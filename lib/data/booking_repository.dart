import 'dart:io';

import 'package:dio/dio.dart';

import 'api_client.dart';
import '../models/booking_models.dart';
import '../models/catalog_models.dart';

// One repository class per module, per docs/12-frontend-data-contracts.md §3.
// Backs the Booking flow (docs/rohit/05-customer-app-screen-list.md's
// "Booking" flow) — product/address selection, issue image upload, and the
// final POST /service-requests submit.
class BookingRepository {
  final ApiClient _client;
  // Server the services come from (see auth_providers' catalog client), so a
  // service's diagnostics are looked up where that service actually lives.
  final ApiTarget _catalogClient;
  BookingRepository(this._client, {required this._catalogClient});

  Future<List<CustomerProductSummary>> listProducts(String customerId) async {
    final res = await _client.dio.get('/customers/me/products');
    return (res.data['data'] as List)
        .map((p) => CustomerProductSummary.fromJson(p as Map<String, dynamic>))
        .toList();
  }

  // Returns the new appliance's id so the booking flow can select it straight
  // away; null if the response doesn't carry one.
  Future<String?> addProduct(
    String customerId, {
    required String brandId,
    required String productTypeId,
    String? modelNumber,
  }) async {
    final res = await _client.dio.post(
      '/customers/me/products',
      data: {
        'brandId': brandId,
        'productTypeId': productTypeId,
        if (modelNumber != null && modelNumber.isNotEmpty)
          'modelNumber': modelNumber,
      },
    );
    final data = res.data is Map ? (res.data as Map)['data'] : null;
    return data is Map ? data['_id'] as String? : null;
  }

  Future<List<ServiceCategory>> listMasters(String masterType) async {
    final res = await _client.dio.get(
      '/masters/$masterType',
      queryParameters: {'active': true, 'limit': 100},
    );
    return (res.data['data'] as List)
        .map((m) => ServiceCategory.fromJson(m as Map<String, dynamic>))
        .toList();
  }

  // Only the symptoms actually linked to this service (Service.symptomIds) —
  // not the full global SYMPTOM master list, which mixes in every other
  // appliance's issues too.
  Future<List<ServiceCategory>> listServiceSymptoms(String serviceId) async {
    final res = await _catalogClient.dio.get(
      '/services/$serviceId/diagnostics',
    );
    final symptoms = res.data['data']['symptoms'] as List;
    return symptoms
        .map((m) => ServiceCategory.fromJson(m as Map<String, dynamic>))
        .toList();
  }

  Future<void> addAddress(String customerId, AddressDraft address) async {
    await _client.dio.post(
      '/customers/me/addresses',
      data: address.toAddAddressJson(),
    );
  }

  // Uploaded against entityType 'CUSTOMER' since the ServiceRequest doesn't
  // exist yet at this point in the flow — the resulting URL is what actually
  // gets submitted as part of createServiceRequestSchema's `images: string[]`,
  // this isn't a permanent association to the customer entity.
  Future<String> uploadIssueImage(String customerId, File file) async {
    final signedRes = await _client.dio.post(
      '/files/signed-upload',
      data: {
        'category': 'ISSUE_IMAGE',
        'entityType': 'CUSTOMER',
        'entityId': customerId,
      },
    );
    final signed = signedRes.data['data'] as Map<String, dynamic>;

    if (signed['mode'] == 'CLOUDINARY') {
      final form = FormData.fromMap({
        'file': await MultipartFile.fromFile(file.path),
        'timestamp': signed['timestamp'].toString(),
        'signature': signed['signature'],
        'api_key': signed['apiKey'],
        'folder': signed['folder'],
      });
      // Deliberately a bare Dio(), not _client.dio — Cloudinary must not
      // receive our API's Authorization/Bearer header.
      final cloudinaryRes = await Dio().post(
        'https://api.cloudinary.com/v1_1/${signed['cloudName']}/auto/upload',
        data: form,
      );
      final confirmRes = await _client.dio.post(
        '/files/confirm',
        data: {
          'category': 'ISSUE_IMAGE',
          'entityType': 'CUSTOMER',
          'entityId': customerId,
          'publicId': cloudinaryRes.data['public_id'],
          'url': cloudinaryRes.data['secure_url'],
          'mimeType': 'image/jpeg',
          'sizeBytes': await file.length(),
        },
      );
      return confirmRes.data['data']['url'] as String;
    }

    final form = FormData.fromMap({
      'file': await MultipartFile.fromFile(file.path),
      'category': 'ISSUE_IMAGE',
      'entityType': 'CUSTOMER',
      'entityId': customerId,
    });
    final res = await _client.dio.post('/files/upload', data: form);
    return res.data['data']['url'] as String;
  }

  Future<AppointmentSlotsResult> getAppointmentSlots(
    String branchId,
    DateTime date,
  ) async {
    final res = await _client.dio.get(
      '/appointment-slots',
      queryParameters: {
        'branchId': branchId,
        // Date-only on the wire — the backend buckets by calendar day, sending
        // a full local timestamp risks the UTC-converted date landing on the
        // wrong side of midnight for the branch's day boundary.
        'date':
            '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}',
      },
    );
    return AppointmentSlotsResult.fromJson(
      res.data['data'] as Map<String, dynamic>,
    );
  }

  Future<Map<String, dynamic>> quote(BookingDraft draft) async {
    final res = await _client.dio.post(
      '/service-requests/quote',
      data: {
        'serviceId': draft.serviceId,
        'addressSnapshot': draft.address!.toAddressSnapshotJson(),
        ...draft.choiceJson(),
      },
    );
    return Map<String, dynamic>.from(res.data['data'] as Map);
  }

  Map<String, dynamic> _bookingBody(
    BookingDraft draft,
    String customerId, {
    double? expectedTotal,
    String? bookingAttemptId,
    String? paymentMode,
  }) =>
      {
        if (bookingAttemptId != null) 'bookingAttemptId': bookingAttemptId,
        ...draft.choiceJson(),
        'expectedTotal': expectedTotal ?? draft.total,
        'customerId': customerId,
        if (draft.customerProductIds.isNotEmpty)
          'customerProductIds': draft.customerProductIds,
        'addressSnapshot': draft.address!.toAddressSnapshotJson(),
        'serviceId': draft.serviceId,
        'symptoms': draft.symptoms,
        if (draft.notes != null && draft.notes!.isNotEmpty)
          'notes': draft.notes,
        'images': draft.imageUrls,
        'source': 'CUSTOMER_APP',
        if (paymentMode != null) 'paymentMode': paymentMode,
        if (draft.scheduledDate != null)
          'scheduledDate': '${draft.scheduledDate!.toIso8601String()}+05:30',
        if (draft.scheduledSlot != null) 'scheduledSlot': draft.scheduledSlot,
      };

  /// Pay after service (and every appliance repair).
  Future<Map<String, dynamic>> createServiceRequest(
    BookingDraft draft,
    String customerId, {
    double? expectedTotal,
    String? bookingAttemptId,
  }) async {
    final res = await _client.dio.post(
      '/service-requests',
      data: _bookingBody(draft, customerId,
          expectedTotal: expectedTotal,
          bookingAttemptId: bookingAttemptId,
          paymentMode: draft.prepayable ? 'AFTER_SERVICE' : null),
    );
    return res.data['data'] as Map<String, dynamic>;
  }

  /// Pay now: the server re-prices the booking and opens a Razorpay order.
  /// The booking is created only after the payment is verified.
  Future<BookingCheckout> startCheckout(
    BookingDraft draft,
    String customerId, {
    required double expectedTotal,
    required String bookingAttemptId,
  }) async {
    final res = await _client.dio.post(
      '/service-requests/checkout',
      data: _bookingBody(draft, customerId,
          expectedTotal: expectedTotal,
          bookingAttemptId: bookingAttemptId,
          paymentMode: 'ONLINE'),
    );
    return BookingCheckout.fromJson(
        Map<String, dynamic>.from(res.data['data'] as Map));
  }

  Future<BookingCheckout> confirmCheckout({
    required String orderId,
    required String paymentId,
    required String signature,
  }) async {
    final res = await _client.dio.post(
      '/service-requests/checkout/confirm',
      data: {'orderId': orderId, 'paymentId': paymentId, 'signature': signature},
    );
    return BookingCheckout.fromJson(
        Map<String, dynamic>.from(res.data['data'] as Map),
        orderId: orderId);
  }

  /// After a lost connection or a closed payment sheet: did it go through?
  Future<BookingCheckout> checkoutStatus(String orderId) async {
    final res = await _client.dio.get('/service-requests/checkout/$orderId');
    return BookingCheckout.fromJson(
        Map<String, dynamic>.from(res.data['data'] as Map),
        orderId: orderId);
  }
}
