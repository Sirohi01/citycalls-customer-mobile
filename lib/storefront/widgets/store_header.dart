import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/customer_models.dart';
import '../../providers/customer_providers.dart';
import '../../providers/location_providers.dart';
import '../../providers/notification_providers.dart';
import '../../screens/notifications_screen.dart';
import '../../screens/service_browse_screen.dart';
import '../../widgets/custom_top_bar.dart' show showLocationPicker;
import '../../widgets/profile_avatar.dart';
import '../../widgets/voice_search_sheet.dart';
import '../store_icons.dart';
import '../store_layout.dart';
import '../store_providers.dart';
import '../store_theme.dart';
import 'festive_effects.dart';
import 'store_kit.dart';

/// Sub-brand wordmark: ClapPro (bolt, heavy italic) and HiGlow (sparkle,
/// spaced serif). Anything else renders as plain bold text.
class BrandMark extends StatelessWidget {
  final String brandId;
  final String label;
  final Color color;
  final Color? iconColor;
  final double size;

  const BrandMark({
    super.key,
    required this.brandId,
    required this.label,
    required this.color,
    this.iconColor,
    this.size = 14,
  });

  @override
  Widget build(BuildContext context) {
    switch (brandId) {
      case 'clappro':
        return Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.bolt_rounded, size: size + 3, color: iconColor ?? color),
          Text('Clap',
              style: TextStyle(
                  fontSize: size,
                  fontWeight: FontWeight.w900,
                  fontStyle: FontStyle.italic,
                  color: color,
                  letterSpacing: -0.2)),
          Text('Pro',
              style: TextStyle(
                  fontSize: size,
                  fontWeight: FontWeight.w500,
                  fontStyle: FontStyle.italic,
                  color: color,
                  letterSpacing: -0.2)),
        ]);
      case 'higlow':
        return Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.auto_awesome_rounded,
              size: size, color: iconColor ?? color),
          const SizedBox(width: 3),
          Text('HiGlow',
              style: TextStyle(
                  fontFamily: 'serif',
                  fontSize: size + 1,
                  fontWeight: FontWeight.w700,
                  color: color,
                  letterSpacing: 1.2)),
        ]);
      default:
        return Text(label,
            style: TextStyle(
                fontSize: size, fontWeight: FontWeight.w800, color: color));
    }
  }
}

/// Top of the header (scrolls away): greeting, big headline, the address the
/// customer books for, notifications and the account button.
class StoreTopBlock extends ConsumerWidget {
  final StoreTab tab;
  const StoreTopBlock({super.key, required this.tab});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = StoreThemeScope.of(context);
    final fg = theme.onHeader;
    final unread = ref
            .watch(myNotificationsProvider)
            .valueOrNull
            ?.any((n) => !n.isRead) ??
        false;

    final eyebrow = theme.eyebrow != null
        ? Text(
            greetingText(theme.eyebrow!, ref.watch(storeClockProvider)),
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: theme.accent,
              letterSpacing: 0.2,
            ),
          )
        : tab.kind == StoreTabKind.brand
            ? Row(mainAxisSize: MainAxisSize.min, children: [
                BrandMark(
                  brandId: tab.id,
                  label: tab.label,
                  color: fg,
                  iconColor: theme.darkHeader ? theme.accent : fg,
                  size: 14,
                ),
                Text('  by CityCalls',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: fg.withValues(alpha: 0.75))),
              ])
            : Text(
                'CityCalls',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: fg,
                ),
              );

    return Stack(
      children: [
        Positioned.fill(
          child: FestiveLayer(
            // The tricolour band is drawn under the header zone instead,
            // where it doesn't run through the address line.
            effects: theme.effects
                .where((e) => e != FestiveEffect.tricolor)
                .toList(),
            accent: theme.accent,
            density: 0.6,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    eyebrow,
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Flexible(
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 260),
                            transitionBuilder: (child, a) => FadeTransition(
                              opacity: a,
                              child: SlideTransition(
                                position: Tween(
                                        begin: const Offset(0, 0.25),
                                        end: Offset.zero)
                                    .animate(a),
                                child: child,
                              ),
                            ),
                            // Shrinks to fit instead of cutting the headline
                            // off on narrow phones.
                            child: FittedBox(
                              key: ValueKey(tab.id),
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                tab.headline,
                                maxLines: 1,
                                style: TextStyle(
                                  fontSize: 25,
                                  height: 1.15,
                                  fontWeight: FontWeight.w900,
                                  color: fg,
                                  letterSpacing: -0.6,
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (tab.chip != null) ...[
                          const SizedBox(width: 8),
                          _HeadlineChip(label: tab.chip!, theme: theme),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    _AddressRow(color: fg),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _RoundButton(
                theme: theme,
                tooltip: 'Notifications',
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const NotificationsScreen())),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Icon(Icons.notifications_none_rounded,
                        size: 22, color: fg),
                    if (unread)
                      Positioned(
                        right: 1,
                        top: 1,
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: const Color(0xFFEF4444),
                            shape: BoxShape.circle,
                            border:
                                Border.all(color: theme.headerTop, width: 1.5),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => Scaffold.of(context).openDrawer(),
                child: Semantics(
                  button: true,
                  label: 'Account menu',
                  child: ProfileAvatar(
                    size: 42,
                    borderWidth: 2,
                    borderColor: fg.withValues(alpha: 0.85),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HeadlineChip extends StatelessWidget {
  final String label;
  final StoreTheme theme;
  const _HeadlineChip({required this.label, required this.theme});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(6, 3, 8, 3),
        decoration: BoxDecoration(
          color: theme.onHeader.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.verified_rounded,
                size: 12, color: theme.darkHeader ? theme.accent : theme.onHeader),
            const SizedBox(width: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: theme.onHeader,
              ),
            ),
          ],
        ),
      );
}

class _RoundButton extends StatelessWidget {
  final StoreTheme theme;
  final Widget child;
  final VoidCallback onTap;
  final String tooltip;
  const _RoundButton({
    required this.theme,
    required this.child,
    required this.onTap,
    required this.tooltip,
  });

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: Material(
          color: theme.onHeader.withValues(alpha: 0.12),
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(width: 42, height: 42, child: Center(child: child)),
          ),
        ),
      );
}

/// "HOME - Block L, 3rd floor ▾" — the default saved address (else the GPS
/// place), opening the address picker.
class _AddressRow extends ConsumerWidget {
  final Color color;
  const _AddressRow({required this.color});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final customer = ref.watch(myProfileProvider).valueOrNull;
    final gps = ref.watch(currentLocationProvider);
    final addresses = customer?.addresses ?? const <CustomerAddress>[];
    final primary = addresses.isEmpty
        ? null
        : addresses.firstWhere((a) => a.isDefault,
            orElse: () => addresses.first);

    String label;
    String detail;
    if (primary != null) {
      label = (primary.label?.trim().isNotEmpty ?? false)
          ? primary.label!.trim().toUpperCase()
          : 'HOME';
      detail = [primary.line1, primary.city]
          .whereType<String>()
          .where((s) => s.trim().isNotEmpty)
          .join(', ');
    } else {
      label = 'LOCATION';
      detail = gps.when(
        data: (place) => place ?? 'Select your address',
        loading: () => 'Finding you…',
        error: (_, __) => 'Select your address',
      );
    }

    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: customer == null ? null : () => showLocationPicker(context, customer),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            Flexible(
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(
                      text: '$label - ',
                      style: const TextStyle(fontWeight: FontWeight.w900)),
                  TextSpan(text: detail),
                ]),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ),
            Icon(Icons.arrow_drop_down_rounded, size: 22, color: color),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Pinned search + tabs
// ---------------------------------------------------------------------------

const storePinnedExtent = 134.0;

/// Search bar + top tabs. Pinned under the status bar; its background turns
/// from the header colour to the light pinned colour as the coloured header
/// scrolls away ([collapse] 0 → 1).
class StorePinnedHeader extends SliverPersistentHeaderDelegate {
  final StoreTheme theme;
  final ValueListenable<double> collapse;
  final List<StoreTab> tabs;
  final String selectedId;
  final List<String> hints;
  final ValueChanged<String> onSelect;

  StorePinnedHeader({
    required this.theme,
    required this.collapse,
    required this.tabs,
    required this.selectedId,
    required this.hints,
    required this.onSelect,
  });

  @override
  double get minExtent => storePinnedExtent;
  @override
  double get maxExtent => storePinnedExtent;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) {
    return ValueListenableBuilder<double>(
      valueListenable: collapse,
      builder: (context, t, _) {
        final bg = Color.lerp(theme.headerTop, theme.pinnedBar, t)!;
        final fg = Color.lerp(theme.onHeader, theme.onPinnedBar, t)!;
        return DecoratedBox(
          decoration: BoxDecoration(
            color: bg,
            boxShadow: t > 0.95
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                child: StoreSearchBar(hints: hints, bordered: t > 0.5),
              ),
              Expanded(
                child: StoreTabStrip(
                  tabs: tabs,
                  selectedId: selectedId,
                  color: fg,
                  dark: Color.lerp(
                              theme.headerTop, theme.pinnedBar, t)!
                          .computeLuminance() <
                      0.4,
                  onSelect: onSelect,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  bool shouldRebuild(covariant StorePinnedHeader old) =>
      old.theme != theme ||
      old.tabs != tabs ||
      old.selectedId != selectedId ||
      old.hints != hints ||
      old.collapse != collapse;
}

/// White search field with rotating hints ("Search "AC repair""). Opens the
/// search screen; the mic starts voice search.
class StoreSearchBar extends StatefulWidget {
  final List<String> hints;
  final bool bordered;
  const StoreSearchBar({super.key, required this.hints, this.bordered = false});

  @override
  State<StoreSearchBar> createState() => _StoreSearchBarState();
}

class _StoreSearchBarState extends State<StoreSearchBar> {
  Timer? _timer;
  int _index = 0;
  // False while this tab is offstage — no point rotating hints nobody sees.
  bool _visible = true;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 2800), (_) {
      if (!mounted || !_visible || widget.hints.length < 2) return;
      setState(() => _index = (_index + 1) % widget.hints.length);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible = TickerMode.valuesOf(context).enabled;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hint = widget.hints.isEmpty
        ? 'Search for services'
        : 'Search "${widget.hints[_index % widget.hints.length]}"';
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => const ServiceBrowseScreen(autofocusSearch: true))),
        child: Container(
          height: 50,
          padding: const EdgeInsets.only(left: 14, right: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: widget.bordered
                  ? const Color(0xFFE2E2E2)
                  : Colors.transparent,
            ),
          ),
          child: Row(
            children: [
              const Icon(Icons.search_rounded,
                  size: 24, color: Color(0xFF1F1F1F)),
              const SizedBox(width: 10),
              Expanded(
                child: ClipRect(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 350),
                    transitionBuilder: (child, a) => SlideTransition(
                      position: Tween(
                              begin: const Offset(0, 0.9), end: Offset.zero)
                          .animate(CurvedAnimation(
                              parent: a, curve: Curves.easeOutCubic)),
                      child: FadeTransition(opacity: a, child: child),
                    ),
                    layoutBuilder: (current, previous) => Stack(
                      alignment: Alignment.centerLeft,
                      children: [...previous, ?current],
                    ),
                    child: Text(
                      hint,
                      key: ValueKey(hint),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14.5,
                        color: Color(0xFF6B6B6B),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
              Container(
                width: 1,
                height: 24,
                color: const Color(0xFFE5E5E5),
              ),
              IconButton(
                tooltip: 'Voice search',
                onPressed: () => startVoiceSearch(context),
                icon: const Icon(Icons.mic_rounded,
                    size: 22, color: Color(0xFF1F1F1F)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Icon tabs with an underline under the selected one; brand tabs show their
/// own colour on dark headers, and an optional badge ("NEW", "24/7").
class StoreTabStrip extends ConsumerWidget {
  final List<StoreTab> tabs;
  final String selectedId;
  final Color color;
  final bool dark;
  final ValueChanged<String> onSelect;

  const StoreTabStrip({
    super.key,
    required this.tabs,
    required this.selectedId,
    required this.color,
    required this.dark,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final layout = ref.watch(storefrontLayoutProvider);
    return ListView.builder(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      itemCount: tabs.length,
      itemBuilder: (context, i) {
        final tab = tabs[i];
        final selected = tab.id == selectedId;
        final brand = tab.kind == StoreTabKind.brand
            ? layout.theme(tab.themeId).accent
            : null;
        final iconColor = brand != null && dark && !selected ? brand : color;
        return InkWell(
          onTap: () => onSelect(tab.id),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    AnimatedScale(
                      scale: selected ? 1.1 : 1,
                      duration: const Duration(milliseconds: 200),
                      child: Icon(storeIcon(tab.icon),
                          size: 24,
                          color: iconColor.withValues(
                              alpha: selected ? 1 : 0.85)),
                    ),
                    if (tab.badge != null)
                      Positioned(
                        right: -18,
                        top: -7,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 5, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE23744),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            tab.badge!,
                            style: const TextStyle(
                              fontSize: 8.5,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  tab.label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: color.withValues(alpha: selected ? 1 : 0.85),
                  ),
                ),
                const SizedBox(height: 6),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  height: 3.5,
                  width: selected ? 34 : 0,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(3)),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
