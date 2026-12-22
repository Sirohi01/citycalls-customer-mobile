import 'dart:async';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:material_ui/material_ui.dart';
import '../app_navigator.dart';
import '../screens/my_complaints_screen.dart';
import '../screens/notifications_screen.dart';
import '../screens/service_request_detail_screen.dart';
import 'customer_repository.dart';
import 'permission_queue.dart';

// Registers this device's FCM token with the backend so
// PUSH-channel notifications (citycalls-api's src/lib/pushAdapter.ts) can
// actually reach it. Token registration, foreground listening, and routing
// a tapped notification to the screen it's about — permission is requested
// here too since Android 13+ and iOS both require an explicit runtime
// prompt, not just declaring it in the manifest/plist.
class PushNotificationService {
  final CustomerRepository _customerRepo;
  PushNotificationService(this._customerRepo);

  bool _tapHandlersAttached = false;
  bool _active = false;
  int _generation = 0;

  void stop() {
    _active = false;
    _generation++;
    _tokenRefreshSub?.cancel();
    _tokenRefreshSub = null;
  }

  StreamSubscription<String>? _tokenRefreshSub;

  Future<void> initialize() async {
    stop();
    _active = true;
    final generation = _generation;
    try {
      final messaging = FirebaseMessaging.instance;
      await PermissionQueue.run(() =>
          messaging.requestPermission(alert: true, badge: true, sound: true));
      if (generation != _generation) return;
      final token = await messaging.getToken();
      if (generation != _generation) return;
      if (token != null) await _registerSafely(token);
      if (generation != _generation) return;
      _tokenRefreshSub = messaging.onTokenRefresh.listen(_registerSafely);
      _attachTapHandlers(messaging);
    } catch (_) {
      // Push registration is best-effort.
    }
  }

  // Tapping a push used to do nothing at all — the app only ever showed a
  // SnackBar for foreground messages and ignored the tap entirely, so a
  // notification about a job was a dead end.
  //
  // citycalls-api sends only `{triggerKey}` as the push data payload
  // (src/lib/notifications.ts), with no entity id, so this routes to the
  // right SCREEN rather than to the exact record. Deep-linking to a single
  // service request needs the backend to include its id in that payload.
  void _attachTapHandlers(FirebaseMessaging messaging) {
    if (_tapHandlersAttached) return;
    _tapHandlersAttached = true;

    FirebaseMessaging.onMessageOpenedApp.listen(_openFor);
    // Android shows nothing for a push while the app is open: show it here.
    FirebaseMessaging.onMessage.listen(_showInApp);

    // A push that launched the app from terminated state isn't delivered
    // through onMessageOpenedApp — it's only readable once, here.
    final generation = _generation;
    messaging.getInitialMessage().then((message) {
      if (generation == _generation && message != null) _openFor(message);
    });
  }

  void _showInApp(RemoteMessage message) {
    if (!_active) return;
    final context = appNavigatorKey.currentContext;
    final title = message.notification?.title;
    final body = message.notification?.body;
    if (context == null || (title == null && body == null)) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    // A newer push replaces the one on screen instead of queueing behind it.
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      duration: const Duration(seconds: 5),
      // Flutter keeps a SnackBar with an action until it is tapped away;
      // this one leaves by itself (and can still be swiped away).
      persist: false,
      content: Text([if (title != null) title, if (body != null) body].join('\n'),
          maxLines: 3, overflow: TextOverflow.ellipsis),
      action: SnackBarAction(label: 'View', onPressed: () => _openFor(message)),
    ));
  }

  void _openFor(RemoteMessage message) {
    if (!_active) return;
    final navigator = appNavigator;
    if (navigator == null) return;
    final triggerKey =
        (message.data['triggerKey'] ?? '').toString().toLowerCase();

    // Complaints aren't a tab, and MyComplaintsScreen has its own AppBar, so
    // it's safe to push as a route.
    if (triggerKey.contains('complaint')) {
      navigator
          .push(MaterialPageRoute(builder: (_) => const MyComplaintsScreen()));
      return;
    }

    // Booking-related pushes go to the Bookings tab. Unwind to the shell and
    // switch tabs rather than pushing MyServicesScreen on top of the stack —
    // it has no back affordance of its own.
    if (_isBookingTrigger(triggerKey)) {
      pendingShellTab.value = ShellTab.bookings;
      navigator.popUntil((route) => route.isFirst);
      // The server sends the booking's id: open it straight away, so an
      // estimate push lands where the customer can approve it.
      final requestId = message.data['serviceRequestId']?.toString();
      if (requestId != null && requestId.isNotEmpty) {
        navigator.push(MaterialPageRoute(
            builder: (_) => ServiceRequestDetailScreen(requestId: requestId)));
      }
      return;
    }

    // Everything else opens the notifications list. It's no longer a bottom
    // tab, but it has its own back button, so it's safe to push as a route.
    navigator.popUntil((route) => route.isFirst);
    navigator
        .push(MaterialPageRoute(builder: (_) => const NotificationsScreen()));
  }

  bool _isBookingTrigger(String triggerKey) =>
      triggerKey.contains('service_request') ||
      triggerKey.contains('estimate') ||
      triggerKey.contains('invoice') ||
      triggerKey.contains('payment') ||
      triggerKey.contains('visit') ||
      triggerKey.contains('technician');

  Future<void> _registerSafely(String token) async {
    if (!_active) return;
    try {
      await _customerRepo.registerFcmToken(token);
    } catch (_) {
      // Best-effort — a failed registration just means this device won't
      // get pushes until the next successful attempt (app resume, token
      // refresh), not worth surfacing to the user over.
    }
  }

  // Called on logout — without this, a device keeps receiving the outgoing
  // account's pushes (or worse, whoever logs in next on this device would
  // receive the previous account's tokens still registered against them,
  // since registerFcmToken uses $addToSet without ever clearing old owners).
  Future<void> unregisterCurrentToken() async {
    stop();
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) await _customerRepo.unregisterFcmToken(token);
    } catch (_) {
      // Best-effort on logout too — worst case the token lingers on the old
      // account until it naturally goes stale/gets replaced.
    }
  }
}
