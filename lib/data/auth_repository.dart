import 'dart:convert';

import 'package:dio/dio.dart';
import 'api_client.dart';
import 'device_name.dart';
import '../models/auth_models.dart';
import 'remembered_login_storage.dart';

class AuthException implements Exception {
  final String message;
  final List<ApiFieldError> errors;
  AuthException(this.message, this.errors);
}

// One repository class per module, per docs/12-frontend-data-contracts.md §3.
class AuthRepository {
  final ApiClient _client;
  AuthRepository(this._client);

  // Sent with every sign-in: a staff number (employee, technician, vendor
  // staff) then gets a customer session for personal bookings and payments,
  // not its staff role — see backend lib/customerPersona.ts.
  static const customerApp = 'customer';

  Future<LoginResponse> login(String identifier, String password) async {
    try {
      final deviceName = await DeviceName.current();
      final res = await _client.dio.post('/auth/login', data: {
        'identifier': identifier,
        'password': password,
        'deviceName': deviceName,
        'app': customerApp,
      });
      final loginResponse =
          LoginResponse.fromJson(res.data['data'] as Map<String, dynamic>);
      await _client.saveTokens(
        accessToken: loginResponse.accessToken,
        refreshToken: loginResponse.refreshToken,
      );
      return loginResponse;
    } on DioException catch (e) {
      final body = e.response?.data;
      if (body is Map<String, dynamic> && body['errors'] != null) {
        final errors = (body['errors'] as List)
            .map((e) => ApiFieldError.fromJson(e as Map<String, dynamic>))
            .toList();
        throw AuthException(
            body['message'] as String? ?? 'Login failed', errors);
      }
      throw AuthException(
          'Unable to reach the server. Please check your connection.', []);
    }
  }

  // Revokes the Session document server-side before dropping the local copy.
  // Clearing only the local token (the previous behaviour) left the refresh
  // token valid on the backend until it naturally expired, so a leaked token
  // stayed usable after the user had "logged out".
  Future<void> logout() => _client.logout();

  // Every device currently signed in to this account. Self-scoped
  // (auth.routes.ts gates these on authMiddleware alone), so a CUSTOMER role
  // can read and revoke its own sessions.
  Future<List<AuthSession>> listSessions() async {
    final res = await _client.dio.get('/auth/sessions');
    return (res.data['data'] as List)
        .map((s) => AuthSession.fromJson(s as Map<String, dynamic>))
        .toList();
  }

  Future<void> revokeSession(String sessionId) async {
    await _client.dio.delete('/auth/sessions/$sessionId');
  }

  // Signs out everywhere, including this device — the caller is responsible
  // for clearing local tokens and returning to login afterwards.
  Future<void> revokeAllSessions() async {
    await _client.dio.post('/auth/sessions/revoke-all');
  }

  Future<void> requestOtp(String mobile) async {
    try {
      await _client.dio.post('/auth/otp/request', data: {'mobile': mobile});
    } on DioException catch (e) {
      throw _toAuthException(e, 'Failed to send OTP. Please try again.');
    }
  }

  // [rememberMe] decides whether the session survives an app restart — see
  // ApiClient.saveTokens.
  Future<LoginResponse> verifyOtp(String mobile, String otp,
      {bool rememberMe = true}) async {
    try {
      final deviceName = await DeviceName.current();
      final res = await _client.dio.post('/auth/otp/verify', data: {
        'mobile': mobile,
        'otp': otp,
        'deviceName': deviceName,
        'app': customerApp,
      });
      final loginResponse =
          LoginResponse.fromJson(res.data['data'] as Map<String, dynamic>);
      await _client.saveTokens(
        accessToken: loginResponse.accessToken,
        refreshToken: loginResponse.refreshToken,
        persist: rememberMe,
      );
      if (rememberMe) {
        // Last remembered number, offered back on the login screen after logout.
        await RememberedLoginStorage.saveMobile(mobile);
      } else {
        await RememberedLoginStorage.clear();
      }
      return loginResponse;
    } on DioException catch (e) {
      throw _toAuthException(e, 'Incorrect or expired OTP.');
    }
  }

  AuthException _toAuthException(DioException e, String fallback) {
    final body = e.response?.data;
    if (body is Map<String, dynamic> && body['errors'] != null) {
      final errors = (body['errors'] as List)
          .map((e) => ApiFieldError.fromJson(e as Map<String, dynamic>))
          .toList();
      return AuthException(body['message'] as String? ?? fallback, errors);
    }
    if (body is Map<String, dynamic> && body['message'] != null) {
      return AuthException(body['message'] as String, []);
    }
    return AuthException(
        'Unable to reach the server. Please check your connection.', []);
  }
}

// Whether a saved access token is a customer session. Sessions signed in
// before the app sent [AuthRepository.customerApp] still carry a staff role
// (and get "needs a customer account" at checkout), so the splash screen asks
// those to sign in once more. Unreadable tokens count as fine — the server
// remains the judge.
bool isCustomerSessionToken(String? token) {
  if (token == null) return true;
  final parts = token.split('.');
  if (parts.length != 3) return true;
  try {
    final claims = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))));
    if (claims is! Map) return true;
    final role = claims['role'];
    return role == null || role == 'CUSTOMER' || role == 'BUSINESS_CUSTOMER';
  } catch (_) {
    return true;
  }
}
