import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../widgets/lazy_tab_stack.dart';
import '../app_navigator.dart';
import '../providers/location_providers.dart';
import '../providers/notification_providers.dart';
import '../providers/push_providers.dart';
import '../storefront/store_defaults.dart';
import '../storefront/store_providers.dart';
import '../storefront/storefront_screen.dart';
import '../storefront/widgets/store_nav_bar.dart';
import 'my_services_screen.dart';
import 'notifications_screen.dart';
import 'profile_screen.dart';
import 'service_browse_screen.dart';

class MainShell extends ConsumerStatefulWidget {
  final int initialIndex;
  const MainShell({super.key, this.initialIndex = 0});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell>
    with WidgetsBindingObserver {
  late int _index = widget.initialIndex;
  // Tabs visited before the current one, most recent last. The phone's back
  // button walks back through these one at a time instead of closing the app.
  final List<int> _tabHistory = [];

  void _selectTab(int index) {
    if (index == _index) return;
    setState(() {
      _tabHistory
        ..remove(_index)
        ..add(_index);
      _index = index;
    });
  }

  // Back: previous tab first, then Home, then Home's "All" top tab, and
  // only then let the app close.
  void _handleBack() {
    if (_tabHistory.isEmpty &&
        _index == ShellTab.home &&
        ref.read(selectedStoreTabProvider) != StoreBrands.all) {
      ref.read(selectedStoreTabProvider.notifier).state = StoreBrands.all;
      return;
    }
    setState(() {
      if (_tabHistory.isNotEmpty) {
        _index = _tabHistory.removeLast();
      } else {
        _index = 0;
      }
    });
  }

  List<Widget> get _tabs => const [
        StorefrontScreen(),
        MyServicesScreen(),
        ServiceBrowseScreen(title: 'All Categories'),
        ProfileScreen(),
      ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    pendingShellTab.addListener(_applyPendingTab);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(pushNotificationServiceProvider).initialize();
      // A push may have been tapped while this shell was still being built
      // (cold start via getInitialMessage), so consume anything already queued.
      _applyPendingTab();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    pendingShellTab.removeListener(_applyPendingTab);
    super.dispose();
  }

  // Coming back from the system settings page (where the customer may have
  // just allowed location or switched GPS on) retries a lookup that came up
  // empty, so the top bar doesn't stay on the saved address until a restart.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final place = ref.read(currentPlaceProvider);
    if (!place.isLoading && place.valueOrNull == null) {
      ref.invalidate(currentPlaceProvider);
    }
  }

  // Tab switch requested from outside the widget tree — see app_navigator.dart.
  void _applyPendingTab() {
    final requested = pendingShellTab.value;
    if (requested == null) return;
    pendingShellTab.value = null;
    if (!mounted) return;
    _selectTab(requested);
    ref.invalidate(unreadNotificationCountProvider);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(foregroundPushMessageProvider, (previous, next) {
      final message = next.valueOrNull;
      if (message == null) return;
      // A push IS a new notification — the Alerts badge and list have to
      // reflect it without waiting for the user to pull-to-refresh.
      ref.invalidate(unreadNotificationCountProvider);
      ref.invalidate(myNotificationsProvider);

      final title = message.notification?.title;
      final body = message.notification?.body;
      if (body == null) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(title != null ? '$title: $body' : body),
          action: SnackBarAction(
            label: 'View',
            onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const NotificationsScreen())),
          ),
        ),
      );
    });

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        systemNavigationBarColor: Color(0xFFF7F8FA),
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      // Pushed screens (service detail, booking steps…) pop on their own
      // before this is reached; here back only switches tabs.
      child: PopScope(
        canPop: _tabHistory.isEmpty &&
            _index == ShellTab.home &&
            ref.watch(selectedStoreTabProvider) == StoreBrands.all,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _handleBack();
        },
        child: Scaffold(
          body: LazyTabStack(index: _index, children: _tabs),
          bottomNavigationBar: StoreNavBar(
            currentIndex: _index,
            onSelect: _selectTab,
          ),
        ),
      ),
    );
  }
}
