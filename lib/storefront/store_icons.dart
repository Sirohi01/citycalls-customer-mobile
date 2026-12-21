import 'package:material_ui/material_ui.dart';

/// Icon for a storefront icon key or a category label. Unknown keys fall
/// back to a generic service icon, so admin typos never crash a tile.
IconData storeIcon(String? key) {
  final k = (key ?? '').toLowerCase();
  const exact = <String, IconData>{
    'all': Icons.grid_view_rounded,
    // Helpers for chores (hands at work) and salon at home (scissors).
    'clappro': Icons.soap_rounded,
    'higlow': Icons.content_cut_rounded,
    'support': Icons.headset_mic_rounded,
    'verified': Icons.verified_rounded,
    'price': Icons.sell_rounded,
    'live': Icons.share_location_rounded,
    'warranty': Icons.shield_rounded,
    'clock': Icons.schedule_rounded,
    'gift': Icons.card_giftcard_rounded,
    'offer': Icons.local_offer_rounded,
    'star': Icons.star_rounded,
    'spa': Icons.spa_rounded,
    'home': Icons.home_rounded,
    'bookings': Icons.receipt_long_rounded,
  };
  final hit = exact[k];
  if (hit != null) return hit;
  bool has(String s) => RegExp('(^|[^a-z])$s').hasMatch(k);
  if (has('ac') || k.contains('air condition')) return Icons.ac_unit_rounded;
  if (has('wash') || has('laundry')) return Icons.local_laundry_service_rounded;
  if (has('fridge') || has('refrigerator')) return Icons.kitchen_rounded;
  if (has('tv') || has('television')) return Icons.tv_rounded;
  if (has('ro') || has('purifier') || has('water')) return Icons.water_drop_rounded;
  if (has('chimney')) return Icons.local_fire_department_rounded;
  if (has('geyser') || has('heater')) return Icons.hot_tub_rounded;
  if (has('electric')) return Icons.electrical_services_rounded;
  if (has('plumb')) return Icons.plumbing_rounded;
  if (has('clean')) return Icons.cleaning_services_rounded;
  if (has('paint')) return Icons.format_paint_rounded;
  if (has('carpent') || has('wood')) return Icons.carpenter_rounded;
  if (has('pest')) return Icons.pest_control_rounded;
  if (has('salon') || has('beauty') || has('bliss') || has('spa')) {
    return Icons.face_retouching_natural_rounded;
  }
  if (has('help') || has('maid')) return Icons.soap_rounded;
  if (has('appliance') || has('repair')) return Icons.build_rounded;
  return Icons.home_repair_service_rounded;
}

/// A soft, stable accent per category so tiles without photos still differ.
Color storeTint(String seed) {
  const palette = [
    Color(0xFF2563EB),
    Color(0xFF16A34A),
    Color(0xFF9333EA),
    Color(0xFFEA580C),
    Color(0xFF0891B2),
    Color(0xFFDB2777),
    Color(0xFF0F766E),
    Color(0xFFCA8A04),
  ];
  var h = 0;
  for (final c in seed.codeUnits) {
    h = (h * 31 + c) & 0x7fffffff;
  }
  return palette[h % palette.length];
}
