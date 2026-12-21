import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/catalog_models.dart';
import '../../providers/catalog_providers.dart';
import '../../screens/service_browse_screen.dart';
import '../../screens/service_detail_screen.dart';
import '../../widgets/state_views.dart';
import '../pricing.dart';
import '../service_groups.dart';
import '../store_defaults.dart';
import '../store_icons.dart';
import '../store_layout.dart';
import '../store_providers.dart';
import '../store_theme.dart';
import 'festive_effects.dart';
import 'header_sections.dart' show railServices;
import 'store_header.dart' show BrandMark;
import 'store_kit.dart';

// Sections on the light page below the coloured header.

/// Horizontal service cards with prices. With props.panel the rail sits in a
/// framed seasonal panel ("The Season's Best") whose crest overlaps the
/// header colour above it.
class StoreServiceRail extends ConsumerWidget {
  final StoreSection section;
  final bool bridge;
  const StoreServiceRail({
    super.key,
    required this.section,
    this.bridge = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = StoreThemeScope.of(context);
    final services = railServices(ref, section);
    final title = section.titleFor(theme) ?? 'Popular services';
    final panel = section.flag('panel');
    final badge = section.prop('badge');
    if (services.isEmpty) {
      final loading = ref.watch(serviceCategoriesProvider).isLoading;
      return loading ? const _RailSkeleton() : const SizedBox.shrink();
    }
    final width = MediaQuery.sizeOf(context).width;
    final cardW = ((width - 16 - 24) / 3.15).clamp(104.0, 150.0);

    // A row (not a fixed-height list) so the rail is exactly as tall as its
    // tallest card: no dead space above "See all services", at any text size.
    final rail = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < services.length; i++) ...[
            if (i > 0) const SizedBox(width: 10),
            SizedBox(
              width: cardW,
              child: StoreServiceCard(service: services[i], badge: badge),
            ),
          ],
        ],
      ),
    );

    final seeAll = _SeeAllButton(
      thumbs: services.take(3).toList(),
      onTap: () {
        final keywords = section.keywords;
        runStoreAction(
          context,
          ref,
          keywords.isEmpty
              ? const StoreAction(StoreActionType.browse)
              : StoreAction(StoreActionType.category, keywords.join(',')),
        );
      },
    );

    if (!panel) {
      return Padding(
        padding: const EdgeInsets.only(top: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StoreSectionTitle(title, subtitle: section.subtitle),
            rail,
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
              child: seeAll,
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.only(top: bridge ? 6 : 18),
      child: CustomPaint(
        painter: ScallopFramePainter(
          color: theme.panelBorder,
          fill: theme.panel,
          gem: theme.festive ? const Color(0xFFD92B2B) : theme.accent,
        ),
        child: Padding(
          padding: const EdgeInsets.only(top: 32, bottom: 16),
          child: Column(
            children: [
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'serif',
                  fontSize: 25,
                  fontWeight: FontWeight.w700,
                  color: theme.panelTitle,
                  letterSpacing: 0.2,
                ),
              ),
              if (section.subtitle != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    section.subtitle!,
                    style: const TextStyle(fontSize: 12, color: StoreInk.muted),
                  ),
                ),
              const SizedBox(height: 14),
              rail,
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
                child: seeAll,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RailSkeleton extends StatelessWidget {
  const _RailSkeleton();

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 260,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
      itemCount: 4,
      physics: const NeverScrollableScrollPhysics(),
      separatorBuilder: (_, __) => const SizedBox(width: 12),
      itemBuilder: (_, __) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 112,
            height: 112,
            decoration: BoxDecoration(
              color: const Color(0xFFF1F1F1),
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          const SizedBox(height: 12),
          Container(width: 60, height: 12, color: const Color(0xFFF1F1F1)),
          const SizedBox(height: 8),
          Container(width: 96, height: 10, color: const Color(0xFFF4F4F4)),
        ],
      ),
    ),
  );
}

/// "See all products ▸" pill with three tiny service thumbnails.
class _SeeAllButton extends ConsumerWidget {
  final List<Service> thumbs;
  final VoidCallback onTap;
  const _SeeAllButton({required this.thumbs, required this.onTap});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 50,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: StoreInk.line),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: 22.0 + 18 * (thumbs.length - 1).clamp(0, 2),
                height: 28,
                child: Stack(
                  children: [
                    for (var i = 0; i < thumbs.length && i < 3; i++)
                      Positioned(
                        left: i * 18.0,
                        child: Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                            color: const Color(0xFFF1F1F1),
                          ),
                          child: ClipOval(
                            child: StoreImage(
                              serviceThumb(ref, thumbs[i].id, size: 96),
                              cacheWidth: 96,
                              fallback: ServiceArt(
                                seed: thumbs[i].name,
                                iconSize: 14,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              const Text(
                'See all services',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1E3A5F),
                ),
              ),
              const Icon(
                Icons.arrow_right_rounded,
                size: 22,
                color: Color(0xFF1E3A5F),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Category collage tiles: two service photos, "+N more" and the name
/// (Blinkit's "Frequently bought" layout).
class StoreTopPicks extends ConsumerWidget {
  final StoreSection section;
  const StoreTopPicks({super.key, required this.section});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories =
        (ref.watch(serviceCategoriesProvider).valueOrNull ??
                const <ServiceCategory>[])
            .where((c) => StoreBrands.brandFor(c.label) == null)
            .take(section.intProp('limit', 6))
            .toList();
    if (categories.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StoreSectionTitle(section.title ?? 'Top picks'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: LayoutBuilder(
              builder: (context, c) {
                const gap = 10.0;
                final w = (c.maxWidth - gap * 2) / 3;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (final cat in categories)
                      SizedBox(
                        width: w,
                        child: _PickTile(category: cat),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _PickTile extends ConsumerWidget {
  final ServiceCategory category;
  const _PickTile({required this.category});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final services =
        ref.watch(homeServicePreviewProvider(category.id)).valueOrNull ??
        const <Service>[];
    final extra = services.length - 2;
    final more = services.length > homeServicePreviewCount
        ? '+${extra - 1}+ more'
        : '+$extra more';
    Widget thumb(int i) => Expanded(
      child: AspectRatio(
        aspectRatio: 1,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
          ),
          clipBehavior: Clip.antiAlias,
          child: i < services.length
              ? StoreImage(
                  serviceThumb(ref, services[i].id, size: 256),
                  cacheWidth: 256,
                  fallback: ServiceArt(seed: services[i].name, iconSize: 20),
                )
              : ServiceArt(seed: category.label, iconSize: 20),
        ),
      ),
    );

    return Material(
      color: const Color(0xFFE6F3F3),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ServiceBrowseScreen(initialCategoryId: category.id),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 6, 6, 8),
          child: Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.bottomCenter,
                children: [
                  Row(children: [thumb(0), const SizedBox(width: 4), thumb(1)]),
                  if (extra > 0)
                    Positioned(
                      bottom: -8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFD5E8E8)),
                        ),
                        child: Text(
                          more,
                          style: const TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1E5F5F),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 32,
                child: Center(
                  child: Text(
                    category.label,
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      height: 1.2,
                      fontWeight: FontWeight.w600,
                      color: StoreInk.title,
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

/// "Continue browsing" — services opened lately, newest first, removable.
class StoreRecentlyViewed extends ConsumerWidget {
  final StoreSection section;
  const StoreRecentlyViewed({super.key, required this.section});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recent = ref.watch(recentlyViewedProvider);
    if (recent.isEmpty) return const SizedBox.shrink();
    final now = ref.watch(storeClockProvider);
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StoreSectionTitle(section.title ?? 'Continue browsing'),
          SizedBox(
            height: 196,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: recent.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (_, i) =>
                  _RecentCard(view: recent[i], ago: timeAgo(recent[i].at, now)),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecentCard extends ConsumerWidget {
  final RecentView view;
  final String ago;
  const _RecentCard({required this.view, required this.ago});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final service = ref.watch(serviceDetailProvider(view.serviceId));
    final s = service.valueOrNull;
    if (service.hasError) return const SizedBox.shrink();
    final price = s == null ? null : PriceInfo.of(s.pricing);
    return SizedBox(
      width: 140,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => ServiceDetailScreen(serviceId: view.serviceId),
            ),
          ),
          child: Ink(
            decoration: BoxDecoration(
              border: Border.all(color: StoreInk.line),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 120,
                  width: double.infinity,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Container(
                        color: const Color(0xFFEFEAFB),
                        child: s == null
                            ? null
                            : StoreImage(
                                serviceThumb(ref, s.id, size: 320),
                                cacheWidth: 320,
                                fallback: ServiceArt(seed: s.name),
                              ),
                      ),
                      Positioned(
                        left: 6,
                        top: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.visibility_outlined,
                                size: 11,
                                color: StoreInk.body,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                ago,
                                style: const TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w600,
                                  color: StoreInk.body,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        right: 4,
                        top: 4,
                        child: Material(
                          color: Colors.white,
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () => ref
                                .read(recentlyViewedProvider.notifier)
                                .remove(view.serviceId),
                            child: const Padding(
                              padding: EdgeInsets.all(4),
                              child: Icon(
                                Icons.close_rounded,
                                size: 14,
                                color: StoreInk.body,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(9, 8, 9, 0),
                  child: Text(
                    s?.name ?? ' ',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      height: 1.2,
                      fontWeight: FontWeight.w600,
                      color: StoreInk.title,
                    ),
                  ),
                ),
                if (price != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(9, 3, 9, 0),
                    child: Text(
                      price.known ? 'From ${price.display}' : price.caption,
                      style: const TextStyle(
                        fontSize: 11,
                        color: StoreInk.muted,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Tall bordered cards with a "Featured" tab on top.
class StoreFeatured extends ConsumerWidget {
  final StoreSection section;
  const StoreFeatured({super.key, required this.section});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (section.items.isEmpty) return const SizedBox.shrink();
    final w = ((MediaQuery.sizeOf(context).width - 32 - 20) / 3.1).clamp(
      100.0,
      150.0,
    );
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StoreSectionTitle(section.title ?? 'Featured'),
          SizedBox(
            height: w * 1.3 + 8,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              itemCount: section.items.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (_, i) {
                final item = section.items[i];
                return SizedBox(
                  width: w,
                  child: Material(
                    borderRadius: BorderRadius.circular(14),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => runStoreAction(context, ref, item.action),
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: const Color(0xFF3B6FD8),
                            width: 2,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              StoreImage(
                                item.image,
                                alignment: Alignment.centerRight,
                                cacheWidth: 420,
                                fallback: ServiceArt(seed: item.title ?? ''),
                              ),
                              const DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Color(0x00000000),
                                      Color(0x00000000),
                                      Color(0xCC000000),
                                    ],
                                    stops: [0, 0.45, 1],
                                  ),
                                ),
                              ),
                              Positioned(
                                left: 0,
                                right: 0,
                                top: 0,
                                child: Center(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: const BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.vertical(
                                        bottom: Radius.circular(6),
                                      ),
                                    ),
                                    child: Text(
                                      item.badge ?? 'Featured',
                                      style: const TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFFD7263D),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                left: 9,
                                right: 9,
                                bottom: 9,
                                child: Text(
                                  item.title ?? '',
                                  maxLines: 3,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    height: 1.15,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Every category as a 4-column grid ("Grocery & Kitchen" layout). Brand
/// categories show as their brand and open the brand tab.
class StoreCategoryGrid extends ConsumerWidget {
  final StoreSection section;
  const StoreCategoryGrid({super.key, required this.section});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(serviceCategoriesProvider);
    final list = categories.valueOrNull ?? const <ServiceCategory>[];
    if (list.isEmpty) {
      if (categories.hasError) {
        return Padding(
          padding: const EdgeInsets.only(top: 16),
          child: AppErrorView(
            error: categories.error!,
            compact: true,
            onRetry: () => ref.invalidate(allServiceCategoriesProvider),
          ),
        );
      }
      return const SizedBox.shrink();
    }
    // Group by parent category when the catalog has a hierarchy.
    final byId = {for (final c in list) c.id: c};
    final groups = <String, List<ServiceCategory>>{};
    for (final c in list) {
      final parent = c.parentId == null ? null : byId[c.parentId];
      final key = parent?.label ?? (section.title ?? 'All services');
      if (c.parentId == null && list.any((x) => x.parentId == c.id)) continue;
      (groups[key] ??= []).add(c);
    }
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final entry in groups.entries) ...[
            StoreSectionTitle(entry.key),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: LayoutBuilder(
                builder: (context, c) {
                  const gap = 10.0;
                  final w = (c.maxWidth - gap * 3) / 4;
                  return Wrap(
                    spacing: gap,
                    runSpacing: 14,
                    children: [
                      for (final cat in entry.value)
                        SizedBox(
                          width: w,
                          child: _CategoryCell(category: cat),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CategoryCell extends ConsumerWidget {
  final ServiceCategory category;
  const _CategoryCell({required this.category});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final brand = StoreBrands.brandFor(category.label);
    final photo = brand != null
        ? null
        : ref
              .watch(masterMediaProvider(category.id))
              .valueOrNull
              ?.where((f) => f.category == 'CATALOG_IMAGE')
              .firstOrNull;
    final repo = ref.read(catalogRepositoryProvider);
    final url = photo == null
        ? null
        : repo.resolveMediaThumbnailUrl(photo, size: 256);
    final layout = ref.watch(storefrontLayoutProvider);
    final brandTheme = brand == null ? null : layout.theme(brand);
    final label = brand == null ? category.label : StoreBrands.label(brand);

    return GestureDetector(
      onTap: () => brand != null
          ? runStoreAction(
              context,
              ref,
              StoreAction(StoreActionType.tab, brand),
            )
          : Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) =>
                    ServiceBrowseScreen(initialCategoryId: category.id),
              ),
            ),
      child: Column(
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: brand != null
                ? _BrandCategoryArt(brand: brand, accent: brandTheme?.accent)
                : Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFFE6F3F3),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    padding: const EdgeInsets.all(8),
                    child: StoreImage(
                      url,
                      fit: BoxFit.contain,
                      cacheWidth: 256,
                      fallback: Icon(
                        storeIcon(category.label),
                        size: 30,
                        color: storeTint(category.label),
                      ),
                    ),
                  ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              height: 1.2,
              fontWeight: FontWeight.w500,
              color: StoreInk.title,
            ),
          ),
        ],
      ),
    );
  }
}

/// A brand category's tile: the brand's own photo with its colour along the
/// bottom (the catalog's photo can still carry the old category name).
class _BrandCategoryArt extends StatelessWidget {
  final String brand;
  final Color? accent;
  const _BrandCategoryArt({required this.brand, this.accent});

  @override
  Widget build(BuildContext context) {
    final tint = accent ?? storeTint(brand);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: tint.withValues(alpha: 0.55), width: 1.4),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          StoreImage(
            StoreBrands.art(brand),
            alignment: StoreBrands.artAlignment(brand),
            fallback: ColoredBox(
              color: tint.withValues(alpha: 0.18),
              child: Icon(storeIcon(brand), size: 30, color: tint),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.55, 1],
                colors: [Colors.transparent, tint.withValues(alpha: 0.6)],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Pastel store tiles in a 4-column grid ("Stores in spotlight").
class StoreStores extends ConsumerWidget {
  final StoreSection section;
  const StoreStores({super.key, required this.section});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (section.items.isEmpty) return const SizedBox.shrink();
    final layout = ref.watch(storefrontLayoutProvider);
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StoreSectionTitle(section.title ?? 'Stores'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: LayoutBuilder(
              builder: (context, c) {
                const gap = 10.0;
                final w = (c.maxWidth - gap * 3) / 4;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (final item in section.items)
                      SizedBox(
                        width: w,
                        height: w * 1.32,
                        child: _StoreTile(item: item, layout: layout),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _StoreTile extends ConsumerWidget {
  final StoreItem item;
  final StorefrontLayout layout;
  const _StoreTile({required this.item, required this.layout});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final brand = item.action.type == StoreActionType.tab
        ? item.action.value
        : null;
    final brandTheme = brand == null ? null : layout.theme(brand);
    final tint = brandTheme?.accent ?? storeTint(item.title ?? '');
    return Material(
      color: item.color ?? const Color(0xFFF1F5F9),
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => runStoreAction(context, ref, item.action),
        child: Stack(
          children: [
            Positioned(
              right: -10,
              bottom: -10,
              child: item.image != null
                  ? SizedBox(
                      width: 76,
                      height: 76,
                      child: StoreImage(item.image, fit: BoxFit.contain),
                    )
                  : Container(
                      width: 70,
                      height: 70,
                      decoration: BoxDecoration(
                        color: tint.withValues(alpha: 0.16),
                        shape: BoxShape.circle,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.only(right: 8, bottom: 8),
                        child: Icon(
                          storeIcon(item.icon),
                          size: 32,
                          color:
                              brandTheme != null &&
                                  brandTheme.accent.computeLuminance() > 0.5
                              ? Color.alphaBlend(
                                  Colors.black.withValues(alpha: 0.25),
                                  brandTheme.accent,
                                )
                              : tint,
                        ),
                      ),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 6, 0),
              child: brand != null
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        BrandMark(
                          brandId: brand,
                          label: item.title ?? '',
                          color: StoreInk.title,
                          iconColor: Color.alphaBlend(
                            Colors.black.withValues(alpha: 0.2),
                            tint,
                          ),
                          size: 12,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          (item.title ?? '').split('\n').skip(1).join(' '),
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: StoreInk.body,
                          ),
                        ),
                      ],
                    )
                  : Text(
                      item.title ?? '',
                      style: const TextStyle(
                        fontSize: 12.5,
                        height: 1.2,
                        fontWeight: FontWeight.w600,
                        color: StoreInk.title,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Wide promo cards that scroll sideways.
class StoreAdCarousel extends ConsumerWidget {
  final StoreSection section;
  const StoreAdCarousel({super.key, required this.section});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (section.items.isEmpty) return const SizedBox.shrink();
    final w = MediaQuery.sizeOf(context).width * 0.8;
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (section.title != null) StoreSectionTitle(section.title!),
          SizedBox(
            height: 160,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: section.items.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (_, i) {
                final item = section.items[i];
                final accent = item.color ?? StoreInk.green;
                return SizedBox(
                  width: w,
                  child: Material(
                    borderRadius: BorderRadius.circular(18),
                    clipBehavior: Clip.antiAlias,
                    color: const Color(0xFFF7F3EE),
                    child: InkWell(
                      onTap: () => runStoreAction(context, ref, item.action),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          StoreImage(
                            item.image,
                            alignment: Alignment.centerRight,
                            cacheWidth: 800,
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Text is clipped, never the Book now button,
                                // on small phones or with large text.
                                Expanded(
                                  child: SingleChildScrollView(
                                    physics:
                                        const NeverScrollableScrollPhysics(),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        SizedBox(
                                          width: w * 0.55,
                                          child: Text(
                                            item.title ?? '',
                                            maxLines: 2,
                                            style: TextStyle(
                                              fontSize: 18,
                                              height: 1.15,
                                              fontWeight: FontWeight.w900,
                                              color: Color.alphaBlend(
                                                Colors.black.withValues(
                                                  alpha: 0.35,
                                                ),
                                                accent,
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        SizedBox(
                                          width: w * 0.5,
                                          child: Text(
                                            item.subtitle ?? '',
                                            maxLines: 2,
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              height: 1.25,
                                              fontWeight: FontWeight.w600,
                                              color: Color(0xFF374151),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                if (item.cta != null)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: accent,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      item.cta!,
                                      maxLines: 1,
                                      softWrap: false,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Coupon / bank-offer cards. Hidden until offers are configured.
class StoreOffers extends ConsumerWidget {
  final StoreSection section;
  const StoreOffers({super.key, required this.section});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (section.items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StoreSectionTitle(section.title ?? 'Offers for you'),
          SizedBox(
            height: 72,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: section.items.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (_, i) {
                final item = section.items[i];
                final tint = item.color ?? StoreInk.blue;
                return Material(
                  color: const Color(0xFFF6F8FC),
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => runStoreAction(context, ref, item.action),
                    child: Container(
                      width: 270,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFE3E8F2)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: tint,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              storeIcon(item.icon ?? 'offer'),
                              color: Colors.white,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.title ?? '',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: StoreInk.title,
                                  ),
                                ),
                                if (item.subtitle != null)
                                  Text(
                                    item.subtitle!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: StoreInk.muted,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right_rounded,
                            color: StoreInk.muted,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Every service of one category, grouped by sub-category: a chip row to
/// pick a group, then each group's heading and its cards two to a row. Rows
/// take the height of their cards, so there is no dead space between them.
class StoreServiceGrid extends ConsumerStatefulWidget {
  final StoreSection section;
  final String? categoryId;
  const StoreServiceGrid({super.key, required this.section, this.categoryId});

  @override
  ConsumerState<StoreServiceGrid> createState() => _StoreServiceGridState();
}

class _StoreServiceGridState extends ConsumerState<StoreServiceGrid> {
  /// Selected group chip; null shows every group.
  String? _group;

  @override
  Widget build(BuildContext context) {
    final theme = StoreThemeScope.of(context);
    final categoriesState = ref.watch(serviceCategoriesProvider);
    final category = widget.categoryId != null
        ? categoriesState.valueOrNull
              ?.where((c) => c.id == widget.categoryId)
              .firstOrNull
        : ref.watch(
            categoryByKeywordsProvider(widget.section.keywords.join(',')),
          );
    final categoryId = widget.categoryId ?? category?.id;
    if (categoryId == null) {
      return SliverToBoxAdapter(
        child: categoriesState.isLoading
            ? _loader(theme.accent)
            : _empty('${widget.section.title ?? 'Services'} coming soon'),
      );
    }

    final state = ref.watch(browseServicesProvider(categoryId));
    final services = state.valueOrNull ?? const <Service>[];
    final groups = groupServices(
      services,
      category: category,
      allCategories:
          ref.watch(allServiceCategoriesProvider).valueOrNull ?? const [],
    );
    final grouped = groups.length > 1;
    final picked = grouped
        ? groups.where((g) => g.key == _group).firstOrNull
        : null;

    // Headings and pairs of cards, built lazily as the page scrolls.
    final rows = <Object>[];
    for (final g in picked == null ? groups : [picked]) {
      if (grouped) rows.add(g);
      for (var i = 0; i < g.services.length; i += 2) {
        rows.add(
          g.services.sublist(
            i,
            i + 2 > g.services.length ? g.services.length : i + 2,
          ),
        );
      }
    }

    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 22),
            child: StoreSectionTitle(
              widget.section.title ?? 'All services',
              subtitle: services.isEmpty
                  ? null
                  : grouped
                  ? '${services.length} services · ${groups.length} categories'
                  : '${services.length} services',
            ),
          ),
        ),
        if (grouped)
          SliverToBoxAdapter(
            child: _GroupChips(
              groups: groups,
              total: services.length,
              selected: picked?.key,
              onSelect: (key) => setState(() => _group = key),
            ),
          ),
        if (rows.isNotEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            sliver: SliverList.builder(
              itemCount: rows.length,
              itemBuilder: (_, i) {
                final row = rows[i];
                if (row is ServiceGroup) {
                  return _GroupHeading(group: row, first: i == 0);
                }
                final pair = row as List<Service>;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: StoreServiceCard(
                          key: ValueKey(pair[0].id),
                          service: pair[0],
                          showSeeMore: false,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: pair.length > 1
                            ? StoreServiceCard(
                                key: ValueKey(pair[1].id),
                                service: pair[1],
                                showSeeMore: false,
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        if (services.isEmpty && state.isLoading)
          SliverToBoxAdapter(child: _loader(theme.accent))
        else if (services.isEmpty && state.hasError)
          SliverToBoxAdapter(
            child: AppErrorView(
              error: state.error!,
              compact: true,
              onRetry: () => ref.invalidate(browseServicesProvider(categoryId)),
            ),
          )
        else if (services.isEmpty)
          SliverToBoxAdapter(child: _empty('Services coming soon')),
      ],
    );
  }

  Widget _loader(Color accent) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 32),
    child: Center(
      child: SizedBox(
        width: 22,
        height: 22,
        child: CircularProgressIndicator(
          strokeWidth: 2.5,
          color: accent.computeLuminance() > 0.6 ? StoreInk.green : accent,
        ),
      ),
    ),
  );

  Widget _empty(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 32),
    child: Column(
      children: [
        Icon(
          Icons.hourglass_top_rounded,
          size: 32,
          color: StoreInk.muted.withValues(alpha: 0.6),
        ),
        const SizedBox(height: 8),
        Text(
          text,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: StoreInk.muted,
          ),
        ),
      ],
    ),
  );
}

/// Sub-category chips above a grouped grid ("All" first).
class _GroupChips extends StatelessWidget {
  final List<ServiceGroup> groups;
  final int total;
  final String? selected;
  final ValueChanged<String?> onSelect;

  const _GroupChips({
    required this.groups,
    required this.total,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final theme = StoreThemeScope.of(context);
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: groups.length + 1,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final g = i == 0 ? null : groups[i - 1];
          final on = selected == g?.key;
          return _GroupChip(
            label: g?.label ?? 'All',
            count: g?.services.length ?? total,
            icon: g?.icon ?? Icons.apps_rounded,
            on: on,
            theme: theme,
            onTap: () => onSelect(g?.key),
          );
        },
      ),
    );
  }
}

class _GroupChip extends StatelessWidget {
  final String label;
  final int count;
  final IconData icon;
  final bool on;
  final StoreTheme theme;
  final VoidCallback onTap;

  const _GroupChip({
    required this.label,
    required this.count,
    required this.icon,
    required this.on,
    required this.theme,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = on ? theme.onAccent : StoreInk.title;
    return Material(
      color: on ? theme.accent : Colors.white,
      shape: StadiumBorder(
        side: BorderSide(color: on ? theme.accent : StoreInk.line),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: on ? fg : StoreInk.muted),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: on ? FontWeight.w800 : FontWeight.w600,
                  color: fg,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                '$count',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: on ? fg.withValues(alpha: 0.75) : StoreInk.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A sub-category heading inside the grid.
class _GroupHeading extends StatelessWidget {
  final ServiceGroup group;
  final bool first;
  const _GroupHeading({required this.group, required this.first});

  @override
  Widget build(BuildContext context) {
    final theme = StoreThemeScope.of(context);
    final tint = theme.accent.computeLuminance() > 0.6
        ? Color.alphaBlend(Colors.black.withValues(alpha: 0.45), theme.accent)
        : theme.accent;
    return Padding(
      padding: EdgeInsets.only(top: first ? 10 : 6, bottom: 12),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: theme.accent.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(group.icon, size: 17, color: tint),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              group.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.2,
                color: StoreInk.title,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${group.services.length}',
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: StoreInk.muted,
            ),
          ),
          const SizedBox(width: 10),
          const Expanded(child: Divider(height: 1, color: StoreInk.line)),
        ],
      ),
    );
  }
}

/// Big faded sign-off at the end of the page.
class StoreFooter extends StatelessWidget {
  final StoreSection section;
  const StoreFooter({super.key, required this.section});

  @override
  Widget build(BuildContext context) {
    final theme = StoreThemeScope.of(context);
    final brand = section.prop('brand');
    final line = switch (brand) {
      'clappro' => 'Helping hands,\nright on time.',
      'higlow' => 'Glow up,\nat home.',
      _ => 'Experts at\nyour door.',
    };
    final ink = Color.alphaBlend(
      theme.page.computeLuminance() > 0.5
          ? Colors.black.withValues(alpha: 0.16)
          : Colors.white.withValues(alpha: 0.2),
      theme.page,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 40, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            line,
            style: TextStyle(
              fontSize: 40,
              height: 1.05,
              fontWeight: FontWeight.w900,
              letterSpacing: -1.2,
              color: ink,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(Icons.favorite_rounded, size: 14, color: ink),
              const SizedBox(width: 6),
              Text(
                brand == null
                    ? 'CityCalls — built for brand services'
                    : '${StoreBrands.label(brand)} by CityCalls',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: ink,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
