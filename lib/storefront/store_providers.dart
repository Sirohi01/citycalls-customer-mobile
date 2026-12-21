import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../data/catalog_search.dart' show searchWords, wholeWordOnly;
import '../models/catalog_models.dart';
import '../providers/auth_providers.dart';
import '../providers/catalog_providers.dart';
import 'store_defaults.dart';
import 'store_layout.dart';
import 'store_theme.dart';

/// Read the storefront (themes, festival schedule, tabs, sections, payment
/// options) from admin → Customer App. On by default; a build can opt out to
/// use only the built-in storefront:
///   flutter run --dart-define=REMOTE_STOREFRONT=false
const remoteStorefrontEnabled =
    bool.fromEnvironment('REMOTE_STOREFRONT', defaultValue: true);

/// QA / preview: force a theme for the All tab, e.g.
///   flutter run --dart-define=STORE_THEME=christmas
const _forcedThemeId = String.fromEnvironment('STORE_THEME');

const _storefrontPath = '/public/customer-app/storefront';
const _cacheKey = 'citycalls_storefront_v1';

class StorefrontRepository {
  final Ref _ref;
  final FlutterSecureStorage _storage;
  StorefrontRepository(this._ref, {FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  /// The last storefront the server sent, so the app opens on the admin's
  /// look straight away (even offline) while it checks for a newer one.
  Future<StorefrontLayout?> cached() async {
    try {
      final raw = await _storage.read(key: _cacheKey);
      if (raw == null) return null;
      final data = jsonDecode(raw);
      if (data is! Map<String, dynamic>) return null;
      return StorefrontLayout.fromJson(data, fallback: defaultStorefront);
    } catch (_) {
      return null;
    }
  }

  Future<StorefrontLayout?> fetch() async {
    final client = _ref.read(catalogApiClientProvider);
    final res = await client.dio.get(_storefrontPath);
    final data = res.data is Map ? res.data['data'] : null;
    if (data is! Map<String, dynamic>) return null;
    // Uploaded pictures come back as server paths ("/uploads/…").
    final resolved = _resolveImages(data, client.resolveUrl) as Map<String, dynamic>;
    unawaited(_storage
        .write(key: _cacheKey, value: jsonEncode(resolved))
        .catchError((_) {}));
    return StorefrontLayout.fromJson(resolved, fallback: defaultStorefront);
  }

  static Object? _resolveImages(Object? node, String Function(String) resolve) {
    if (node is Map) {
      return <String, dynamic>{
        for (final e in node.entries)
          e.key.toString(): e.key == 'image' && e.value is String && (e.value as String).startsWith('/')
              ? resolve(e.value as String)
              : _resolveImages(e.value, resolve),
      };
    }
    if (node is List) return node.map((n) => _resolveImages(n, resolve)).toList();
    return node;
  }
}

final storefrontRepositoryProvider =
    Provider<StorefrontRepository>((ref) => StorefrontRepository(ref));

final _cachedStorefrontProvider = FutureProvider<StorefrontLayout?>((ref) async {
  if (!remoteStorefrontEnabled) return null;
  return ref.watch(storefrontRepositoryProvider).cached();
});

final _remoteStorefrontProvider = FutureProvider<StorefrontLayout?>((ref) async {
  if (!remoteStorefrontEnabled) return null;
  try {
    return await ref.watch(storefrontRepositoryProvider).fetch();
  } catch (_) {
    // A server hiccup must never blank the home screen: keep what we have.
    return null;
  }
});

/// The layout on screen: the server's fresh copy once it answers, else the
/// copy saved last time, else the built-in one — the first frame never waits
/// on the network, and theme changes morph in smoothly.
final storefrontLayoutProvider = Provider<StorefrontLayout>((ref) {
  return ref.watch(_remoteStorefrontProvider).valueOrNull ??
      ref.watch(_cachedStorefrontProvider).valueOrNull ??
      defaultStorefront;
});

/// Pull-to-refresh / app resume: ask the server again.
void refreshStorefront(WidgetRef ref) => ref.invalidate(_remoteStorefrontProvider);

/// How fixed-price bookings may be paid, as set in the admin panel.
final checkoutOptionsProvider = Provider<CheckoutOptions>(
    (ref) => ref.watch(storefrontLayoutProvider).checkout);

/// "Now" for festival scheduling; the preview gallery overrides it.
final storeClockProvider = Provider<DateTime>((ref) => DateTime.now());

/// Theme id forced from outside (dart-define or preview), if any.
final forcedStoreThemeProvider = Provider<String?>(
    (ref) => _forcedThemeId.isEmpty ? null : _forcedThemeId);

/// The festival theme dressing the All tab right now, if any.
final activeFestivalProvider = Provider<StoreTheme?>((ref) {
  final layout = ref.watch(storefrontLayoutProvider);
  final forced = ref.watch(forcedStoreThemeProvider);
  if (forced != null) {
    final theme = layout.themes[forced] ?? StoreThemes.byId(forced);
    if (theme != null && theme.id != StoreThemes.classic.id) return theme;
    if (theme != null) return null;
  }
  final now = ref.watch(storeClockProvider);
  for (final f in layout.festivals) {
    if (f.isLiveAt(now)) return f;
  }
  return layout.autoFestivals ? StoreThemes.festiveOn(now) : null;
});

final selectedStoreTabProvider =
    StateProvider<String>((ref) => StoreBrands.all);

/// Tabs on screen: the layout's fixed tabs, then (optionally) one per live
/// catalog category that doesn't already belong to a brand tab.
final storeTabsProvider = Provider<List<StoreTab>>((ref) {
  final layout = ref.watch(storefrontLayoutProvider);
  final tabs = [...layout.tabs];
  if (!layout.autoCategoryTabs) return tabs;
  final categories =
      ref.watch(serviceCategoriesProvider).valueOrNull ?? const [];
  for (final c in categories) {
    if (StoreBrands.brandFor(c.label) != null) continue;
    final id = 'cat:${c.id}';
    if (tabs.any((t) => t.id == id)) continue;
    tabs.add(StoreTab(
      id: id,
      label: c.label,
      icon: c.label,
      kind: StoreTabKind.category,
      themeId: StoreThemes.classic.id,
      headline: c.label,
      categoryId: c.id,
      sections: categoryTabSections(c.label.toLowerCase()),
    ));
  }
  return tabs;
});

final currentStoreTabProvider = Provider<StoreTab>((ref) {
  final tabs = ref.watch(storeTabsProvider);
  final id = ref.watch(selectedStoreTabProvider);
  return tabs.where((t) => t.id == id).firstOrNull ?? tabs.first;
});

/// Theme for a tab: the All tab wears the live festival theme, if any.
StoreTheme themeForTab(Ref ref, StoreTab tab) {
  final layout = ref.watch(storefrontLayoutProvider);
  if (tab.kind == StoreTabKind.all) {
    final festival = ref.watch(activeFestivalProvider);
    if (festival != null) return festival;
  }
  return layout.theme(tab.themeId);
}

final currentStoreThemeProvider = Provider<StoreTheme>((ref) {
  return themeForTab(ref, ref.watch(currentStoreTabProvider));
});

// ---------------------------------------------------------------------------
// Catalog lookups by keyword
// ---------------------------------------------------------------------------

/// The category a list of label keywords points at. Keywords are tried in
/// order, so 'washing,appliance' prefers a Washing Machine category and
/// falls back to Appliances. A keyword matches the start of any word in the
/// label (so 'ac' finds "AC Repair" but not "Replacement"), or a phrase.
ServiceCategory? matchCategory(
    List<ServiceCategory> categories, List<String> keywords) {
  for (final raw in keywords) {
    final k = raw.trim().toLowerCase();
    if (k.isEmpty) continue;
    for (final c in categories) {
      final label = c.label.toLowerCase();
      if (k.contains(' ')) {
        if (label.contains(k)) return c;
        continue;
      }
      // "ac" is a whole word (never "acne"); "Air Conditioner" counts as AC.
      final words = searchWords(c.label);
      if (words.any((w) => wholeWordOnly(k) ? w == k : w.startsWith(k))) {
        return c;
      }
    }
  }
  return null;
}

/// Keyword list (joined with ',') → category, or null while loading / none.
final categoryByKeywordsProvider =
    Provider.family<ServiceCategory?, String>((ref, keywords) {
  final categories =
      ref.watch(serviceCategoriesProvider).valueOrNull ?? const [];
  return matchCategory(categories, keywords.split(','));
});

// ---------------------------------------------------------------------------
// Recently viewed services ("Continue browsing")
// ---------------------------------------------------------------------------

class RecentView {
  final String serviceId;
  final DateTime at;
  const RecentView(this.serviceId, this.at);

  Map<String, dynamic> toJson() =>
      {'id': serviceId, 'at': at.toUtc().toIso8601String()};

  static RecentView? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'] as String?;
    final at = DateTime.tryParse(json['at'] as String? ?? '');
    return id == null || at == null ? null : RecentView(id, at.toLocal());
  }
}

const _recentKey = 'citycalls_recent_services';
const _recentMax = 10;

class RecentlyViewedNotifier extends StateNotifier<List<RecentView>> {
  RecentlyViewedNotifier({
    FlutterSecureStorage? storage,
    bool load = true,
    List<RecentView> initial = const [],
  })  : _storage = storage ?? const FlutterSecureStorage(),
        super(initial) {
    if (load) _load();
  }

  final FlutterSecureStorage _storage;

  Future<void> _load() async {
    try {
      final raw = await _storage.read(key: _recentKey);
      if (raw == null || !mounted) return;
      state = (jsonDecode(raw) as List)
          .map(RecentView.fromJson)
          .whereType<RecentView>()
          .toList();
    } catch (_) {
      // Unreadable history is just empty history.
    }
  }

  Future<void> record(String serviceId) async {
    state = [
      RecentView(serviceId, DateTime.now()),
      ...state.where((v) => v.serviceId != serviceId),
    ].take(_recentMax).toList();
    await _save();
  }

  Future<void> remove(String serviceId) async {
    state = state.where((v) => v.serviceId != serviceId).toList();
    await _save();
  }

  Future<void> clear() async {
    state = const [];
    try {
      await _storage.delete(key: _recentKey);
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      await _storage.write(
          key: _recentKey,
          value: jsonEncode(state.map((v) => v.toJson()).toList()));
    } catch (_) {}
  }
}

final recentlyViewedProvider =
    StateNotifierProvider<RecentlyViewedNotifier, List<RecentView>>(
        (ref) => RecentlyViewedNotifier());

/// "2 days ago" style label for the Continue browsing cards.
String timeAgo(DateTime at, DateTime now) {
  final d = now.difference(at);
  if (d.inMinutes < 1) return 'Just now';
  if (d.inMinutes < 60) return '${d.inMinutes} min ago';
  if (d.inHours < 24) return '${d.inHours} hr ago';
  if (d.inDays == 1) return 'Yesterday';
  if (d.inDays < 7) return '${d.inDays} days ago';
  final weeks = d.inDays ~/ 7;
  return weeks == 1 ? '1 week ago' : '$weeks weeks ago';
}

// ---------------------------------------------------------------------------
// Service pages wear their brand's look
// ---------------------------------------------------------------------------

/// The brand (ClapPro / HiGlow, null for CityCalls) a service's category
/// belongs to, and that brand tab's theme as set in admin. Festival themes
/// stay on the home page; service pages keep the everyday brand colours.
final serviceLookProvider =
    Provider.family<({StoreTheme theme, String? brand}), String?>(
        (ref, categoryId) {
  final layout = ref.watch(storefrontLayoutProvider);
  final categories =
      ref.watch(serviceCategoriesProvider).valueOrNull ?? const [];
  final category = categoryId == null
      ? null
      : categories.where((c) => c.id == categoryId).firstOrNull;
  final brand = category == null ? null : StoreBrands.brandFor(category.label);
  final tab =
      layout.tabs.where((t) => t.id == (brand ?? StoreBrands.all)).firstOrNull;
  final fallback = brand == StoreBrands.clapPro
      ? StoreThemes.clapPro.id
      : brand == StoreBrands.hiGlow
          ? StoreThemes.hiGlow.id
          : StoreThemes.classic.id;
  return (theme: layout.theme(tab?.themeId ?? fallback), brand: brand);
});
