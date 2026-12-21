import 'package:citycalls_customer/data/catalog_search.dart';
import 'package:citycalls_customer/models/catalog_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final appliances = ServiceCategory(
    id: 'appliances',
    label: 'Home Appliances',
    key: 'HOME_APPLIANCES',
  );
  final categories = [
    appliances,
    ServiceCategory(id: 'cleaning', label: 'Home Cleaning'),
    ServiceCategory(id: 'beauty', label: 'Beauty Saloon'),
    ServiceCategory(id: 'help', label: 'HelpNow'),
  ];
  final products = [
    ServiceCategory(id: 'washer', label: 'Washing Machine'),
    ServiceCategory(id: 'front', label: 'Front Load', parentId: 'washer'),
  ];
  final services = [
    _service(
      'ingredient-prep',
      'Ingredient Preparation',
      'help',
      description: 'Washing vegetables and making mixes.',
    ),
    _service('laundry', 'Clothes Sorting & Machine Washing', 'help'),
    _service('clean', 'Clean appliance exteriors', 'cleaning'),
    _service('pcb', 'PCB Repair', 'appliances', products: ['front']),
    _service('washer-repair', 'Washing Machine Repair', 'appliances'),
  ];

  List<String> matchingServices(String query) {
    return CatalogSearch(query)
        .matchingServices(
          services,
          categories: categories,
          productTypes: products,
        )
        .map((service) => service.id)
        .toList();
  }

  test('searches category and service links using the category ID', () {
    final matches = CatalogSearch('home appli').matchingCategories(categories);
    expect(matches.map((category) => category.id), ['appliances']);
    expect(matchingServices('home appli'), ['pcb', 'washer-repair']);
  });

  test('ranks appliance repair above unrelated description fragments', () {
    expect(matchingServices(' washing ma '), ['washer-repair', 'pcb']);
    expect(matchingServices('washing machine pcb'), ['pcb']);
    expect(matchingServices('WASHING-MACHINE'), [
      'washer-repair',
      'pcb',
      'laundry',
    ]);
  });

  test('recognizes category aliases and spoken spacing', () {
    expect(
      CatalogSearch('beauty salon').matchingCategories(categories).single.id,
      'beauty',
    );
    expect(
      CatalogSearch('help n').matchingCategories(categories).single.id,
      'help',
    );
    expect(
      CatalogSearch('helpnow').matchingCategories(categories).single.id,
      'help',
    );
  });

  test('handles empty and unmatched searches', () {
    expect(matchingServices('  ... '), services.map((service) => service.id));
    expect(matchingServices('unlisted service'), isEmpty);
  });

  test('"ac" finds AC services, never acne or accessories', () {
    final cats = [
      ServiceCategory(id: 'ac', label: 'Air Conditioner'),
      ServiceCategory(id: 'skin', label: 'Acne & Skin Care'),
    ];
    final list = [
      _service('ac-repair', 'AC Repair', 'ac'),
      _service('split', 'Split air conditioner service', 'ac'),
      _service('acne', 'Acne Facial', 'skin'),
      _service('acc', 'Accessories fitting', 'skin'),
    ];
    final found = CatalogSearch('ac')
        .matchingServices(list, categories: cats, productTypes: const [])
        .map((s) => s.id)
        .toList();
    expect(found, containsAll(['ac-repair', 'split']));
    expect(found, isNot(contains('acne')));
    expect(found, isNot(contains('acc')));
    expect(CatalogSearch('ac').matchingCategories(cats).map((c) => c.id), [
      'ac',
    ]);
    // Longer words still match while typing.
    expect(CatalogSearch('acn').matchingCategories(cats).map((c) => c.id), [
      'skin',
    ]);
  });
}

Service _service(
  String id,
  String name,
  String categoryId, {
  String? description,
  List<String> products = const [],
}) {
  return Service(
    id: id,
    name: name,
    description: description,
    categoryId: categoryId,
    applicableProductTypeIds: products,
    pricing: ServicePricing(
      basePrice: 0,
      visitingCharge: 0,
      inspectionCharge: 0,
    ),
    expectedDurationMinutes: 60,
    warrantyPeriodDays: 0,
  );
}
