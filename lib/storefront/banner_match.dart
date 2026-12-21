import '../models/catalog_models.dart';
import 'store_defaults.dart';

/// Where a tapped admin banner leads when the admin didn't link a service.
sealed class BannerTarget {
  const BannerTarget();
}

class BannerService extends BannerTarget {
  final Service service;
  const BannerService(this.service);
}

class BannerCategory extends BannerTarget {
  final String categoryId;
  const BannerCategory(this.categoryId);
}

// Marketing words that say nothing about which service is meant.
const _stopWords = {
  'a',
  'an',
  'the',
  'and',
  'or',
  'for',
  'at',
  'of',
  'on',
  'in',
  'to',
  'up',
  'upto',
  'with',
  'your',
  'our',
  'get',
  'now',
  'book',
  'flat',
  'off',
  'save',
  'extra',
  'limited',
  'offer',
  'offers',
  'deal',
  'deals',
  'sale',
  'special',
  'best',
  'top',
  'new',
  'all',
  'any',
  'rs',
  'service',
  'services',
  'today',
};

// Words that only name a whole brand ("Flat 20% off on Salon Services").
const _brandWords = {
  'salon',
  'beauty',
  'bliss',
  'higlow',
  'glow',
  'help',
  'helper',
  'helpers',
  'clappro',
  'clap',
  'pro',
  'home',
  'care',
};

List<String> _words(String text) => text
    .toLowerCase()
    .replaceAll('saloon', 'salon')
    .split(RegExp(r'[^a-z0-9]+'))
    .where((w) => w.length >= 2 && !RegExp(r'^\d+$').hasMatch(w))
    .toList();

// Short words must match whole ("ac" is not "acne"); longer ones match a
// word's start either way ("facial" ~ "facials", "cleaning" ~ "clean").
bool _same(String token, String word) {
  if (token.length <= 2) return word == token;
  return word.startsWith(token) ||
      (word.length >= 3 &&
          token.length > word.length &&
          token.startsWith(word));
}

bool _hits(String token, List<String> words) =>
    words.any((w) => _same(token, w));

/// Picks the service (or, for a general offer, the category) a banner's
/// title talks about: "AC Service & Repair" → AC Repair & Service,
/// "Kitchen Chimney Service" → Chimney Repair, "Flat 20% off on Home
/// Cleaning" → the Home Cleaning category, "…on Salon Services" → [home].
///
/// [pool] is every service the banner may point at (the tab's category, or
/// all of them on the All tab); [home] is that tab's own category.
BannerTarget? matchBanner(
  String title, {
  required List<Service> pool,
  required List<ServiceCategory> categories,
  ServiceCategory? home,
}) {
  final tokens = {
    for (final w in _words(title))
      if (!_stopWords.contains(w)) w,
  }.toList();
  if (tokens.isEmpty) return home == null ? null : BannerCategory(home.id);

  // The title is a category's own name ("Home Cleaning").
  for (final c in categories) {
    final label = _words(c.label)
        .where((w) => !_stopWords.contains(w))
        .toList();
    if (label.isEmpty) continue;
    if (tokens.every((t) => _hits(t, label)) &&
        label.every((w) => tokens.any((t) => _same(t, w)))) {
      return BannerCategory(c.id);
    }
  }
  // Only brand words ("Salon Services", "Beauty Services").
  if (tokens.every(_brandWords.contains)) {
    return home == null ? null : BannerCategory(home.id);
  }

  final names = [for (final s in pool) _words(s.name)];
  final df = {
    for (final t in tokens) t: names.where((n) => _hits(t, n)).length,
  };
  final useful = tokens.where((t) => df[t]! > 0).toList();
  if (useful.isEmpty) return home == null ? null : BannerCategory(home.id);

  // Rare words weigh more ("chimney" beats "kitchen"); a name that has every
  // useful word wins outright; then the shorter, more exact name.
  Service? best;
  var bestScore = 0.0;
  for (var i = 0; i < pool.length; i++) {
    final matched = useful.where((t) => _hits(t, names[i])).toList();
    if (matched.isEmpty) continue;
    var score = matched.fold<double>(0, (sum, t) => sum + 1 / df[t]!);
    if (matched.length == useful.length) score += 100;
    final better =
        score > bestScore ||
        (score == bestScore &&
            best != null &&
            pool[i].name.length < best.name.length);
    if (better) {
      best = pool[i];
      bestScore = score;
    }
  }
  return best == null ? null : BannerService(best);
}

/// The category a banner list belongs to: a brand tab's category, else none.
ServiceCategory? bannerHomeCategory(
  String? brand,
  List<ServiceCategory> categories,
) {
  if (brand == null) return null;
  return categories
      .where((c) => StoreBrands.brandFor(c.label) == brand)
      .firstOrNull;
}
