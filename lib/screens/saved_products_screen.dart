import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/booking_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/add_product_sheet.dart';
import '../widgets/state_views.dart';

// Per docs/rohit/05-customer-app-screen-list.md "Profile" — Saved Products.
class SavedProductsScreen extends ConsumerWidget {
  const SavedProductsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final products = ref.watch(customerProductsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Saved Appliances')),
      body: products.when(
        data: (items) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FilledButton.icon(
                onPressed: () => showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  builder: (sheetContext) => AddProductSheet(
                    onAdded: (_) {
                      Navigator.of(sheetContext).pop();
                      ref.invalidate(customerProductsProvider);
                    },
                  ),
                ),
                icon: const Icon(Icons.add),
                label: const Text('Add Appliance'),
              ),
              const SizedBox(height: 20),
              if (items.isEmpty)
                Expanded(
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.build_outlined, color: AppColors.neutral200, size: 44),
                        const SizedBox(height: 12),
                        const Text('No saved appliances yet.', style: TextStyle(color: AppColors.neutral500)),
                      ],
                    ),
                  ),
                )
              else
                Expanded(
                  child: ListView.separated(
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, i) {
                      final p = items[i];
                      return Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
                              child: Icon(Icons.build_outlined, color: Theme.of(context).colorScheme.primary, size: 20),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('${p.brandLabel} ${p.productTypeLabel}', style: const TextStyle(fontWeight: FontWeight.w600)),
                                  if (p.modelNumber != null && p.modelNumber!.isNotEmpty)
                                    Text(p.modelNumber!, style: const TextStyle(color: AppColors.neutral500, fontSize: 12)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: AppErrorView(error: err, onRetry: () => ref.invalidate(customerProductsProvider)),
        ),
      ),
    );
  }
}
