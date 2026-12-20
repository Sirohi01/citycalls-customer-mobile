import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/booking_models.dart';
import '../../models/catalog_models.dart';
import '../../providers/booking_providers.dart';
import '../../storefront/pricing.dart';
import '../../widgets/add_product_sheet.dart';
import 'address_select_screen.dart';
import '../../widgets/state_views.dart';

// Per docs/rohit/05-customer-app-screen-list.md "Booking" — Product Select/Add,
// Stage 1 of docs/manish/06-complete-workflow-document.md.
class ProductSelectScreen extends ConsumerStatefulWidget {
  final BookingDraft draft;
  const ProductSelectScreen({super.key, required this.draft});

  @override
  ConsumerState<ProductSelectScreen> createState() =>
      _ProductSelectScreenState();
}

/// What to call the appliance in "Add new …": the service's own type
/// ("Split AC"), the word several types share ("AC"), else "appliance".
String applianceNoun(List<String> labels) {
  final clean = labels
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .toSet()
      .toList();
  if (clean.isEmpty) return 'appliance';
  if (clean.length == 1) return clean.first;
  final last = clean.map((l) => l.split(RegExp(r'\s+')).last).toSet();
  return last.length == 1 ? last.first : 'appliance';
}

class _ProductSelectScreenState extends ConsumerState<ProductSelectScreen> {
  static const _maxAppliances = 10;
  // In the order the customer picked them.
  final List<String> _selected = [];

  void _toggle(String id) {
    setState(() {
      if (_selected.contains(id)) {
        _selected.remove(id);
      } else if (_selected.length < _maxAppliances) {
        _selected.add(id);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('You can book up to 10 appliances in one visit'),
          ),
        );
      }
    });
  }

  void _proceed(List<String> productIds, String noun) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AddressSelectScreen(
          draft: widget.draft.copyWith(
            customerProductIds: productIds,
            applianceLabel: productIds.length > 1 ? '${noun}s' : noun,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final products = ref
        .watch(customerProductsProvider)
        .whenData(
          (items) => items
              .where(
                (product) =>
                    widget.draft.acceptsProductType(product.productTypeId),
              )
              .toList(),
        );
    final types =
        ref.watch(productTypesProvider).valueOrNull ??
        const <ServiceCategory>[];
    final noun =
        widget.draft.applianceLabel ??
        applianceNoun(
          types
              .where((t) => widget.draft.acceptsProductType(t.id))
              .map((t) => t.label)
              .toList(),
        );
    final available =
        products.valueOrNull?.map((p) => p.id).toSet() ?? const <String>{};
    final selected = _selected.where(available.contains).toList();
    final charge = widget.draft.serviceCharge;
    final stepNo = widget.draft.stepNumber(1);
    final steps = widget.draft.totalSteps;

    return Scaffold(
      backgroundColor: const Color(0xFFF6F7F9),
      body: Stack(
        children: [
          // Background Gradient matching the UI
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 350,
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFFE8F6EC),
                    Color(0xFFF2F8F3),
                    Color(0xFFF6F7F9),
                  ],
                  stops: [0.0, 0.5, 1.0],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // --- Custom Header (Back Button & Title) ---
                Padding(
                  padding: const EdgeInsets.only(
                    top: 16,
                    left: 20,
                    right: 20,
                    bottom: 12,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            InkWell(
                              onTap: () => Navigator.pop(context),
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: Colors.grey.shade200,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.02,
                                      ),
                                      blurRadius: 4,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.arrow_back,
                                  color: Color(0xFF16A34A),
                                  size: 20,
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Flexible(
                              child: Text(
                                'Select $noun',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black87,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      RichText(
                        text: TextSpan(
                          children: [
                            TextSpan(
                              text: 'Step $stepNo ',
                              style: const TextStyle(
                                color: Color(0xFF16A34A),
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                            TextSpan(
                              text: 'of $steps',
                              style: const TextStyle(
                                color: Colors.black54,
                                fontWeight: FontWeight.w500,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // --- Progress ---
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 4,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 16),
                      // Progress Bar
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: stepNo / steps,
                          minHeight: 5,
                          backgroundColor: Colors.grey.shade200,
                          valueColor: const AlwaysStoppedAnimation(
                            Color(0xFF16A34A),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // --- Question Card ---
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF0FDF4),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.devices_other_rounded,
                          color: Color(0xFF16A34A),
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Which ones need',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.black87,
                                height: 1.2,
                              ),
                            ),
                            Text(
                              '${widget.draft.serviceName}?',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF16A34A),
                                height: 1.2,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              charge > 0
                                  ? 'Pick one or more — ${formatRupees(charge)} service charge each. Parts, if needed, are quoted before work starts.'
                                  : 'Pick one or more. Parts, if needed, are quoted before work starts.',
                              style: const TextStyle(
                                color: Colors.black54,
                                fontSize: 13,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // --- Product List ---
                Expanded(
                  child: products.when(
                    data: (items) => ListView(
                      padding: const EdgeInsets.only(top: 8, bottom: 20),
                      children: [
                        ...items.map(
                          (p) => _ProductTile(
                            title: '${p.brandLabel} ${p.productTypeLabel}',
                            subtitle: p.modelNumber,
                            icon: _applianceIcon(p.productTypeLabel),
                            selected: selected.contains(p.id),
                            onTap: () => _toggle(p.id),
                          ),
                        ),
                        if (widget.draft.applicableProductTypeIds.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 12,
                            ),
                            child: Text(
                              'No appliance types are configured for this service. You can continue with Skip.',
                            ),
                          )
                        else
                          _ProductTile(
                            title: 'Add new $noun',
                            icon: Icons.add,
                            isAction: true,
                            selected: false,
                            onTap: () => _showAddProductSheet(context),
                          ),
                      ],
                    ),
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (err, _) => Center(
                      child: AppErrorView(
                        error: err,
                        onRetry: () => ref.invalidate(customerProductsProvider),
                      ),
                    ),
                  ),
                ),

                // --- Sticky Bottom Action ---
                if (products.hasValue)
                  Container(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 10,
                          offset: const Offset(0, -4),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (selected.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Row(
                              children: [
                                Text(
                                  '${selected.length} selected',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                    color: Colors.black87,
                                  ),
                                ),
                                const Spacer(),
                                if (charge > 0)
                                  Text(
                                    '${selected.length} × ${formatRupees(charge)} = ${formatRupees(charge * selected.length)}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 14,
                                      color: Color(0xFF16A34A),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        Row(
                          children: [
                            Expanded(
                              child: InkWell(
                                onTap: () => _proceed(const [], noun),
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: const Color(0xFF16A34A),
                                      width: 1.5,
                                    ),
                                  ),
                                  alignment: Alignment.center,
                                  child: const Text(
                                    'Skip',
                                    style: TextStyle(
                                      color: Color(0xFF16A34A),
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: InkWell(
                                onTap: selected.isEmpty
                                    ? null
                                    : () => _proceed(selected, noun),
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color: selected.isNotEmpty
                                        ? const Color(0xFF16A34A)
                                        : Colors.grey.shade400,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  alignment: Alignment.center,
                                  child: const Text(
                                    'Continue',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showAddProductSheet(BuildContext context) {
    // No backgroundColor override: the sheet's white rounded surface comes from
    // the theme, and a transparent one left the form floating on the dimmed
    // screen behind it.
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => AddProductSheet(
        allowedProductTypeIds: widget.draft.applicableProductTypeIds,
        onAdded: (newId) {
          Navigator.of(sheetContext).pop();
          ref.invalidate(customerProductsProvider);
          // The appliance they just added is one they want to book for.
          if (newId != null && !_selected.contains(newId)) {
            setState(() => _selected.add(newId));
          }
        },
      ),
    );
  }
}

// Picks a glyph from the appliance type's name so a washing machine doesn't
// show up with an AC icon. Unknown types get a generic appliance icon.
IconData _applianceIcon(String productType) {
  final t = productType.toLowerCase();
  if (RegExp(r'\bac\b').hasMatch(t) || t.contains('air cond')) {
    return Icons.ac_unit;
  }
  if (t.contains('wash') || t.contains('laundry')) {
    return Icons.local_laundry_service_outlined;
  }
  if (t.contains('fridge') || t.contains('refrigerator')) {
    return Icons.kitchen_outlined;
  }
  if (RegExp(r'\btv\b').hasMatch(t) || t.contains('television')) {
    return Icons.tv_outlined;
  }
  if (t.contains('microwave') || t.contains('oven')) {
    return Icons.microwave_outlined;
  }
  if (t.contains('water') ||
      t.contains('purif') ||
      RegExp(r'\bro\b').hasMatch(t)) {
    return Icons.water_drop_outlined;
  }
  if (t.contains('geyser') || t.contains('heater')) {
    return Icons.thermostat_outlined;
  }
  if (t.contains('fan') || t.contains('cooler')) return Icons.air_rounded;
  return Icons.devices_other_outlined;
}

class _ProductTile extends StatelessWidget {
  static const _green = Color(0xFF16A34A);

  final String title;
  final String? subtitle;
  final IconData icon;
  final bool selected;
  // "Add new AC" - styled as an action, never shown as selected.
  final bool isAction;
  final VoidCallback onTap;
  const _ProductTile({
    required this.title,
    this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
    this.isAction = false,
  });

  @override
  Widget build(BuildContext context) {
    final highlight = isAction || selected;

    return Container(
      margin: const EdgeInsets.only(bottom: 12, left: 20, right: 20),
      decoration: BoxDecoration(
        color: isAction ? const Color(0xFFF7FDF9) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: selected
              ? _green
              : isAction
              ? _green.withValues(alpha: 0.4)
              : Colors.grey.shade200,
          width: selected ? 1.5 : 1,
        ),
        boxShadow: [
          if (!selected && !isAction)
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
        ],
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: highlight
                          ? const Color(0xFFF0FDF4)
                          : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      icon,
                      color: highlight ? _green : Colors.black38,
                      size: isAction ? 24 : 28,
                    ),
                  ),
                  if (selected)
                    Positioned(
                      top: -6,
                      left: -6,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: _green,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.check,
                          color: Colors.white,
                          size: 14,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: isAction
                            ? const Color(0xFF166534)
                            : Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (isAction)
                      const Text(
                        'Brand, type and model number',
                        style: TextStyle(color: Colors.black54, fontSize: 12),
                      )
                    else ...[
                      if (subtitle != null && subtitle!.trim().isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            'Model: ${subtitle!.trim()}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.black54,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF0FDF4),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.bookmark_outline_rounded,
                              color: _green,
                              size: 14,
                            ),
                            SizedBox(width: 4),
                            Text(
                              'Saved appliance',
                              style: TextStyle(
                                color: _green,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Icon(
                isAction
                    ? Icons.add_circle_outline_rounded
                    : selected
                    ? Icons.check_box_rounded
                    : Icons.check_box_outline_blank_rounded,
                color: isAction || selected ? _green : Colors.black38,
                size: 24,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
