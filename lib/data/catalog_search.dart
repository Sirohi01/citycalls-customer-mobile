import '../models/catalog_models.dart';
import '../storefront/store_defaults.dart' show StoreBrands;

final _wordBoundary = RegExp(r'[^\p{L}\p{M}\p{N}]+', unicode: true);
final _camelCaseBoundary = RegExp(r'([a-z])([A-Z])');
final _saloon = RegExp(r'\bsaloons?\b');
final _ac = RegExp(r'\ba\s+c\b');

final _airConditioner = RegExp(r'\bair\s+condition(er|ers|ing|ed)?\b');

/// Short words people type in full (AC, RO, TV…). They match whole words
/// only, so "ac" finds AC services and not "acne" or "accessories".
const _wholeWordTerms = {'ac', 'ro', 'tv', 'pc', 'led', 'lcd', 'cctv', 'dth', 'ups'};

bool wholeWordOnly(String term) => term.length < 2 || _wholeWordTerms.contains(term);

/// Lower-case search words of [text]. "Air conditioner" also reads as "ac".
List<String> searchWords(String text) => _words(text);

List<String> _words(String text) => text
    .replaceAllMapped(_camelCaseBoundary, (match) => '${match[1]} ${match[2]}')
    .toLowerCase()
    .replaceAll(_wordBoundary, ' ')
    .replaceAll(_saloon, 'salon')
    .replaceAll(_ac, 'ac')
    .replaceAllMapped(_airConditioner, (match) => 'ac ${match[0]}')
    .split(' ')
    .where((word) => word.isNotEmpty)
    .toList();

class CatalogSearch {
  CatalogSearch(String query) : _terms = _words(query);

  final List<String> _terms;

  bool get isEmpty => _terms.isEmpty;

  List<ServiceCategory> matchingCategories(List<ServiceCategory> categories) {
    if (isEmpty) return const [];
    return _ranked(categories, _masterScore, (category) => category.label);
  }

  List<Service> matchingServices(
    List<Service> services, {
    required List<ServiceCategory> categories,
    required List<ServiceCategory> productTypes,
  }) {
    if (isEmpty) return services;
    final categoryScores = {
      for (final category in categories) category.id: _masterScore(category),
    };
    final productsById = {for (final type in productTypes) type.id: type};

    return _ranked(services, (service) {
      final title = _words(service.name);
      final titleScore = _phraseScore(title);
      if (titleScore > 0) return 60 + titleScore;

      final products = <String, ServiceCategory>{};
      for (final id in service.applicableProductTypeIds) {
        var type = productsById[id];
        while (type != null && !products.containsKey(type.id)) {
          products[type.id] = type;
          type = productsById[type.parentId];
        }
      }
      final productScores = products.values.map(_masterScore);
      final bestProductScore = productScores.fold(
        0,
        (best, score) => score > best ? score : best,
      );
      if (bestProductScore > 0) return 50 + bestProductScore;

      final categoryScore = categoryScores[service.categoryId] ?? 0;
      if (categoryScore > 0) return 40 + categoryScore;

      // Accept reordered title words once they are fully typed.
      if (_terms.every((term) => title.any((word) => _sameWord(word, term)))) {
        return 30;
      }
      // Join a real appliance link with the title for "washing machine pcb".
      final missingTitleWords = _terms
          .where((term) => !title.any((word) => wholeWordOnly(term)
              ? _sameWord(word, term)
              : word.startsWith(term)))
          .toList();
      if (missingTitleWords.isNotEmpty &&
          missingTitleWords.length < _terms.length) {
        final productWords = {
          for (final type in products.values) ..._words(type.label),
        };
        if (missingTitleWords.every(productWords.contains)) return 20;
      }

      return _phraseScore(
        _words(service.description ?? ''),
        allowPartial: false,
      );
    }, (service) => service.name);
  }

  int _masterScore(ServiceCategory entry) {
    // Brand categories answer to their brand too ("clappro" finds Help Now).
    final brand = StoreBrands.brandFor(entry.label);
    final labelWords = _words(
      brand == null ? entry.label : '${StoreBrands.label(brand)} ${entry.label}',
    );
    final label = _phraseScore(labelWords);
    if (label == 0 &&
        _terms.length == 1 &&
        !wholeWordOnly(_terms.single) &&
        labelWords.join().startsWith(_terms.single)) {
      return 1;
    }
    return label > 0 ? label + 1 : _phraseScore(_words(entry.key ?? ''));
  }

  int _phraseScore(List<String> words, {bool allowPartial = true}) {
    var best = 0;
    for (var start = 0; start + _terms.length <= words.length; start++) {
      var matched = true;
      var exact = true;
      for (var index = 0; index < _terms.length; index++) {
        final word = words[start + index];
        final term = _terms[index];
        if (_sameWord(word, term)) continue;
        exact = false;
        final canPrefix = allowPartial &&
            !wholeWordOnly(term) &&
            (index == _terms.length - 1 || term.length >= 3);
        if (!canPrefix ||
            !(word.startsWith(term) ||
                (word == 'salon' && 'saloon'.startsWith(term)))) {
          matched = false;
          break;
        }
      }
      if (matched) {
        if (exact) return words.length == _terms.length ? 3 : 2;
        best = 1;
      }
    }
    return best;
  }
}

bool _sameWord(String word, String term) =>
    word == term || word == '${term}s' || term == '${word}s';

List<T> _ranked<T>(
  List<T> items,
  int Function(T) score,
  String Function(T) label,
) {
  final matches = <({T item, int score, String label})>[];
  for (final item in items) {
    final rank = score(item);
    if (rank > 0) {
      matches.add((item: item, score: rank, label: label(item).toLowerCase()));
    }
  }
  matches.sort((a, b) {
    final relevance = b.score.compareTo(a.score);
    return relevance != 0 ? relevance : a.label.compareTo(b.label);
  });
  return [for (final match in matches) match.item];
}
