import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/booking_repository.dart';
import '../models/booking_models.dart';
import '../models/catalog_models.dart';
import 'auth_providers.dart';
import 'customer_providers.dart';
import 'catalog_providers.dart';

final bookingRepositoryProvider = Provider<BookingRepository>((ref) {
  return BookingRepository(
    ref.watch(apiClientProvider),
    catalogClient: ref.watch(catalogApiClientProvider),
  );
});

final customerProductsProvider = FutureProvider<List<CustomerProductSummary>>((ref) async {
  final customerId = (await ref.watch(myProfileProvider.future)).id;
  return ref.watch(bookingRepositoryProvider).listProducts(customerId);
});

final brandsProvider = FutureProvider<List<ServiceCategory>>((ref) {
  return ref.watch(bookingRepositoryProvider).listMasters('BRAND');
});

final productTypesProvider = FutureProvider<List<ServiceCategory>>((ref) {
  return ref.watch(bookingRepositoryProvider).listMasters('PRODUCT_TYPE');
});

// Scoped to the service being booked — shows only the symptoms actually
// linked to that appliance/service (Service.symptomIds), not every symptom
// across every product in the catalog.
final serviceSymptomsProvider = FutureProvider.family<List<ServiceCategory>, String>((ref, serviceId) {
  return ref.watch(bookingRepositoryProvider).listServiceSymptoms(serviceId);
});

// Coverage can be reused as the user moves through the wizard with the same
// service and PIN. A different address PIN gets its own check.
final bookingBranchProvider = FutureProvider.autoDispose
    .family<CoverageResult, ({String serviceId, String pinCode})>((ref, args) async {
  final link = ref.keepAlive();
  final expiry = Timer(const Duration(minutes: 2), link.close);
  ref.onDispose(expiry.cancel);
  try {
    final coverage = await ref
        .watch(catalogRepositoryProvider)
        .checkCoverage(args.serviceId, args.pinCode);
    if (!coverage.serviceable) link.close();
    return coverage;
  } catch (_) {
    link.close();
    rethrow;
  }
});

final appointmentSlotsProvider = FutureProvider.autoDispose.family<AppointmentSlotsResult, ({String branchId, DateTime date})>((ref, args) {
  return ref.watch(bookingRepositoryProvider).getAppointmentSlots(args.branchId, args.date);
});
