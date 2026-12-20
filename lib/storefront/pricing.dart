import '../models/catalog_models.dart';

/// "₹1,23,456" — Indian digit grouping, paise only when there are any.
String formatRupees(num value) {
  final negative = value < 0;
  final abs = value.abs();
  final whole = abs.floor();
  final paise = ((abs - whole) * 100).round();
  final digits = whole.toString();
  String grouped;
  if (digits.length <= 3) {
    grouped = digits;
  } else {
    final last3 = digits.substring(digits.length - 3);
    var rest = digits.substring(0, digits.length - 3);
    final parts = <String>[];
    while (rest.length > 2) {
      parts.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) parts.insert(0, rest);
    grouped = '${parts.join(',')},$last3';
  }
  final tail = paise > 0 ? '.${paise.toString().padLeft(2, '0')}' : '';
  return '${negative ? '-' : ''}₹$grouped$tail';
}

/// Everything a screen needs to show a service's price the same way
/// everywhere: the main amount, its unit, the struck-through list price and
/// the saving, plus a one-line explanation of how the price works.
class PriceInfo {
  final String mode;

  /// Main amount; null when the price is only known after inspection.
  final double? amount;
  final String unit;

  /// Small word above / before the amount ("Starting at", "Inspection").
  final String lead;

  /// One line explaining the price ("per helper, per hour").
  final String caption;
  final double? compareAt;

  /// The service has admin-set options (BHK…) and none is picked yet, so the
  /// amount is the cheapest one ("From ₹899").
  final bool fromOptions;

  const PriceInfo({
    required this.mode,
    required this.amount,
    this.unit = '',
    this.lead = '',
    required this.caption,
    this.compareAt,
    this.fromOptions = false,
  });

  /// How a service is charged, shown the same way on every screen:
  /// appliances — a service charge, parts quoted later; everything else — a
  /// fixed price (per option when the admin set options). Never a visiting
  /// charge.
  factory PriceInfo.of(ServicePricing p, {String? optionKey}) {
    double? positive(double v) => v > 0 ? v : null;
    switch (p.mode) {
      case 'HOURLY':
        final rate = positive(p.hourlyRate) ?? positive(p.basePrice);
        return PriceInfo(
          mode: p.mode,
          amount: rate,
          unit: '/hr',
          caption: 'per helper, per hour',
          compareAt: p.mrp,
        );
      case 'ESTIMATE':
        final charge = positive(p.serviceCharge);
        return PriceInfo(
          mode: p.mode,
          amount: charge,
          lead: charge != null ? 'Service charge' : '',
          caption: 'Parts, if needed, quoted before work starts',
          compareAt: charge != null ? p.mrp : null,
        );
      default:
        final picked = p.option(optionKey);
        if (picked != null) {
          return PriceInfo(
            mode: p.mode,
            amount: picked.price,
            lead: picked.label,
            caption: 'Fixed price · no hidden charges',
            compareAt: picked.mrp ?? p.mrp,
          );
        }
        if (p.options.isNotEmpty) {
          final cheapest = p.options.reduce((a, b) => a.price <= b.price ? a : b);
          return PriceInfo(
            mode: p.mode,
            amount: cheapest.price,
            lead: 'From',
            caption: 'Price depends on the option you pick',
            compareAt: cheapest.mrp,
            fromOptions: true,
          );
        }
        return PriceInfo(
          mode: p.mode,
          amount: positive(p.basePrice),
          caption: 'Fixed price · no hidden charges',
          compareAt: p.mrp,
        );
    }
  }

  bool get known => amount != null;

  /// Saving against the list price; zero when there is no real discount.
  double get savings {
    final a = amount, c = compareAt;
    if (a == null || c == null || c <= a) return 0;
    return c - a;
  }

  bool get hasDiscount => savings > 0;
  int get percentOff =>
      hasDiscount ? (savings / compareAt! * 100).round().clamp(1, 99) : 0;

  /// "₹499", "₹249/hr" or "On inspection".
  String get display =>
      amount == null ? 'On inspection' : '${formatRupees(amount!)}$unit';

  String get compareAtDisplay =>
      hasDiscount ? '${formatRupees(compareAt!)}$unit' : '';
  String get savingsDisplay => hasDiscount ? '${formatRupees(savings)} OFF' : '';
}

/// Lowest known price among [services] (used for "Starting at ₹X" tiles).
PriceInfo? cheapestPrice(Iterable<Service> services) {
  PriceInfo? best;
  for (final s in services) {
    final p = PriceInfo.of(s.pricing);
    if (!p.known) continue;
    if (best == null || p.amount! < best.amount!) best = p;
  }
  return best;
}
