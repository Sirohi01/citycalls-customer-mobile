import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import '../providers/auth_providers.dart';
import '../providers/customer_providers.dart';
import '../providers/location_providers.dart';
import '../providers/notification_providers.dart';
import '../models/customer_models.dart';
import '../screens/profile_screen.dart';
import '../screens/service_browse_screen.dart';
import '../screens/notifications_screen.dart';
import '../theme/app_theme.dart';
import 'voice_search_sheet.dart';

/// Fixed header: menu, logo and notifications. [foreground] is the icon and
/// text colour — white on the dark headers, dark on a light one.
class CustomTopBar extends StatelessWidget {
  final Color foreground;
  const CustomTopBar({super.key, this.foreground = Colors.white});

  @override
  Widget build(BuildContext context) => _HeaderRow(foreground: foreground);
}

/// Location picker + search bar. Lives inside the home screen's scroll view
/// so it scrolls away with the content while [CustomTopBar] stays pinned.
class TopBarLocationSearch extends ConsumerWidget {
  final Color foreground;
  const TopBarLocationSearch({super.key, this.foreground = Colors.white});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(myProfileProvider);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        children: [
          const SizedBox(height: 8),
          _LocationRow(profile: profile, foreground: foreground),
          const SizedBox(height: 12),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: _SearchBar(),
          ),
        ],
      ),
    );
  }
}

class _HeaderRow extends ConsumerWidget {
  final Color foreground;
  const _HeaderRow({required this.foreground});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The lime "City" washes out on a light header; use the brand green there.
    final cityColor = foreground == Colors.white
        ? const Color(0xFF8BD450)
        : const Color(0xFF16A34A);
    final hasUnreadNotification = ref
            .watch(myNotificationsProvider)
            .valueOrNull
            ?.any((notification) => !notification.isRead) ??
        false;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          InkWell(
            onTap: () => Scaffold.of(context).openDrawer(),
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.all(4.0),
              child: Icon(Icons.menu_rounded, size: 28, color: foreground),
            ),
          ),
          // The logo asset has dark "Calls" lettering, which disappears on
          // the dark header — so the wordmark is drawn as text instead.
          Text.rich(
            TextSpan(
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.5,
                height: 1,
              ),
              children: [
                TextSpan(text: 'City', style: TextStyle(color: cityColor)),
                TextSpan(
                    text: 'Calls',
                    style: TextStyle(
                        color: foreground, fontWeight: FontWeight.w500)),
              ],
            ),
          ),
          InkWell(
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const NotificationsScreen()),
              );
            },
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.all(4.0),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(Icons.notifications_none_rounded,
                      size: 26, color: foreground),
                  if (hasUnreadNotification)
                    Positioned(
                      top: 2,
                      right: 2,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: const Color(0xFFEF4444),
                          shape: BoxShape.circle,
                          border: Border.all(
                              color: const Color(0xFF0B0B0B), width: 1.5),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LocationRow extends ConsumerWidget {
  final AsyncValue profile;
  final Color foreground;
  const _LocationRow({required this.profile, required this.foreground});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentLocation = ref.watch(currentLocationProvider);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: profile.when(
        data: (customer) {
          final c = customer as Customer;
          final addresses = c.addresses;
          final primary = addresses.isEmpty
              ? null
              : addresses.firstWhere((a) => a.isDefault,
                  orElse: () => addresses.first);

          final savedText = primary == null
              ? 'Select Location'
              : '${primary.city}, ${primary.state}';
          final locationText = currentLocation.when(
            data: (current) => current ?? savedText,
            loading: () => 'Fetching location...',
            error: (_, __) => savedText,
          );

          // The chevron here used to be decoration on a non-tappable Row —
          // it looked like a location switcher and did nothing. It now opens
          // the saved-address picker and writes the choice back through
          // isDefault, which is what the rest of the app reads.
          return InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => _openPicker(context, ref, c),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Icon(Icons.location_on, color: foreground, size: 20),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      locationText,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: foreground,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.keyboard_arrow_down_rounded,
                      color: foreground, size: 20),
                ],
              ),
            ),
          );
        },
        loading: () => const SizedBox(height: 20),
        error: (_, __) => const SizedBox(height: 20),
      ),
    );
  }

  void _openPicker(BuildContext context, WidgetRef ref, Customer customer) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => _LocationPickerSheet(customer: customer),
    );
  }
}

class _LocationPickerSheet extends ConsumerStatefulWidget {
  final Customer customer;
  const _LocationPickerSheet({required this.customer});

  @override
  ConsumerState<_LocationPickerSheet> createState() =>
      _LocationPickerSheetState();
}

class _LocationPickerSheetState extends ConsumerState<_LocationPickerSheet> {
  String? _saving;

  // Permission is normally asked at app start; this is the retry path for a
  // customer who said no, or has GPS switched off. When the OS won't prompt
  // again it takes them to the settings page that can fix it — MainShell
  // re-checks when they come back.
  Future<void> _useCurrentLocation() async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final access = await ensureLocationAccess();
    switch (access) {
      case LocationAccess.granted:
        ref.invalidate(currentPlaceProvider);
        navigator.pop();
      case LocationAccess.serviceOff:
        navigator.pop();
        messenger.showSnackBar(const SnackBar(
            content: Text('Turn on location (GPS), then come back.')));
        await Geolocator.openLocationSettings();
      case LocationAccess.deniedForever:
        navigator.pop();
        messenger.showSnackBar(const SnackBar(
            content: Text('Allow location for CityCalls in Settings.')));
        await Geolocator.openAppSettings();
      case LocationAccess.denied:
        messenger.showSnackBar(const SnackBar(
            content: Text('Location permission is needed to use your current location.')));
    }
  }

  Future<void> _select(CustomerAddress address) async {
    if (address.isDefault) {
      Navigator.pop(context);
      return;
    }
    setState(() => _saving = address.id);
    final previousDefault = widget.customer.addresses
        .where((a) => a.isDefault)
        .map((a) => a.id)
        .firstOrNull;
    try {
      await ref.read(customerRepositoryProvider).setDefaultAddress(
            widget.customer.id,
            address.id,
            previousDefaultId: previousDefault,
          );
      ref.invalidate(myProfileProvider);
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = null);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text("Couldn't change your location. Please try again.")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final addresses = widget.customer.addresses;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Your location',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            const Text(
              'Used to find the branch that serves you.',
              style: TextStyle(fontSize: 12.5, color: AppColors.neutral500),
            ),
            const SizedBox(height: 14),
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: _useCurrentLocation,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF16A34A)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.my_location, size: 20, color: Color(0xFF16A34A)),
                    SizedBox(width: 12),
                    Text(
                      'Use current location',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                        color: Color(0xFF16A34A),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            if (addresses.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  "You haven't saved an address yet.",
                  style: TextStyle(fontSize: 13.5, color: AppColors.neutral500),
                ),
              )
            else
              ConstrainedBox(
                constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(context).size.height * 0.45),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: addresses.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) => _addressTile(addresses[i]),
                ),
              ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: () {
                Navigator.pop(context);
                // Profile opens with Saved Addresses as the first section.
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const ProfileScreen()),
                );
              },
              icon: const Icon(Icons.add_location_alt_outlined, size: 18),
              label: const Text('Manage addresses'),
              style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(46)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _addressTile(CustomerAddress address) {
    final selected = address.isDefault;
    final busy = _saving == address.id;

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: _saving != null ? null : () => _select(address),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? const Color(0xFF16A34A) : AppColors.neutral200,
            width: selected ? 1.5 : 1,
          ),
          color: selected ? const Color(0xFFF0FDF4) : AppColors.white,
        ),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              size: 20,
              color: selected ? const Color(0xFF16A34A) : AppColors.neutral500,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    address.label?.isNotEmpty == true
                        ? address.label!
                        : '${address.city}, ${address.state}',
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 13.5),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [address.line1, address.city, address.pinCode]
                        .where((v) => v != null && v.isNotEmpty)
                        .join(', '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.neutral500,
                        height: 1.35),
                  ),
                ],
              ),
            ),
            if (busy)
              const SizedBox(
                  height: 16,
                  width: 16,
                  child: CircularProgressIndicator(strokeWidth: 2)),
          ],
        ),
      ),
    );
  }
}

class _SearchBar extends StatelessWidget {
  const _SearchBar();

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const ServiceBrowseScreen()),
        );
      },
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.25),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            const Icon(Icons.search_rounded,
                color: Color(0xFF334155), size: 24),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'Search for “AC Repair”, “Home Cleaning”...',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Color(0xFF64748B),
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(width: 8),
            InkWell(
              onTap: () => startVoiceSearch(context),
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding: const EdgeInsets.all(7),
                decoration: const BoxDecoration(
                  color: Color(0xFFDCFCE7),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.mic_rounded,
                    color: Color(0xFF16A34A), size: 18),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
