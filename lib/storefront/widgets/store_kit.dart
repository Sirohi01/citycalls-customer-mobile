import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app_navigator.dart';
import '../../models/catalog_models.dart';
import '../../providers/catalog_providers.dart';
import '../../screens/service_browse_screen.dart';
import '../../screens/service_detail_screen.dart';
import '../../screens/support_screen.dart';
import '../pricing.dart';
import '../store_icons.dart';
import '../store_layout.dart';
import '../store_providers.dart';
import '../store_theme.dart';

/// The (animated) theme of the tab on screen, for every section below it.
class StoreThemeScope extends InheritedWidget {
  final StoreTheme theme;
  const StoreThemeScope({super.key, required this.theme, required super.child});

  static StoreTheme of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<StoreThemeScope>()?.theme ??
      StoreThemes.classic;

  @override
  bool updateShouldNotify(StoreThemeScope old) => old.theme != theme;
}

/// Page ink colours shared by the white-page sections.
abstract final class StoreInk {
  static const title = Color(0xFF1F1F1F);
  static const body = Color(0xFF3A3A3A);
  static const muted = Color(0xFF6B7280);
  static const line = Color(0xFFE8E8E8);
  static const green = Color(0xFF0C831F); // "Book" button (Blinkit ADD green)
  static const blue = Color(0xFF2563EB); // "₹181 OFF"
  static const priceHighlight = Color(0xFFFFE45C);
}

/// Runs a tile's action. Category actions resolve their keywords against the
/// live catalog; a keyword with no matching category opens search instead.
void runStoreAction(BuildContext context, WidgetRef ref, StoreAction action) {
  final nav = Navigator.of(context);
  switch (action.type) {
    case StoreActionType.none:
      return;
    case StoreActionType.tab:
      final id = action.value;
      if (id != null) ref.read(selectedStoreTabProvider.notifier).state = id;
      pendingShellTab.value = ShellTab.home;
    case StoreActionType.category:
      final category =
          ref.read(categoryByKeywordsProvider(action.keywords.join(',')));
      nav.push(MaterialPageRoute(
        builder: (_) => category != null
            ? ServiceBrowseScreen(initialCategoryId: category.id)
            : ServiceBrowseScreen(
                initialQuery: action.keywords.firstOrNull,
                autofocusSearch: false),
      ));
    case StoreActionType.service:
      final id = action.value;
      if (id == null) return;
      nav.push(MaterialPageRoute(
          builder: (_) => ServiceDetailScreen(serviceId: id)));
    case StoreActionType.browse:
      nav.push(MaterialPageRoute(builder: (_) => const ServiceBrowseScreen()));
    case StoreActionType.search:
      nav.push(MaterialPageRoute(
        builder: (_) => ServiceBrowseScreen(
          initialQuery: action.value,
          autofocusSearch: action.value == null,
        ),
      ));
    case StoreActionType.bookings:
      pendingShellTab.value = ShellTab.bookings;
    case StoreActionType.support:
      nav.push(MaterialPageRoute(builder: (_) => const SupportScreen()));
    case StoreActionType.url:
      final uri = Uri.tryParse(action.value ?? '');
      if (uri != null && (uri.scheme == 'https' || uri.scheme == 'http')) {
        launchUrl(uri, mode: LaunchMode.externalApplication);
      }
  }
}

/// Asset ('assets/…') or network image with a soft fade-in and a fallback.
class StoreImage extends StatelessWidget {
  final String? src;
  final BoxFit fit;
  final Alignment alignment;
  final Widget? fallback;
  final int? cacheWidth;

  const StoreImage(
    this.src, {
    super.key,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.fallback,
    this.cacheWidth,
  });

  @override
  Widget build(BuildContext context) {
    final s = src;
    final empty = fallback ?? const SizedBox.shrink();
    if (s == null || s.isEmpty) return empty;
    if (!s.startsWith('http')) {
      return Image.asset(s,
          fit: fit,
          alignment: alignment,
          cacheWidth: cacheWidth,
          errorBuilder: (_, __, ___) => empty);
    }
    return Image.network(
      s,
      fit: fit,
      alignment: alignment,
      cacheWidth: cacheWidth,
      frameBuilder: (_, child, frame, sync) => AnimatedOpacity(
        opacity: sync || frame != null ? 1 : 0,
        duration: const Duration(milliseconds: 260),
        child: child,
      ),
      errorBuilder: (_, __, ___) => empty,
    );
  }
}

/// First photo of a service, sized for cards (null while loading / none).
String? serviceThumb(WidgetRef ref, String serviceId, {int size = 512}) {
  final files = ref.watch(serviceMediaProvider(serviceId)).valueOrNull;
  final image = files?.where((f) => !f.isVideo).firstOrNull;
  if (image == null) return null;
  return ref
      .read(catalogRepositoryProvider)
      .resolveMediaThumbnailUrl(image, size: size);
}

/// Placeholder art for a service without photos: a soft tint and its icon.
class ServiceArt extends StatelessWidget {
  final String seed;
  final double iconSize;
  const ServiceArt({super.key, required this.seed, this.iconSize = 34});

  @override
  Widget build(BuildContext context) {
    final tint = storeTint(seed);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(tint.withValues(alpha: 0.10), Colors.white),
            Color.alphaBlend(tint.withValues(alpha: 0.24), Colors.white),
          ],
        ),
      ),
      child: Center(
        child: Icon(storeIcon(seed), size: iconSize, color: tint),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Prices
// ---------------------------------------------------------------------------

/// Card price block, Blinkit style: the price (on a yellow highlight when it
/// is discounted), the struck list price, then "₹X OFF" underneath.
class PriceTag extends StatelessWidget {
  final PriceInfo price;
  final double size;
  final bool showCaption;

  const PriceTag(
    this.price, {
    super.key,
    this.size = 15,
    this.showCaption = false,
  });

  @override
  Widget build(BuildContext context) {
    final amount = Text(
      price.display,
      maxLines: 1,
      style: TextStyle(
        fontSize: price.known ? size : size - 2.5,
        fontWeight: FontWeight.w800,
        color: StoreInk.title,
        height: 1.1,
        letterSpacing: -0.2,
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (price.lead.isNotEmpty)
          Text(price.lead,
              style: const TextStyle(
                  fontSize: 10, color: StoreInk.muted, height: 1.2)),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (price.hasDiscount)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: StoreInk.priceHighlight,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: amount,
              )
            else
              Flexible(child: amount),
            if (price.hasDiscount) ...[
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  price.compareAtDisplay,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: StoreInk.muted,
                    decoration: TextDecoration.lineThrough,
                    decorationColor: StoreInk.muted,
                  ),
                ),
              ),
            ],
          ],
        ),
        if (price.hasDiscount)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              price.savingsDisplay,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: StoreInk.blue,
              ),
            ),
          )
        else if (showCaption)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              price.caption,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10.5, color: StoreInk.muted),
            ),
          ),
      ],
    );
  }
}

/// "42% OFF" ribbon for a card corner.
class DiscountRibbon extends StatelessWidget {
  final int percent;
  const DiscountRibbon(this.percent, {super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(6, 3, 6, 4),
        decoration: const BoxDecoration(
          color: Color(0xFF2563EB),
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(10),
            bottomRight: Radius.circular(8),
          ),
        ),
        child: Text(
          '$percent%\nOFF',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 9,
            height: 1.05,
            fontWeight: FontWeight.w900,
            color: Colors.white,
          ),
        ),
      );
}

// ---------------------------------------------------------------------------
// Service card
// ---------------------------------------------------------------------------

String serviceDurationLabel(int minutes) {
  if (minutes <= 0) return '';
  if (minutes < 60) return '$minutes min';
  final h = minutes ~/ 60, m = minutes % 60;
  return m == 0 ? (h == 1 ? '1 hr' : '$h hrs') : '$h hr $m min';
}

/// Product-style service card (image, BOOK button, price, name, chips),
/// used in rails and grids.
class StoreServiceCard extends ConsumerWidget {
  final Service service;
  final String? badge;
  final bool showSeeMore;

  const StoreServiceCard({
    super.key,
    required this.service,
    this.badge,
    this.showSeeMore = true,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final price = PriceInfo.of(service.pricing);
    final thumb = serviceThumb(ref, service.id);
    final duration = serviceDurationLabel(service.expectedDurationMinutes);
    void open() => Navigator.of(context).push(MaterialPageRoute(
        builder: (_) =>
            ServiceDetailScreen(serviceId: service.id, initial: service)));

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(0xFFF5F5F5),
                        border: Border.all(color: StoreInk.line),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: StoreImage(
                        thumb,
                        cacheWidth: 512,
                        fallback: ServiceArt(seed: service.name),
                      ),
                    ),
                  ),
                ),
                if (price.hasDiscount)
                  Positioned(
                      left: 0, top: 0, child: DiscountRibbon(price.percentOff))
                else if (badge != null)
                  Positioned(
                    left: 0,
                    top: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 3),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(12),
                          bottomRight: Radius.circular(8),
                        ),
                      ),
                      child: Text(
                        badge!,
                        style: const TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFD7263D),
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  right: 6,
                  bottom: -14,
                  child: _BookButton(onTap: open, sub: price.unit.isNotEmpty ? 'hourly' : null),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          PriceTag(price),
          const SizedBox(height: 4),
          Text(
            service.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: StoreInk.title,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 5),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              if (duration.isNotEmpty)
                _MiniChip(icon: Icons.schedule_rounded, label: duration),
              if (service.warrantyPeriodDays > 0)
                _MiniChip(
                    icon: Icons.shield_outlined,
                    label: '${service.warrantyPeriodDays}d warranty'),
            ],
          ),
          if (showSeeMore) ...[
            const SizedBox(height: 6),
            _SeeMoreLink(categoryId: service.categoryId),
          ],
        ],
      ),
    );
  }
}

class _BookButton extends StatelessWidget {
  final VoidCallback onTap;
  final String? sub;
  const _BookButton({required this.onTap, this.sub});

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        elevation: 0,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            width: 66,
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: StoreInk.green, width: 1.2),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'BOOK',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: StoreInk.green,
                    height: 1.1,
                  ),
                ),
                if (sub != null)
                  Text(sub!,
                      style: const TextStyle(
                          fontSize: 9, color: StoreInk.green, height: 1.2)),
              ],
            ),
          ),
        ),
      );
}

class _MiniChip extends StatelessWidget {
  final IconData icon;
  final String label;
  const _MiniChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
        decoration: BoxDecoration(
          color: const Color(0xFFF3F4F6),
          borderRadius: BorderRadius.circular(5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 10.5, color: StoreInk.muted),
            const SizedBox(width: 3),
            Text(label,
                style: const TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                    color: StoreInk.body)),
          ],
        ),
      );
}

class _SeeMoreLink extends StatelessWidget {
  final String categoryId;
  const _SeeMoreLink({required this.categoryId});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) =>
                ServiceBrowseScreen(initialCategoryId: categoryId))),
        child: Container(
          padding: const EdgeInsets.fromLTRB(7, 3, 4, 3),
          decoration: BoxDecoration(
            color: const Color(0xFFF0FAF2),
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: const Color(0xFFBFE5C6)),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('See more like this',
                  style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                      color: StoreInk.green)),
              Icon(Icons.arrow_right_rounded, size: 14, color: StoreInk.green),
            ],
          ),
        ),
      );
}

/// Section heading on the white page: title, optional subtitle and action.
class StoreSectionTitle extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Color? color;

  const StoreSectionTitle(
    this.title, {
    super.key,
    this.subtitle,
    this.actionLabel,
    this.onAction,
    this.color,
  });

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 12, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: color ?? StoreInk.title,
                      letterSpacing: -0.3,
                    ),
                  ),
                  if (subtitle != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(subtitle!,
                          style: const TextStyle(
                              fontSize: 12, color: StoreInk.muted)),
                    ),
                ],
              ),
            ),
            if (actionLabel != null)
              TextButton(
                onPressed: onAction,
                style: TextButton.styleFrom(
                  foregroundColor: StoreInk.green,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  minimumSize: const Size(0, 32),
                  textStyle: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w700),
                ),
                child: Text(actionLabel!),
              ),
          ],
        ),
      );
}
