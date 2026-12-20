import 'dart:async';

import 'package:citycalls_customer/data/api_client.dart';
import 'package:citycalls_customer/data/booking_repository.dart';
import 'package:citycalls_customer/models/booking_models.dart';
import 'package:citycalls_customer/data/geo_repository.dart';
import 'package:citycalls_customer/models/geo_models.dart';
import 'package:citycalls_customer/providers/geo_providers.dart';
import 'package:citycalls_customer/models/catalog_models.dart';
import 'package:citycalls_customer/models/customer_models.dart';
import 'package:citycalls_customer/providers/customer_providers.dart';
import 'package:citycalls_customer/providers/booking_providers.dart';
import 'package:citycalls_customer/screens/booking/booking_review_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Geo extends GeoRepository {
  _Geo() : super(ApiClient(baseUrl: 'https://test.invalid'));

  @override
  Future<PincodeArea?> lookupPincode(String pinCode) async => null;
}

class _Quotes extends BookingRepository {
  final Future<Map<String, dynamic>> Function(BookingDraft) load;
  _Quotes(this.load, ApiClient client, this.onAddAddress)
    : super(client, catalogClient: client);
  final void Function(AddressDraft)? onAddAddress;
  @override
  Future<void> addAddress(String customerId, AddressDraft address) async {
    onAddAddress?.call(address);
  }

  @override
  Future<Map<String, dynamic>> quote(BookingDraft draft) => load(draft);
}

BookingDraft draft(String mode) => BookingDraft(
  serviceId: 'service',
  serviceName: 'Household service',
  pinCode: '110001',
  hasProductStep: false,
  pricingMode: mode,
  unitPrice: 200,
  address: AddressDraft(
    line1: 'Test address',
    city: 'Delhi',
    state: 'Delhi',
    pinCode: '110001',
  ),
);

Customer _profile(List<CustomerAddress> addresses) => Customer(
  id: 'customer1',
  name: 'Test customer',
  addresses: addresses,
  consent: {},
);

CustomerAddress _savedAddress(String label, String street, String pin) =>
    CustomerAddress(
      id: street,
      label: label,
      line1: street,
      city: 'Delhi',
      state: 'Delhi',
      pinCode: pin,
      isDefault: false,
    );

void main() {
  Widget screen(
    BookingDraft d,
    Future<Map<String, dynamic>> Function(BookingDraft) load, {
    List<Override> overrides = const [],
    void Function(AddressDraft)? onAddAddress,
  }) => ProviderScope(
    overrides: [
      ...overrides,
      bookingRepositoryProvider.overrideWithValue(
        _Quotes(load, ApiClient(baseUrl: 'https://test.invalid'), onAddAddress),
      ),
    ],
    child: MaterialApp(home: BookingReviewScreen(draft: d)),
  );

  testWidgets('cannot confirm while authoritative price is loading', (
    tester,
  ) async {
    final quote = Completer<Map<String, dynamic>>();
    await tester.pumpWidget(screen(draft('FIXED'), (_) => quote.future));
    expect(
      tester
          .widget<FilledButton>(
            find.byWidgetPredicate((w) => w is FilledButton),
          )
          .onPressed,
      isNull,
    );
    quote.complete({'total': 399});
    await tester.pumpAndSettle();
    expect(find.text('₹399'), findsWidgets);
    expect(find.text('Pay ₹399 & book'), findsOneWidget);
    expect(find.text('Visiting charge'), findsOneWidget);
    expect(find.text('Booked hours'), findsNothing);
    expect(
      tester
          .widget<FilledButton>(
            find.byWidgetPredicate((w) => w is FilledButton),
          )
          .onPressed,
      isNotNull,
    );
  });

  testWidgets(
    'review keeps the hourly plan and saves address edits without re-quoting',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final plans = <int>[];
      final booking = draft('HOURLY').copyWith(
        hours: 3,
        scheduledDate: DateUtils.dateOnly(DateTime.now()),
        scheduledSlot: '10:00 AM - 11:00 AM',
      );
      await tester.pumpWidget(
        screen(
          booking,
          (d) async {
            plans.add(d.hours);
            return {'total': d.hours * 200};
          },
          overrides: [
            myProfileProvider.overrideWith(
              (ref) async => _profile([
                _savedAddress('Office', 'Updated address', '110001'),
              ]),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Hourly plan'), findsOneWidget);
      expect(find.byType(DropdownButton<int>), findsNothing);
      expect(find.byTooltip('Edit Service'), findsNothing);

      final edit = find.byTooltip('Edit Address');
      await tester.scrollUntilVisible(edit, 200);
      await tester.tap(edit);
      await tester.pumpAndSettle();
      expect(find.text('Saved addresses'), findsOneWidget);
      await tester.tap(find.text('Office'));
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Updated address'), findsOneWidget);
      expect(plans, [3]);
    },
  );

  testWidgets('notes, photos and date open separate editors', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final booking = draft('FIXED').copyWith(
      notes: 'Existing notes',
      imageUrls: ['https://test.invalid/photo.jpg'],
      scheduledDate: DateUtils.dateOnly(DateTime.now()),
      scheduledSlot: '10:00 AM - 11:00 AM',
    );
    await tester.pumpWidget(screen(booking, (_) async => {'total': 200}));
    await tester.pumpAndSettle();

    Future<void> open(String label) async {
      final edit = find.byTooltip(label);
      await tester.scrollUntilVisible(edit, 180);
      await tester.tap(edit);
      await tester.pumpAndSettle();
    }

    await open('Edit Notes');
    expect(find.text('Edit notes'), findsOneWidget);
    expect(find.byType(TextFormField), findsOneWidget);
    expect(find.text('Add photo'), findsNothing);
    await tester.enterText(find.byType(TextFormField), 'Updated notes');
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(find.text('Updated notes'), findsOneWidget);

    await open('Edit Photos attached');
    expect(find.text('Edit photos'), findsOneWidget);
    expect(find.byType(TextFormField), findsNothing);
    await tester.tap(find.byTooltip('Remove attached photo 1'));
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('1 photo(s)'), findsOneWidget);

    await open('Edit Preferred date');
    expect(find.byType(DatePickerDialog), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('a new PIN is saved only after its available time is selected', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final booking = draft('FIXED').copyWith(
      scheduledDate: DateUtils.dateOnly(DateTime.now()),
      scheduledSlot: '10:00 AM - 11:00 AM',
    );
    final pinned = <String>[];
    await tester.pumpWidget(
      screen(
        booking,
        (_) async => {'total': 200},
        overrides: [
          myProfileProvider.overrideWith(
            (ref) async => _profile([
              _savedAddress('Other home', 'Alternate address', '110002'),
            ]),
          ),
          bookingBranchProvider.overrideWith((ref, args) async {
            pinned.add(args.pinCode);
            return CoverageResult(serviceable: true, branchId: 'new-branch');
          }),
          appointmentSlotsProvider.overrideWith((ref, args) async {
            expect(args.branchId, 'new-branch');
            return AppointmentSlotsResult(
              dayClosed: false,
              slots: [
                AppointmentSlot(
                  key: 'noon',
                  label: '12:00 PM',
                  remaining: 1,
                  available: true,
                ),
              ],
            );
          }),
        ],
      ),
    );
    await tester.pumpAndSettle();
    final edit = find.byTooltip('Edit Address');
    await tester.scrollUntilVisible(edit, 180);
    await tester.tap(edit);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Other home'));
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    expect(find.text('Edit preferred time'), findsOneWidget);
    expect(find.byType(TextFormField), findsNothing);
    expect(pinned, ['110002']);
    await tester.tap(find.text('12:00 PM'));
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(find.textContaining('110002'), findsOneWidget);
  });

  testWidgets(
    'saving a new address updates review and the saved address list',
    (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final saved = <CustomerAddress>[];
      await tester.pumpWidget(
        screen(
          draft('FIXED'),
          (_) async => {'total': 200},
          overrides: [
            myProfileProvider.overrideWith((ref) async => _profile([...saved])),
            geoRepositoryProvider.overrideWithValue(_Geo()),
          ],
          onAddAddress: (address) {
            saved.add(
              _savedAddress(address.label!, address.line1, address.pinCode),
            );
          },
        ),
      );
      await tester.pumpAndSettle();
      final edit = find.byTooltip('Edit Address');
      await tester.scrollUntilVisible(edit, 180);
      await tester.tap(edit);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add new address'));
      await tester.pumpAndSettle();

      Future<void> enter(String label, String value) async {
        final field = find.widgetWithText(TextFormField, label);
        await tester.ensureVisible(field);
        await tester.enterText(field, value);
      }

      await enter('Address label', 'New home');
      await enter('House / Flat / Street', 'Flat 21');
      await enter('PIN Code', '110001');
      await tester.pumpAndSettle();
      await enter('City', 'Delhi');
      await enter('State', 'Delhi');
      final save = find.text('Add Address & Continue');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();

      expect(saved.single.line1, 'Flat 21');
      expect(find.textContaining('Flat 21'), findsOneWidget);
      await tester.tap(edit);
      await tester.pumpAndSettle();
      expect(find.text('New home'), findsOneWidget);
    },
  );

  testWidgets('failed quote leaves booking confirmation disabled', (
    tester,
  ) async {
    await tester.pumpWidget(
      screen(draft('FIXED'), (_) async => throw StateError('offline')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Price unavailable'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
            find.byWidgetPredicate((w) => w is FilledButton),
          )
          .onPressed,
      isNull,
    );
  });
}
