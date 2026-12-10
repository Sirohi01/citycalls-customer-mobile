import 'package:citycalls_customer/models/booking_models.dart';
import 'package:citycalls_customer/models/catalog_models.dart';
import 'package:citycalls_customer/providers/booking_providers.dart';
import 'package:citycalls_customer/screens/booking/product_select_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final types = [
    ServiceCategory(id: 'ac', label: 'Split AC', key: 'SPLIT_AC'),
    ServiceCategory(id: 'microwave', label: 'Microwave Oven'),
  ];

  test('legacy AC and microwave services resolve different master types', () {
    expect(legacyApplianceTypeIds('AC Service', types), ['ac']);
    expect(legacyApplianceTypeIds('Microwave Oven Repair', types), [
      'microwave',
    ]);
    expect(legacyApplianceTypeIds('Unmapped Appliance Repair', types), isEmpty);
  });

  testWidgets('AC booking filters saved appliances and add appliance options', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(550, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          customerProductsProvider.overrideWith(
            (ref) async => [
              CustomerProductSummary(
                id: '1',
                brandLabel: 'Brand',
                productTypeLabel: 'Split AC',
                productTypeId: 'ac',
              ),
              CustomerProductSummary(
                id: '2',
                brandLabel: 'Brand',
                productTypeLabel: 'Microwave Oven',
                productTypeId: 'microwave',
              ),
            ],
          ),
          productTypesProvider.overrideWith((ref) async => types),
          brandsProvider.overrideWith(
            (ref) async => [ServiceCategory(id: 'brand', label: 'Brand')],
          ),
        ],
        child: MaterialApp(
          home: ProductSelectScreen(
            draft: BookingDraft(
              serviceId: 'service',
              serviceName: 'AC Service',
              pinCode: '110001',
              applicableProductTypeIds: ['ac'],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Brand Split AC'), findsOneWidget);
    expect(find.textContaining('Microwave'), findsNothing);
    await tester.tap(find.text('Add a new appliance'));
    await tester.pumpAndSettle();
    final dropdown = tester.widget<DropdownButton<String>>(
      find.byType(DropdownButton<String>).first,
    );
    expect(dropdown.items!.map((item) => item.value), ['ac']);
  });
}
