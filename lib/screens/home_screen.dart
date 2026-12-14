import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/customer_providers.dart';
import '../providers/service_request_providers.dart';
import '../providers/catalog_providers.dart';
import '../models/catalog_models.dart';
import 'service_browse_screen.dart';
import 'service_detail_screen.dart';
import '../widgets/custom_top_bar.dart';
import '../widgets/app_drawer.dart';
import '../widgets/state_views.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(serviceCategoriesProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      drawer: const AppDrawer(),
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Column(
          children: [
            Container(
              // The dark header and the dark banner strip below it are two
              // separate boxes; a 1px dark shadow covers the sub-pixel seam
              // that otherwise shows as a light line under the search bar.
              decoration: const BoxDecoration(
                color: _kHeroDark,
                boxShadow: [
                  BoxShadow(color: _kHeroDark, offset: Offset(0, 1)),
                ],
              ),
              child: const SafeArea(
                bottom: false,
                child: CustomTopBar(),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                color: const Color(0xFF16A34A),
                onRefresh: () async {
                  ref.invalidate(myProfileProvider);
                  ref.invalidate(myServiceRequestsProvider);
                  ref.invalidate(serviceCategoriesProvider);
                  ref.invalidate(catalogProductTypesProvider);
                  ref.invalidate(masterMediaProvider);
                  ref.invalidate(homeServicePreviewProvider);
                  ref.invalidate(browseServicesProvider);
                  ref.invalidate(appBannersProvider(_homeBannerPath));
                  try {
                    await ref.read(serviceCategoriesProvider.future);
                  } catch (_) {
                    if (context.mounted && categories.hasValue) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Could not refresh categories.'),
                        ),
                      );
                    }
                  }
                },
                child: ListView(
                  padding: const EdgeInsets.only(top: 0, bottom: 24),
                  children: [
                    // Padding(
                    //   padding: const EdgeInsets.symmetric(horizontal: 16),
                    //   child: _StatsCard(
                    //       activeCount: activeCount,
                    //       completedCount: completedCount),
                    // ),
                    // const SizedBox(height: 12),
                    // No bottom padding: the banner ends the header block,
                    // with no strip of header colour beneath it.
                    Container(
                      color: _kHeroDark,
                      child: const Column(
                        children: [
                          TopBarLocationSearch(),
                          _HomeTopBanner(),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    const _TopCategoriesSection(),
                    const SizedBox(height: 12),
                    // Divider + heading so the promo carousel reads as its
                    // own section rather than part of the category grid.
                    const Divider(
                      height: 1,
                      thickness: 1,
                      indent: 16,
                      endIndent: 16,
                      color: Color(0xFFE2E8F0),
                    ),
                    const SizedBox(height: 8),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        'Offers & Deals',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF0F172A),
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16),
                      child: _PromoBanner(),
                    ),
                    const SizedBox(height: 16),
                    ...categories.when<List<Widget>>(
                      skipError: true,
                      data: (cats) => [
                        for (int i = 0; i < cats.length; i++)
                          _CategoryServiceSection(
                            category: cats[i],
                            accent: _categoryIconColors[
                                i % _categoryIconColors.length],
                          ),
                      ],
                      loading: () => const [],
                      error: (err, __) => [
                        AppErrorView(
                          error: err,
                          compact: true,
                          onRetry: () =>
                              ref.invalidate(serviceCategoriesProvider),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Dark hero header (top bar + banner) sitting above "Our Categories".
const _kHeroDark = Color(0xFF0B0B0B);
const _kHeroLime = Color(0xFF8BD450);

typedef _HeroSlide = ({
  String tag,
  String title1,
  String title2,
  String subtitle,
  // Asset path (bundled fallback) or http(s) URL (from the API).
  String? image,
  IconData icon,
  String button,
});

// Bundled home top banners (assets/home_top_bannar/) — shown until the API
// answers, and if it fails or has no active banners.
const List<_HeroSlide> _homeHeroSlides = [
  (
    tag: 'Trusted Professionals',
    title1: 'AC Service',
    title2: '& Repair',
    subtitle: 'Expert technicians for cooling,\ngas refill and installation.',
    image: 'assets/home_top_bannar/ac-bannar.png',
    icon: Icons.ac_unit_rounded,
    button: 'Book a Service',
  ),
  (
    tag: 'Doorstep Service',
    title1: 'Washing Machine',
    title2: 'Repair',
    subtitle: 'Front-load, top-load and\nsemi-automatic — all brands.',
    image: 'assets/home_top_bannar/wosing-bannar.png',
    icon: Icons.local_laundry_service_rounded,
    button: 'Book a Service',
  ),
  (
    tag: 'Brand Experts',
    title1: 'Refrigerator',
    title2: 'Repair',
    subtitle: 'Cooling issues, gas refill\nand compressor repair.',
    image: 'assets/home_top_bannar/frez-bannar.png',
    icon: Icons.kitchen_rounded,
    button: 'Book a Service',
  ),
  (
    tag: 'Pure Water',
    title1: 'RO Purifier',
    title2: 'Service',
    subtitle: 'Filter change, repair and\nregular maintenance.',
    image: 'assets/home_top_bannar/ro-bannar.png',
    icon: Icons.water_drop_rounded,
    button: 'Book a Service',
  ),
  (
    tag: 'Same Day Visit',
    title1: 'TV Repair',
    title2: '& Installation',
    subtitle: 'LED, LCD and Smart TV\nrepair and wall mounting.',
    image: 'assets/home_top_bannar/tv-bannar.png',
    icon: Icons.tv_rounded,
    button: 'Book a Service',
  ),
  (
    tag: 'Deep Cleaning',
    title1: 'Kitchen Chimney',
    title2: 'Service',
    subtitle: 'Deep cleaning and repair\nfor a smoke-free kitchen.',
    image: 'assets/home_top_bannar/chemni-bannar.png',
    icon: Icons.cleaning_services_rounded,
    button: 'Book a Service',
  ),
];

const _homeBannerPath = '/public/customer-app/home-banners';

// Home tab's top banner: admin → Customer App → Home Banner, from the API.
class _HomeTopBanner extends ConsumerWidget {
  const _HomeTopBanner();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final banners = ref.watch(appBannersProvider(_homeBannerPath)).valueOrNull;
    if (banners == null || banners.isEmpty) return const _HeroBanner();
    return _HeroBanner(
      slides: [
        for (final b in banners)
          (
            tag: b.tagLine,
            title1: b.titleLine1,
            title2: b.titleLine2,
            subtitle: b.description,
            image: b.imageUrl,
            icon: Icons.home_repair_service_rounded,
            button: b.buttonText,
          ),
      ],
    );
  }
}

class _HeroBanner extends StatefulWidget {
  final List<_HeroSlide> slides;
  final Color accent;
  final Color cardColor;
  final String? categoryId;
  // Light card (e.g. the Salon tab): dark titles, an accent-filled button
  // and a thin accent border, for banner photos that are light on the left.
  final bool lightCard;

  const _HeroBanner({
    this.slides = _homeHeroSlides,
    this.accent = _kHeroLime,
    this.cardColor = const Color(0xFF151515),
    this.categoryId,
    this.lightCard = false,
  });

  @override
  State<_HeroBanner> createState() => _HeroBannerState();
}

class _HeroBannerState extends State<_HeroBanner> {
  late final PageController _pageController;
  Timer? _timer;
  int _currentPage = 0;

  List<_HeroSlide> get _slides => widget.slides;

  @override
  void initState() {
    super.initState();
    _currentPage = _slides.length * 1000; // Start high to allow swiping left
    _pageController = PageController(initialPage: _currentPage);
    _startTimer();
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 5), (timer) {
      if (_pageController.hasClients) {
        _pageController.animateToPage(
          _currentPage + 1,
          duration: const Duration(milliseconds: 700),
          curve: Curves.fastOutSlowIn,
        );
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      // Edge to edge across the screen — no side margin or rounded corners.
      height: 190,
      decoration: BoxDecoration(
        color: widget.cardColor,
        boxShadow: widget.lightCard
            ? [
                BoxShadow(
                  color: widget.accent.withValues(alpha: 0.12),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ]
            : null,
      ),
      child: Stack(
        children: [
          ClipRect(
            child: PageView.builder(
              controller: _pageController,
              onPageChanged: (index) => setState(() => _currentPage = index),
              itemBuilder: (context, index) =>
                  _buildSlide(context, _slides[index % _slides.length]),
            ),
          ),
          // Navigation Dots
          Positioned(
            bottom: 14,
            right: 16,
            child: Row(
              children: List.generate(_slides.length, (index) {
                final isActive = _currentPage % _slides.length == index;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  width: isActive ? 18 : 10,
                  height: 6,
                  margin: const EdgeInsets.only(left: 5),
                  decoration: BoxDecoration(
                    color: isActive
                        ? widget.accent
                        : widget.lightCard
                            ? widget.accent.withValues(alpha: 0.25)
                            : Colors.white.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(10),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSlide(BuildContext context, _HeroSlide slide) {
    final accent = widget.accent;
    final card = widget.cardColor;
    final light = widget.lightCard;
    // Light cards: near-black titles tinted with the tab's accent (plum on
    // Salon, dark brown on HelpNow).
    final titleColor = light
        ? Color.alphaBlend(
            accent.withValues(alpha: 0.22), const Color(0xFF111111))
        : Colors.white;
    final subtitleColor = light
        ? Color.alphaBlend(
            accent.withValues(alpha: 0.18), const Color(0xFF4B5563))
        : Colors.white;
    final image = slide.image;
    return Stack(
      children: [
        // Full-bleed banner photo (dark on the left, so the text below stays
        // readable). Without a photo, a large glowing icon fills the right
        // side instead.
        if (image != null)
          Positioned.fill(
            child: image.startsWith('http')
                ? Image.network(
                    image,
                    fit: BoxFit.cover,
                    alignment: Alignment.centerRight,
                    // Fade the photo in over the dark card instead of popping.
                    frameBuilder: (_, child, frame, syncLoaded) =>
                        AnimatedOpacity(
                      opacity: syncLoaded || frame != null ? 1 : 0,
                      duration: const Duration(milliseconds: 300),
                      child: child,
                    ),
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  )
                : Image.asset(
                    image,
                    fit: BoxFit.cover,
                    alignment: Alignment.centerRight,
                  ),
          )
        else ...[
          Positioned(
            right: -40,
            top: -30,
            child: Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [
                  accent.withValues(alpha: 0.35),
                  accent.withValues(alpha: 0.0),
                ]),
              ),
            ),
          ),
          Positioned(
            right: 22,
            top: 34,
            child: Container(
              width: 104,
              height: 104,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accent.withValues(alpha: 0.12),
                border: Border.all(
                    color: accent.withValues(alpha: 0.5), width: 1.5),
              ),
              child: Icon(slide.icon, color: accent, size: 54),
            ),
          ),
        ],
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                // A light card's photos are already light on the left, so
                // only a soft wash goes over them — a heavy one makes the
                // whole banner look washed-out white.
                // On a light card the text side gets a soft white wash
                // (not the pink card colour) so the dark text stands out.
                colors: light && image != null
                    ? [
                        Colors.white.withValues(alpha: 0.75),
                        Colors.white.withValues(alpha: 0.45),
                        Colors.white.withValues(alpha: 0.0),
                      ]
                    // Dark cards: the photos are already dark on the left, so
                    // a lighter fade keeps the white text readable without
                    // blacking out half the photo.
                    : image != null
                        ? [
                            card.withValues(alpha: 0.8),
                            card.withValues(alpha: 0.45),
                            card.withValues(alpha: 0.0),
                          ]
                        : [
                            card,
                            card.withValues(alpha: 0.6),
                            card.withValues(alpha: 0.0),
                          ],
                stops: light && image != null
                    ? const [0.0, 0.42, 0.65]
                    : image != null
                        ? const [0.0, 0.38, 0.62]
                        : const [0.0, 0.45, 0.7],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: accent, width: 1),
                ),
                child: Text(
                  slide.tag,
                  style: TextStyle(
                    color: accent,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                slide.title1,
                style: TextStyle(
                  color: titleColor,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  height: 1.1,
                  letterSpacing: -0.3,
                ),
              ),
              Text(
                slide.title2,
                style: TextStyle(
                  color: accent,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                slide.subtitle,
                style: TextStyle(
                  color: subtitleColor,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  height: 1.3,
                ),
              ),
              const Spacer(),
              Material(
                color: light
                    ? accent
                    : (accent == _kHeroLime ? Colors.white : accent),
                shape: const StadiumBorder(),
                child: InkWell(
                  customBorder: const StadiumBorder(),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => ServiceBrowseScreen(
                          initialCategoryId: widget.categoryId))),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 10, 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          slide.button,
                          style: TextStyle(
                            color: light
                                ? (accent.computeLuminance() > 0.4
                                    ? const Color(0xFF0F172A)
                                    : Colors.white)
                                : (accent == _kHeroLime
                                    ? const Color(0xFF0F172A)
                                    : (accent.computeLuminance() > 0.4
                                        ? const Color(0xFF0E1A0E)
                                        : Colors.white)),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(Icons.chevron_right_rounded,
                            size: 18,
                            color: light
                                ? (accent.computeLuminance() > 0.4
                                    ? const Color(0xFF0F172A)
                                    : Colors.white)
                                : (accent == _kHeroLime
                                    ? const Color(0xFF0F172A)
                                    : (accent.computeLuminance() > 0.4
                                        ? const Color(0xFF0E1A0E)
                                        : Colors.white))),
                      ],
                    ),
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

// The original light promo carousel, shown below "Our Categories".
class _PromoBanner extends StatefulWidget {
  const _PromoBanner();

  @override
  State<_PromoBanner> createState() => _PromoBannerState();
}

class _PromoBannerState extends State<_PromoBanner> {
  late final PageController _pageController;
  Timer? _timer;
  int _currentPage = 0;

  final List<Map<String, dynamic>> _slides = [
    {
      'title1': 'We Are Just\n',
      'title2': 'A Call Away',
      'subtitle': 'Book trusted professionals\nat your doorstep',
      'imageUrl': 'assets/home/home_bannar.png',
      'buttonColor': const Color(0xFF16A34A),
    },
    {
      'title1': 'Flat 20% Off\n',
      'title2': 'On AC Repair',
      'subtitle': 'Beat the summer heat with\nour expert technicians',
      'imageUrl': 'assets/home/home_bannar2.png',
      'buttonColor': const Color(0xFF2563EB),
    },
    {
      'title1': 'Deep Cleaning\n',
      'title2': 'Starts at ₹999',
      'subtitle': 'Give your home the shine\nit deserves today',
      'imageUrl': 'assets/home/home_bannar3.png',
      'buttonColor': const Color(0xFFDC2626),
    },
  ];

  @override
  void initState() {
    super.initState();
    _currentPage = _slides.length * 1000; // Start high to allow swiping left
    _pageController = PageController(initialPage: _currentPage);
    _startTimer();
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 5), (timer) {
      if (_pageController.hasClients) {
        final nextPage = _currentPage + 1;
        _pageController.animateToPage(
          nextPage,
          duration: const Duration(milliseconds: 700),
          curve: Curves.fastOutSlowIn,
        );
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 165,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: const Color(0xFFF8FAFC),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: PageView.builder(
              controller: _pageController,
              onPageChanged: (index) {
                setState(() {
                  _currentPage = index;
                });
              },
              itemBuilder: (context, index) {
                final slide = _slides[index % _slides.length];
                final buttonColor = slide['buttonColor'] as Color;
                return Stack(
                  children: [
                    // Background Image
                    Positioned.fill(
                      child: Image(
                        image: (slide['imageUrl'] as String).startsWith('http')
                            ? NetworkImage(slide['imageUrl'] as String)
                            : AssetImage(slide['imageUrl'] as String)
                                as ImageProvider,
                        fit: BoxFit.cover,
                        // A banner whose URL 404s used to throw and leave a
                        // blank slide; the dark card behind it reads fine.
                        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                      ),
                    ),
                    // Content
                    Positioned.fill(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            RichText(
                              text: TextSpan(
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.black,
                                  height: 1.2,
                                  letterSpacing: -0.5,
                                ),
                                children: [
                                  TextSpan(text: slide['title1'] as String),
                                  TextSpan(
                                    text: slide['title2'] as String,
                                    style: TextStyle(color: buttonColor),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              slide['subtitle'] as String,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Colors.black87,
                                height: 1.2,
                              ),
                            ),
                            const SizedBox(height: 10),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          // Navigation Dots
          Positioned(
            bottom: 14,
            right: 20,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: List.generate(
                _slides.length,
                (index) {
                  final activeIndex = _currentPage % _slides.length;
                  final isActive = activeIndex == index;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    width: isActive ? 24 : 6,
                    height: 6,
                    margin: const EdgeInsets.only(left: 6),
                    decoration: BoxDecoration(
                      color: isActive
                          ? _slides[activeIndex]['buttonColor'] as Color
                          : Colors.white.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

IconData _iconForCategory(String label) {
  final l = label.toLowerCase();
  if (l.contains('ac') || l.contains('air')) {
    return Icons.ac_unit_rounded;
  }
  if (l.contains('electric')) {
    return Icons.bolt_rounded;
  }
  if (l.contains('plumb')) {
    return Icons.plumbing_rounded;
  }
  if (l.contains('clean')) {
    return Icons.cleaning_services_rounded;
  }
  if (l.contains('paint')) {
    return Icons.format_paint_rounded;
  }
  if (l.contains('carpent') || l.contains('wood')) {
    return Icons.carpenter_rounded;
  }
  if (l.contains('pest')) {
    return Icons.pest_control_rounded;
  }
  if (l.contains('beauty') ||
      l.contains('salon') ||
      l.contains('bliss') ||
      l.contains('spa')) {
    return Icons.spa_rounded;
  }
  if (l.contains('appliance') || l.contains('repair')) {
    return Icons.build_rounded;
  }
  if (l.contains('help')) {
    return Icons.bolt_rounded;
  }
  return Icons.miscellaneous_services_rounded;
}

const _categoryIconColors = [
  Color(0xFF9333EA),
  Color(0xFF0284C7),
  Color(0xFF16A34A),
  Color(0xFFEA580C),
];

// Service.expectedDurationMinutes rendered for a customer (service detail
// and favourites; the home grid cards no longer show it).
String formatServiceDuration(int minutes) {
  if (minutes < 60) return '$minutes min';
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  if (rest == 0) return hours == 1 ? '1 hr' : '$hours hrs';
  return '$hours hr $rest min';
}

const _maxCategoryPills = 5;
const _categoryStripGap = 5.0;
const _categoryThumbnailSize = 256;

double _categoryPillWidth(BuildContext context) =>
    (MediaQuery.of(context).size.width - 32 - 4 * _categoryStripGap) / 5;

class _TopCategoriesSection extends ConsumerWidget {
  const _TopCategoriesSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(serviceCategoriesProvider);

    return categories.when(
      skipError: true,
      data: (cats) {
        final displayCats = cats
            .where((c) =>
                !c.label.toLowerCase().contains('bliss') &&
                !c.label.toLowerCase().contains('salon'))
            .toList();
        if (displayCats.isEmpty) return const SizedBox.shrink();

        final itemsToShow = displayCats.length > _maxCategoryPills
            ? _maxCategoryPills
            : displayCats.length;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'Our Categories',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF0F172A),
                  letterSpacing: -0.3,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (int i = 0; i < itemsToShow; i++) ...[
                    _buildCategoryItem(context, ref, displayCats[i], i),
                    if (i != itemsToShow - 1)
                      const SizedBox(width: _categoryStripGap),
                  ],
                ],
              ),
            ),
          ],
        );
      },
      loading: () => const SizedBox(
        height: 120,
        child: Center(
          child: CircularProgressIndicator(
              strokeWidth: 2.5, color: Color(0xFF16A34A)),
        ),
      ),
      error: (err, __) => AppErrorView(
        error: err,
        compact: true,
        onRetry: () => ref.invalidate(serviceCategoriesProvider),
      ),
    );
  }

  Widget _buildCategoryItem(BuildContext context, WidgetRef ref,
      ServiceCategory category, int index) {
    final width = _categoryPillWidth(context);
    final iconColor = _categoryIconColors[index % _categoryIconColors.length];
    final placeholder =
        Icon(_iconForCategory(category.label), color: iconColor, size: 32);
    final photo = ref
        .watch(masterMediaProvider(category.id))
        .valueOrNull
        ?.where((file) => file.category == 'CATALOG_IMAGE')
        .firstOrNull;
    final catalog = ref.read(catalogRepositoryProvider);

    return GestureDetector(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ServiceBrowseScreen(initialCategoryId: category.id),
        ),
      ),
      child: SizedBox(
        width: width,
        child: Column(
          children: [
            Container(
              height: 66,
              width: width,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.zero,
                border: Border.all(
                    color: iconColor.withValues(alpha: 0.16), width: 1),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withValues(alpha: 0.045),
                      blurRadius: 12,
                      offset: const Offset(0, 4))
                ],
              ),
              child: Center(
                child: photo == null
                    ? placeholder
                    : _buildCategoryPhoto(
                        catalog.resolveMediaThumbnailUrl(
                          photo,
                          size: _categoryThumbnailSize,
                        ),
                        placeholder,
                        originalUrl: catalog.resolveMediaUrl(photo),
                      ),
              ),
            ),
            const SizedBox(height: 5),
            Text(
              category.label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 10.8,
                  fontWeight: FontWeight.w700,
                  height: 1.08,
                  color: Color(0xFF334155)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryPhoto(String url, Widget placeholder,
      {String? originalUrl}) {
    return Image(
      image: ResizeImage(
        NetworkImage(url),
        width: _categoryThumbnailSize,
        height: _categoryThumbnailSize,
        policy: ResizeImagePolicy.fit,
      ),
      width: double.infinity,
      height: double.infinity,
      fit: BoxFit.contain,
      frameBuilder: (_, child, frame, synchronous) =>
          synchronous || frame != null ? child : placeholder,
      errorBuilder: (_, __, ___) => originalUrl == null || originalUrl == url
          ? placeholder
          : _buildCategoryPhoto(originalUrl, placeholder),
    );
  }
}

// One block per category below the promo banner: the category name, a
// "View more" link when it has more than [homeServicePreviewCount] services,
// and the first few services as list cards.
class _CategoryServiceSection extends ConsumerWidget {
  final ServiceCategory category;
  final Color accent;
  const _CategoryServiceSection({required this.category, required this.accent});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final servicesAsync = ref.watch(homeServicePreviewProvider(category.id));
    final items = servicesAsync.valueOrNull ?? const <Service>[];
    final hasMore = items.length > homeServicePreviewCount;

    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    category.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
                if (hasMore)
                  InkWell(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            ServiceBrowseScreen(initialCategoryId: category.id),
                      ),
                    ),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                      child: Text(
                        'View more',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF16A34A),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          // Thin rule just under the name / "View more" row, same style as
          // the one above "Offers & Deals".
          const SizedBox(height: 4),
          const Divider(
            height: 1,
            thickness: 1,
            indent: 16,
            endIndent: 16,
            color: Color(0xFFE2E8F0),
          ),
          const SizedBox(height: 10),
          servicesAsync.when(
            data: (items) {
              if (items.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  child: Text(
                    'Services coming soon',
                    style: TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
                  ),
                );
              }
              final count = hasMore ? homeServicePreviewCount : items.length;
              // Two cards per row.
              final cardWidth =
                  (MediaQuery.of(context).size.width - 32 - 12) / 2;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (int i = 0; i < count; i++)
                      SizedBox(
                        width: cardWidth,
                        child:
                            _ServiceGridCard(service: items[i], accent: accent),
                      ),
                  ],
                ),
              );
            },
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Color(0xFF16A34A)),
                ),
              ),
            ),
            error: (_, __) => const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Text(
                "Couldn't load services",
                style: TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ServiceGridCard extends ConsumerWidget {
  final Service service;
  final Color accent;
  const _ServiceGridCard({super.key, required this.service, required this.accent});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final media = ref.watch(serviceMediaProvider(service.id));
    final catalogRepo = ref.read(catalogRepositoryProvider);
    final thumbnailUrl = media.maybeWhen(
      data: (files) {
        final images = files.where((f) => !f.isVideo);
        return images.isEmpty
            ? null
            : catalogRepo.resolveMediaThumbnailUrl(images.first, size: 512);
      },
      orElse: () => null,
    );
    // No photo: a wash of the category's accent with its service icon, so the
    // card keeps the same shape and the text still sits on a dark fade.
    final placeholder = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(accent.withValues(alpha: 0.35), Colors.white),
            accent,
          ],
        ),
      ),
      child: Align(
        alignment: const Alignment(0, -0.35),
        child: Icon(Icons.home_repair_service_rounded,
            color: Colors.white.withValues(alpha: 0.85), size: 32),
      ),
    );

    return AspectRatio(
      // 4:3 to match the recommended service-photo shape, so a 4:3 upload
      // fills the card without being cropped.
      aspectRatio: 4 / 3,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0F172A).withValues(alpha: 0.10),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Material(
            color: const Color(0xFFE2E8F0),
            child: InkWell(
              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => ServiceDetailScreen(serviceId: service.id))),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Full-bleed photo.
                  thumbnailUrl != null
                      ? Image.network(
                          thumbnailUrl,
                          fit: BoxFit.cover,
                          cacheWidth: 512,
                          frameBuilder: (_, child, frame, synchronous) =>
                              synchronous || frame != null ? child : placeholder,
                          errorBuilder: (_, __, ___) => placeholder,
                        )
                      : placeholder,
                  // Dark fade at the bottom so the white text always reads,
                  // whatever the photo looks like.
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0x00000000),
                          Color(0x26000000),
                          Color(0xD9000000),
                        ],
                        stops: [0.25, 0.45, 1.0],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 9,
                    right: 9,
                    bottom: 8,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          service.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                            height: 1.2,
                            shadows: [
                              Shadow(color: Color(0x66000000), blurRadius: 4),
                            ],
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Starting at',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      height: 1.1,
                                      fontWeight: FontWeight.w500,
                                      color:
                                          Colors.white.withValues(alpha: 0.8),
                                    ),
                                  ),
                                  Text(
                                    service.pricing.mode == 'ESTIMATE'
                                        ? 'After inspection'
                                        : '₹${(service.pricing.mode == 'HOURLY' ? service.pricing.hourlyRate : service.pricing.basePrice).toStringAsFixed(0)}${service.pricing.mode == 'HOURLY' ? '/hr/helper' : ''}',
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      height: 1.2,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: accent,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(Icons.arrow_forward_rounded,
                                  color: accent.computeLuminance() > 0.4
                                      ? const Color(0xFF0E1A0E)
                                      : Colors.white,
                                  size: 14),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Salon / HelpNow tabs: same layout as the home screen's top (dark header,
// location + search, hero banner) tinted in the tab's own colour, followed by
// every service in that tab's category as a two-column grid.
// ---------------------------------------------------------------------------

class SalonHomeScreen extends StatelessWidget {
  const SalonHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const _CategoryLanding(
      keywords: ['salon', 'saloon', 'bliss', 'beauty'],
      title: 'Salon Services',
      bannerPath: '/public/customer-app/salon-banners',
      // Luxury Dark Olive & Gold theme matching salon.citycalls.in
      accent: Color(0xFFD4AF37),
      pageColor: Color(0xFF0E1A0E),
      headerColor: Color(0xFF0E1A0E),
      headerForeground: Colors.white,
      cardColor: Color(0xFF152415),
      textColor: Color(0xFFF2EDE8),
      lightCard: false,
      slides: [
        (
          tag: 'PREMIUM BEAUTY',
          title1: 'The Art of Hair',
          title2: '& Styling',
          subtitle: 'Expert stylists at your doorstep.\nPrecision cuts, color & bespoke care.',
          image: null,
          icon: Icons.content_cut_rounded,
          button: 'Explore Services',
        ),
        (
          tag: 'REJUVENATION',
          title1: 'Glow From Within',
          title2: 'Luxury Facials',
          subtitle: 'Therapies designed to refresh,\nrestore, and reveal your natural radiance.',
          image: null,
          icon: Icons.face_retouching_natural_rounded,
          button: 'Explore Rituals',
        ),
        (
          tag: 'BRIDAL & ARTISTRY',
          title1: 'Flawless Beauty',
          title2: '& Perfection',
          subtitle: 'Exquisite bridal & bespoke artistry\nin the comfort of your home.',
          image: null,
          icon: Icons.spa_rounded,
          button: 'Book Artist',
        ),
      ],
    );
  }
}

class HelpNowHomeScreen extends StatelessWidget {
  const HelpNowHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const _CategoryLanding(
      keywords: ['help'],
      title: 'HelpNow Services',
      bannerPath: '/public/customer-app/helpnow-banners',
      // HelpNow Amber header #FCC423 with dark text and warm amber card
      accent: Color(0xFFFCC423),
      pageColor: Color(0xFFFFF7E8),
      headerColor: Color(0xFFFCC423),
      headerForeground: Color(0xFF111827),
      cardColor: Color(0xFFFFE0A3),
      textColor: Color(0xFF0F172A),
      lightCard: true,
      slides: [
        (
          tag: 'PREMIUM MAID SERVICES',
          title1: 'Your Home,',
          title2: 'Our Priority.',
          subtitle: 'Expert, background-checked maids.\nDedicated home care for daily comfort.',
          image: null,
          icon: Icons.cleaning_services_rounded,
          button: 'Book Service Now',
        ),
        (
          tag: 'SAME-DAY HOURLY BOOKING',
          title1: 'Book in Minutes,',
          title2: 'Relax for Hours.',
          subtitle: 'Flexible hourly booking — choose your slot,\nand we handle the rest with perfection.',
          image: null,
          icon: Icons.schedule_rounded,
          button: 'Book Service Now',
        ),
        (
          tag: '100% SATISFACTION',
          title1: 'Expert Maids,',
          title2: 'Spotless Homes.',
          subtitle: 'Background-verified maids arrive on time.\nTransparent pricing with zero hidden fees.',
          image: null,
          icon: Icons.verified_rounded,
          button: 'Book Service Now',
        ),
      ],
    );
  }
}

final _categoryRefreshProvider = StateProvider.autoDispose.family<int, String>(
  (ref, categoryId) => 0,
);

class _CategoryLanding extends ConsumerWidget {
  final List<String> keywords;
  final String title;
  final Color accent;
  final Color pageColor;
  final Color headerColor;
  // Top bar / location text and icons; dark when [headerColor] is light.
  final Color headerForeground;
  final Color cardColor;
  final bool lightCard;
  final Color? textColor;
  // Bundled slides — shown until the API answers, and if it fails or has no
  // active banners.
  final List<_HeroSlide> slides;
  // Public API path of this tab's admin-managed banners, if it has any.
  final String? bannerPath;

  const _CategoryLanding({
    required this.keywords,
    required this.title,
    required this.accent,
    this.pageColor = const Color(0xFFF8FAFC),
    required this.headerColor,
    this.headerForeground = Colors.white,
    required this.cardColor,
    this.lightCard = false,
    this.textColor,
    required this.slides,
    this.bannerPath,
  });

  List<_HeroSlide> _bannerSlides(WidgetRef ref) {
    final path = bannerPath;
    if (path == null) return slides;
    final banners = ref.watch(appBannersProvider(path)).valueOrNull;
    if (banners == null || banners.isEmpty) return slides;
    return [
      for (final b in banners)
        (
          tag: b.tagLine,
          title1: b.titleLine1,
          title2: b.titleLine2,
          subtitle: b.description,
          image: b.imageUrl,
          icon: slides.first.icon,
          button: b.buttonText,
        ),
    ];
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(serviceCategoriesProvider);
    final category = categories.valueOrNull
        ?.where((c) => keywords.any((k) => c.label.toLowerCase().contains(k)))
        .firstOrNull;

    return Scaffold(
      backgroundColor: pageColor,
      drawer: const AppDrawer(),
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        // Dark status-bar icons over a light header, light over a dark one.
        value: headerForeground == Colors.white
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        child: Column(
          children: [
            Container(
              decoration: BoxDecoration(
                color: headerColor,
                boxShadow: [
                  BoxShadow(color: headerColor, offset: const Offset(0, 1))
                ],
              ),
              child: SafeArea(
                  bottom: false,
                  child: CustomTopBar(foreground: headerForeground)),
            ),
            Expanded(
              child: RefreshIndicator(
                color: accent,
                onRefresh: () async {
                  ref.invalidate(serviceCategoriesProvider);
                  if (category != null) {
                    ref.invalidate(categoryServicesPageProvider(
                      (categoryId: category.id, page: 1),
                    ));
                    ref
                        .read(_categoryRefreshProvider(category.id).notifier)
                        .state++;
                    ref.invalidate(homeServicePreviewProvider(category.id));
                    ref.invalidate(browseServicesProvider(category.id));
                  }
                  if (bannerPath != null) {
                    ref.invalidate(appBannersProvider(bannerPath!));
                  }
                },
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Column(
                        children: [
                          Container(
                            color: headerColor,
                            child: Column(
                              children: [
                                TopBarLocationSearch(foreground: headerForeground),
                                _HeroBanner(
                                  slides: _bannerSlides(ref),
                                  accent: accent,
                                  cardColor: cardColor,
                                  categoryId: category?.id,
                                  lightCard: lightCard,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Row(
                              children: [
                                Container(
                                  width: 4,
                                  height: 18,
                                  decoration: BoxDecoration(
                                    color: accent,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  title,
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: textColor ??
                                        (pageColor.computeLuminance() < 0.2
                                            ? const Color(0xFFF2EDE8)
                                            : (headerForeground == Colors.white
                                                ? const Color(0xFF0F172A)
                                                : headerForeground)),
                                    letterSpacing: -0.2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                      ),
                    ),
                    if (categories.isLoading && category == null)
                      SliverToBoxAdapter(child: _landingLoader(accent))
                    else if (category == null)
                      SliverToBoxAdapter(
                        child: _landingEmpty(accent, '$title coming soon', textColor),
                      )
                    else
                      _CategoryServicesGrid(
                        key: ValueKey((
                          category.id,
                          ref.watch(_categoryRefreshProvider(category.id)),
                        )),
                        category: category,
                        accent: accent,
                        textColor: textColor,
                      ),
                    const SliverToBoxAdapter(child: SizedBox(height: 24)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryServicesGrid extends ConsumerStatefulWidget {
  const _CategoryServicesGrid({
    super.key,
    required this.category,
    required this.accent,
    this.textColor,
  });

  final ServiceCategory category;
  final Color accent;
  final Color? textColor;

  @override
  ConsumerState<_CategoryServicesGrid> createState() => _CategoryServicesGridState();
}

class _CategoryServicesGridState extends ConsumerState<_CategoryServicesGrid> {
  int _pageCount = 1;

  @override
  Widget build(BuildContext context) {
    final items = <String, Service>{};
    Object? error;
    var loading = false;
    var hasMore = false;

    for (var page = 1; page <= _pageCount; page++) {
      final state = ref.watch(categoryServicesPageProvider(
        (categoryId: widget.category.id, page: page),
      ));
      final result = state.valueOrNull;
      if (result == null) {
        loading = state.isLoading;
        error = state.error;
        break;
      }
      items.addEntries(result.items.map((item) => MapEntry(item.id, item)));
      hasMore = result.hasMore;
      if (!hasMore) break;
    }

    final services = items.values.toList(growable: false);
    return SliverMainAxisGroup(
      slivers: [
        if (services.isNotEmpty)
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 4 / 3,
              ),
              itemCount: services.length,
              itemBuilder: (_, index) => _ServiceGridCard(
                key: ValueKey(services[index].id),
                service: services[index],
                accent: widget.accent,
              ),
            ),
          ),
        if (loading)
          SliverToBoxAdapter(child: _landingLoader(widget.accent))
        else if (error != null)
          SliverToBoxAdapter(
            child: AppErrorView(
              error: error,
              compact: true,
              onRetry: () => ref.invalidate(categoryServicesPageProvider(
                (categoryId: widget.category.id, page: _pageCount),
              )),
            ),
          )
        else if (services.isEmpty)
          SliverToBoxAdapter(
            child: _landingEmpty(widget.accent, 'Services coming soon', widget.textColor),
          )
        else if (hasMore)
          SliverToBoxAdapter(
            child: Center(
              child: TextButton(
                onPressed: () => setState(() => _pageCount++),
                child: const Text('Load more services'),
              ),
            ),
          ),
      ],
    );
  }
}

Widget _landingLoader(Color accent) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Center(
        child: SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(strokeWidth: 2.5, color: accent),
        ),
      ),
    );

Widget _landingEmpty(Color accent, String text, [Color? textColor]) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.hourglass_top_rounded, color: accent, size: 30),
          ),
          const SizedBox(height: 12),
          Text(
            text,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: textColor ?? const Color(0xFF64748B),
            ),
          ),
        ],
      ),
    );
