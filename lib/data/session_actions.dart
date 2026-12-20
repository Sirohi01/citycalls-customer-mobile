import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../app_navigator.dart';
import '../providers/auth_providers.dart';
import '../providers/booking_providers.dart';
import '../providers/complaint_providers.dart';
import '../providers/customer_providers.dart';
import '../providers/favourites_providers.dart';
import '../providers/finance_providers.dart';
import '../providers/notification_providers.dart';
import '../providers/push_providers.dart';
import '../providers/realtime_providers.dart';
import '../providers/service_request_providers.dart';
import '../screens/otp_request_screen.dart';
import '../storefront/store_providers.dart';

bool _signingOut = false;

Future<void> signOut(BuildContext context, {bool everywhere = false}) async {
  if (_signingOut) return;
  _signingOut = true;
  final container = ProviderScope.containerOf(context);
  final navigator = Navigator.of(context);
  final client = container.read(apiClientProvider);
  final generation = client.sessionGeneration;

  try {
    await container
        .read(pushNotificationServiceProvider)
        .unregisterCurrentToken()
        .timeout(const Duration(seconds: 2), onTimeout: () {});
    if (generation != client.sessionGeneration) return;
    final auth = container.read(authRepositoryProvider);
    container.read(socketServiceProvider).disconnect();
    if (everywhere) {
      await auth.revokeAllSessions();
      await container.read(apiClientProvider).clearTokens();
    } else {
      await auth.logout();
    }

    if (!navigator.mounted) return;
    navigator.pushAndRemoveUntil(
      PageRouteBuilder<void>(
        pageBuilder: (_, __, ___) => const OtpRequestScreen(),
        transitionDuration: Duration.zero,
      ),
      (route) => false,
    );
    resetSessionState(container);
  } finally {
    _signingOut = false;
  }
}

void resetSessionState(ProviderContainer container) {
  container.read(pushNotificationServiceProvider).stop();
  pendingShellTab.value = null;
  // The next account on this phone shouldn't see what this one browsed.
  container.read(recentlyViewedProvider.notifier).clear();
  WidgetsBinding.instance.addPostFrameCallback((_) {
    container.invalidate(authProvider);
    container.invalidate(myProfileProvider);
    container.invalidate(profilePhotoUrlProvider);
    container.invalidate(profileSetupProvider);
    container.invalidate(favouritesProvider);
    container.invalidate(activeSessionsProvider);
    container.invalidate(customerProductsProvider);
    container.invalidate(bookingBranchProvider);
    container.invalidate(myComplaintsProvider);
    container.invalidate(complaintDetailProvider);
    container.invalidate(myNotificationsProvider);
    container.invalidate(unreadNotificationCountProvider);
    container.invalidate(myServiceRequestsProvider);
    container.invalidate(serviceRequestDetailProvider);
    container.invalidate(assignmentHistoryProvider);
    container.invalidate(activityLogProvider);
    container.invalidate(serviceVisitsProvider);
    container.invalidate(reopenHistoryProvider);
    container.invalidate(estimateForRequestProvider);
    container.invalidate(proformaForRequestProvider);
    container.invalidate(invoiceForRequestProvider);
    container.invalidate(paymentsForInvoiceProvider);
    container.invalidate(invoiceNotesProvider);
    container.invalidate(serviceRequestRealtimeProvider);
    container.invalidate(selectedStoreTabProvider);
  });
}
