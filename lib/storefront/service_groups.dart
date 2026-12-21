import 'package:material_ui/material_ui.dart';

import '../models/catalog_models.dart';
import 'store_defaults.dart';

/// One sub-category heading on a category page and the services under it.
class ServiceGroup {
  final String key;
  final String label;
  final IconData icon;
  final List<Service> services;

  const ServiceGroup({
    required this.key,
    required this.label,
    required this.icon,
    required this.services,
  });
}

/// Splits a category's services into sub-category groups.
///
/// A service the admin put in a sub-category (Service.subCategoryId, a
/// category whose parent is this one) goes under that sub-category. Every
/// other service is placed by its name, using the rules for the category's
/// kind (salon, household help, appliances, cleaning, pest control), so the
/// live catalog groups well without any data change. Whatever matches no rule
/// lands in "More services". Admin sub-categories come first, in their sort
/// order, then the name groups in their usual order.
List<ServiceGroup> groupServices(
  List<Service> services, {
  ServiceCategory? category,
  List<ServiceCategory> allCategories = const [],
}) {
  if (services.isEmpty) return const [];
  final subs = {
    for (final c in allCategories)
      if (c.parentId != null) c.id: c,
  };
  final rules = _rulesFor(category);

  final explicit = <String, List<Service>>{};
  final auto = <_GroupRule, List<Service>>{};
  final rest = <Service>[];
  for (final s in services) {
    final sub = s.subCategoryId == null ? null : subs[s.subCategoryId];
    if (sub != null) {
      (explicit[sub.id] ??= []).add(s);
      continue;
    }
    final rule = _match(rules, s.name);
    if (rule != null) {
      (auto[rule] ??= []).add(s);
    } else {
      rest.add(s);
    }
  }

  final groups = <ServiceGroup>[];
  final explicitIds = explicit.keys.toList()
    ..sort((a, b) {
      final x = subs[a]!, y = subs[b]!;
      final bySort = x.sortOrder.compareTo(y.sortOrder);
      return bySort != 0 ? bySort : x.label.compareTo(y.label);
    });
  for (final id in explicitIds) {
    final sub = subs[id]!;
    groups.add(ServiceGroup(
      key: 'sub:$id',
      label: sub.label,
      icon: _iconForLabel(sub.label, rules),
      services: explicit[id]!,
    ));
  }

  final autoRules = auto.keys.toList()
    ..sort((a, b) => a.order.compareTo(b.order));
  for (final rule in autoRules) {
    final same = groups.indexWhere(
        (g) => g.label.toLowerCase() == rule.label.toLowerCase());
    if (same >= 0) {
      groups[same] = ServiceGroup(
        key: groups[same].key,
        label: groups[same].label,
        icon: groups[same].icon,
        services: [...groups[same].services, ...auto[rule]!],
      );
      continue;
    }
    groups.add(ServiceGroup(
      key: 'auto:${rule.key}',
      label: rule.label,
      icon: rule.icon,
      services: auto[rule]!,
    ));
  }

  if (rest.isNotEmpty) {
    groups.add(ServiceGroup(
      key: 'more',
      label: groups.isEmpty ? 'All services' : 'More services',
      icon: Icons.grid_view_rounded,
      services: rest,
    ));
  }
  return groups;
}

// ---------------------------------------------------------------------------
// Name rules
// ---------------------------------------------------------------------------

class _GroupRule {
  final String key;
  final String label;
  final IconData icon;

  /// Position on the page (rules are matched in list order instead).
  final int order;
  final List<String> keywords;

  const _GroupRule(this.key, this.label, this.icon, this.order, this.keywords);
}

/// A keyword matches the start of any word in the name ('wax' finds
/// "Rica Waxing"); a keyword with a space or dash matches as a phrase.
bool _matches(_GroupRule rule, String lower, List<String> words) {
  for (final k in rule.keywords) {
    if (k.contains(' ') || k.contains('-')) {
      if (lower.contains(k)) return true;
    } else if (words.any((w) => w.startsWith(k))) {
      return true;
    }
  }
  return false;
}

_GroupRule? _match(List<_GroupRule> rules, String name) {
  final lower = name.toLowerCase();
  final words = lower.split(RegExp(r'[^a-z0-9]+'));
  for (final r in rules) {
    if (_matches(r, lower, words)) return r;
  }
  return null;
}

IconData _iconForLabel(String label, List<_GroupRule> rules) =>
    _match(rules, label)?.icon ?? Icons.label_outline_rounded;

List<_GroupRule> _rulesFor(ServiceCategory? category) {
  if (category == null) return const [];
  final label = '${category.label} ${category.key ?? ''}'.toLowerCase();
  final brand = StoreBrands.brandFor(category.label) ??
      StoreBrands.brandFor(category.key?.replaceAll('_', ' ') ?? '');
  if (brand == StoreBrands.hiGlow) return _salonRules;
  if (brand == StoreBrands.clapPro) return _helpRules;
  if (label.contains('pest')) return _pestRules;
  if (label.contains('clean')) return _cleaningRules;
  if (label.contains('appliance') ||
      RegExp(r'(^|[^a-z])ac([^a-z]|$)').hasMatch(label)) {
    return _applianceRules;
  }
  return const [];
}

// Matched top to bottom; `order` sets where each heading sits on the page.
const _salonRules = [
  _GroupRule('packages', 'Packages & combos', Icons.card_giftcard_rounded, 9,
      ['package', 'combo', 'membership', 'salon at home', 'beauty at home']),
  _GroupRule('makeup', 'Makeup & bridal', Icons.brush_rounded, 8,
      ['makeup', 'make up', 'make-up', 'bridal', 'saree', 'engagement', 'reception', 'event']),
  _GroupRule('nails', 'Manicure & pedicure', Icons.back_hand_outlined, 6,
      ['manicure', 'pedicure', 'nail']),
  _GroupRule('waxing', 'Waxing & threading', Icons.auto_fix_high_rounded, 4,
      ['wax', 'thread']),
  _GroupRule('brows', 'Brows & lashes', Icons.visibility_outlined, 5,
      ['eyebrow', 'eyelash', 'lash', 'brow']),
  _GroupRule('colour', 'Hair colour', Icons.palette_outlined, 1,
      ['colour', 'color', 'highlight', 'root touch', 'balayage']),
  _GroupRule('haircut', 'Haircut & styling', Icons.content_cut_rounded, 0,
      ['haircut', 'hair cut', 'styling', 'hairstyl', 'blow dry', 'trim']),
  _GroupRule('hairspa', 'Hair spa & treatments', Icons.spa_outlined, 2,
      ['hair', 'keratin', 'rebond', 'smoothen', 'straighten', 'dandruff', 'scalp', 'head massage']),
  _GroupRule('body', 'Bleach, de-tan & body', Icons.self_improvement_rounded, 7,
      ['bleach', 'tan', 'polish', 'scrub', 'body']),
  _GroupRule('facial', 'Facials & cleanup', Icons.face_retouching_natural_rounded, 3,
      ['facial', 'cleanup', 'clean-up', 'clean up', 'skin', 'face', 'glow']),
];

const _helpRules = [
  _GroupRule('laundry', 'Laundry & wardrobe', Icons.local_laundry_service_outlined, 3,
      ['laundry', 'iron', 'wardrobe', 'bedding', 'clothes', 'fold']),
  _GroupRule('kitchen', 'Kitchen & cooking', Icons.soup_kitchen_outlined, 1,
      ['dish', 'utensil', 'cook', 'meal', 'kitchen', 'chef', 'roti']),
  _GroupRule('cleaning', 'Cleaning help', Icons.cleaning_services_outlined, 2,
      ['clean', 'sweep', 'mop', 'dust', 'wiping', 'wipe', 'bathroom', 'toilet', 'window', 'trash', 'garbage', 'fridge']),
  _GroupRule('care', 'Elder & family care', Icons.elderly_rounded, 4,
      ['senior', 'elder', 'baby', 'child', 'patient', 'care']),
  _GroupRule('daily', 'Daily & hourly help', Icons.schedule_rounded, 0,
      ['maid', 'helper', 'help', 'monthly', 'hourly', 'hour', 'one-time', 'custom', 'house', 'move']),
];

const _applianceRules = [
  _GroupRule('ac', 'AC & cooling', Icons.ac_unit_rounded, 0,
      ['ac', 'air conditioner', 'cooler']),
  _GroupRule('washing', 'Washing machine', Icons.local_laundry_service_outlined, 1,
      ['washing', 'washer', 'dryer']),
  _GroupRule('kitchen', 'Kitchen appliances', Icons.kitchen_outlined, 2,
      ['refrigerator', 'fridge', 'microwave', 'oven', 'chimney', 'dishwasher', 'kitchen', 'hob', 'stove', 'mixer']),
  _GroupRule('water', 'Water purifier & geyser', Icons.water_drop_outlined, 3,
      ['ro', 'purifier', 'geyser', 'water heater', 'heater']),
  _GroupRule('tv', 'TV & electronics', Icons.tv_rounded, 4,
      ['tv', 'led', 'lcd', 'television', 'inverter', 'ups', 'battery', 'speaker']),
];

const _cleaningRules = [
  _GroupRule('commercial', 'Office & commercial', Icons.business_rounded, 4,
      ['commercial', 'office', 'shop']),
  _GroupRule('laundry', 'Laundry & ironing', Icons.local_laundry_service_outlined, 3,
      ['laundry', 'iron']),
  _GroupRule('furnish', 'Sofa & furnishing', Icons.chair_outlined, 2,
      ['sofa', 'carpet', 'mattress', 'curtain', 'upholstery', 'chair']),
  _GroupRule('kitchenbath', 'Kitchen & bathroom', Icons.bathtub_outlined, 1,
      ['kitchen', 'bathroom', 'toilet', 'dish', 'utensil', 'meal']),
  _GroupRule('home', 'Full home cleaning', Icons.home_outlined, 0,
      ['home', 'house', 'residential', 'deep', 'move', 'quick', 'full', 'flat', 'villa', 'dust', 'wiping', 'other']),
];

const _pestRules = [
  _GroupRule('termite', 'Termite & wood borer', Icons.forest_outlined, 1,
      ['termite', 'wood', 'borer']),
  _GroupRule('rodent', 'Rats & lizards', Icons.pest_control_rodent_outlined, 2,
      ['rodent', 'rat', 'mice', 'mouse', 'lizard']),
  _GroupRule('insects', 'Cockroach, ants & insects', Icons.bug_report_outlined, 0,
      ['cockroach', 'ant', 'bed', 'bug', 'mosquito', 'flea', 'fly', 'insect', 'spider']),
  _GroupRule('general', 'General & disinfection', Icons.sanitizer_outlined, 3,
      ['general', 'disinfect', 'saniti', 'residential', 'commercial', 'office', 'home']),
];
