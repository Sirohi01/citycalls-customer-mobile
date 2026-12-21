import 'dart:convert';

import 'package:citycalls_customer/data/auth_repository.dart';
import 'package:flutter_test/flutter_test.dart';

String _token(Map<String, Object?> claims) {
  String part(Object value) =>
      base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
  return '${part({'alg': 'HS256'})}.${part(claims)}.signature';
}

void main() {
  test('customer and business customer tokens are customer sessions', () {
    expect(isCustomerSessionToken(_token({'role': 'CUSTOMER'})), isTrue);
    expect(isCustomerSessionToken(_token({'role': 'BUSINESS_CUSTOMER'})), isTrue);
    expect(
        isCustomerSessionToken(
            _token({'role': 'CUSTOMER', 'persona': 'CUSTOMER'})),
        isTrue);
  });

  test('a staff-role token needs a fresh customer sign-in', () {
    expect(isCustomerSessionToken(_token({'role': 'TECHNICIAN'})), isFalse);
    expect(isCustomerSessionToken(_token({'role': 'EMPLOYEE'})), isFalse);
  });

  test('missing or unreadable tokens are left to the server', () {
    expect(isCustomerSessionToken(null), isTrue);
    expect(isCustomerSessionToken('not-a-jwt'), isTrue);
    expect(isCustomerSessionToken('a.%%%.c'), isTrue);
  });
}
