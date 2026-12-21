import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/catalog_providers.dart';
import '../providers/customer_providers.dart';
import '../providers/notification_providers.dart';
import '../widgets/app_drawer.dart';
import 'store_layout.dart';
import 'store_providers.dart';
import 'store_theme.dart';
import 'widgets/festive_effects.dart';
import 'widgets/header_sections.dart';
import 'widgets/page_sections.dart';
import 'widgets/store_header.dart';
import 'widgets/store_kit.dart';

/// The customer home, Blinkit style: a coloured header (greeting, headline,
/// address), a pinned search bar + top tabs, and a stack of sections. Every
/// tab (All / ClapPro / HiGlow / categories) has its own theme and sections,
/// and the All tab wears the live festival theme (Christmas, New Year,
/// Republic Day…). All of it comes from [storefrontLayoutProvider], so the
/// server can drive it later without an app update.
class StorefrontScreen extends ConsumerStatefulWidget {
  const StorefrontScreen({super.key});

  @override
  ConsumerState<StorefrontScreen> createState() => _StorefrontScreenState();
}

const _headerZone = {
  StoreSectionType.hero,
  StoreSectionType.promoChips,
  StoreSectionType.offerTiles,
  StoreSectionType.spotlight,
};

const _bridgeBand = 30.0;

class _StorefrontScreenState extends ConsumerState<StorefrontScreen> {
  final _scroll = ScrollController();
  final _collapse = ValueNotifier<double>(0);
  final _topKey = GlobalKey();
  final _zoneKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll.dispose();
    _collapse.dispose();
    super.dispose();
  }

  double get _topHeight => _topKey.currentContext?.size?.height ?? 110;

  // 0 while the coloured header is still visible under the pinned bar, 1 once
  // it has scrolled away (the pinned bar then turns light).
  void _onScroll() {
    final zone = _zoneKey.currentContext?.size?.height ?? 0;
    final start = _topHeight + zone - 56;
    final t = ((_scroll.offset - start) / 44).clamp(0.0, 1.0);
    if ((t - _collapse.value).abs() > 0.001) _collapse.value = t;
  }

  void _selectTab(String id) {
    final current = ref.read(selectedStoreTabProvider);
    if (current == id) {
      if (_scroll.hasClients) {
        _scroll.animateTo(0,
            duration: const Duration(milliseconds: 400),
            curve: Curves.easeOutCubic);
      }
      return;
    }
    HapticFeedback.selectionClick();
    ref.read(selectedStoreTabProvider.notifier).state = id;
  }

  // A new tab starts at its top, keeping the search + tabs pinned.
  void _resetScrollForNewTab() {
    if (!_scroll.hasClients) return;
    final top = _topHeight;
    if (_scroll.offset > top) _scroll.jumpTo(top);
  }

  Future<void> _refresh(StoreTab tab) async {
    ref.invalidate(allServiceCategoriesProvider);
    ref.invalidate(homeServicePreviewProvider);
    ref.invalidate(browseServicesProvider);
    ref.invalidate(masterMediaProvider);
    ref.invalidate(appBannersProvider);
    refreshStorefront(ref);
    ref.invalidate(myProfileProvider);
    ref.invalidate(myNotificationsProvider);
    try {
      await ref.read(serviceCategoriesProvider.future);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Couldn't refresh. Check your connection.")),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(selectedStoreTabProvider, (prev, next) {
      if (prev != next) _resetScrollForNewTab();
    });
    final tab = ref.watch(currentStoreTabProvider);
    final tabs = ref.watch(storeTabsProvider);
    final target = ref.watch(currentStoreThemeProvider);
    final layout = ref.watch(storefrontLayoutProvider);
    final statusTop = MediaQuery.paddingOf(context).top;

    return TweenAnimationBuilder<StoreTheme>(
      tween: StoreThemeTween(end: target),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
      builder: (context, theme, _) {
        final visible =
            tab.sections.where((s) => s.visibleFor(target)).toList();
        var split = 0;
        while (split < visible.length && _headerZone.contains(visible[split].type)) {
          split++;
        }
        final zone = visible.sublist(0, split);
        var rest = visible.sublist(split);
        StoreSection? bridge;
        if (zone.isNotEmpty &&
            rest.isNotEmpty &&
            rest.first.type == StoreSectionType.serviceRail &&
            rest.first.flag('panel')) {
          bridge = rest.first;
          rest = rest.sublist(1);
        }

        final page = Stack(
          children: [
            Padding(
              padding: EdgeInsets.only(top: statusTop),
              child: RefreshIndicator(
                color: theme.darkHeader ? theme.headerTop : StoreInk.green,
                edgeOffset: storePinnedExtent,
                onRefresh: () => _refresh(tab),
                child: CustomScrollView(
                  controller: _scroll,
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: ColoredBox(
                        key: _topKey,
                        color: theme.headerTop,
                        child: StoreTopBlock(tab: tab),
                      ),
                    ),
                    SliverPersistentHeader(
                      pinned: true,
                      delegate: StorePinnedHeader(
                        theme: theme,
                        collapse: _collapse,
                        tabs: tabs,
                        selectedId: tab.id,
                        hints: layout.searchHints,
                        onSelect: _selectTab,
                      ),
                    ),
                    if (zone.isNotEmpty)
                      SliverToBoxAdapter(
                        child: Container(
                          key: _zoneKey,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [theme.headerTop, theme.headerBottom],
                            ),
                          ),
                          child: Column(
                            children: [
                              for (var i = 0; i < zone.length; i++)
                                KeyedSubtree(
                                  key: ValueKey('${tab.id}-z$i-${zone[i].type.name}'),
                                  child: _headerSection(zone[i], tab),
                                ),
                              if (theme.effects.contains(FestiveEffect.fairyLights))
                                const Padding(
                                  padding: EdgeInsets.only(top: 8),
                                  child: FestiveLights(),
                                ),
                              for (final (band, height) in const [
                                (FestiveEffect.garland, 34.0),
                                (FestiveEffect.tricolor, 40.0),
                                (FestiveEffect.diyas, 38.0),
                              ])
                                if (theme.effects.contains(band))
                                  Padding(
                                    padding: const EdgeInsets.only(top: 10),
                                    child: SizedBox(
                                      height: height,
                                      child: FestiveLayer(
                                        effects: [band],
                                        accent: theme.accent,
                                      ),
                                    ),
                                  ),
                              SizedBox(height: bridge != null ? 4 : 18),
                            ],
                          ),
                        ),
                      ),
                    if (bridge != null)
                      SliverToBoxAdapter(
                        key: ValueKey('${tab.id}-bridge'),
                        child: Stack(
                          children: [
                            Positioned(
                              top: 0,
                              left: 0,
                              right: 0,
                              height: _bridgeBand,
                              child: ColoredBox(color: theme.headerBottom),
                            ),
                            StoreServiceRail(section: bridge, bridge: true),
                          ],
                        ),
                      ),
                    for (var i = 0; i < rest.length; i++)
                      _pageSliver(rest[i], tab, i),
                    const SliverToBoxAdapter(child: SizedBox(height: 16)),
                  ],
                ),
              ),
            ),
            // Status bar strip: header colour, then the pinned colour.
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: statusTop,
              child: ValueListenableBuilder<double>(
                valueListenable: _collapse,
                builder: (_, t, __) => ColoredBox(
                  color: Color.lerp(theme.headerTop, theme.pinnedBar, t)!,
                ),
              ),
            ),
          ],
        );

        return StoreThemeScope(
          theme: theme,
          child: Scaffold(
            backgroundColor: theme.page,
            drawer: const AppDrawer(),
            body: ValueListenableBuilder<double>(
              valueListenable: _collapse,
              child: page,
              builder: (_, t, child) {
                final bar = Color.lerp(theme.headerTop, theme.pinnedBar, t)!;
                return AnnotatedRegion<SystemUiOverlayStyle>(
                  value: bar.computeLuminance() < 0.4
                      ? SystemUiOverlayStyle.light
                      : SystemUiOverlayStyle.dark,
                  child: child!,
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _headerSection(StoreSection s, StoreTab tab) => switch (s.type) {
        StoreSectionType.hero => StoreHeroCarousel(section: s, tab: tab),
        StoreSectionType.promoChips => StorePromoChips(section: s),
        StoreSectionType.offerTiles => StoreOfferTiles(section: s),
        StoreSectionType.spotlight => StoreSpotlight(section: s),
        _ => const SizedBox.shrink(),
      };

  Widget _pageSliver(StoreSection s, StoreTab tab, int index) {
    final key = ValueKey('${tab.id}-p$index-${s.type.name}');
    if (s.type == StoreSectionType.serviceGrid) {
      return StoreServiceGrid(key: key, section: s, categoryId: tab.categoryId);
    }
    final Widget child = switch (s.type) {
      StoreSectionType.hero => StoreHeroCarousel(section: s, tab: tab),
      StoreSectionType.promoChips => Padding(
          padding: const EdgeInsets.only(top: 14),
          child: StorePromoChips(section: s, onHeader: false),
        ),
      StoreSectionType.offerTiles => StoreOfferTiles(section: s),
      StoreSectionType.spotlight => StoreSpotlight(section: s),
      StoreSectionType.serviceRail => StoreServiceRail(section: s),
      StoreSectionType.topPicks => StoreTopPicks(section: s),
      StoreSectionType.recentlyViewed => StoreRecentlyViewed(section: s),
      StoreSectionType.featured => StoreFeatured(section: s),
      StoreSectionType.categoryGrid => StoreCategoryGrid(section: s),
      StoreSectionType.stores => StoreStores(section: s),
      StoreSectionType.adCarousel => StoreAdCarousel(section: s),
      StoreSectionType.offers => StoreOffers(section: s),
      StoreSectionType.footer => StoreFooter(section: s),
      StoreSectionType.serviceGrid => const SizedBox.shrink(),
    };
    return SliverToBoxAdapter(key: key, child: child);
  }
}
