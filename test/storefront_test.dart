import 'dart:convert';

import 'package:citycalls_customer/models/catalog_models.dart';
import 'package:citycalls_customer/storefront/pricing.dart';
import 'package:citycalls_customer/storefront/store_defaults.dart';
import 'package:citycalls_customer/storefront/store_layout.dart';
import 'package:citycalls_customer/storefront/store_providers.dart';
import 'package:citycalls_customer/storefront/store_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

ServicePricing _p({
  String mode = 'FIXED',
  double base = 0,
  double hourly = 0,
  double inspection = 0,
  double visit = 0,
  double? mrp,
}) =>
    ServicePricing(
      mode: mode,
      basePrice: base,
      hourlyRate: hourly,
      inspectionCharge: inspection,
      visitingCharge: visit,
      mrp: mrp,
    );

void main() {
  group('formatRupees', () {
    test('uses Indian digit grouping', () {
      expect(formatRupees(0), '₹0');
      expect(formatRupees(999), '₹999');
      expect(formatRupees(1299), '₹1,299');
      expect(formatRupees(123456), '₹1,23,456');
      expect(formatRupees(12345678), '₹1,23,45,678');
    });

    test('shows paise only when there are any', () {
      expect(formatRupees(99.5), '₹99.50');
      expect(formatRupees(100.0), '₹100');
    });
  });

  group('PriceInfo', () {
    test('fixed price with a list price shows the saving', () {
      final p = PriceInfo.of(_p(base: 499, mrp: 799));
      expect(p.display, '₹499');
      expect(p.hasDiscount, isTrue);
      expect(p.compareAtDisplay, '₹799');
      expect(p.savingsDisplay, '₹300 OFF');
      expect(p.percentOff, 38);
    });

    test('a list price at or below the price is not a discount', () {
      expect(PriceInfo.of(_p(base: 499, mrp: 499)).hasDiscount, isFalse);
      expect(PriceInfo.of(_p(base: 499, mrp: 300)).hasDiscount, isFalse);
      expect(PriceInfo.of(_p(base: 499)).hasDiscount, isFalse);
    });

    test('hourly services show the hourly rate per hour', () {
      final p = PriceInfo.of(_p(mode: 'HOURLY', hourly: 249, base: 100));
      expect(p.display, '₹249/hr');
      expect(p.caption, 'per helper, per hour');
    });

    test('appliance repairs show a service charge, parts later', () {
      final p = PriceInfo.of(_p(mode: 'ESTIMATE', inspection: 299));
      expect(p.display, '₹299');
      expect(p.lead, 'Service charge');
      expect(p.caption, 'Parts, if needed, quoted before work starts');
      expect(PriceInfo.of(_p(mode: 'ESTIMATE', base: 199)).display, '₹199');
    });

    test('estimate services with no charge say so instead of ₹0', () {
      final p = PriceInfo.of(_p(mode: 'ESTIMATE'));
      expect(p.known, isFalse);
      expect(p.display, 'On inspection');
    });

    test('a zero fixed price is never shown as ₹0', () {
      expect(PriceInfo.of(_p(base: 0)).display, 'On inspection');
    });

    test('a visiting charge is never added to the shown price', () {
      expect(PriceInfo.of(_p(base: 99, visit: 49)).display, '₹99');
    });

    test('BHK options: from the cheapest, then the picked one', () {
      final pricing = ServicePricing.fromJson({
        'mode': 'FIXED',
        'basePrice': 0,
        'options': [
          {'key': '2bhk', 'label': '2 BHK', 'price': 1199, 'mrp': 1499},
          {'key': '1bhk', 'label': '1 BHK', 'price': 899},
          {'key': 'bad', 'label': 'Free', 'price': 0},
        ],
      });
      expect(pricing.options.length, 2);
      final from = PriceInfo.of(pricing);
      expect(from.lead, 'From');
      expect(from.display, '₹899');
      expect(from.fromOptions, isTrue);
      final picked = PriceInfo.of(pricing, optionKey: '2bhk');
      expect(picked.display, '₹1,199');
      expect(picked.lead, '2 BHK');
      expect(picked.savingsDisplay, '₹300 OFF');
    });

    test('mrp is read from the API as mrp or compareAtPrice', () {
      expect(ServicePricing.fromJson({'basePrice': 10, 'mrp': 20}).mrp, 20);
      expect(
          ServicePricing.fromJson({'basePrice': 10, 'compareAtPrice': 15}).mrp,
          15);
      expect(ServicePricing.fromJson({'basePrice': 10, 'mrp': 0}).mrp, isNull);
    });
  });

  group('festival calendar', () {
    test('Christmas runs Dec 18–26', () {
      expect(StoreThemes.festiveOn(DateTime(2026, 12, 17)), isNull);
      expect(StoreThemes.festiveOn(DateTime(2026, 12, 18))?.id, 'christmas');
      expect(StoreThemes.festiveOn(DateTime(2026, 12, 26))?.id, 'christmas');
      expect(StoreThemes.festiveOn(DateTime(2026, 12, 27)), isNull);
    });

    test('New Year wraps across the year end and names the new year', () {
      expect(StoreThemes.festiveOn(DateTime(2026, 12, 31))?.eyebrow,
          'Happy New Year 2027');
      expect(StoreThemes.festiveOn(DateTime(2027, 1, 2))?.eyebrow,
          'Happy New Year 2027');
      expect(StoreThemes.festiveOn(DateTime(2027, 1, 3)), isNull);
    });

    test('Republic Day and Independence Day', () {
      expect(StoreThemes.festiveOn(DateTime(2027, 1, 26))?.id, 'republicday');
      expect(
          StoreThemes.festiveOn(DateTime(2027, 8, 15))?.id, 'independenceday');
    });

    test('server themes go live only inside their window', () {
      final t = StoreThemes.diwali.copyWith(
        startsAt: DateTime(2027, 10, 28),
        endsAt: DateTime(2027, 11, 2),
      );
      expect(t.isLiveAt(DateTime(2027, 10, 27)), isFalse);
      expect(t.isLiveAt(DateTime(2027, 10, 30)), isTrue);
      expect(t.isLiveAt(DateTime(2027, 11, 2)), isFalse);
    });
  });

  group('StoreTheme JSON', () {
    test('round-trips through JSON', () {
      final json = StoreThemes.christmas.toJson();
      final back = StoreTheme.fromJson(json);
      expect(back.id, 'christmas');
      expect(back.headerTop, StoreThemes.christmas.headerTop);
      expect(back.effects, StoreThemes.christmas.effects);
      expect(back.eyebrow, 'Merry Christmas');
    });

    test('missing keys fall back to the base theme', () {
      final t = StoreTheme.fromJson(
          {'id': 'promo', 'accent': '#FF0000'}, base: StoreThemes.hiGlow);
      expect(t.accent, const Color(0xFFFF0000));
      expect(t.headerTop, StoreThemes.hiGlow.headerTop);
    });

    test('parses #RRGGBB and #AARRGGBB, rejects junk', () {
      expect(parseHexColor('#0B0B0B'), const Color(0xFF0B0B0B));
      expect(parseHexColor('#800B0B0B'), const Color(0x800B0B0B));
      expect(parseHexColor('red'), isNull);
      expect(parseHexColor(12), isNull);
    });
  });

  group('StorefrontLayout JSON', () {
    test('the built-in layout survives a JSON round trip', () {
      final encoded = jsonEncode(defaultStorefront.toJson());
      final back = StorefrontLayout.fromJson(
          jsonDecode(encoded) as Map<String, dynamic>);
      expect(back.tabs.map((t) => t.id),
          defaultStorefront.tabs.map((t) => t.id));
      expect(back.tab('all')!.sections.length,
          defaultStorefront.tab('all')!.sections.length);
      expect(back.navBubble?.action.type, StoreActionType.support);
    });

    test('unknown section types from a newer server are skipped', () {
      final layout = StorefrontLayout.fromJson({
        'tabs': [
          {
            'id': 'all',
            'kind': 'all',
            'headline': 'Hi',
            'sections': [
              {'type': 'hero'},
              {'type': 'hologram3d'},
              {'type': 'footer'},
            ],
          },
        ],
      }, fallback: defaultStorefront);
      expect(layout.tab('all')!.sections.map((s) => s.type),
          [StoreSectionType.hero, StoreSectionType.footer]);
    });

    test('a partial server layout keeps the built-in pieces it leaves out', () {
      final layout = StorefrontLayout.fromJson(
          {'searchHints': ['geyser repair']},
          fallback: defaultStorefront);
      expect(layout.searchHints, ['geyser repair']);
      expect(layout.tabs.length, defaultStorefront.tabs.length);
      expect(layout.theme('higlow').accent, StoreThemes.hiGlow.accent);
    });

    test('a server tab overrides only what the admin changed', () {
      final layout = StorefrontLayout.fromJson({
        'tabs': [
          {'id': 'clappro', 'headline': 'Cleaners in 30 minutes', 'sections': []},
          {'id': 'higlow', 'hidden': true},
          {'id': 'all', 'hidden': true},
        ],
      }, fallback: defaultStorefront);
      final clap = layout.tab('clappro')!;
      expect(clap.headline, 'Cleaners in 30 minutes');
      expect(clap.label, 'ClapPro');
      expect(clap.sections.length,
          defaultStorefront.tab('clappro')!.sections.length);
      expect(layout.tab('higlow'), isNull);
      expect(layout.tab('all'), isNotNull, reason: 'All can never be hidden');
    });

    test('the everyday theme and admin themes built on a preset', () {
      final layout = StorefrontLayout.fromJson({
        'defaultThemeId': 'calm',
        'themes': [
          {'id': 'calm', 'base': 'higlow', 'accent': '#FF0000'},
        ],
        'festivals': [
          {
            'id': 'holi-2027',
            'base': 'holi',
            'startsAt': '2027-03-03T18:30:00.000Z',
            'endsAt': '2027-03-05T18:30:00.000Z',
          },
        ],
        'autoFestivals': false,
        'checkout': {'onlinePayment': false, 'payAfterService': false},
      }, fallback: defaultStorefront);
      expect(layout.tab('all')!.themeId, 'calm');
      expect(layout.theme('calm').accent, const Color(0xFFFF0000));
      expect(layout.theme('calm').panel, StoreThemes.hiGlow.panel);
      expect(layout.festivals.single.header, StoreThemes.holi.header);
      expect(layout.autoFestivals, isFalse);
      expect(layout.checkout.payAfterService, isFalse);
      expect(layout.checkout.onlinePayment, isTrue,
          reason: 'there is always a way to pay');
      expect(greetingText('Happy New Year {year}', DateTime(2026, 12, 30)),
          'Happy New Year 2027');
    });

    test('sections can be limited to festivals and retitled per festival', () {
      final rail = defaultStorefront
          .tab('all')!
          .sections
          .firstWhere((s) => s.type == StoreSectionType.serviceRail);
      expect(rail.titleFor(StoreThemes.christmas), "The Season's Best");
      expect(rail.titleFor(StoreThemes.classic), 'Handpicked for you');
      final xmasOnly = defaultStorefront
          .tab('all')!
          .sections
          .firstWhere((s) => s.onlyThemes.contains('christmas'));
      expect(xmasOnly.visibleFor(StoreThemes.christmas), isTrue);
      expect(xmasOnly.visibleFor(StoreThemes.classic), isFalse);
      // An admin theme keyed "christmas-2026" on the Christmas look counts too.
      final adminXmas = StoreTheme.fromJson(
          {'id': 'christmas-2026', 'base': 'christmas'},
          base: StoreThemes.christmas);
      expect(xmasOnly.visibleFor(adminXmas), isTrue);
      expect(rail.titleFor(adminXmas), "The Season's Best");
      // Keywords typed in the admin panel arrive as one comma string.
      expect(
          const StoreSection(StoreSectionType.serviceGrid,
              props: {'keywords': 'AC, air condition'}).keywords,
          ['ac', 'air condition']);
    });
  });

  group('matchCategory', () {
    final cats = [
      ServiceCategory(id: '1', label: 'Appliance Repair'),
      ServiceCategory(id: '2', label: 'AC Service & Repair'),
      ServiceCategory(id: '3', label: 'Part Replacement'),
      ServiceCategory(id: '4', label: 'Beauty & Salon'),
    ];

    test('matches the start of a word, not the middle', () {
      expect(matchCategory(cats, ['ac'])?.id, '2');
      expect(matchCategory([cats[2]], ['ac']), isNull);
    });

    test('tries keywords in order', () {
      expect(matchCategory(cats, ['washing', 'appliance'])?.id, '1');
    });

    test('brand keywords find brand categories', () {
      expect(StoreBrands.brandFor('Beauty & Salon'), StoreBrands.hiGlow);
      expect(StoreBrands.brandFor('Help Now'), StoreBrands.clapPro);
      expect(StoreBrands.brandFor('AC Service'), isNull);
    });
  });

  test('timeAgo labels', () {
    final now = DateTime(2026, 12, 20, 12);
    expect(timeAgo(now.subtract(const Duration(seconds: 20)), now), 'Just now');
    expect(timeAgo(now.subtract(const Duration(hours: 5)), now), '5 hr ago');
    expect(timeAgo(now.subtract(const Duration(days: 1)), now), 'Yesterday');
    expect(timeAgo(now.subtract(const Duration(days: 2)), now), '2 days ago');
    expect(timeAgo(now.subtract(const Duration(days: 15)), now), '2 weeks ago');
  });
}
