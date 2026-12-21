import 'dart:math' as math;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/catalog_models.dart';
import '../../providers/catalog_providers.dart';
import '../../screens/service_browse_screen.dart';
import '../../screens/service_detail_screen.dart';
import '../banner_match.dart';
import '../pricing.dart';
import '../store_icons.dart';
import '../store_layout.dart';
import '../store_providers.dart';
import '../store_theme.dart';
import 'festive_effects.dart';
import 'store_kit.dart';

// Sections that sit on the header colour, right under the pinned tabs.

/// Auto-sliding banner carousel. Admin banners (props.bannerPath) replace the
/// built-in slides once they load.
class StoreHeroCarousel extends ConsumerStatefulWidget {
  final StoreSection section;
  final StoreTab tab;
  const StoreHeroCarousel({
    super.key,
    required this.section,
    required this.tab,
  });

  @override
  ConsumerState<StoreHeroCarousel> createState() => _StoreHeroCarouselState();
}

class _StoreHeroCarouselState extends ConsumerState<StoreHeroCarousel> {
  static const _loops = 1000;
  late final PageController _controller = PageController(
    viewportFraction: 1,
    initialPage: _loops * 8,
  );
  Timer? _timer;
  int _page = _loops * 8;
  bool _visible = true;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted || !_visible || !_controller.hasClients) return;
      _controller.animateToPage(
        _page + 1,
        duration: const Duration(milliseconds: 650),
        curve: Curves.fastOutSlowIn,
      );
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
    _controller.dispose();
    super.dispose();
  }

  /// Admin banners (with the banner each slide came from) once they load,
  /// else the section's own slides.
  List<({StoreItem item, AppBanner? banner})> _slides() {
    final path = widget.section.prop('bannerPath');
    if (path != null) {
      final banners = ref.watch(appBannersProvider(path)).valueOrNull;
      if (banners != null && banners.isNotEmpty) {
        return [
          for (final b in banners)
            (
              item: StoreItem(
                eyebrow: b.tagLine,
                title: '${b.titleLine1}\n${b.titleLine2}',
                subtitle: b.description,
                cta: b.buttonText,
                image: b.imageUrl,
              ),
              banner: b,
            ),
        ];
      }
    }
    return [
      for (final item in widget.section.items) (item: item, banner: null),
    ];
  }

  bool _opening = false;

  void _tap(StoreItem item, AppBanner? banner) {
    if (item.action.type != StoreActionType.none) {
      runStoreAction(context, ref, item.action);
      return;
    }
    if (banner != null) {
      _openBanner(banner);
      return;
    }
    _openTabCategory();
  }

  /// A banner opens the service the admin linked, else the service (or for
  /// a general offer, the category) its title names.
  Future<void> _openBanner(AppBanner banner) async {
    final linked = banner.serviceId;
    if (linked != null) {
      runStoreAction(
        context,
        ref,
        StoreAction(StoreActionType.service, linked),
      );
      return;
    }
    if (_opening) return;
    _opening = true;
    try {
      final categories = await ref.read(serviceCategoriesProvider.future);
      final tab = widget.tab;
      final home = tab.categoryId != null
          ? categories.where((c) => c.id == tab.categoryId).firstOrNull
          : bannerHomeCategory(
              tab.kind == StoreTabKind.brand ? tab.id : null,
              categories,
            );
      final pool = await ref.read(browseServicesProvider(home?.id).future);
      if (!mounted) return;
      final target = matchBanner(
        '${banner.titleLine1} ${banner.titleLine2}',
        pool: pool,
        categories: categories,
        home: home,
      );
      final nav = Navigator.of(context);
      switch (target) {
        case BannerService(:final service):
          nav.push(
            MaterialPageRoute(
              builder: (_) =>
                  ServiceDetailScreen(serviceId: service.id, initial: service),
            ),
          );
        case BannerCategory(:final categoryId):
          nav.push(
            MaterialPageRoute(
              builder: (_) =>
                  ServiceBrowseScreen(initialCategoryId: categoryId),
            ),
          );
        case null:
          _openTabCategory();
      }
    } catch (_) {
      if (mounted) _openTabCategory();
    } finally {
      _opening = false;
    }
  }

  // Brand / category tab banners open that tab's category.
  void _openTabCategory() {
    final keywords = widget.tab.keywords.isNotEmpty
        ? widget.tab.keywords
        : widget.tab.categoryId != null
        ? [widget.tab.label.toLowerCase()]
        : const <String>[];
    runStoreAction(
      context,
      ref,
      keywords.isEmpty
          ? const StoreAction(StoreActionType.browse)
          : StoreAction(StoreActionType.category, keywords.join(',')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = StoreThemeScope.of(context);
    final slides = _slides();
    if (slides.isEmpty) return const SizedBox.shrink();
    final active = _page % slides.length;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
      child: Column(
        children: [
          Container(
            height: 172,
            decoration: BoxDecoration(
              color: theme.surface,
              borderRadius: BorderRadius.circular(20),
              border: theme.festive
                  ? Border.all(
                      color: theme.accent.withValues(alpha: 0.75),
                      width: 1.4,
                    )
                  : null,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.18),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(19),
              child: Stack(
                children: [
                  PageView.builder(
                    controller: _controller,
                    onPageChanged: (p) => setState(() => _page = p),
                    itemBuilder: (_, i) {
                      final slide = slides[i % slides.length];
                      return _HeroSlide(
                        item: slide.item,
                        theme: theme,
                        onTap: () => _tap(slide.item, slide.banner),
                      );
                    },
                  ),
                  if (theme.festive)
                    Positioned.fill(
                      child: FestiveLayer(
                        effects: theme.effects
                            .where(
                              (e) =>
                                  e == FestiveEffect.stars ||
                                  e == FestiveEffect.sparkles,
                            )
                            .toList(),
                        accent: theme.accent,
                        density: 0.5,
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (slides.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < slides.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 260),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: i == active ? 18 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: i == active
                            ? theme.accent
                            : theme.onHeader.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _HeroSlide extends StatelessWidget {
  final StoreItem item;
  final StoreTheme theme;
  final VoidCallback onTap;
  const _HeroSlide({
    required this.item,
    required this.theme,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final lines = (item.title ?? '').split('\n');
    final card = theme.surface;
    final light = card.computeLuminance() > 0.5;
    final ink = light ? const Color(0xFF111827) : Colors.white;
    final hasImage = item.image != null && item.image!.isNotEmpty;

    return GestureDetector(
      onTap: onTap,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (hasImage)
            StoreImage(item.image, alignment: Alignment.centerRight)
          else ...[
            Positioned(
              right: -36,
              top: -30,
              child: Container(
                width: 210,
                height: 210,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      theme.accent.withValues(alpha: 0.38),
                      theme.accent.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              right: 22,
              top: 30,
              child: Container(
                width: 104,
                height: 104,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: theme.accent.withValues(alpha: 0.14),
                  border: Border.all(
                    color: theme.accent.withValues(alpha: 0.6),
                    width: 1.5,
                  ),
                ),
                child: Icon(
                  storeIcon(item.icon),
                  size: 52,
                  color: light ? const Color(0xFF111827) : theme.accent,
                ),
              ),
            ),
          ],
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  card.withValues(alpha: hasImage ? 0.88 : 1),
                  card.withValues(alpha: hasImage ? 0.5 : 0.6),
                  card.withValues(alpha: 0),
                ],
                stops: const [0, 0.42, 0.68],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Text is clipped, never the CTA, on small phones or with
                // large text.
                Expanded(
                  child: SingleChildScrollView(
                    physics: const NeverScrollableScrollPhysics(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if ((item.eyebrow ?? '').isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: light ? ink : theme.accent,
                              ),
                            ),
                            child: Text(
                              item.eyebrow!.toUpperCase(),
                              style: TextStyle(
                                fontSize: 9.5,
                                letterSpacing: 0.6,
                                fontWeight: FontWeight.w700,
                                color: light ? ink : theme.accent,
                              ),
                            ),
                          ),
                        const SizedBox(height: 9),
                        for (var i = 0; i < lines.length && i < 2; i++)
                          Text(
                            lines[i],
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 21,
                              height: 1.15,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                              color: i == 0 || light ? ink : theme.accent,
                            ),
                          ),
                        if ((item.subtitle ?? '').isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: SizedBox(
                              width: 190,
                              child: Text(
                                item.subtitle!,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  height: 1.3,
                                  color: ink.withValues(alpha: 0.85),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if ((item.cta ?? '').isNotEmpty)
                  Container(
                    padding: const EdgeInsets.fromLTRB(14, 7, 8, 7),
                    decoration: BoxDecoration(
                      color: light ? const Color(0xFF111827) : theme.accent,
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          item.cta!,
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: light ? theme.accent : theme.onAccent,
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: light ? theme.accent : theme.onAccent,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Scrolling pill chips ("Verified experts at your door  ›").
class StorePromoChips extends ConsumerWidget {
  final StoreSection section;
  final bool onHeader;
  const StorePromoChips({
    super.key,
    required this.section,
    this.onHeader = true,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = StoreThemeScope.of(context);
    if (section.items.isEmpty) return const SizedBox.shrink();
    final fg = onHeader ? theme.onHeader : StoreInk.title;
    final bg = onHeader
        ? Color.alphaBlend(
            theme.onHeader.withValues(alpha: 0.08),
            theme.headerBottom,
          )
        : const Color(0xFFF6F6F6);
    final border = onHeader
        ? theme.accent.withValues(alpha: theme.darkHeader ? 0.55 : 0.0)
        : StoreInk.line;
    return SizedBox(
      height: 46,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
        itemCount: section.items.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (_, i) {
          final item = section.items[i];
          return Material(
            color: bg,
            shape: StadiumBorder(side: BorderSide(color: border)),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: item.action.type == StoreActionType.none
                  ? null
                  : () => runStoreAction(context, ref, item.action),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 0, 10, 0),
                child: Row(
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: onHeader && theme.darkHeader
                            ? theme.accent
                            : (onHeader
                                  ? theme.onHeader
                                  : storeTint(item.title ?? '')),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        storeIcon(item.icon),
                        size: 14,
                        color: onHeader && theme.darkHeader
                            ? theme.onAccent
                            : (onHeader ? theme.headerTop : Colors.white),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      item.title ?? '',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: fg,
                      ),
                    ),
                    if (item.action.type != StoreActionType.none) ...[
                      const SizedBox(width: 4),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: fg.withValues(alpha: 0.8),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Bento of offer tiles on the header colour: a tall tile on the left and a
/// 2×2 grid on the right. "{price}" in a badge becomes the cheapest live
/// price in that tile's category ("Starting at ₹299").
class StoreOfferTiles extends ConsumerWidget {
  final StoreSection section;
  const StoreOfferTiles({super.key, required this.section});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = section.items;
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: LayoutBuilder(
        builder: (context, c) {
          const gap = 10.0;
          final tall = (c.maxWidth - gap * 2) * 0.34;
          final small = (c.maxWidth - tall - gap * 2) / 2;
          // Room for title + price on top and the photo below them.
          final smallH = math.max(small * 1.22, 132.0);
          final rest = items.skip(1).take(4).toList();
          return SizedBox(
            height: smallH * 2 + gap,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: tall,
                  child: _OfferTile(item: items.first, tall: true),
                ),
                const SizedBox(width: gap),
                Expanded(
                  child: Column(
                    children: [
                      for (var row = 0; row < 2; row++) ...[
                        if (row == 1) const SizedBox(height: gap),
                        Expanded(
                          child: Row(
                            children: [
                              for (var col = 0; col < 2; col++) ...[
                                if (col == 1) const SizedBox(width: gap),
                                Expanded(
                                  child: row * 2 + col < rest.length
                                      ? _OfferTile(item: rest[row * 2 + col])
                                      : const SizedBox.shrink(),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _OfferTile extends ConsumerWidget {
  final StoreItem item;
  final bool tall;
  const _OfferTile({required this.item, this.tall = false});

  String? _badge(WidgetRef ref) {
    final badge = item.badge;
    if (badge == null || !badge.contains('{price}')) return badge;
    if (item.action.type != StoreActionType.category) return null;
    final category = ref.watch(
      categoryByKeywordsProvider(item.action.keywords.join(',')),
    );
    if (category == null) return null;
    final services = ref
        .watch(homeServicePreviewProvider(category.id))
        .valueOrNull;
    final cheapest = services == null ? null : cheapestPrice(services);
    if (cheapest == null) return null;
    return badge.replaceAll('{price}', cheapest.display);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = StoreThemeScope.of(context);
    final badge = _badge(ref);
    // Flat card a shade off the header colour: blends in, no shadow.
    final base = theme.header.last;
    final card = Color.alphaBlend(theme.onHeader.withValues(alpha: 0.07), base);
    final light = card.computeLuminance() > 0.5;
    final ink = light ? const Color(0xFF111827) : theme.onHeader;
    final muted = ink.withValues(alpha: 0.65);
    final title = (item.title ?? '').replaceAll('\n', tall ? '\n' : ' ');
    final isPrice = _isPrice(item.eyebrow, item.badge);
    final price = isPrice ? badge : null;
    final tag = isPrice ? null : item.eyebrow;

    Widget fadedImage({
      required double fadeTo,
      BoxFit fit = BoxFit.cover,
      Alignment alignment = Alignment.centerRight,
    }) => ShaderMask(
      shaderCallback: (r) => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: const [Colors.transparent, Colors.black],
        stops: [0, fadeTo],
      ).createShader(r),
      blendMode: BlendMode.dstIn,
      child: StoreImage(item.image, fit: fit, alignment: alignment),
    );

    return Material(
      color: card,
      elevation: 0,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => runStoreAction(context, ref, item.action),
        child: LayoutBuilder(
          builder: (context, box) {
            // Text block on top, then a clear gap, then the photo (a column,
            // so a two-line title pushes the photo down instead of under it).
            final text = Padding(
              padding: EdgeInsets.fromLTRB(10, tall ? 12 : 9, 8, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: tall ? 3 : 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: tall && theme.festive ? 'serif' : null,
                      fontSize: tall ? 17 : 12.5,
                      height: 1.15,
                      fontWeight: FontWeight.w800,
                      color: ink,
                    ),
                  ),
                  if (tall && item.subtitle != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      item.subtitle!,
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.25,
                        fontWeight: FontWeight.w600,
                        color: muted,
                      ),
                    ),
                  ],
                  SizedBox(height: tall ? 8 : 5),
                  if (price != null)
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: 'From ',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: muted,
                            ),
                          ),
                          TextSpan(
                            text: price,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w900,
                              color: light
                                  ? const Color(0xFF15803D)
                                  : theme.accent,
                            ),
                          ),
                        ],
                      ),
                      maxLines: 1,
                    )
                  else if (tag != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: theme.tag,
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        tag,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: theme.onTag,
                        ),
                      ),
                    ),
                ],
              ),
            );
            if (!tall) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  text,
                  const SizedBox(height: 6),
                  Expanded(child: fadedImage(fadeTo: 0.3)),
                ],
              );
            }
            return Stack(
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: math.min(150, box.maxHeight * 0.55),
                  child: fadedImage(
                    fadeTo: 0.3,
                    fit: BoxFit.contain,
                    alignment: Alignment.bottomCenter,
                  ),
                ),
                text,
              ],
            );
          },
        ),
      ),
    );
  }
}

/// A "Starting at {price}" tile (old wording included) shows its price as
/// "From ₹499" under the title.
bool _isPrice(String? eyebrow, String? badge) {
  final e = eyebrow?.trim().toLowerCase() ?? '';
  return (badge?.contains('₹') ?? false) ||
      (badge?.contains('{price}') ?? false) ||
      e == 'starting at' ||
      e == 'from' ||
      e == 'starts at';
}

/// One wide call-to-action card ("Let's play Secret Santa" style).
class StoreSpotlight extends ConsumerWidget {
  final StoreSection section;
  const StoreSpotlight({super.key, required this.section});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = StoreThemeScope.of(context);
    final item = section.items.firstOrNull;
    if (item == null) return const SizedBox.shrink();
    // Festival tag colour when it is dark enough for white text, else the
    // tile surface (New Year's gold tag would wash the text out).
    final base =
        item.color ??
        (theme.festive && theme.tag.computeLuminance() < 0.4
            ? theme.tag
            : theme.surface);
    final dark = Color.alphaBlend(Colors.black.withValues(alpha: 0.35), base);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Material(
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => runStoreAction(context, ref, item.action),
          child: Ink(
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [dark, base]),
              border: Border.all(color: theme.accent.withValues(alpha: 0.35)),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: FestiveLayer(
                    // Only the light particle effects fit inside a card.
                    effects: theme.effects
                        .where(
                          (e) =>
                              !e.isBand &&
                              e != FestiveEffect.lanterns &&
                              e != FestiveEffect.crescent &&
                              e != FestiveEffect.kites,
                        )
                        .toList(),
                    accent: theme.accent,
                    density: 0.35,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 74,
                        child: Text(
                          item.eyebrow ?? '',
                          style: TextStyle(
                            fontFamily: 'serif',
                            fontStyle: FontStyle.italic,
                            fontSize: 15,
                            height: 1.05,
                            fontWeight: FontWeight.w700,
                            color: theme.accent,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.title ?? '',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                                height: 1.2,
                              ),
                            ),
                            if (item.subtitle != null)
                              Text(
                                item.subtitle!,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.white.withValues(alpha: 0.85),
                                  height: 1.3,
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (item.cta != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: theme.headerBottom,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: theme.accent, width: 1.4),
                          ),
                          child: Text(
                            item.cta!,
                            style: TextStyle(
                              fontFamily: 'serif',
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: theme.accent,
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
      ),
    );
  }
}

/// Services shown in a rail: the section's category when it names one
/// (props.keywords), otherwise a mix of the first services of each category.
List<Service> railServices(WidgetRef ref, StoreSection section) {
  final limit = section.intProp('limit', 10);
  final keywords = section.keywords;
  final categories =
      ref.watch(serviceCategoriesProvider).valueOrNull ?? const [];
  if (keywords.isNotEmpty) {
    final c = matchCategory(categories, keywords);
    if (c == null) return const [];
    return (ref.watch(homeServicePreviewProvider(c.id)).valueOrNull ??
            const <Service>[])
        .take(limit)
        .toList();
  }
  final pools = [
    for (final c in categories)
      ref.watch(homeServicePreviewProvider(c.id)).valueOrNull ??
          const <Service>[],
  ];
  final out = <Service>[];
  for (var round = 0; round < 3 && out.length < limit; round++) {
    for (final pool in pools) {
      if (round < pool.length) out.add(pool[round]);
      if (out.length >= limit) break;
    }
  }
  return out;
}
