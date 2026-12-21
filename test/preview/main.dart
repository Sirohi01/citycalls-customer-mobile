// Web preview of the customer home (storefront) with fake catalog data, so
// the UI can be looked at and screenshotted without a phone or a backend.
//
//   flutter build web -t test/preview/main.dart -o build/preview --no-pub --no-tree-shake-icons
//   serve build/preview and open e.g.
//     /?tab=all                     (theme from today's date)
//     /?tab=all&theme=christmas     (force a festival: christmas, newyear,
//                                    sankranti, republicday, holi, eid,
//                                    independenceday, rakhi, janmashtami,
//                                    ganesh, onam, navratri, diwali)
//     /?tab=clappro   /?tab=higlow   /?tab=cat:c-ac
//     /?screen=detail&id=s15        (service page; s15 has BHK prices)
//     /?screen=review&kind=fixed    (review & pay: fixed | appliance | hourly)
//     /?screen=tab&index=1          (shell tab: 1 bookings, 2 categories,
//                                    3 profile; add &cats=live for the five
//                                    categories api.citycalls.in has)
//
// Not shipped: it lives under test/ and only this web build uses it.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:citycalls_customer/data/api_client.dart';
import 'package:citycalls_customer/data/booking_repository.dart';
import 'package:citycalls_customer/data/catalog_repository.dart';
import 'package:citycalls_customer/models/booking_models.dart';
import 'package:citycalls_customer/providers/booking_providers.dart';
import 'package:citycalls_customer/models/service_request_models.dart';
import 'package:citycalls_customer/providers/service_request_providers.dart';
import 'package:citycalls_customer/screens/booking/booking_review_screen.dart';
import 'package:citycalls_customer/screens/booking/booking_tint.dart';
import 'package:citycalls_customer/storefront/store_theme.dart';
import 'package:citycalls_customer/screens/my_services_screen.dart';
import 'package:citycalls_customer/screens/profile_screen.dart';
import 'package:citycalls_customer/screens/service_browse_screen.dart';
import 'package:citycalls_customer/screens/service_detail_screen.dart';
import 'package:citycalls_customer/models/catalog_models.dart';
import 'package:citycalls_customer/models/customer_models.dart';
import 'package:citycalls_customer/models/media_models.dart';
import 'package:citycalls_customer/models/notification_models.dart';
import 'package:citycalls_customer/providers/catalog_providers.dart';
import 'package:citycalls_customer/providers/customer_providers.dart';
import 'package:citycalls_customer/providers/location_providers.dart';
import 'package:citycalls_customer/providers/notification_providers.dart';
import 'package:citycalls_customer/storefront/store_providers.dart';
import 'package:citycalls_customer/storefront/storefront_screen.dart';
import 'package:citycalls_customer/storefront/widgets/store_nav_bar.dart';
import 'package:citycalls_customer/theme/app_theme.dart';

class _PreviewCatalog extends CatalogRepository {
  _PreviewCatalog() : super(ApiClient(baseUrl: 'https://preview.invalid'));

  @override
  String resolveMediaThumbnailUrl(MediaFile file, {required int size}) =>
      file.url;

  @override
  String resolveMediaUrl(MediaFile file) => file.url;
}

ServiceCategory _cat(String id, String label) =>
    ServiceCategory(id: id, label: label);

final _categories = [
  _cat('c-ac', 'AC Service & Repair'),
  _cat('c-app', 'Appliance Repair'),
  _cat('c-clean', 'Home Cleaning'),
  _cat('c-elec', 'Electrician'),
  _cat('c-plumb', 'Plumbing'),
  _cat('c-pest', 'Pest Control'),
  _cat('c-paint', 'Painting'),
  _cat('c-help', 'Help Now'),
  _cat('c-salon', 'Beauty Saloon'),
];

// The live catalog's five flat categories (api.citycalls.in).
final _liveCategories = [
  _cat('c-app', 'Home Appliances'),
  _cat('c-clean', 'Home Cleaning'),
  _cat('c-pest', 'Pest Control'),
  _cat('c-salon', 'Beauty Saloon'),
  _cat('c-help', 'Help Now'),
];

String _inDays(int days) => DateTime.now()
    .add(Duration(days: days))
    .toUtc()
    .toIso8601String();

final _bookings = [
  {
    '_id': 'r1',
    'number': 'SR-24117',
    'status': 'APPOINTMENT_SCHEDULED',
    'priority': 'NORMAL',
    'createdAt': _inDays(-1),
    'service': {'name': 'Deep Home Cleaning'},
    'scheduledDate': _inDays(1),
    'scheduledSlot': '10:00 AM - 12:00 PM',
    'addressSnapshot': {
      'line1': 'Block L, 3rd floor, No. 309',
      'line2': 'Sector 45',
      'city': 'Gurugram',
    },
    'assignee': {'type': 'EMPLOYEE', 'name': 'Ramesh Kumar'},
    'bookingPrice': {
      'mode': 'FIXED',
      'total': 3499,
      'option': {'label': '2 BHK'},
    },
    'paymentMode': 'ONLINE',
    'prepayment': {'amount': 3499, 'paidAt': _inDays(-1)},
  },
  {
    '_id': 'r2',
    'number': 'SR-24109',
    'status': 'ESTIMATE_SHARED',
    'priority': 'URGENT',
    'createdAt': _inDays(-2),
    'service': {'name': 'Split AC Repair'},
    'scheduledDate': _inDays(0),
    'scheduledSlot': '04:00 PM - 06:00 PM',
    'addressSnapshot': {
      'line1': 'Tower 4, Flat 1102',
      'line2': 'DLF Phase 3',
      'city': 'Gurugram',
    },
    'assignee': {'type': 'VENDOR', 'name': 'CoolFix Services'},
    'bookingPrice': {'mode': 'ESTIMATE', 'total': 299},
    'paymentMode': 'AFTER_SERVICE',
  },
  {
    '_id': 'r3',
    'number': 'SR-24121',
    'status': 'NEW',
    'priority': 'NORMAL',
    'createdAt': _inDays(0),
    'service': {'name': 'Helper by the hour'},
    'scheduledDate': _inDays(3),
    'scheduledSlot': '09:00 AM - 11:00 AM',
    'addressSnapshot': {
      'line1': 'House 88',
      'line2': 'Sushant Lok 1',
      'city': 'Gurugram',
    },
    'assignee': {'type': 'BRANCH', 'name': 'Gurugram'},
    'bookingPrice': {'mode': 'HOURLY', 'total': 796, 'hours': 4, 'helpers': 1},
    'paymentMode': 'AFTER_SERVICE',
  },
  {
    '_id': 'r4',
    'number': 'SR-23980',
    'status': 'CLOSED',
    'priority': 'NORMAL',
    'createdAt': _inDays(-20),
    'service': {'name': 'Haircut for Men'},
    'scheduledDate': _inDays(-19),
    'scheduledSlot': '06:00 PM - 08:00 PM',
    'addressSnapshot': {'line1': 'Block L, 309', 'city': 'Gurugram'},
    'assignee': {'type': 'EMPLOYEE', 'name': 'Sana Ali'},
    'bookingPrice': {'mode': 'FIXED', 'total': 349},
    'paymentMode': 'AFTER_SERVICE',
  },
  {
    '_id': 'r5',
    'number': 'SR-23911',
    'status': 'CANCELLED',
    'priority': 'NORMAL',
    'createdAt': _inDays(-34),
    'service': {'name': 'Cockroach Control'},
    'scheduledDate': _inDays(-33),
    'scheduledSlot': '12:00 PM - 02:00 PM',
    'addressSnapshot': {'line1': 'Block L, 309', 'city': 'Gurugram'},
    'bookingPrice': {'mode': 'FIXED', 'total': 999},
  },
];

Service _svc(
  String id,
  String cat,
  String name,
  double price, {
  double? mrp,
  String mode = 'FIXED',
  int minutes = 60,
  int warranty = 0,
  double inspection = 0,
  double visit = 0,
  List<PriceOption> options = const [],
}) =>
    Service(
      id: id,
      name: name,
      categoryId: cat,
      pricing: ServicePricing(
        mode: mode,
        hourlyRate: mode == 'HOURLY' ? price : 0,
        basePrice: price,
        visitingCharge: visit,
        inspectionCharge: inspection,
        mrp: mrp,
        options: options,
      ),
      expectedDurationMinutes: minutes,
      warrantyPeriodDays: warranty,
    );

final _services = <String, List<Service>>{
  'c-ac': [
    _svc('s1', 'c-ac', 'AC Service (Split / Window)', 499, mrp: 799, minutes: 60, warranty: 30),
    _svc('s2', 'c-ac', 'AC Gas Refill & Leak Fix', 2199, mrp: 2999, minutes: 90, warranty: 90),
    _svc('s3', 'c-ac', 'AC Installation', 1299, minutes: 120, warranty: 30),
    _svc('s4', 'c-ac', 'AC Repair — Not Cooling', 0, mode: 'ESTIMATE', inspection: 299),
  ],
  'c-app': [
    _svc('s5', 'c-app', 'Washing Machine Repair', 0, mode: 'ESTIMATE', inspection: 249),
    _svc('s6', 'c-app', 'Refrigerator Repair', 349, mrp: 449, minutes: 60, warranty: 30),
    _svc('s7', 'c-app', 'RO Purifier Service', 399, minutes: 45),
    _svc('s8', 'c-app', 'Chimney Deep Cleaning', 999, mrp: 1499, minutes: 90),
  ],
  'c-clean': [
    _svc('s9', 'c-clean', 'Full Home Deep Cleaning', 3499, mrp: 4999, minutes: 300),
    _svc('s10', 'c-clean', 'Bathroom Cleaning', 449, mrp: 599, minutes: 60),
    _svc('s11', 'c-clean', 'Sofa Shampooing', 599, minutes: 90),
  ],
  'c-elec': [
    _svc('s12', 'c-elec', 'Fan Installation', 149, minutes: 30),
    _svc('s13', 'c-elec', 'Switchboard Repair', 99, minutes: 30, visit: 49),
  ],
  'c-plumb': [
    _svc('s14', 'c-plumb', 'Tap & Mixer Repair', 129, minutes: 30),
  ],
  'c-pest': [
    _svc('s15', 'c-pest', 'Cockroach Control', 899, mrp: 1199, minutes: 60, warranty: 90, options: const [
      PriceOption(key: '1bhk', label: '1 BHK', price: 899, mrp: 1199),
      PriceOption(key: '2bhk', label: '2 BHK', price: 1199, mrp: 1499),
      PriceOption(key: '3bhk', label: '3 BHK', price: 1499, mrp: 1899),
      PriceOption(key: '4bhk', label: '4 BHK+', price: 1899),
    ]),
  ],
  'c-paint': [
    _svc('s16', 'c-paint', 'Wall Painting (per room)', 0, mode: 'ESTIMATE'),
  ],
  'c-help': [
    _svc('s17', 'c-help', 'House Help — 2 Hours', 249, mrp: 299, minutes: 120),
    _svc('s18', 'c-help', 'Cook for a Party', 799, minutes: 180),
    _svc('s19', 'c-help', 'Utensil Cleaning', 199, minutes: 60),
    _svc('s20', 'c-help', 'Laundry & Ironing', 179, mrp: 229, minutes: 60),
    _svc('s30', 'c-help', 'Dishwashing Help', 149, mrp: 199, minutes: 60),
    _svc('s31', 'c-help', 'Floor Sweeping & Mopping', 199, minutes: 60),
    _svc('s32', 'c-help', 'Kitchen Helper', 249, minutes: 90),
    _svc('s33', 'c-help', 'Senior Citizen Daily Help', 499, minutes: 240),
    _svc('s34', 'c-help', 'Monthly Home Helper', 6999, mrp: 7999, minutes: 240),
  ],
  'c-salon': [
    _svc('s21', 'c-salon', 'Haircut & Styling', 399, mrp: 599, minutes: 45),
    _svc('s22', 'c-salon', 'Luxury Facial', 1299, mrp: 1899, minutes: 75),
    _svc('s23', 'c-salon', 'Bridal Makeup', 8999, minutes: 180),
    _svc('s24', 'c-salon', 'Manicure & Pedicure', 799, minutes: 60),
    _svc('s40', 'c-salon', 'Gold Facial', 1499, mrp: 1999, minutes: 75),
    _svc('s41', 'c-salon', 'Rica Waxing', 899, minutes: 60),
    _svc('s42', 'c-salon', 'Eyebrow Threading', 99, minutes: 15),
    _svc('s43', 'c-salon', 'Global Hair Color', 1999, mrp: 2499, minutes: 120),
    _svc('s44', 'c-salon', 'Premium Hair Spa', 1199, minutes: 60),
    _svc('s45', 'c-salon', 'Party Makeup', 2499, minutes: 90),
    _svc('s46', 'c-salon', 'Bridal Beauty Package', 14999, mrp: 17999, minutes: 300),
  ],
};

const _photos = [
  'assets/home_top_bannar/ac-bannar.png',
  'assets/home_top_bannar/wosing-bannar.png',
  'assets/home_top_bannar/frez-bannar.png',
  'assets/home_top_bannar/ro-bannar.png',
  'assets/home_top_bannar/tv-bannar.png',
  'assets/home_top_bannar/chemni-bannar.png',
  'assets/home/hero_appliances.png',
  'assets/salon_top_bannar/cuting.png',
];

Service? _byId(String id) {
  for (final list in _services.values) {
    for (final s in list) {
      if (s.id == id) return s;
    }
  }
  return null;
}

String? _q(String key) => Uri.base.queryParameters[key];

/// Server-style quote: GST at 18% on top, rounded to the rupee.
Map<String, dynamic> _quote(String description, int qty, double unit,
    {double? rate}) {
  final subtotal = qty * unit;
  final tax = (subtotal * 0.18 * 100).roundToDouble() / 100;
  final half = (tax / 2 * 100).roundToDouble() / 100;
  final pre = subtotal + tax;
  return {
    'unitPrice': rate ?? unit,
    'items': [
      {'description': description, 'qty': qty, 'unitPrice': unit, 'lineTotal': subtotal},
    ],
    'subtotal': subtotal,
    'taxBreakup': {'cgst': half, 'sgst': half, 'igst': 0},
    'roundOff': ((pre.round() - pre) * 100).roundToDouble() / 100,
    'total': pre.round(),
  };
}

final _previewApi = ApiClient(baseUrl: 'https://preview.invalid');

class _PreviewBooking extends BookingRepository {
  _PreviewBooking() : super(_previewApi, catalogClient: _previewApi);

  @override
  Future<Map<String, dynamic>> quote(BookingDraft draft) async => switch (draft.pricingMode) {
        'ESTIMATE' => _quote('Service charge', draft.quantity, draft.serviceCharge),
        'HOURLY' => _quote('Booked work', 1, draft.unitPrice * draft.hours * draft.helpers,
            rate: draft.unitPrice),
        _ => _quote('Fixed service', 1, draft.unitPrice),
      };
}

BookingDraft _reviewDraft(String kind) {
  final address = AddressDraft(
    label: 'Home',
    line1: 'Block L, 3rd floor, No. 309',
    city: 'Gurugram',
    state: 'Haryana',
    pinCode: '122001',
  );
  final when = DateTime(2026, 12, 22);
  return switch (kind) {
    'appliance' => BookingDraft(
        pricingMode: 'ESTIMATE',
        unitPrice: 299,
        serviceCharge: 299,
        serviceId: 's4',
        serviceName: 'AC Repair — Not Cooling',
        pinCode: '122001',
        customerProductIds: const ['p1', 'p2', 'p3'],
        applianceLabel: 'Split ACs',
        address: address,
        symptoms: const ['Not cooling', 'Water leaking'],
        imageUrls: const ['a', 'b'],
        scheduledDate: when,
        scheduledSlot: '10:00 AM - 12:00 PM',
      ),
    'hourly' => BookingDraft(
        pricingMode: 'HOURLY',
        unitPrice: 249,
        hours: 3,
        helpers: 2,
        serviceId: 's17',
        serviceName: 'House Help',
        pinCode: '122001',
        hasProductStep: false,
        address: address,
        scheduledDate: when,
        scheduledSlot: '04:00 PM - 06:00 PM',
      ),
    _ => BookingDraft(
        pricingMode: 'FIXED',
        unitPrice: 1199,
        optionKey: '2bhk',
        optionLabel: '2 BHK',
        serviceId: 's15',
        serviceName: 'Cockroach Control',
        pinCode: '122001',
        hasProductStep: false,
        address: address,
        notes: 'Kitchen and both bathrooms',
        scheduledDate: when,
        scheduledSlot: '12:00 PM - 02:00 PM',
      ),
  };
}

void main() {
  final date = DateTime.tryParse(_q('date') ?? '') ?? DateTime(2026, 11, 20);
  final theme = _q('theme');
  final tab = _q('tab') ?? 'all';
  final now = date.add(const Duration(hours: 12));

  runApp(ProviderScope(
    overrides: [
      catalogRepositoryProvider.overrideWithValue(_PreviewCatalog()),
      bookingRepositoryProvider.overrideWithValue(_PreviewBooking()),
      allServiceCategoriesProvider.overrideWith((ref) async =>
          _q('cats') == 'live' ? _liveCategories : _categories),
      myServiceRequestsProvider.overrideWith((ref) async => [
            for (final b in _bookings) ServiceRequestSummary.fromJson(b),
          ]),
      customerProductsProvider.overrideWith((ref) async => [
            CustomerProductSummary(
                id: 'p1', brandLabel: 'LG', productTypeLabel: 'Split AC'),
            CustomerProductSummary(
                id: 'p2', brandLabel: 'Samsung', productTypeLabel: 'Refrigerator'),
          ]),
      homeServicePreviewProvider.overrideWith(
          (ref, id) async => _services[id] ?? const <Service>[]),
      browseServicesProvider.overrideWith(
          (ref, id) async => id == null
              ? _services.values.expand((l) => l).toList()
              : _services[id] ?? const <Service>[]),
      categoryServicesPageProvider.overrideWith((ref, args) async =>
          (items: _services[args.categoryId] ?? const <Service>[], hasMore: false)),
      serviceDetailProvider.overrideWith((ref, id) async => _byId(id)!),
      serviceMediaProvider.overrideWith((ref, id) async {
        // A few services without photos, to show the placeholder art.
        final n = int.tryParse(id.substring(1)) ?? 0;
        if (n % 5 == 0) return const <MediaFile>[];
        return [
          MediaFile(
              id: 'm$id',
              category: 'CATALOG_IMAGE',
              provider: 'CLOUDINARY',
              url: _photos[n % _photos.length]),
        ];
      }),
      masterMediaProvider.overrideWith((ref, id) async => const <MediaFile>[]),
      appBannersProvider.overrideWith((ref, path) async => const <AppBanner>[]),
      myProfileProvider.overrideWith((ref) async => Customer(
            id: 'cust',
            name: 'Aarav Sharma',
            addresses: [
              CustomerAddress(
                id: 'a1',
                label: 'Home',
                line1: 'Block L, 3rd floor, No. 309',
                city: 'Gurugram',
                state: 'Haryana',
                pinCode: '122001',
                isDefault: true,
              ),
              // Saved by an older build: the map pin sits in the landmark.
              CustomerAddress(
                id: 'a2',
                label: 'Office',
                line1: 'Tower B, 7th floor',
                line2: 'Cyber City',
                landmark: 'Map: 28.49520, 77.08950',
                city: 'Gurugram',
                state: 'Haryana',
                pinCode: '122002',
                isDefault: false,
              ),
            ],
            consent: const {},
          )),
      profilePhotoUrlProvider.overrideWith((ref) async => null),
      myNotificationsProvider.overrideWith((ref) async => [
            AppNotification(
                id: 'n1',
                body: 'Your technician is on the way',
                createdAt: '2026-11-20T10:00:00Z'),
          ]),
      currentLocationProvider.overrideWith((ref) async => 'Sector 45, Gurugram'),
      storeClockProvider.overrideWithValue(now),
      forcedStoreThemeProvider.overrideWithValue(theme),
      selectedStoreTabProvider.overrideWith((ref) => tab),
      recentlyViewedProvider.overrideWith((ref) => RecentlyViewedNotifier(
            load: false,
            initial: [
              RecentView('s2', now.subtract(const Duration(days: 2))),
              RecentView('s22', now.subtract(const Duration(hours: 5))),
              RecentView('s9', now.subtract(const Duration(days: 9))),
            ],
          )),
    ],
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: const _PreviewShell(),
    ),
  ));
}

// Headless Chrome won't make a window narrower than ~500px, so the preview
// lays out in a fixed phone-width frame (?w=, default 412) on the left.
class _PreviewShell extends StatelessWidget {
  const _PreviewShell();

  @override
  Widget build(BuildContext context) {
    final width = double.tryParse(_q('w') ?? '') ?? 412;
    final mq = MediaQuery.of(context);
    return Align(
      alignment: Alignment.topLeft,
      child: SizedBox(
        width: width,
        child: MediaQuery(
          data: mq.copyWith(size: Size(width, mq.size.height)),
          child: switch (_q('screen')) {
            'detail' => ServiceDetailScreen(serviceId: _q('id') ?? 's15'),
            'review' => Builder(builder: (_) {
                final brand = _q('brand');
                BookingTint.use(
                  brand == 'clappro'
                      ? StoreThemes.clapPro
                      : brand == 'higlow'
                          ? StoreThemes.hiGlow
                          : StoreThemes.classic,
                  brand: brand != null,
                );
                return BookingReviewScreen(draft: _reviewDraft(_q('kind') ?? 'fixed'));
              }),
            'tab' => _TabPreview(index: int.tryParse(_q('index') ?? '') ?? 1),
            _ => Scaffold(
                body: const StorefrontScreen(),
                bottomNavigationBar:
                    StoreNavBar(currentIndex: 0, onSelect: (_) {}),
              ),
          },
        ),
      ),
    );
  }
}

class _TabPreview extends StatelessWidget {
  final int index;
  const _TabPreview({required this.index});

  @override
  Widget build(BuildContext context) => Scaffold(
        body: switch (index) {
          1 => const MyServicesScreen(),
          2 => const ServiceBrowseScreen(title: 'All Categories'),
          3 => const ProfileScreen(),
          _ => const StorefrontScreen(),
        },
        bottomNavigationBar: StoreNavBar(currentIndex: index, onSelect: (_) {}),
      );
}
