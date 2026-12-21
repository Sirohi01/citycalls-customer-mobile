import 'package:citycalls_customer/data/catalog_search.dart';
import 'package:citycalls_customer/models/booking_models.dart';
import 'package:citycalls_customer/models/catalog_models.dart';
import 'package:citycalls_customer/models/customer_models.dart';
import 'package:citycalls_customer/models/service_request_models.dart';
import 'package:citycalls_customer/screens/my_services_screen.dart';
import 'package:citycalls_customer/storefront/store_defaults.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('landmark', () {
    test('hides the map pin older builds wrote there', () {
      expect(visibleLandmark('Map: 28.45950, 77.02660'), isNull);
      expect(visibleLandmark('map:28.1,77.2'), isNull);
      expect(visibleLandmark('28.45950, 77.02660'), isNull);
      expect(visibleLandmark('  '), isNull);
      expect(visibleLandmark(null), isNull);
    });

    test('keeps what the customer typed', () {
      expect(visibleLandmark(' Near City Hospital '), 'Near City Hospital');
      expect(visibleLandmark('Opp. Gate 2, Sector 21'), 'Opp. Gate 2, Sector 21');
    });

    test('the map pin travels as geo, not in the landmark', () {
      final json = AddressDraft(
        line1: 'B-204',
        city: 'Noida',
        state: 'Uttar Pradesh',
        pinCode: '201301',
        lat: 28.6,
        lng: 77.3,
      ).toAddAddressJson();
      expect(json['geo'], {'lat': 28.6, 'lng': 77.3});
      expect(json.containsKey('landmark'), isFalse);
    });

    test('a saved address reads its geo', () {
      final a = CustomerAddress.fromJson({
        '_id': 'a1',
        'line1': 'B-204',
        'city': 'Noida',
        'state': 'UP',
        'pinCode': '201301',
        'geo': {'lat': 28.6, 'lng': 77},
      });
      expect(a.lat, 28.6);
      expect(a.lng, 77.0);
    });
  });

  group('brand categories', () {
    test('show as their brand', () {
      expect(StoreBrands.displayLabel('Help Now'), 'ClapPro');
      expect(StoreBrands.displayLabel('Beauty Saloon'), 'HiGlow');
      expect(StoreBrands.displayLabel('Pest Control'), 'Pest Control');
    });

    test('search finds them by brand name', () {
      final cats = [
        ServiceCategory(id: 'h', label: 'Help Now'),
        ServiceCategory(id: 's', label: 'Beauty Saloon'),
        ServiceCategory(id: 'p', label: 'Pest Control'),
      ];
      expect(CatalogSearch('clappro').matchingCategories(cats).map((c) => c.id),
          ['h']);
      expect(CatalogSearch('higlow').matchingCategories(cats).map((c) => c.id),
          ['s']);
    });
  });

  group('booking summary', () {
    test('reads schedule, address, expert, price and payment', () {
      final r = ServiceRequestSummary.fromJson({
        '_id': 'r1',
        'number': 'SR-1',
        'status': 'APPOINTMENT_SCHEDULED',
        'createdAt': '2026-12-20T10:00:00Z',
        'service': {'name': 'Deep Cleaning'},
        'scheduledDate': '2026-12-22T00:00:00+05:30',
        'scheduledSlot': '10:00 AM - 12:00 PM',
        'addressSnapshot': {
          'line1': 'B-204',
          'line2': 'Sector 62',
          'city': 'Noida',
          'landmark': 'Map: 28.1, 77.2',
        },
        'assignee': {'type': 'EMPLOYEE', 'name': 'Ramesh'},
        'bookingPrice': {
          'mode': 'FIXED',
          'total': 3499,
          'option': {'label': '2 BHK'},
        },
        'paymentMode': 'ONLINE',
        'prepayment': {'amount': 3499},
      });
      expect(r.addressLine, 'B-204, Sector 62, Noida');
      expect(r.expertName, 'Ramesh');
      expect(r.priceTotal, 3499);
      expect(r.priceNote, '2 BHK');
      expect(r.isPaidOnline, isTrue);
      expect(r.isEstimate, isFalse);
    });

    test('branch routing is not shown as the expert', () {
      final r = ServiceRequestSummary.fromJson({
        '_id': 'r2',
        'number': 'SR-2',
        'status': 'NEW',
        'createdAt': '2026-12-20T10:00:00Z',
        'assignee': {'type': 'BRANCH', 'name': 'Noida'},
        'bookingPrice': {'mode': 'HOURLY', 'total': 796, 'hours': 4, 'helpers': 2},
      });
      expect(r.expertName, isNull);
      expect(r.priceNote, '4 hrs · 2 helpers');
      expect(r.isPaidOnline, isFalse);
    });

    test('old bookings without the new fields still parse', () {
      final r = ServiceRequestSummary.fromJson({
        '_id': 'r3',
        'number': 'SR-3',
        'status': 'CLOSED',
        'createdAt': '2026-01-01T00:00:00Z',
      });
      expect(r.scheduledDate, isNull);
      expect(r.addressLine, isNull);
      expect(r.priceTotal, isNull);
    });

    test('slots are compacted for small phones', () {
      expect(compactSlot('10:00 AM - 12:00 PM'), '10 AM – 12 PM');
      expect(compactSlot('04:00 PM - 06:30 PM'), '4 PM – 6:30 PM');
    });
  });
}
