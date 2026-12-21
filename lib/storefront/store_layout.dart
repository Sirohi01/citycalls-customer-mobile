import 'package:material_ui/material_ui.dart';

import 'store_theme.dart';

/// What happens when a storefront tile, chip or button is tapped. The same
/// values come from the server, so admins can point any tile anywhere.
enum StoreActionType {
  none,
  tab, // switch the top tab: value = tab id ('clappro', 'higlow', ...)
  category, // open a category: value = comma-separated label keywords
  service, // open a service: value = service id
  browse, // all services
  search, // open search, value = optional query
  bookings, // Bookings tab
  support, // Help & Support
  url, // external link
}

@immutable
class StoreAction {
  final StoreActionType type;
  final String? value;
  const StoreAction(this.type, [this.value]);

  static const none = StoreAction(StoreActionType.none);

  List<String> get keywords => (value ?? '')
      .split(',')
      .map((k) => k.trim().toLowerCase())
      .where((k) => k.isNotEmpty)
      .toList();

  factory StoreAction.fromJson(Object? json) {
    if (json is! Map) return none;
    final name = (json['type'] as String? ?? '').toLowerCase();
    final type = StoreActionType.values
            .where((t) => t.name.toLowerCase() == name)
            .firstOrNull ??
        StoreActionType.none;
    return StoreAction(type, json['value']?.toString());
  }

  Map<String, dynamic> toJson() =>
      {'type': type.name, if (value != null) 'value': value};
}

/// One piece of content inside a section: a chip, a bento tile, a banner, a
/// store tile, an offer card. Sections read only the fields they need.
@immutable
class StoreItem {
  final String? eyebrow;
  final String? title;
  final String? subtitle;
  final String? badge;
  final String? cta;

  /// Asset path ('assets/...') or http(s) URL.
  final String? image;

  /// Icon key (see storeIcon) used when there is no image.
  final String? icon;
  final Color? color;
  final StoreAction action;

  const StoreItem({
    this.eyebrow,
    this.title,
    this.subtitle,
    this.badge,
    this.cta,
    this.image,
    this.icon,
    this.color,
    this.action = StoreAction.none,
  });

  factory StoreItem.fromJson(Map<String, dynamic> json) => StoreItem(
        eyebrow: json['eyebrow'] as String?,
        title: json['title'] as String?,
        subtitle: json['subtitle'] as String?,
        badge: json['badge'] as String?,
        cta: json['cta'] as String?,
        image: json['image'] as String?,
        icon: json['icon'] as String?,
        color: parseHexColor(json['color']),
        action: StoreAction.fromJson(json['action']),
      );

  Map<String, dynamic> toJson() => {
        if (eyebrow != null) 'eyebrow': eyebrow,
        if (title != null) 'title': title,
        if (subtitle != null) 'subtitle': subtitle,
        if (badge != null) 'badge': badge,
        if (cta != null) 'cta': cta,
        if (image != null) 'image': image,
        if (icon != null) 'icon': icon,
        if (color != null) 'color': colorToHex(color!),
        'action': action.toJson(),
      };
}

/// Section kinds the app knows how to draw. Unknown types from a newer
/// server are skipped, so old app versions never break.
enum StoreSectionType {
  hero, // auto-sliding banner carousel (props.bannerPath = admin banners)
  promoChips, // scrolling pill chips under the hero
  offerTiles, // bento: one tall tile + 2×2 tiles on the header colour
  spotlight, // one wide call-to-action card
  serviceRail, // horizontal service cards with prices (props.panel = framed)
  topPicks, // category collage tiles ("+12 more")
  recentlyViewed, // services the customer opened lately
  featured, // tall bordered cards ("Featured this week")
  categoryGrid, // every category as a 4-column grid
  stores, // pastel store tiles ("Stores in spotlight")
  adCarousel, // wide promo cards
  offers, // coupon / bank offer cards
  serviceGrid, // every service of one category, paginated
  footer, // big sign-off text at the end of the page
}

@immutable
class StoreSection {
  final StoreSectionType type;
  final String? title;
  final String? subtitle;
  final List<StoreItem> items;

  /// Per-festival title override, e.g. {'christmas': "The Season's Best"}.
  final Map<String, String> themedTitles;

  /// Only show while one of these themes is active (empty = always).
  final List<String> onlyThemes;

  /// Section-specific settings: bannerPath, keywords, panel, badge, limit…
  final Map<String, dynamic> props;

  const StoreSection(
    this.type, {
    this.title,
    this.subtitle,
    this.items = const [],
    this.themedTitles = const {},
    this.onlyThemes = const [],
    this.props = const {},
  });

  /// Title for the live theme: its own key first, then its built-in look
  /// ("christmas" also covers an admin theme keyed "christmas-2026").
  String? titleFor(StoreTheme theme) =>
      themedTitles[theme.id] ??
      (theme.baseId == null ? null : themedTitles[theme.baseId]) ??
      title;
  bool visibleFor(StoreTheme theme) =>
      onlyThemes.isEmpty || onlyThemes.any(theme.answersTo);

  String? prop(String key) => props[key]?.toString();
  bool flag(String key) => props[key] == true;
  int intProp(String key, int fallback) =>
      (props[key] as num?)?.toInt() ?? fallback;
  /// Category keywords: a list (built-in layout) or "ac, air condition"
  /// (typed in the admin panel).
  List<String> get keywords {
    final raw = props['keywords'];
    final parts = raw is List ? raw.map((k) => k.toString()) : (raw?.toString() ?? '').split(',');
    return parts.map((k) => k.trim().toLowerCase()).where((k) => k.isNotEmpty).toList();
  }

  static StoreSection? fromJson(Map<String, dynamic> json) {
    final name = (json['type'] as String? ?? '').toLowerCase();
    final type = StoreSectionType.values
        .where((t) => t.name.toLowerCase() == name)
        .firstOrNull;
    if (type == null) return null;
    return StoreSection(
      type,
      title: json['title'] as String?,
      subtitle: json['subtitle'] as String?,
      items: (json['items'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(StoreItem.fromJson)
          .toList(),
      themedTitles: Map<String, String>.from(
          (json['themedTitles'] as Map? ?? const {})
              .map((k, v) => MapEntry(k.toString(), v.toString()))),
      onlyThemes: (json['onlyThemes'] as List? ?? const [])
          .map((t) => t.toString())
          .toList(),
      props: Map<String, dynamic>.from(json['props'] as Map? ?? const {}),
    );
  }

  Map<String, dynamic> toJson() => {
        'type': type.name,
        if (title != null) 'title': title,
        if (subtitle != null) 'subtitle': subtitle,
        if (items.isNotEmpty) 'items': items.map((i) => i.toJson()).toList(),
        if (themedTitles.isNotEmpty) 'themedTitles': themedTitles,
        if (onlyThemes.isNotEmpty) 'onlyThemes': onlyThemes,
        if (props.isNotEmpty) 'props': props,
      };
}

enum StoreTabKind { all, brand, category }

/// A top tab under the search bar. Each tab carries its own theme and page.
@immutable
class StoreTab {
  final String id;
  final String label;
  final String icon;
  final StoreTabKind kind;
  final String themeId;
  final String? badge;

  /// Big header line for this tab ("Experts at your door").
  final String headline;

  /// Small chip next to the headline ("Verified experts").
  final String? chip;

  /// Brand / category tabs: which service category they show (matched by
  /// label keyword, so renaming a category in admin doesn't break the tab).
  final List<String> keywords;

  /// Category tabs built from the live catalog carry the category id.
  final String? categoryId;
  final List<StoreSection> sections;

  const StoreTab({
    required this.id,
    required this.label,
    required this.icon,
    required this.kind,
    required this.themeId,
    required this.headline,
    this.chip,
    this.badge,
    this.keywords = const [],
    this.categoryId,
    this.sections = const [],
  });

  /// Server JSON. With [base] (the built-in tab of the same id) every field
  /// the admin left out keeps the built-in value, and no sections means the
  /// built-in sections.
  static StoreTab? fromJson(Map<String, dynamic> json, {StoreTab? base}) {
    final id = json['id'] as String? ?? base?.id;
    if (id == null) return null;
    final kindName = (json['kind'] as String? ?? '').toLowerCase();
    final sections = (json['sections'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(StoreSection.fromJson)
        .whereType<StoreSection>()
        .toList();
    String? text(String key, String? fallback) {
      final value = json[key];
      return value is String && value.trim().isNotEmpty ? value : fallback;
    }

    return StoreTab(
      id: id,
      label: text('label', base?.label) ?? id,
      icon: text('icon', base?.icon) ?? id,
      kind: StoreTabKind.values.where((k) => k.name == kindName).firstOrNull ??
          base?.kind ??
          StoreTabKind.brand,
      themeId: text('themeId', base?.themeId) ?? 'classic',
      headline: text('headline', base?.headline) ?? '',
      chip: text('chip', base?.chip),
      badge: text('badge', base?.badge),
      keywords: json['keywords'] is List
          ? (json['keywords'] as List)
              .map((k) => k.toString().toLowerCase())
              .toList()
          : base?.keywords ?? const [],
      categoryId: text('categoryId', base?.categoryId),
      sections: sections.isEmpty ? base?.sections ?? const [] : sections,
    );
  }

  StoreTab copyWith({String? themeId}) => StoreTab(
        id: id,
        label: label,
        icon: icon,
        kind: kind,
        themeId: themeId ?? this.themeId,
        headline: headline,
        chip: chip,
        badge: badge,
        keywords: keywords,
        categoryId: categoryId,
        sections: sections,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'icon': icon,
        'kind': kind.name,
        'themeId': themeId,
        'headline': headline,
        if (chip != null) 'chip': chip,
        if (badge != null) 'badge': badge,
        if (keywords.isNotEmpty) 'keywords': keywords,
        if (categoryId != null) 'categoryId': categoryId,
        'sections': sections.map((s) => s.toJson()).toList(),
      };
}

/// The whole customer home: themes, tabs and their sections. Today it is
/// built in the app (store_defaults.dart); the server sends the same JSON
/// from admin → Customer App → Storefront once that is live.
@immutable
class StorefrontLayout {
  final int version;
  final Map<String, StoreTheme> themes;
  final List<StoreTab> tabs;

  /// Append one tab per live catalog category after the fixed tabs.
  final bool autoCategoryTabs;
  final List<String> searchHints;

  /// Round button at the right end of the bottom bar.
  final StoreItem? navBubble;

  /// Scheduled festival themes from the server (absolute windows). When none
  /// is live, the built-in yearly festivals apply.
  final List<StoreTheme> festivals;

  /// Run the built-in yearly festivals (Christmas, New Year, Republic Day,
  /// Independence Day) when the server has none live. The server turns this
  /// off: festivals then only come from the admin's schedule.
  final bool autoFestivals;

  /// How fixed-price bookings may be paid (admin → App Storefront).
  final CheckoutOptions checkout;

  const StorefrontLayout({
    this.version = 1,
    required this.themes,
    required this.tabs,
    this.autoCategoryTabs = true,
    this.searchHints = const [],
    this.navBubble,
    this.festivals = const [],
    this.autoFestivals = true,
    this.checkout = const CheckoutOptions(),
  });

  StoreTheme theme(String id) =>
      themes[id] ?? StoreThemes.byId(id) ?? StoreThemes.classic;

  StoreTab? tab(String id) => tabs.where((t) => t.id == id).firstOrNull;

  factory StorefrontLayout.fromJson(Map<String, dynamic> json,
      {StorefrontLayout? fallback}) {
    StoreTheme parseTheme(Map<String, dynamic> raw, StoreTheme defaultBase) {
      // An admin theme names the built-in look it starts from ("base"), so
      // anything it leaves out still matches that look.
      final base = StoreThemes.byId(raw['base'] as String? ?? '') ??
          StoreThemes.byId(raw['id'] as String? ?? '') ??
          defaultBase;
      return StoreTheme.fromJson(raw, base: base);
    }

    final themes = <String, StoreTheme>{...?fallback?.themes};
    for (final raw
        in (json['themes'] as List? ?? const []).whereType<Map<String, dynamic>>()) {
      final theme = parseTheme(raw, StoreThemes.classic);
      themes[theme.id] = theme;
    }
    final festivals = (json['festivals'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map((raw) => parseTheme(raw, StoreThemes.classic))
        .toList();
    for (final f in festivals) {
      themes.putIfAbsent(f.id, () => f);
    }

    // Each server tab overrides the built-in tab with the same id; tabs the
    // server does not mention stay, hidden ones go, new ones are added.
    final builtIn = fallback?.tabs ?? const <StoreTab>[];
    final serverTabs = (json['tabs'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final mentioned = serverTabs.map((t) => t['id']).toSet();
    final hidden = serverTabs
        .where((t) => t['hidden'] == true && t['id'] != 'all')
        .map((t) => t['id'])
        .toSet();
    var tabs = <StoreTab>[
      for (final raw in serverTabs)
        if (!hidden.contains(raw['id']))
          ?StoreTab.fromJson(raw,
              base: builtIn.where((t) => t.id == raw['id']).firstOrNull),
      for (final tab in builtIn)
        if (!mentioned.contains(tab.id)) tab,
    ];
    if (!tabs.any((t) => t.kind == StoreTabKind.all)) {
      final all = builtIn.where((t) => t.kind == StoreTabKind.all).firstOrNull;
      if (all != null) tabs = [all, ...tabs];
    }

    // The admin's everyday theme dresses the All tab unless the admin gave
    // the All tab a look of its own.
    final everyday = json['defaultThemeId'] as String?;
    final allOverride = serverTabs
        .where((t) => t['id'] == 'all')
        .map((t) => t['themeId'])
        .whereType<String>()
        .where((id) => id.isNotEmpty)
        .firstOrNull;
    if (everyday != null && allOverride == null && themes.containsKey(everyday)) {
      tabs = [
        for (final t in tabs)
          t.kind == StoreTabKind.all ? t.copyWith(themeId: everyday) : t,
      ];
    }

    final bubble = json['navBubble'];
    return StorefrontLayout(
      version: (json['version'] as num?)?.toInt() ?? 1,
      themes: themes,
      tabs: tabs.isEmpty ? builtIn : tabs,
      autoCategoryTabs: json['autoCategoryTabs'] as bool? ??
          fallback?.autoCategoryTabs ??
          true,
      searchHints: (json['searchHints'] as List?)
              ?.map((h) => h.toString())
              .toList() ??
          fallback?.searchHints ??
          const [],
      navBubble: bubble is Map<String, dynamic>
          ? StoreItem.fromJson(bubble)
          : fallback?.navBubble,
      festivals: festivals,
      autoFestivals: json['autoFestivals'] as bool? ??
          fallback?.autoFestivals ??
          true,
      checkout: CheckoutOptions.fromJson(json['checkout']),
    );
  }

  Map<String, dynamic> toJson() => {
        'version': version,
        'themes': themes.values.map((t) => t.toJson()).toList(),
        'tabs': tabs.map((t) => t.toJson()).toList(),
        'autoCategoryTabs': autoCategoryTabs,
        'searchHints': searchHints,
        if (navBubble != null) 'navBubble': navBubble!.toJson(),
        'festivals': festivals.map((t) => t.toJson()).toList(),
        'autoFestivals': autoFestivals,
        'checkout': checkout.toJson(),
      };
}

/// Which ways a fixed-price booking can be paid. Appliance repairs are always
/// paid after the visit (service charge + parts).
@immutable
class CheckoutOptions {
  final bool onlinePayment;
  final bool payAfterService;

  const CheckoutOptions({this.onlinePayment = true, this.payAfterService = true});

  factory CheckoutOptions.fromJson(Object? json) {
    if (json is! Map) return const CheckoutOptions();
    final online = json['onlinePayment'] as bool? ?? true;
    final later = json['payAfterService'] as bool? ?? true;
    // Never leave the customer with no way to pay.
    return CheckoutOptions(onlinePayment: online || !later, payAfterService: later);
  }

  Map<String, dynamic> toJson() =>
      {'onlinePayment': onlinePayment, 'payAfterService': payAfterService};
}
