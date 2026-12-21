import 'package:material_ui/material_ui.dart';

/// Animated decorations a theme can draw over the header (see
/// widgets/festive_effects.dart). Names match the server JSON values.
enum FestiveEffect {
  snow,
  stars,
  fairyLights,
  confetti,
  tricolor,
  sparkles,
  petals,
  kites,
  crescent,
  fireworks,
  diyas,
  balloons,
  hearts,
  lanterns,
  gulal,
  garland,
}

extension FestiveEffectPlacement on FestiveEffect {
  /// Drawn as their own strip under the header blocks (fairy lights,
  /// tricolour, marigold toran, diyas) rather than over the address and
  /// search bar.
  bool get isBand =>
      this == FestiveEffect.fairyLights ||
      this == FestiveEffect.tricolor ||
      this == FestiveEffect.garland ||
      this == FestiveEffect.diyas;
}

FestiveEffect? _effectFromName(String name) {
  for (final e in FestiveEffect.values) {
    if (e.name.toLowerCase() == name.toLowerCase()) return e;
  }
  return null;
}

Color? parseHexColor(Object? value) {
  if (value is! String) return null;
  var hex = value.trim().replaceFirst('#', '');
  if (hex.length == 6) hex = 'FF$hex';
  if (hex.length != 8) return null;
  final v = int.tryParse(hex, radix: 16);
  return v == null ? null : Color(v);
}

String colorToHex(Color c) =>
    '#${c.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';

/// Every colour and decoration the storefront paints with. One theme per top
/// tab (All / ClapPro / HiGlow …) plus festival themes (Christmas, New Year,
/// Republic Day …) that replace the All tab's look while they are live.
///
/// Built-in presets live in [StoreThemes]; the same shape comes from the
/// server as JSON (admin → Customer App → Themes) once that is switched on.
@immutable
class StoreTheme {
  final String id;
  final String name;

  /// The built-in look an admin theme starts from ("christmas" for a theme
  /// keyed "christmas-2026"), so festival-only sections still match it.
  final String? baseId;

  /// Header gradient, top to bottom (one colour = solid).
  final List<Color> header;
  final Color onHeader;

  /// Brand colour used on the light page (buttons, tags, highlights).
  final Color accent;
  final Color onAccent;

  /// Tiles and cards that sit on the header colour (offer bento, hero card).
  final Color surface;
  final Color onSurface;

  /// Small pills such as "Up to 65% OFF" / "₹59".
  final Color tag;
  final Color onTag;

  /// Framed seasonal panel ("The Season's Best").
  final Color panel;
  final Color panelBorder;
  final Color panelTitle;

  /// Page below the header, and the pinned search/tab bar once scrolled.
  final Color page;
  final Color pinnedBar;

  /// Optional greeting above the headline ("Merry Christmas").
  final String? eyebrow;
  final List<FestiveEffect> effects;
  final bool festive;

  /// Absolute live window (server themes). Built-in festivals use yearly
  /// month/day windows instead — see [StoreThemes.festiveOn].
  final DateTime? startsAt;
  final DateTime? endsAt;

  const StoreTheme({
    required this.id,
    required this.name,
    this.baseId,
    required this.header,
    required this.onHeader,
    required this.accent,
    required this.onAccent,
    required this.surface,
    required this.onSurface,
    required this.tag,
    required this.onTag,
    required this.panel,
    required this.panelBorder,
    required this.panelTitle,
    required this.page,
    required this.pinnedBar,
    this.eyebrow,
    this.effects = const [],
    this.festive = false,
    this.startsAt,
    this.endsAt,
  });

  Color get headerTop => header.first;
  Color get headerBottom => header.last;
  bool get darkHeader => headerTop.computeLuminance() < 0.4;
  bool get darkPinnedBar => pinnedBar.computeLuminance() < 0.4;
  Color get onPinnedBar =>
      darkPinnedBar ? Colors.white : const Color(0xFF0F172A);

  /// True for this theme's own id or the built-in look it is based on.
  bool answersTo(String key) => key == id || key == baseId;

  bool isLiveAt(DateTime t) =>
      (startsAt == null || !t.isBefore(startsAt!)) &&
      (endsAt == null || t.isBefore(endsAt!));

  StoreTheme copyWith({
    String? id,
    String? name,
    String? eyebrow,
    List<FestiveEffect>? effects,
    DateTime? startsAt,
    DateTime? endsAt,
  }) => StoreTheme(
    id: id ?? this.id,
    name: name ?? this.name,
    baseId: baseId,
    header: header,
    onHeader: onHeader,
    accent: accent,
    onAccent: onAccent,
    surface: surface,
    onSurface: onSurface,
    tag: tag,
    onTag: onTag,
    panel: panel,
    panelBorder: panelBorder,
    panelTitle: panelTitle,
    page: page,
    pinnedBar: pinnedBar,
    eyebrow: eyebrow ?? this.eyebrow,
    effects: effects ?? this.effects,
    festive: festive,
    startsAt: startsAt ?? this.startsAt,
    endsAt: endsAt ?? this.endsAt,
  );

  /// Server JSON. Missing keys fall back to [base] (default: classic), so an
  /// admin can ship a theme that only changes a few colours.
  factory StoreTheme.fromJson(Map<String, dynamic> json, {StoreTheme? base}) {
    final b = base ?? StoreThemes.classic;
    Color c(String key, Color fallback) => parseHexColor(json[key]) ?? fallback;
    final header =
        (json['header'] as List?)
            ?.map(parseHexColor)
            .whereType<Color>()
            .toList() ??
        const <Color>[];
    return StoreTheme(
      id: json['id'] as String? ?? b.id,
      name: json['name'] as String? ?? b.name,
      baseId: (json['base'] as String?) ?? b.baseId ?? b.id,
      header: header.isEmpty ? b.header : header,
      onHeader: c('onHeader', b.onHeader),
      accent: c('accent', b.accent),
      onAccent: c('onAccent', b.onAccent),
      surface: c('surface', b.surface),
      onSurface: c('onSurface', b.onSurface),
      tag: c('tag', b.tag),
      onTag: c('onTag', b.onTag),
      panel: c('panel', b.panel),
      panelBorder: c('panelBorder', b.panelBorder),
      panelTitle: c('panelTitle', b.panelTitle),
      page: c('page', b.page),
      pinnedBar: c('pinnedBar', b.pinnedBar),
      eyebrow:
          json['eyebrow'] as String? ??
          (json.containsKey('eyebrow') ? null : b.eyebrow),
      effects:
          (json['effects'] as List?)
              ?.whereType<String>()
              .map(_effectFromName)
              .whereType<FestiveEffect>()
              .toList() ??
          b.effects,
      festive: json['festive'] as bool? ?? b.festive,
      startsAt: DateTime.tryParse(json['startsAt'] as String? ?? '')?.toLocal(),
      endsAt: DateTime.tryParse(json['endsAt'] as String? ?? '')?.toLocal(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    if (baseId != null) 'base': baseId,
    'header': header.map(colorToHex).toList(),
    'onHeader': colorToHex(onHeader),
    'accent': colorToHex(accent),
    'onAccent': colorToHex(onAccent),
    'surface': colorToHex(surface),
    'onSurface': colorToHex(onSurface),
    'tag': colorToHex(tag),
    'onTag': colorToHex(onTag),
    'panel': colorToHex(panel),
    'panelBorder': colorToHex(panelBorder),
    'panelTitle': colorToHex(panelTitle),
    'page': colorToHex(page),
    'pinnedBar': colorToHex(pinnedBar),
    if (eyebrow != null) 'eyebrow': eyebrow,
    'effects': effects.map((e) => e.name).toList(),
    'festive': festive,
    if (startsAt != null) 'startsAt': startsAt!.toUtc().toIso8601String(),
    if (endsAt != null) 'endsAt': endsAt!.toUtc().toIso8601String(),
  };

  /// Colour morph between two themes — tab switches animate through this.
  static StoreTheme lerp(StoreTheme a, StoreTheme b, double t) {
    if (t <= 0) return a;
    if (t >= 1) return b;
    Color l(Color x, Color y) => Color.lerp(x, y, t)!;
    return StoreTheme(
      id: b.id,
      baseId: b.baseId,
      name: b.name,
      header: [l(a.headerTop, b.headerTop), l(a.headerBottom, b.headerBottom)],
      onHeader: l(a.onHeader, b.onHeader),
      accent: l(a.accent, b.accent),
      onAccent: l(a.onAccent, b.onAccent),
      surface: l(a.surface, b.surface),
      onSurface: l(a.onSurface, b.onSurface),
      tag: l(a.tag, b.tag),
      onTag: l(a.onTag, b.onTag),
      panel: l(a.panel, b.panel),
      panelBorder: l(a.panelBorder, b.panelBorder),
      panelTitle: l(a.panelTitle, b.panelTitle),
      page: l(a.page, b.page),
      pinnedBar: l(a.pinnedBar, b.pinnedBar),
      eyebrow: t < 0.5 ? a.eyebrow : b.eyebrow,
      effects: t < 0.5 ? a.effects : b.effects,
      festive: t < 0.5 ? a.festive : b.festive,
    );
  }
}

class StoreThemeTween extends Tween<StoreTheme> {
  StoreThemeTween({super.begin, super.end});

  @override
  StoreTheme lerp(double t) => StoreTheme.lerp(begin!, end!, t);
}

/// Yearly window for a built-in festival, inclusive of both days.
class _YearlyWindow {
  final int fromMonth, fromDay, toMonth, toDay;
  const _YearlyWindow(this.fromMonth, this.fromDay, this.toMonth, this.toDay);

  bool contains(DateTime t) {
    final md = t.month * 100 + t.day;
    final from = fromMonth * 100 + fromDay;
    final to = toMonth * 100 + toDay;
    // Windows that cross New Year (Dec 29 → Jan 2) wrap around.
    return from <= to ? md >= from && md <= to : md >= from || md <= to;
  }
}

/// Admin greetings may say "{year}": the year that is starting in late
/// December (New Year), else the current year.
String greetingText(String text, DateTime now) =>
    text.replaceAll('{year}', '${now.month == 12 ? now.year + 1 : now.year}');

/// Built-in themes. The brand colours are the app's existing ones: CityCalls
/// dark + lime, ClapPro amber, HiGlow olive + gold.
abstract final class StoreThemes {
  static const classic = StoreTheme(
    id: 'classic',
    name: 'CityCalls',
    header: [Color(0xFF0B0B0B), Color(0xFF121212)],
    onHeader: Colors.white,
    accent: Color(0xFF8BD450),
    onAccent: Color(0xFF0F172A),
    surface: Color(0xFF1A1A1A),
    onSurface: Colors.white,
    tag: Color(0xFF8BD450),
    onTag: Color(0xFF0F172A),
    panel: Color(0xFFF2F9EA),
    panelBorder: Color(0xFF8BD450),
    panelTitle: Color(0xFF0F172A),
    page: Color(0xFFFFFFFF),
    pinnedBar: Color(0xFFFFFFFF),
  );

  static const clapPro = StoreTheme(
    id: 'clappro',
    name: 'ClapPro',
    header: [Color(0xFFFCC423), Color(0xFFFFD24D)],
    onHeader: Color(0xFF111827),
    accent: Color(0xFFFCC423),
    onAccent: Color(0xFF111827),
    surface: Color(0xFFFFF1C7),
    onSurface: Color(0xFF111827),
    tag: Color(0xFF111827),
    onTag: Color(0xFFFCC423),
    panel: Color(0xFFFFF7E0),
    panelBorder: Color(0xFFF0B400),
    panelTitle: Color(0xFF3B2A00),
    page: Color(0xFFFFFDF7),
    pinnedBar: Color(0xFFFFF8E6),
  );

  static const hiGlow = StoreTheme(
    id: 'higlow',
    name: 'HiGlow',
    header: [Color(0xFF0E1A0E), Color(0xFF152415)],
    onHeader: Color(0xFFF2EDE8),
    accent: Color(0xFFD4AF37),
    onAccent: Color(0xFF0E1A0E),
    surface: Color(0xFF1C301C),
    onSurface: Color(0xFFF2EDE8),
    tag: Color(0xFFD4AF37),
    onTag: Color(0xFF0E1A0E),
    panel: Color(0xFFF7F1E1),
    panelBorder: Color(0xFFD4AF37),
    panelTitle: Color(0xFF1E2B12),
    page: Color(0xFFFCFAF4),
    pinnedBar: Color(0xFFFBF7EC),
  );

  static const christmas = StoreTheme(
    id: 'christmas',
    name: 'Christmas',
    header: [Color(0xFF9E1018), Color(0xFF7C0A11)],
    onHeader: Colors.white,
    accent: Color(0xFFF4C553),
    onAccent: Color(0xFF4A0A0D),
    surface: Color(0xFF6B0A10),
    onSurface: Colors.white,
    tag: Color(0xFF1F7A34),
    onTag: Colors.white,
    panel: Color(0xFFFBEFD7),
    panelBorder: Color(0xFFC9962E),
    panelTitle: Color(0xFF6B0A10),
    page: Color(0xFFFFFFFF),
    pinnedBar: Color(0xFFFBF3E4),
    eyebrow: 'Merry Christmas',
    effects: [
      FestiveEffect.snow,
      FestiveEffect.fairyLights,
      FestiveEffect.stars,
    ],
    festive: true,
  );

  static const newYear = StoreTheme(
    id: 'newyear',
    name: 'New Year',
    header: [Color(0xFF0D0B2E), Color(0xFF2B1260)],
    onHeader: Colors.white,
    accent: Color(0xFFF7C948),
    onAccent: Color(0xFF1A1033),
    surface: Color(0xFF241552),
    onSurface: Colors.white,
    tag: Color(0xFFF7C948),
    onTag: Color(0xFF1A1033),
    panel: Color(0xFFF4F0FF),
    panelBorder: Color(0xFFE3B341),
    panelTitle: Color(0xFF2B1260),
    page: Color(0xFFFFFFFF),
    pinnedBar: Color(0xFFF6F3FF),
    eyebrow: 'Happy New Year',
    effects: [
      FestiveEffect.fireworks,
      FestiveEffect.confetti,
      FestiveEffect.stars,
    ],
    festive: true,
  );

  static const republicDay = StoreTheme(
    id: 'republicday',
    name: 'Republic Day',
    header: [Color(0xFF0B2F6B), Color(0xFF0A2458)],
    onHeader: Colors.white,
    accent: Color(0xFFFF9933),
    onAccent: Color(0xFF0B2F6B),
    surface: Color(0xFF123B80),
    onSurface: Colors.white,
    tag: Color(0xFF138808),
    onTag: Colors.white,
    panel: Color(0xFFFFF6EC),
    panelBorder: Color(0xFFFF9933),
    panelTitle: Color(0xFF0B2F6B),
    page: Color(0xFFFFFFFF),
    pinnedBar: Color(0xFFFFF8F0),
    eyebrow: 'Happy Republic Day',
    effects: [FestiveEffect.tricolor, FestiveEffect.sparkles],
    festive: true,
  );

  // Kites fill the Delhi sky on 15 August.
  static final independenceDay = republicDay.copyWith(
    id: 'independenceday',
    name: 'Independence Day',
    eyebrow: 'Happy Independence Day',
    effects: const [FestiveEffect.tricolor, FestiveEffect.kites],
  );

  static const diwali = StoreTheme(
    id: 'diwali',
    name: 'Diwali',
    header: [Color(0xFF4A0D02), Color(0xFF2E0701)],
    onHeader: Colors.white,
    accent: Color(0xFFFFB72B),
    onAccent: Color(0xFF3A0A00),
    surface: Color(0xFF5E1505),
    onSurface: Colors.white,
    tag: Color(0xFFFFB72B),
    onTag: Color(0xFF3A0A00),
    panel: Color(0xFFFFF4E0),
    panelBorder: Color(0xFFE39B1B),
    panelTitle: Color(0xFF5E1505),
    page: Color(0xFFFFFFFF),
    pinnedBar: Color(0xFFFFF6E8),
    eyebrow: 'Happy Diwali',
    effects: [
      FestiveEffect.fireworks,
      FestiveEffect.fairyLights,
      FestiveEffect.diyas,
    ],
    festive: true,
  );

  static const holi = StoreTheme(
    id: 'holi',
    name: 'Holi',
    header: [Color(0xFF7A1FA2), Color(0xFFC2185B)],
    onHeader: Colors.white,
    accent: Color(0xFFFFE14D),
    onAccent: Color(0xFF4A0F5E),
    surface: Color(0xFF8E2A9E),
    onSurface: Colors.white,
    tag: Color(0xFF00A86B),
    onTag: Colors.white,
    panel: Color(0xFFFFF0F7),
    panelBorder: Color(0xFFE040A0),
    panelTitle: Color(0xFF7A1FA2),
    page: Color(0xFFFFFFFF),
    pinnedBar: Color(0xFFFFF3FA),
    eyebrow: 'Happy Holi',
    effects: [FestiveEffect.gulal, FestiveEffect.confetti],
    festive: true,
  );

  static const sankranti = StoreTheme(
    id: 'sankranti',
    name: 'Makar Sankranti & Lohri',
    header: [Color(0xFF0E7AC4), Color(0xFF0A5C99)],
    onHeader: Colors.white,
    accent: Color(0xFFFFC83D),
    onAccent: Color(0xFF0A3F6B),
    surface: Color(0xFF0F6BAA),
    onSurface: Colors.white,
    tag: Color(0xFFE8452C),
    onTag: Colors.white,
    panel: Color(0xFFEAF6FF),
    panelBorder: Color(0xFFFFC83D),
    panelTitle: Color(0xFF0A4A80),
    page: Color(0xFFFFFFFF),
    pinnedBar: Color(0xFFF1F8FF),
    eyebrow: 'Happy Makar Sankranti',
    effects: [FestiveEffect.kites],
    festive: true,
  );

  static const eid = StoreTheme(
    id: 'eid',
    name: 'Eid',
    header: [Color(0xFF0B3D2E), Color(0xFF0F5A41)],
    onHeader: Colors.white,
    accent: Color(0xFFE9C46A),
    onAccent: Color(0xFF0B3D2E),
    surface: Color(0xFF12543F),
    onSurface: Colors.white,
    tag: Color(0xFFE9C46A),
    onTag: Color(0xFF0B3D2E),
    panel: Color(0xFFEEF7F1),
    panelBorder: Color(0xFFC9A44C),
    panelTitle: Color(0xFF0B3D2E),
    page: Color(0xFFFFFFFF),
    pinnedBar: Color(0xFFF2F9F5),
    eyebrow: 'Eid Mubarak',
    effects: [
      FestiveEffect.crescent,
      FestiveEffect.lanterns,
      FestiveEffect.stars,
    ],
    festive: true,
  );

  static const rakhi = StoreTheme(
    id: 'rakhi',
    name: 'Raksha Bandhan',
    header: [Color(0xFFC2185B), Color(0xFFE65100)],
    onHeader: Colors.white,
    accent: Color(0xFFFFD54F),
    onAccent: Color(0xFF5A0B2A),
    surface: Color(0xFFA3154D),
    onSurface: Colors.white,
    tag: Color(0xFFFFD54F),
    onTag: Color(0xFF5A0B2A),
    panel: Color(0xFFFFF1F5),
    panelBorder: Color(0xFFF06292),
    panelTitle: Color(0xFF8E1047),
    page: Color(0xFFFFFFFF),
    pinnedBar: Color(0xFFFFF5F8),
    eyebrow: 'Happy Raksha Bandhan',
    effects: [FestiveEffect.hearts, FestiveEffect.sparkles],
    festive: true,
  );

  static const janmashtami = StoreTheme(
    id: 'janmashtami',
    name: 'Janmashtami',
    header: [Color(0xFF0B2C5F), Color(0xFF0E5E7A)],
    onHeader: Colors.white,
    accent: Color(0xFFF2C14E),
    onAccent: Color(0xFF0B2C5F),
    surface: Color(0xFF12406E),
    onSurface: Colors.white,
    tag: Color(0xFF2BB673),
    onTag: Colors.white,
    panel: Color(0xFFEEF6FB),
    panelBorder: Color(0xFF2A9D8F),
    panelTitle: Color(0xFF0B2C5F),
    page: Color(0xFFFFFFFF),
    pinnedBar: Color(0xFFF2F8FC),
    eyebrow: 'Happy Janmashtami',
    effects: [FestiveEffect.stars, FestiveEffect.garland],
    festive: true,
  );

  static const ganesh = StoreTheme(
    id: 'ganesh',
    name: 'Ganesh Chaturthi',
    header: [Color(0xFFB3261E), Color(0xFFE8590C)],
    onHeader: Colors.white,
    accent: Color(0xFFFFD23F),
    onAccent: Color(0xFF5C1008),
    surface: Color(0xFF9C2018),
    onSurface: Colors.white,
    tag: Color(0xFFFFD23F),
    onTag: Color(0xFF5C1008),
    panel: Color(0xFFFFF4E6),
    panelBorder: Color(0xFFF08C00),
    panelTitle: Color(0xFF9C2018),
    page: Color(0xFFFFFFFF),
    pinnedBar: Color(0xFFFFF7EC),
    eyebrow: 'Ganpati Bappa Morya',
    effects: [FestiveEffect.petals, FestiveEffect.garland],
    festive: true,
  );

  static const onam = StoreTheme(
    id: 'onam',
    name: 'Onam',
    header: [Color(0xFF1B5E20), Color(0xFF2E7D32)],
    onHeader: Colors.white,
    accent: Color(0xFFFFC107),
    onAccent: Color(0xFF1B3A10),
    surface: Color(0xFF256C2A),
    onSurface: Colors.white,
    tag: Color(0xFFFF8F00),
    onTag: Colors.white,
    panel: Color(0xFFFFFBEA),
    panelBorder: Color(0xFFF9A825),
    panelTitle: Color(0xFF1B5E20),
    page: Color(0xFFFFFFFF),
    pinnedBar: Color(0xFFFFFCEF),
    eyebrow: 'Happy Onam',
    effects: [FestiveEffect.petals, FestiveEffect.garland],
    festive: true,
  );

  static const navratri = StoreTheme(
    id: 'navratri',
    name: 'Navratri & Dussehra',
    header: [Color(0xFF6A1B9A), Color(0xFFAD1457)],
    onHeader: Colors.white,
    accent: Color(0xFFFFB300),
    onAccent: Color(0xFF3E0A4F),
    surface: Color(0xFF7B1FA2),
    onSurface: Colors.white,
    tag: Color(0xFFFFB300),
    onTag: Color(0xFF3E0A4F),
    panel: Color(0xFFFCF0FA),
    panelBorder: Color(0xFFD81B60),
    panelTitle: Color(0xFF6A1B9A),
    page: Color(0xFFFFFFFF),
    pinnedBar: Color(0xFFFDF4FB),
    eyebrow: 'Happy Navratri',
    effects: [FestiveEffect.garland, FestiveEffect.sparkles],
    festive: true,
  );

  static final all = <StoreTheme>[
    classic,
    clapPro,
    hiGlow,
    christmas,
    newYear,
    republicDay,
    independenceDay,
    diwali,
    holi,
    sankranti,
    eid,
    rakhi,
    janmashtami,
    ganesh,
    onam,
    navratri,
  ];

  static StoreTheme? byId(String id) {
    final key = id.toLowerCase();
    for (final t in all) {
      if (t.id == key) return t;
    }
    return null;
  }

  // Fixed-date festivals switch on by themselves every year. Diwali, Holi,
  // Eid, Rakhi, Janmashtami, Ganesh Chaturthi, Onam and Navratri move with
  // the lunar calendar, so they only run when the admin schedules them
  // (admin → App Themes → Festival calendar).
  static final _yearly = <(StoreTheme, _YearlyWindow)>[
    (christmas, const _YearlyWindow(12, 18, 12, 26)),
    (newYear, const _YearlyWindow(12, 29, 1, 2)),
    // Lohri 13/14 Jan, Sankranti & Pongal 14/15 Jan — solar, so fixed.
    (sankranti, const _YearlyWindow(1, 13, 1, 16)),
    (republicDay, const _YearlyWindow(1, 23, 1, 27)),
    (independenceDay, const _YearlyWindow(8, 12, 8, 16)),
  ];

  /// The built-in festival running on [t], if any. New Year's greeting names
  /// the year that is starting.
  static StoreTheme? festiveOn(DateTime t) {
    for (final (theme, window) in _yearly) {
      if (!window.contains(t)) continue;
      if (theme.id == newYear.id) {
        final year = t.month == 12 ? t.year + 1 : t.year;
        return theme.copyWith(eyebrow: 'Happy New Year $year');
      }
      return theme;
    }
    return null;
  }
}
