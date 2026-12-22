import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/catalog_providers.dart';
import '../providers/booking_providers.dart';
import '../providers/customer_providers.dart';
import '../providers/favourites_providers.dart';
import '../providers/location_providers.dart';
import 'favourites_screen.dart';
import '../models/catalog_models.dart';
import '../models/customer_models.dart';
import '../widgets/media_gallery.dart';
import '../models/media_models.dart';
import '../models/booking_models.dart';
import 'booking/address_select_screen.dart';
import 'booking/booking_tint.dart';
import 'booking/product_select_screen.dart';
import '../widgets/state_views.dart';
import '../storefront/pricing.dart';
import '../storefront/service_groups.dart';
import '../storefront/store_defaults.dart' show StoreBrands;
import '../storefront/store_providers.dart'
    show recentlyViewedProvider, serviceLookProvider;
import '../storefront/store_theme.dart';
import '../storefront/widgets/store_header.dart' show BrandMark;
import '../storefront/widgets/store_kit.dart' show ServiceArt;

/// One service: photos, price and options, what's included, coverage check
/// and the Book button. The page wears its brand's theme — ClapPro amber,
/// HiGlow olive and gold, otherwise the CityCalls dark and lime — taken from
/// that brand tab's theme in admin.
class ServiceDetailScreen extends ConsumerStatefulWidget {
  final String serviceId;

  /// The service as a list already had it, so the page (and its colours)
  /// show straight away while the full record loads.
  final Service? initial;
  const ServiceDetailScreen({super.key, required this.serviceId, this.initial});

  @override
  ConsumerState<ServiceDetailScreen> createState() =>
      _ServiceDetailScreenState();
}

// Where the PIN code being checked came from.
enum _PinSource { current, saved, manual }

const _kTitle = Color(0xFF0F172A);
const _kBody = Color(0xFF475569);
const _kMuted = Color(0xFF64748B);
const _kFaint = Color(0xFF94A3B8);
const _kGreen = Color(0xFF16A34A);

/// Colours for one service page, worked out from its brand theme.
class _Look {
  final StoreTheme theme;
  final String? brand;
  const _Look(this.theme, this.brand);

  Color get page => theme.page;
  Color get accent => theme.accent;

  /// Headings: the theme's dark brand ink (deep olive on HiGlow, brown on
  /// ClapPro), never lighter than readable.
  Color get title =>
      theme.panelTitle.computeLuminance() < 0.2 ? theme.panelTitle : _kTitle;

  /// The accent, darkened enough to read on the light page.
  Color get ink {
    if (theme.accent.computeLuminance() < 0.3) return theme.accent;
    final hsl = HSLColor.fromColor(theme.accent);
    return hsl.withLightness(hsl.lightness.clamp(0.0, 0.34)).toColor();
  }

  Color get soft =>
      Color.alphaBlend(theme.accent.withValues(alpha: 0.14), Colors.white);
  Color get line => Color.alphaBlend(
    theme.accent.withValues(alpha: 0.22),
    const Color(0xFFE8EAED),
  );

  /// Main button: the dark brand colour with accent text on dark themes
  /// (HiGlow, CityCalls), the accent itself on light ones (ClapPro).
  Color get ctaBg => theme.darkHeader ? theme.headerTop : theme.accent;
  Color get ctaFg => theme.darkHeader ? theme.accent : theme.onAccent;

  String get brandName => StoreBrands.label(brand ?? StoreBrands.all);
}

class _LookScope extends InheritedWidget {
  final _Look look;
  const _LookScope({required this.look, required super.child});

  static _Look of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_LookScope>()!.look;

  @override
  bool updateShouldNotify(_LookScope old) =>
      old.look.theme != look.theme || old.look.brand != look.brand;
}

class _ServiceDetailScreenState extends ConsumerState<ServiceDetailScreen> {
  final _pinCodeController = TextEditingController();
  CoverageResult? _coverage;
  bool _checking = false;
  String? _checkingPin;
  int _coverageCheck = 0;
  String? _checkError;
  _PinSource _pinSource = _PinSource.manual;
  String? _savedAddressId;
  // Set once the customer picks a source or types a PIN themselves, so a
  // slow location lookup finishing afterwards can't overwrite their choice.
  bool _userPicked = false;
  // Admin-set price option (e.g. "2 BHK") the customer picked.
  String? _optionKey;
  _Look _look = const _Look(StoreThemes.classic, null);

  @override
  void initState() {
    super.initState();
    _applyDefaultPin();
    // Feeds Home's "Continue browsing" rail.
    ref.read(recentlyViewedProvider.notifier).record(widget.serviceId);
  }

  Future<void> _applyDefaultPin() async {
    final current = ref.read(currentPlaceProvider).valueOrNull;
    if (current != null && current.hasPin) {
      _useCurrent(current);
      return;
    }
    try {
      final customer = await ref.read(myProfileProvider.future);
      if (!mounted || _userPicked) return;
      final latestLocation = ref.read(currentPlaceProvider).valueOrNull;
      if (latestLocation != null && latestLocation.hasPin) {
        _useCurrent(latestLocation);
        return;
      }
      if (customer.addresses.isNotEmpty) {
        _useSaved(
          customer.addresses.firstWhere(
            (address) => address.isDefault,
            orElse: () => customer.addresses.first,
          ),
        );
        return;
      }
    } catch (_) {
      // A location or manual PIN can still be used.
    }
    if (!mounted || _userPicked) return;
    try {
      final place = await ref
          .read(currentPlaceProvider.future)
          .timeout(const Duration(seconds: 4));
      if (mounted && !_userPicked && place != null && place.hasPin) {
        _useCurrent(place);
      }
    } catch (_) {
      // Leave the manual PIN field available.
    }
  }

  void _useCurrent(CurrentPlace place) {
    setState(() {
      _pinCodeController.text = place.pinCode;
      _pinSource = _PinSource.current;
      _savedAddressId = null;
    });
    _checkCoverage();
  }

  void _useSaved(CustomerAddress address) {
    setState(() {
      _pinCodeController.text = address.pinCode;
      _pinSource = _PinSource.saved;
      _savedAddressId = address.id;
    });
    _checkCoverage();
  }

  @override
  void dispose() {
    _pinCodeController.dispose();
    super.dispose();
  }

  Future<void> _checkCoverage() async {
    final pinCode = _pinCodeController.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(pinCode) ||
        (_checking && _checkingPin == pinCode)) {
      return;
    }
    final check = ++_coverageCheck;
    setState(() {
      _checkingPin = pinCode;
      _checking = true;
      _checkError = null;
      _coverage = null;
    });
    try {
      final result = await ref.read(
        bookingBranchProvider((serviceId: widget.serviceId, pinCode: pinCode))
            .future,
      );
      if (mounted && check == _coverageCheck) {
        setState(() => _coverage = result);
      }
    } catch (_) {
      if (mounted && check == _coverageCheck) {
        setState(() => _checkError = 'Could not check coverage. Try again.');
      }
    } finally {
      if (mounted && check == _coverageCheck) {
        setState(() => _checking = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(serviceDetailProvider(widget.serviceId));
    final s = async.valueOrNull ?? widget.initial;
    final look = ref.watch(serviceLookProvider(s?.categoryId));
    _look = _Look(look.theme, look.brand);
    final media = ref.watch(serviceMediaProvider(widget.serviceId));
    final catalogRepo = ref.read(catalogRepositoryProvider);
    final files = media.valueOrNull ?? const <MediaFile>[];
    final imageUrls = files
        .where((f) => !f.isVideo)
        .map(catalogRepo.resolveMediaUrl)
        .toList();
    final videos = files.where((f) => f.isVideo).toList();

    return _LookScope(
      look: _look,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: _look.theme.darkHeader
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        child: Scaffold(
          backgroundColor: _look.page,
          body: s == null
              ? Column(
                  children: [
                    _HeaderBand(
                      serviceId: widget.serviceId,
                      overlap: 0,
                      child: const SizedBox(height: 18),
                    ),
                    Expanded(
                      child: async.hasError
                          ? Center(
                              child: AppErrorView(
                                error: async.error!,
                                onRetry: () => ref.invalidate(
                                  serviceDetailProvider(widget.serviceId),
                                ),
                              ),
                            )
                          : Center(
                              child: CircularProgressIndicator(
                                color: _look.ink,
                              ),
                            ),
                    ),
                  ],
                )
              : CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(
                      child: _HeaderBand(
                        serviceId: widget.serviceId,
                        child: _HeroGallery(
                          service: s,
                          imageUrls: imageUrls,
                          loading: media.isLoading,
                        ),
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                      sliver: SliverList.list(
                        children: [
                          _buildHeader(s),
                          if (_buildStats(s) case final stats?) ...[
                            const SizedBox(height: 18),
                            stats,
                          ],
                          if (s.description != null &&
                              s.description!.trim().isNotEmpty) ...[
                            const SizedBox(height: 24),
                            const _SectionTitle('About this service'),
                            const SizedBox(height: 10),
                            _Card(
                              child: Text(
                                s.description!,
                                style: const TextStyle(
                                  color: _kBody,
                                  fontSize: 13.5,
                                  height: 1.55,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 24),
                          const _SectionTitle('How it works'),
                          const SizedBox(height: 10),
                          _buildSteps(s),
                          const SizedBox(height: 24),
                          _SectionTitle('Why book with ${_look.brandName}'),
                          const SizedBox(height: 10),
                          _buildAssurances(s),
                          const SizedBox(height: 24),
                          const _SectionTitle('Check availability'),
                          const SizedBox(height: 10),
                          _buildCoverageCard(),
                          if (videos.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            MediaGallerySection(
                              media: videos,
                              resolveUrl: catalogRepo.resolveMediaUrl,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
          bottomNavigationBar: s == null ? null : _buildBottomBar(s),
        ),
      ),
    );
  }

  /// Sub-category the app lists this service under ("Facials & cleanup").
  String? _groupLabel(Service s) {
    final top = ref.watch(serviceCategoriesProvider).valueOrNull ?? const [];
    final category = top.where((c) => c.id == s.categoryId).firstOrNull;
    if (category == null) return null;
    final groups = groupServices(
      [s],
      category: category,
      allCategories:
          ref.watch(allServiceCategoriesProvider).valueOrNull ?? const [],
    );
    final g = groups.firstOrNull;
    return g == null || g.key == 'more' ? null : g.label;
  }

  Widget _buildHeader(Service s) {
    final look = _look;
    final price = PriceInfo.of(s.pricing, optionKey: _optionKey);
    final group = _groupLabel(s);
    final duration = _durationLabel(s.expectedDurationMinutes);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            _Pill(
              background: look.theme.tag,
              foreground: look.theme.onTag,
              icon: look.brand == StoreBrands.hiGlow
                  ? Icons.content_cut_rounded
                  : look.brand == StoreBrands.clapPro
                  ? Icons.soap_rounded
                  : Icons.verified_rounded,
              label: look.brandName,
            ),
            if (group != null)
              _Pill(background: look.soft, foreground: look.ink, label: group),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          s.name,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w900,
            color: look.title,
            height: 1.2,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: 7,
          runSpacing: 4,
          children: [
            if (price.lead.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(
                  price.lead,
                  style: const TextStyle(fontSize: 11.5, color: _kMuted),
                ),
              ),
            Text(
              price.display,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w900,
                color: _kTitle,
                height: 1,
                letterSpacing: -0.4,
              ),
            ),
            if (price.hasDiscount) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(
                  price.compareAtDisplay,
                  style: const TextStyle(
                    fontSize: 13,
                    color: _kFaint,
                    decoration: TextDecoration.lineThrough,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F5E9),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '${price.percentOff}% OFF',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF15803D),
                  ),
                ),
              ),
            ],
          ],
        ),
        if (price.caption.isNotEmpty) ...[
          const SizedBox(height: 5),
          Text(
            price.caption,
            style: const TextStyle(fontSize: 11.5, color: _kMuted),
          ),
        ],
        const SizedBox(height: 12),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            if (duration.isNotEmpty)
              _InfoChip(icon: Icons.schedule_rounded, label: duration),
            if (s.warrantyPeriodDays > 0)
              _InfoChip(
                icon: Icons.shield_outlined,
                label: '${s.warrantyPeriodDays}-day warranty',
              ),
            const _InfoChip(
              icon: Icons.directions_car_outlined,
              label: 'No visiting charge',
            ),
          ],
        ),
        if (s.pricing.options.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text(
            'Choose your size',
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: look.title,
            ),
          ),
          const SizedBox(height: 8),
          _OptionPicker(
            options: s.pricing.options,
            selected: _optionKey,
            onSelected: (key) => setState(() => _optionKey = key),
          ),
        ],
      ],
    );
  }

  Widget? _buildStats(Service s) {
    final estimate = s.pricing.mode == 'ESTIMATE';
    final hourly = s.pricing.mode == 'HOURLY';
    final tiles = <Widget>[
      if (estimate && s.pricing.serviceCharge > 0)
        _StatTile(
          icon: Icons.handyman_rounded,
          value: formatRupees(s.pricing.serviceCharge),
          label: 'Service charge',
        )
      else if (hourly)
        const _StatTile(
          icon: Icons.timer_outlined,
          value: 'Hourly',
          label: 'Pay for time used',
        ),
      const _StatTile(
        icon: Icons.directions_car_rounded,
        value: 'FREE',
        label: 'Visiting charge',
      ),
      if (estimate)
        const _StatTile(
          icon: Icons.settings_suggest_rounded,
          value: 'On approval',
          label: 'Parts, if needed',
        )
      else
        const _StatTile(
          icon: Icons.lock_rounded,
          value: 'Fixed',
          label: 'No hidden costs',
        ),
    ];
    return Row(
      children: [
        for (int i = 0; i < tiles.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(child: tiles[i]),
        ],
      ],
    );
  }

  Widget _buildSteps(Service s) {
    final steps = switch ((s.pricing.mode, _look.brand)) {
      ('ESTIMATE', _) => const [
        (Icons.event_available_rounded, 'Book a visit', 'Pick a slot'),
        (Icons.engineering_rounded, 'Expert checks', 'Parts quote you approve'),
        (Icons.payments_outlined, 'Pay after', 'Only for what is done'),
      ],
      ('HOURLY', _) => const [
        (Icons.timer_outlined, 'Choose hours', 'And how many helpers'),
        (Icons.directions_walk_rounded, 'Helper arrives', 'On your slot'),
        (Icons.payments_outlined, 'Pay by the hour', 'Online or after'),
      ],
      (_, StoreBrands.hiGlow) => const [
        (Icons.event_available_rounded, 'Pick a slot', 'Today or later'),
        (
          Icons.face_retouching_natural_rounded,
          'Expert at home',
          'Sealed, single-use kit',
        ),
        (Icons.payments_outlined, 'Pay your way', 'Online or after'),
      ],
      _ => const [
        (Icons.event_available_rounded, 'Pick a slot', 'Today or later'),
        (
          Icons.home_repair_service_rounded,
          'Pro arrives',
          'Verified and trained',
        ),
        (Icons.payments_outlined, 'Pay your way', 'Online or after'),
      ],
    };
    // Same height for all three cards, whatever their text wraps to.
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (int i = 0; i < steps.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: _StepCard(
                number: i + 1,
                icon: steps[i].$1,
                title: steps[i].$2,
                subtitle: steps[i].$3,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAssurances(Service s) {
    final look = _look;
    final estimate = s.pricing.mode == 'ESTIMATE';
    final warranty = s.warrantyPeriodDays > 0
        ? '${s.warrantyPeriodDays}-day service warranty'
        : 'Quality assured';
    final items = switch (look.brand) {
      StoreBrands.hiGlow => [
        (
          Icons.workspace_premium_outlined,
          'Certified beauty experts',
          'Trained, ID-checked professionals',
        ),
        (
          Icons.inventory_2_outlined,
          'Salon-grade products',
          'Branded, sealed and single-use kits',
        ),
        (
          Icons.clean_hands_outlined,
          'Hygiene first',
          'Fresh towels, sanitised tools',
        ),
        (
          Icons.receipt_long_outlined,
          'Fixed, honest price',
          'No visiting charge · pay online or after',
        ),
      ],
      StoreBrands.clapPro => [
        (
          Icons.verified_user_outlined,
          'Verified helpers',
          'Background-checked and trained',
        ),
        (
          Icons.bolt_rounded,
          'Quick slots',
          'Book for today, by the hour or package',
        ),
        (
          Icons.receipt_long_outlined,
          'Clear pricing',
          'No visiting charge · pay online or after',
        ),
        (
          Icons.sentiment_satisfied_alt_rounded,
          'Happiness promise',
          'Not right? We send someone again',
        ),
      ],
      _ => [
        (
          Icons.verified_user_outlined,
          'Background-verified professionals',
          'Trained, ID-checked experts only',
        ),
        (
          Icons.receipt_long_outlined,
          'Transparent pricing',
          estimate
              ? 'No visiting charge · parts only after your approval'
              : 'No visiting charge · pay online or after service',
        ),
        (
          Icons.shield_outlined,
          warranty,
          'Free re-visit if the issue comes back',
        ),
      ],
    };
    return _Card(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Column(
        children: [
          for (int i = 0; i < items.length; i++) ...[
            if (i > 0)
              Divider(height: 1, color: look.line.withValues(alpha: 0.5)),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 11),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: look.soft,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(items[i].$1, color: look.ink, size: 19),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          items[i].$2,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          items[i].$3,
                          style: const TextStyle(fontSize: 12, color: _kMuted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // "Current location" first, then each saved address; typing a PIN is the
  // third way and clears the selection.
  Widget _buildPinSources() {
    final place = ref.watch(currentPlaceProvider).valueOrNull;
    final addresses =
        ref.watch(myProfileProvider).valueOrNull?.addresses ?? const [];
    final showCurrent = place != null && place.hasPin;
    if (!showCurrent && addresses.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          if (showCurrent)
            _SourceChip(
              icon: Icons.my_location_rounded,
              label: 'Current location',
              selected: _pinSource == _PinSource.current,
              onTap: () {
                _userPicked = true;
                _useCurrent(place);
              },
            ),
          for (final a in addresses)
            _SourceChip(
              icon: Icons.home_outlined,
              label: (a.label?.trim().isNotEmpty ?? false)
                  ? a.label!.trim()
                  : a.city,
              selected:
                  _pinSource == _PinSource.saved && _savedAddressId == a.id,
              onTap: () {
                _userPicked = true;
                _useSaved(a);
              },
            ),
        ],
      ),
    );
  }

  String? _pinSourceNote() {
    switch (_pinSource) {
      case _PinSource.current:
        final label = ref.read(currentPlaceProvider).valueOrNull?.label;
        return label == null
            ? 'Using your current location.'
            : 'Using your current location · $label';
      case _PinSource.saved:
        final a = ref
            .read(myProfileProvider)
            .valueOrNull
            ?.addresses
            .where((a) => a.id == _savedAddressId)
            .firstOrNull;
        final name = (a?.label?.trim().isNotEmpty ?? false)
            ? a!.label!.trim()
            : null;
        return name == null
            ? 'Using your saved address.'
            : 'Using your saved address · $name';
      case _PinSource.manual:
        return null;
    }
  }

  Widget _buildCoverageCard() {
    final look = _look;
    final coverage = _coverage;
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Check if we serve your area - use where you are, a saved address, or another PIN code.',
            style: TextStyle(fontSize: 12.5, color: _kMuted),
          ),
          const SizedBox(height: 12),
          _buildPinSources(),
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 42,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: TextField(
                    controller: _pinCodeController,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.5,
                    ),
                    decoration: InputDecoration(
                      border: InputBorder.none,
                      hintText: 'PIN code',
                      hintStyle: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 0,
                        color: _kFaint,
                      ),
                      prefixIcon: Icon(
                        Icons.location_on_outlined,
                        color: look.ink,
                        size: 18,
                      ),
                      prefixIconConstraints: const BoxConstraints(
                        minWidth: 38,
                        minHeight: 38,
                      ),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 11),
                      counterText: '',
                    ),
                    onChanged: (value) {
                      setState(() {
                        _userPicked = true;
                        _pinSource = _PinSource.manual;
                        _savedAddressId = null;
                        _coverageCheck++;
                        _checking = false;
                        _checkError = null;
                        _coverage = null;
                      });
                      if (value.trim().length == 6) _checkCoverage();
                    },
                  ),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                height: 42,
                child: ElevatedButton(
                  onPressed: _checking ? null : _checkCoverage,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: look.ctaBg,
                    foregroundColor: look.ctaFg,
                    disabledBackgroundColor: look.ctaBg.withValues(alpha: 0.6),
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                  ),
                  child: _checking
                      ? SizedBox(
                          height: 16,
                          width: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: look.ctaFg,
                          ),
                        )
                      : const Text(
                          'Check',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                          ),
                        ),
                ),
              ),
            ],
          ),
          if (_pinSourceNote() case final note?) ...[
            const SizedBox(height: 8),
            Text(note, style: const TextStyle(color: _kFaint, fontSize: 11.5)),
          ],
          if (_checkError != null) ...[
            const SizedBox(height: 10),
            Text(
              _checkError!,
              style: const TextStyle(color: Colors.red, fontSize: 12),
            ),
          ],
          if (coverage != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: coverage.serviceable
                    ? const Color(0xFFF0FDF4)
                    : const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: coverage.serviceable
                      ? const Color(0xFFBBF7D0)
                      : const Color(0xFFFECACA),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    coverage.serviceable
                        ? Icons.check_circle_rounded
                        : Icons.error_rounded,
                    color: coverage.serviceable ? _kGreen : Colors.red,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      coverage.serviceable
                          ? 'Great news — this service is available in your area!'
                          : 'Sorry, this service isn\'t available in your area yet — ${_coverageReasonLabel(coverage.reason)}',
                      style: TextStyle(
                        color: coverage.serviceable
                            ? const Color(0xFF166534)
                            : const Color(0xFFB91C1C),
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // Appliance repairs (priced as a service charge per appliance) ask which
  // appliances to book; fixed-price services go straight to the address step.
  Future<void> _startBooking(Service s) async {
    final options = s.pricing.options;
    var optionKey = s.pricing.option(_optionKey)?.key;
    if (options.isNotEmpty && optionKey == null) {
      optionKey = await _pickOption(s);
      if (!mounted || optionKey == null) return;
      setState(() => _optionKey = optionKey);
    }
    final option = s.pricing.option(optionKey);
    final needsAppliance = s.pricing.mode == 'ESTIMATE';

    var allowedTypes = s.applicableProductTypeIds;
    if (needsAppliance && allowedTypes.isEmpty) {
      try {
        final masters = await ref.read(productTypesProvider.future);
        allowedTypes = legacyApplianceTypeIds(s.name, masters);
      } catch (_) {
        // Keep the appliance step usable via Skip if the catalog is offline.
      }
      if (!mounted) return;
    }

    final draft = BookingDraft(
      pricingMode: s.pricing.mode,
      unitPrice:
          option?.price ??
          (s.pricing.mode == 'HOURLY'
              ? s.pricing.hourlyRate
              : s.pricing.basePrice),
      serviceCharge: s.pricing.mode == 'ESTIMATE' ? s.pricing.serviceCharge : 0,
      optionKey: option?.key,
      optionLabel: option?.label,
      serviceId: widget.serviceId,
      serviceName: s.name,
      applicableProductTypeIds: allowedTypes,
      pinCode: _pinCodeController.text.trim(),
      hasProductStep: needsAppliance,
      preferredAddressId: _pinSource == _PinSource.saved
          ? _savedAddressId
          : null,
      preferCurrentLocation: _pinSource == _PinSource.current,
    );
    // The steps take this page's brand colours.
    BookingTint.use(_look.theme, brand: _look.brand != null);
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => needsAppliance
            ? ProductSelectScreen(draft: draft)
            : AddressSelectScreen(draft: draft),
      ),
    );
  }

  Future<String?> _pickOption(Service s) {
    final look = _look;
    return showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      // The sheet sits outside this page, so it gets the page's colours here.
      builder: (sheetContext) => _LookScope(
        look: look,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Choose your size',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: look.title,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${s.name} · fixed price, no visiting charge',
                  style: const TextStyle(fontSize: 12.5, color: _kMuted),
                ),
                const SizedBox(height: 14),
                _OptionPicker(
                  options: s.pricing.options,
                  selected: _optionKey,
                  onSelected: (key) => Navigator.of(sheetContext).pop(key),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomBar(Service s) {
    final look = _look;
    final canBook = _coverage?.serviceable == true;
    final price = PriceInfo.of(s.pricing, optionKey: _optionKey);
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(color: look.line.withValues(alpha: 0.6)),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(
            children: [
              // Price side gets at most ~45% of the bar, so a long caption
              // (appliance "inspection" prices) never squeezes Book Now.
              Flexible(
                flex: 9,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              price.display,
                              maxLines: 1,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                                color: _kTitle,
                              ),
                            ),
                          ),
                        ),
                        if (price.hasDiscount) ...[
                          const SizedBox(width: 6),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 3),
                            child: Text(
                              price.compareAtDisplay,
                              style: const TextStyle(
                                fontSize: 12,
                                color: _kFaint,
                                decoration: TextDecoration.lineThrough,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    Text(
                      canBook
                          ? (price.lead.isNotEmpty &&
                                    price.lead != 'Service charge'
                                ? price.lead
                                : price.caption)
                          : 'Check PIN code to book',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11.5, color: _kMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 11,
                child: SizedBox(
                  height: 46,
                  child: ElevatedButton.icon(
                    onPressed: canBook ? () => _startBooking(s) : null,
                    icon: const Icon(Icons.calendar_month_rounded, size: 17),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Book Now',
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: look.ctaBg,
                      foregroundColor: look.ctaFg,
                      disabledBackgroundColor: Color.alphaBlend(
                        look.ctaBg.withValues(alpha: 0.28),
                        Colors.white,
                      ),
                      disabledForegroundColor: look.ctaFg.withValues(
                        alpha: 0.55,
                      ),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _durationLabel(int minutes) {
  if (minutes <= 0) return '';
  if (minutes < 60) return '$minutes min';
  final h = minutes ~/ 60, m = minutes % 60;
  return m == 0 ? (h == 1 ? '1 hr' : '$h hrs') : '$h hr $m min';
}

/// Brand-coloured band behind the top bar and the top of the photo card.
class _HeaderBand extends StatelessWidget {
  final String serviceId;
  final Widget child;

  /// How far the child hangs below the band.
  final double overlap;
  const _HeaderBand({
    required this.serviceId,
    required this.child,
    this.overlap = 72,
  });

  @override
  Widget build(BuildContext context) {
    final look = _LookScope.of(context);
    final t = look.theme;
    final blob = t.darkHeader
        ? t.accent.withValues(alpha: 0.16)
        : Colors.white.withValues(alpha: 0.3);
    return Stack(
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          bottom: overlap,
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(
              bottom: Radius.circular(28),
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [t.headerTop, t.headerBottom],
                ),
              ),
              child: Stack(
                children: [
                  Positioned(
                    right: -46,
                    top: -34,
                    child: _Blob(size: 170, color: blob),
                  ),
                  Positioned(
                    left: -30,
                    bottom: 18,
                    child: _Blob(size: 96, color: blob),
                  ),
                ],
              ),
            ),
          ),
        ),
        Column(
          children: [
            SizedBox(height: MediaQuery.paddingOf(context).top),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
              child: Row(
                children: [
                  _RoundButton(
                    icon: Icons.arrow_back_rounded,
                    onTap: () => Navigator.pop(context),
                  ),
                  Expanded(
                    child: Center(
                      child: BrandMark(
                        brandId: look.brand ?? StoreBrands.all,
                        label: 'CityCalls',
                        color: t.onHeader,
                        iconColor: t.darkHeader ? t.accent : t.onHeader,
                        size: 16,
                      ),
                    ),
                  ),
                  _FavouriteButton(serviceId: serviceId),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: child,
            ),
          ],
        ),
      ],
    );
  }
}

class _Blob extends StatelessWidget {
  final double size;
  final Color color;
  const _Blob({required this.size, required this.color});

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}

class _SourceChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _SourceChip({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final look = _LookScope.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? look.soft : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? look.ink : const Color(0xFFE2E8F0),
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: selected ? look.ink : _kMuted),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: selected ? look.ink : const Color(0xFF334155),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Photo carousel in a rounded card. Each photo fills the whole frame (cover,
// no empty margins) and the carousel auto-advances when there are several.
class _HeroGallery extends StatefulWidget {
  final Service service;
  final List<String> imageUrls;
  final bool loading;
  const _HeroGallery({
    required this.service,
    required this.imageUrls,
    required this.loading,
  });

  @override
  State<_HeroGallery> createState() => _HeroGalleryState();
}

class _HeroGalleryState extends State<_HeroGallery> {
  final _controller = PageController();
  int _index = 0;
  Timer? _timer;

  static const _autoScrollEvery = Duration(seconds: 4);

  @override
  void initState() {
    super.initState();
    _restartTimer();
  }

  @override
  void didUpdateWidget(covariant _HeroGallery oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Photos usually arrive after the first build (media loads separately).
    if (oldWidget.imageUrls.length != widget.imageUrls.length) _restartTimer();
  }

  // (Re)start auto-scroll; called again after a manual swipe so the next
  // automatic move waits a full interval.
  void _restartTimer() {
    _timer?.cancel();
    if (widget.imageUrls.length < 2) return;
    _timer = Timer.periodic(_autoScrollEvery, (_) {
      if (!_controller.hasClients) return;
      final next = (_index + 1) % widget.imageUrls.length;
      if (next == 0) {
        _controller.jumpToPage(0);
      } else {
        _controller.animateToPage(
          next,
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeInOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final look = _LookScope.of(context);
    final urls = widget.imageUrls;
    final fallback = ServiceArt(seed: widget.service.name, iconSize: 72);

    return Column(
      children: [
        AspectRatio(
          aspectRatio: 4 / 3,
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.16),
                  blurRadius: 26,
                  offset: const Offset(0, 14),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(21),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  urls.isEmpty
                      ? (widget.loading
                            ? Center(
                                child: SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: look.ink,
                                  ),
                                ),
                              )
                            : fallback)
                      : PageView.builder(
                          controller: _controller,
                          itemCount: urls.length,
                          onPageChanged: (i) => setState(() => _index = i),
                          // Listener (not a GestureDetector) so it doesn't fight the
                          // PageView for the swipe; a touch resets the countdown.
                          itemBuilder: (_, i) => Listener(
                            onPointerDown: (_) => _restartTimer(),
                            child: _FullPhoto(url: urls[i], fallback: fallback),
                          ),
                        ),
                  if (urls.length > 1)
                    Positioned(
                      right: 10,
                      bottom: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${_index + 1}/${urls.length}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        if (urls.length > 1) ...[
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(urls.length, (i) {
              final active = i == _index;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: active ? 18 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: active ? look.ink : const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(6),
                ),
              );
            }),
          ),
        ],
      ],
    );
  }
}

// Shows the entire photo (BoxFit.contain) so nothing is cropped, over a
// blurred, enlarged copy of itself so non-matching aspect ratios don't leave
// empty bars.
class _FullPhoto extends StatelessWidget {
  final String url;
  final Widget fallback;
  const _FullPhoto({required this.url, required this.fallback});

  @override
  Widget build(BuildContext context) {
    final look = _LookScope.of(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
          child: Image.network(
            url,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
          ),
        ),
        Container(color: Colors.white.withValues(alpha: 0.25)),
        Image.network(
          url,
          fit: BoxFit.contain,
          loadingBuilder: (_, child, progress) => progress == null
              ? child
              : Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: look.ink,
                    ),
                  ),
                ),
          errorBuilder: (_, __, ___) => fallback,
        ),
      ],
    );
  }
}

/// Round button on the coloured band.
class _RoundButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _RoundButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = _LookScope.of(context).theme;
    return Material(
      color: t.onHeader.withValues(alpha: 0.14),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(9),
          child: Icon(icon, size: 20, color: t.onHeader),
        ),
      ),
    );
  }
}

// Heart in the top bar: saves / removes this service from My Favourites.
class _FavouriteButton extends ConsumerWidget {
  final String serviceId;
  const _FavouriteButton({required this.serviceId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = _LookScope.of(context).theme;
    final isFav =
        ref.watch(favouritesProvider).valueOrNull?.contains(serviceId) ?? false;
    return Material(
      color: isFav ? Colors.white : t.onHeader.withValues(alpha: 0.14),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () async {
          final messenger = ScaffoldMessenger.of(context);
          final navigator = Navigator.of(context);
          final added = await ref
              .read(favouritesProvider.notifier)
              .toggle(serviceId);
          messenger
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(
                  added ? 'Added to favourites' : 'Removed from favourites',
                ),
                // Leaves by itself even with the View action.
                persist: false,
                action: added
                    ? SnackBarAction(
                        label: 'View',
                        onPressed: () => navigator.push(
                          MaterialPageRoute(
                            builder: (_) => const FavouritesScreen(),
                          ),
                        ),
                      )
                    : null,
              ),
            );
        },
        child: Padding(
          padding: const EdgeInsets.all(9),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            transitionBuilder: (child, anim) =>
                ScaleTransition(scale: anim, child: child),
            child: Icon(
              isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              key: ValueKey(isFav),
              size: 20,
              color: isFav ? const Color(0xFFEF4444) : t.onHeader,
            ),
          ),
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const _Card({required this.child, this.padding = const EdgeInsets.all(14)});

  @override
  Widget build(BuildContext context) {
    final look = _LookScope.of(context);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: look.line.withValues(alpha: 0.55)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Section heading with a short accent bar.
class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    final look = _LookScope.of(context);
    return Row(
      children: [
        Container(
          width: 4,
          height: 18,
          decoration: BoxDecoration(
            color: look.accent,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
              color: look.title,
              letterSpacing: -0.2,
            ),
          ),
        ),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  final Color background;
  final Color foreground;
  final IconData? icon;
  final String label;
  const _Pill({
    required this.background,
    required this.foreground,
    required this.label,
    this.icon,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 12.5, color: foreground),
          const SizedBox(width: 4),
        ],
        Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
            color: foreground,
            letterSpacing: 0.1,
          ),
        ),
      ],
    ),
  );
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;
  const _InfoChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final look = _LookScope.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: look.line.withValues(alpha: 0.7)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13.5, color: look.ink),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF334155),
            ),
          ),
        ],
      ),
    );
  }
}

/// Admin-set price options as tappable cards ("1 BHK ₹999").
class _OptionPicker extends StatelessWidget {
  final List<PriceOption> options;
  final String? selected;
  final ValueChanged<String> onSelected;
  const _OptionPicker({
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final option in options)
          _OptionCard(
            option: option,
            selected: option.key == selected,
            onTap: () => onSelected(option.key),
          ),
      ],
    );
  }
}

class _OptionCard extends StatelessWidget {
  final PriceOption option;
  final bool selected;
  final VoidCallback onTap;
  const _OptionCard({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final look = _LookScope.of(context);
    final mrp = option.mrp;
    return Material(
      color: selected ? look.soft : Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          constraints: const BoxConstraints(minWidth: 96),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? look.ink : const Color(0xFFE2E8F0),
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    option.label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: selected ? look.ink : _kTitle,
                    ),
                  ),
                  if (selected) ...[
                    const SizedBox(width: 4),
                    Icon(Icons.check_circle_rounded, size: 14, color: look.ink),
                  ],
                ],
              ),
              const SizedBox(height: 3),
              Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatRupees(option.price),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: _kTitle,
                    ),
                  ),
                  if (mrp != null) ...[
                    const SizedBox(width: 4),
                    Text(
                      formatRupees(mrp),
                      style: const TextStyle(
                        fontSize: 11,
                        color: _kFaint,
                        decoration: TextDecoration.lineThrough,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  const _StatTile({
    required this.icon,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final look = _LookScope.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: look.line.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(color: look.soft, shape: BoxShape.circle),
            child: Icon(icon, color: look.ink, size: 15),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: _kTitle,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10.5, color: _kMuted, height: 1.2),
          ),
        ],
      ),
    );
  }
}

class _StepCard extends StatelessWidget {
  final int number;
  final IconData icon;
  final String title;
  final String subtitle;
  const _StepCard({
    required this.number,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final look = _LookScope.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 11),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: look.line.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 20,
                height: 20,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: look.ctaBg,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '$number',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    color: look.ctaFg,
                  ),
                ),
              ),
              const Spacer(),
              Icon(icon, size: 18, color: look.ink),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: _kTitle,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10.5, color: _kMuted, height: 1.3),
          ),
        ],
      ),
    );
  }
}

// Mirrors catalog.service.ts's checkCoverage() reason codes — shown raw
// before this (e.g. "PIN_CODE_NOT_SERVICEABLE") reads as a bug, not a real
// coverage message.
String _coverageReasonLabel(String? reason) {
  switch (reason) {
    case 'PIN_CODE_NOT_SERVICEABLE':
      return 'we don\'t currently service this area';
    case 'SERVICE_NOT_ACTIVE':
      return 'this service isn\'t currently available';
    default:
      return 'please try a different PIN code';
  }
}
