import 'package:material_ui/material_ui.dart';

import 'store_layout.dart';
import 'store_theme.dart';

/// Brand tab ids and the category-label keywords that find each brand's
/// services in the catalog. Keywords (not ids) so a category renamed in admin
/// still lands in the right tab.
abstract final class StoreBrands {
  static const all = 'all';
  static const clapPro = 'clappro';
  static const hiGlow = 'higlow';

  static const clapProKeywords = ['clappro', 'clap pro', 'help'];
  static const hiGlowKeywords = [
    'higlow',
    'hi glow',
    'salon',
    'saloon',
    'bliss',
    'beauty',
  ];

  /// The brand tab a category belongs to, if any.
  static String? brandFor(String categoryLabel) {
    final l = categoryLabel.toLowerCase();
    if (hiGlowKeywords.any(l.contains)) return hiGlow;
    if (clapProKeywords.any(l.contains)) return clapPro;
    return null;
  }

  static String label(String brandId) =>
      brandId == hiGlow ? 'HiGlow' : brandId == clapPro ? 'ClapPro' : 'CityCalls';

  /// What the customer sees for a catalog category: the brand categories
  /// ("Help Now", "Beauty Saloon" in the catalog) show as their brand.
  static String displayLabel(String categoryLabel) {
    final brand = brandFor(categoryLabel);
    return brand == null ? categoryLabel : label(brand);
  }

  static String tagline(String brandId) => brandId == hiGlow
      ? 'Salon & spa at home'
      : brandId == clapPro
          ? 'Helpers by the hour'
          : 'Home services';

  /// Built-in photo of the brand, shown where a category tile would use the
  /// catalog's own image (which can still carry the old category name).
  static String art(String brandId) => brandId == hiGlow
      ? 'assets/salon_top_bannar/cuting.png'
      : 'assets/home/clappro_helpers.jpg';

  /// Where [art] keeps its subject in frame when cropped.
  static Alignment artAlignment(String brandId) =>
      brandId == hiGlow ? const Alignment(0.2, -0.4) : const Alignment(0, -0.5);
}

const _homeBanners = '/public/customer-app/home-banners';
const _clapProBanners = '/public/customer-app/helpnow-banners';
const _hiGlowBanners = '/public/customer-app/salon-banners';

StoreAction _cat(String keywords) =>
    StoreAction(StoreActionType.category, keywords);
const _toClapPro = StoreAction(StoreActionType.tab, StoreBrands.clapPro);
const _toHiGlow = StoreAction(StoreActionType.tab, StoreBrands.hiGlow);

/// The storefront the app ships with. Built in code for now (phase 1, client
/// side); the server sends this same structure as JSON later, and anything
/// it leaves out falls back to what is here.
final StorefrontLayout defaultStorefront = StorefrontLayout(
  themes: {
    for (final t in StoreThemes.all) t.id: t,
  },
  searchHints: const [
    'AC repair',
    'deep cleaning',
    'washing machine repair',
    'haircut at home',
    'maid for 2 hours',
    'RO service',
    'fridge gas refill',
    'facial at home',
  ],
  navBubble: const StoreItem(
    title: 'Help',
    icon: 'support',
    color: Color(0xFF16A34A),
    action: StoreAction(StoreActionType.support),
  ),
  tabs: [
    StoreTab(
      id: StoreBrands.all,
      label: 'All',
      icon: 'all',
      kind: StoreTabKind.all,
      themeId: StoreThemes.classic.id,
      headline: 'Experts at your door',
      sections: _allSections,
    ),
    StoreTab(
      id: StoreBrands.clapPro,
      label: 'ClapPro',
      icon: 'clappro',
      kind: StoreTabKind.brand,
      themeId: StoreThemes.clapPro.id,
      headline: 'Helpers by the hour',
      badge: 'NEW',
      keywords: StoreBrands.clapProKeywords,
      sections: _clapProSections,
    ),
    StoreTab(
      id: StoreBrands.hiGlow,
      label: 'HiGlow',
      icon: 'higlow',
      kind: StoreTabKind.brand,
      themeId: StoreThemes.hiGlow.id,
      headline: 'Salon at home',
      keywords: StoreBrands.hiGlowKeywords,
      sections: _hiGlowSections,
    ),
  ],
);

/// Page for a category tab built from the live catalog (AC, Cleaning, …).
List<StoreSection> categoryTabSections(String keywords) => [
      StoreSection(
        StoreSectionType.promoChips,
        items: _trustChips,
      ),
      StoreSection(
        StoreSectionType.serviceGrid,
        title: 'All services',
        props: {'keywords': keywords.split(',')},
      ),
      const StoreSection(StoreSectionType.footer),
    ];

const _trustChips = [
  StoreItem(icon: 'verified', title: 'Verified experts at your door'),
  StoreItem(icon: 'price', title: 'Upfront, transparent pricing'),
  StoreItem(icon: 'live', title: 'Track your technician live'),
  StoreItem(icon: 'warranty', title: 'Service warranty on eligible jobs'),
];

final _allSections = <StoreSection>[
  const StoreSection(
    StoreSectionType.hero,
    props: {'bannerPath': _homeBanners},
    items: [
      StoreItem(
        eyebrow: 'Trusted Professionals',
        title: 'AC Service\n& Repair',
        subtitle: 'Cooling, gas refill and installation.',
        cta: 'Book a Service',
        image: 'assets/home_top_bannar/ac-bannar.png',
        action: StoreAction(StoreActionType.category, 'ac,air condition'),
      ),
      StoreItem(
        eyebrow: 'Doorstep Service',
        title: 'Washing Machine\nRepair',
        subtitle: 'Front-load, top-load — all brands.',
        cta: 'Book a Service',
        image: 'assets/home_top_bannar/wosing-bannar.png',
        action: StoreAction(StoreActionType.category, 'washing,appliance'),
      ),
      StoreItem(
        eyebrow: 'Brand Experts',
        title: 'Refrigerator\nRepair',
        subtitle: 'Cooling issues, gas refill, compressor.',
        cta: 'Book a Service',
        image: 'assets/home_top_bannar/frez-bannar.png',
        action: StoreAction(StoreActionType.category, 'refrigerator,fridge,appliance'),
      ),
      StoreItem(
        eyebrow: 'Pure Water',
        title: 'RO Purifier\nService',
        subtitle: 'Filter change, repair, maintenance.',
        cta: 'Book a Service',
        image: 'assets/home_top_bannar/ro-bannar.png',
        action: StoreAction(StoreActionType.category, 'ro,purifier,appliance'),
      ),
      StoreItem(
        eyebrow: 'Deep Cleaning',
        title: 'Kitchen Chimney\nService',
        subtitle: 'Deep cleaning for a smoke-free kitchen.',
        cta: 'Book a Service',
        image: 'assets/home_top_bannar/chemni-bannar.png',
        action: StoreAction(StoreActionType.category, 'chimney,appliance'),
      ),
    ],
  ),
  const StoreSection(StoreSectionType.promoChips, items: _trustChips),
  StoreSection(
    StoreSectionType.offerTiles,
    items: [
      const StoreItem(
        eyebrow: 'ClapPro',
        title: 'Helpers\nby the hour',
        subtitle: 'Cleaning · cooking · chores',
        image: 'assets/home/clappro_helpers.jpg',
        action: _toClapPro,
      ),
      StoreItem(
        eyebrow: 'Starting at',
        badge: '{price}',
        title: 'AC Service',
        image: 'assets/home_top_bannar/ac-bannar.png',
        action: _cat('ac,air condition'),
      ),
      const StoreItem(
        eyebrow: 'HiGlow',
        badge: 'Salon',
        title: 'Beauty at Home',
        image: 'assets/salon_top_bannar/cuting.png',
        action: _toHiGlow,
      ),
      StoreItem(
        eyebrow: 'Starting at',
        badge: '{price}',
        title: 'Appliance Repair',
        image: 'assets/home/hero_appliances.png',
        action: _cat('appliance,repair'),
      ),
      StoreItem(
        eyebrow: 'Starting at',
        badge: '{price}',
        title: 'Home Cleaning',
        image: 'assets/home_top_bannar/chemni-bannar.png',
        action: _cat('clean'),
      ),
    ],
  ),
  // Festival-only call-to-action cards.
  const StoreSection(
    StoreSectionType.spotlight,
    onlyThemes: ['christmas'],
    items: [
      StoreItem(
        eyebrow: 'Christmas Ready',
        title: 'Sparkling home for the holidays',
        subtitle: 'Deep cleaning & party help from ClapPro',
        cta: 'Book',
        action: _toClapPro,
      ),
    ],
  ),
  const StoreSection(
    StoreSectionType.spotlight,
    onlyThemes: ['newyear'],
    items: [
      StoreItem(
        eyebrow: 'New Year, New Home',
        title: 'Start the year spotless',
        subtitle: 'Full-home deep cleaning by verified pros',
        cta: 'Book',
        action: StoreAction(StoreActionType.category, 'clean'),
      ),
    ],
  ),
  const StoreSection(
    StoreSectionType.spotlight,
    onlyThemes: ['republicday', 'independenceday'],
    items: [
      StoreItem(
        eyebrow: 'Jai Hind',
        title: 'Celebrate with a happy home',
        subtitle: 'Festive deals on home services',
        cta: 'Explore',
        action: StoreAction(StoreActionType.browse),
      ),
    ],
  ),
  const StoreSection(
    StoreSectionType.spotlight,
    onlyThemes: ['diwali'],
    items: [
      StoreItem(
        eyebrow: 'Diwali Ready',
        title: 'Shine bright this Diwali',
        subtitle: 'Deep cleaning, repairs & salon at home',
        cta: 'Book',
        action: StoreAction(StoreActionType.category, 'clean'),
      ),
    ],
  ),
  const StoreSection(
    StoreSectionType.spotlight,
    onlyThemes: ['sankranti'],
    items: [
      StoreItem(
        eyebrow: 'Sankranti Specials',
        title: 'A fresh start this harvest season',
        subtitle: 'Home cleaning & appliance check-ups',
        cta: 'Book',
        action: StoreAction(StoreActionType.category, 'clean'),
      ),
    ],
  ),
  const StoreSection(
    StoreSectionType.spotlight,
    onlyThemes: ['holi'],
    items: [
      StoreItem(
        eyebrow: 'Holi Ready',
        title: 'Colour-proof your home',
        subtitle: 'Post-Holi deep cleaning & sofa shampoo',
        cta: 'Book',
        action: StoreAction(StoreActionType.category, 'clean'),
      ),
    ],
  ),
  const StoreSection(
    StoreSectionType.spotlight,
    onlyThemes: ['eid'],
    items: [
      StoreItem(
        eyebrow: 'Eid Mubarak',
        title: 'Get your home Eid-ready',
        subtitle: 'Deep cleaning, kitchen help & salon at home',
        cta: 'Book',
        action: _toClapPro,
      ),
    ],
  ),
  const StoreSection(
    StoreSectionType.spotlight,
    onlyThemes: ['rakhi'],
    items: [
      StoreItem(
        eyebrow: 'Raksha Bandhan',
        title: 'Look your best this Rakhi',
        subtitle: 'HiGlow salon at home for the whole family',
        cta: 'Book',
        action: _toHiGlow,
      ),
    ],
  ),
  const StoreSection(
    StoreSectionType.spotlight,
    onlyThemes: ['janmashtami'],
    items: [
      StoreItem(
        eyebrow: 'Janmashtami',
        title: 'Ready your home for the celebrations',
        subtitle: 'Cleaning & festive help from ClapPro',
        cta: 'Book',
        action: _toClapPro,
      ),
    ],
  ),
  const StoreSection(
    StoreSectionType.spotlight,
    onlyThemes: ['ganesh'],
    items: [
      StoreItem(
        eyebrow: 'Ganpati Bappa Morya',
        title: 'Welcome Bappa to a spotless home',
        subtitle: 'Deep cleaning & pest control before the festival',
        cta: 'Book',
        action: StoreAction(StoreActionType.category, 'clean'),
      ),
    ],
  ),
  const StoreSection(
    StoreSectionType.spotlight,
    onlyThemes: ['onam'],
    items: [
      StoreItem(
        eyebrow: 'Happy Onam',
        title: 'Celebrate Onam at a sparkling home',
        subtitle: 'Cleaning, kitchen help & salon at home',
        cta: 'Book',
        action: _toClapPro,
      ),
    ],
  ),
  const StoreSection(
    StoreSectionType.spotlight,
    onlyThemes: ['navratri'],
    items: [
      StoreItem(
        eyebrow: 'Navratri Specials',
        title: 'Glow through all nine nights',
        subtitle: 'HiGlow makeup & salon at home',
        cta: 'Book',
        action: _toHiGlow,
      ),
    ],
  ),
  const StoreSection(
    StoreSectionType.serviceRail,
    title: 'Handpicked for you',
    themedTitles: {
      'christmas': "The Season's Best",
      'newyear': 'New Year Specials',
      'republicday': 'Republic Day Picks',
      'independenceday': 'Freedom Picks',
      'diwali': 'Diwali Specials',
      'holi': 'Holi Specials',
      'sankranti': 'Sankranti Specials',
      'eid': 'Eid Specials',
      'rakhi': 'Rakhi Specials',
      'janmashtami': 'Janmashtami Picks',
      'ganesh': 'Ganeshotsav Picks',
      'onam': 'Onam Specials',
      'navratri': 'Navratri Specials',
    },
    props: {'panel': true, 'badge': 'Popular', 'limit': 10},
  ),
  const StoreSection(
    StoreSectionType.topPicks,
    title: 'Top picks for your home',
    props: {'limit': 6},
  ),
  const StoreSection(
    StoreSectionType.recentlyViewed,
    title: 'Continue browsing',
  ),
  const StoreSection(
    StoreSectionType.featured,
    title: 'Featured this week',
    items: [
      StoreItem(
        title: 'We are just\na call away',
        image: 'assets/home/home_bannar.png',
        action: StoreAction(StoreActionType.browse),
      ),
      StoreItem(
        title: 'Geyser\nRepair',
        image: 'assets/home/home_bannar2.png',
        action: StoreAction(StoreActionType.category, 'geyser,appliance'),
      ),
      StoreItem(
        title: 'Deep\nCleaning',
        image: 'assets/home/home_bannar3.png',
        action: StoreAction(StoreActionType.category, 'clean'),
      ),
      StoreItem(
        title: 'TV Repair &\nInstallation',
        image: 'assets/home_top_bannar/tv-bannar.png',
        action: StoreAction(StoreActionType.category, 'tv,television,appliance'),
      ),
    ],
  ),
  const StoreSection(
    StoreSectionType.categoryGrid,
    title: 'All services',
  ),
  const StoreSection(
    StoreSectionType.stores,
    title: 'Stores in spotlight',
    items: [
      StoreItem(
        title: 'ClapPro\nHelpers',
        icon: 'clappro',
        color: Color(0xFFFFF1C7),
        action: _toClapPro,
      ),
      StoreItem(
        title: 'HiGlow\nSalon',
        icon: 'higlow',
        color: Color(0xFFF1EBD8),
        action: _toHiGlow,
      ),
      StoreItem(
        title: 'AC\nCare',
        icon: 'ac',
        color: Color(0xFFDCEBFF),
        action: StoreAction(StoreActionType.category, 'ac,air condition'),
      ),
      StoreItem(
        title: 'Appliance\nRepair',
        icon: 'appliance',
        color: Color(0xFFE3F5E1),
        action: StoreAction(StoreActionType.category, 'appliance,repair'),
      ),
      StoreItem(
        title: 'Cleaning\nStore',
        icon: 'clean',
        color: Color(0xFFE0F4F4),
        action: StoreAction(StoreActionType.category, 'clean'),
      ),
      StoreItem(
        title: 'Pest\nControl',
        icon: 'pest',
        color: Color(0xFFF1E6FA),
        action: StoreAction(StoreActionType.category, 'pest'),
      ),
      StoreItem(
        title: 'Electrician\n& Plumber',
        icon: 'electric',
        color: Color(0xFFFFE9DC),
        action: StoreAction(StoreActionType.category, 'electric,plumb'),
      ),
      StoreItem(
        title: 'Painting\nStore',
        icon: 'paint',
        color: Color(0xFFFCE4EC),
        action: StoreAction(StoreActionType.category, 'paint'),
      ),
    ],
  ),
  const StoreSection(
    StoreSectionType.adCarousel,
    items: [
      StoreItem(
        title: 'We are just a call away',
        subtitle: 'Trusted professionals at your doorstep',
        cta: 'Book now',
        image: 'assets/home/home_bannar.png',
        color: Color(0xFF16A34A),
        action: StoreAction(StoreActionType.browse),
      ),
      StoreItem(
        title: 'Beat the heat',
        subtitle: 'AC service by expert technicians',
        cta: 'Book now',
        image: 'assets/home/home_bannar2.png',
        color: Color(0xFF2563EB),
        action: StoreAction(StoreActionType.category, 'ac,air condition'),
      ),
      StoreItem(
        title: 'Give your home the shine',
        subtitle: 'Deep cleaning by verified pros',
        cta: 'Book now',
        image: 'assets/home/home_bannar3.png',
        color: Color(0xFFDC2626),
        action: StoreAction(StoreActionType.category, 'clean'),
      ),
    ],
  ),
  const StoreSection(StoreSectionType.footer),
];

final _clapProSections = <StoreSection>[
  const StoreSection(
    StoreSectionType.hero,
    props: {'bannerPath': _clapProBanners},
    items: [
      StoreItem(
        eyebrow: 'Premium Home Help',
        title: 'Your Home,\nOur Priority.',
        subtitle: 'Background-checked helpers for daily comfort.',
        cta: 'Book ClapPro',
        icon: 'clean',
      ),
      StoreItem(
        eyebrow: 'Same-day Hourly Booking',
        title: 'Book in Minutes,\nRelax for Hours.',
        subtitle: 'Choose your slot — we handle the rest.',
        cta: 'Book ClapPro',
        icon: 'clock',
      ),
      StoreItem(
        eyebrow: '100% Satisfaction',
        title: 'Expert Helpers,\nSpotless Homes.',
        subtitle: 'On time, transparent pricing, zero hidden fees.',
        cta: 'Book ClapPro',
        icon: 'verified',
      ),
    ],
  ),
  const StoreSection(
    StoreSectionType.promoChips,
    items: [
      StoreItem(icon: 'verified', title: 'Background-verified helpers'),
      StoreItem(icon: 'clock', title: 'Book by the hour'),
      StoreItem(icon: 'price', title: 'No hidden fees'),
    ],
  ),
  const StoreSection(
    StoreSectionType.serviceRail,
    title: 'Most loved on ClapPro',
    props: {
      'keywords': StoreBrands.clapProKeywords,
      'panel': true,
      'badge': 'ClapPro',
      'limit': 8,
    },
  ),
  const StoreSection(
    StoreSectionType.serviceGrid,
    title: 'All ClapPro services',
    props: {'keywords': StoreBrands.clapProKeywords},
  ),
  const StoreSection(StoreSectionType.footer, props: {'brand': StoreBrands.clapPro}),
];

final _hiGlowSections = <StoreSection>[
  const StoreSection(
    StoreSectionType.hero,
    props: {'bannerPath': _hiGlowBanners},
    items: [
      StoreItem(
        eyebrow: 'Premium Beauty',
        title: 'The Art of Hair\n& Styling',
        subtitle: 'Precision cuts, colour & bespoke care.',
        cta: 'Explore HiGlow',
        image: 'assets/salon_top_bannar/cuting.png',
      ),
      StoreItem(
        eyebrow: 'Rejuvenation',
        title: 'Glow From Within\nLuxury Facials',
        subtitle: 'Therapies that refresh and restore.',
        cta: 'Explore Rituals',
        icon: 'higlow',
      ),
      StoreItem(
        eyebrow: 'Bridal & Artistry',
        title: 'Flawless Beauty\n& Perfection',
        subtitle: 'Bridal artistry in the comfort of home.',
        cta: 'Book Artist',
        icon: 'spa',
      ),
    ],
  ),
  const StoreSection(
    StoreSectionType.promoChips,
    items: [
      StoreItem(icon: 'verified', title: 'Expert stylists at your door'),
      StoreItem(icon: 'spa', title: 'Salon-grade care at home'),
      StoreItem(icon: 'price', title: 'Upfront pricing'),
    ],
  ),
  const StoreSection(
    StoreSectionType.serviceRail,
    title: 'HiGlow bestsellers',
    props: {
      'keywords': StoreBrands.hiGlowKeywords,
      'panel': true,
      'badge': 'HiGlow',
      'limit': 8,
    },
  ),
  const StoreSection(
    StoreSectionType.serviceGrid,
    title: 'All HiGlow services',
    props: {'keywords': StoreBrands.hiGlowKeywords},
  ),
  const StoreSection(StoreSectionType.footer, props: {'brand': StoreBrands.hiGlow}),
];
