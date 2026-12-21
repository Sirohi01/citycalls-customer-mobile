import 'package:url_launcher/url_launcher.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/finance_models.dart';
import '../providers/finance_providers.dart';
import '../providers/service_request_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/status_badge.dart';
import '../widgets/state_views.dart';

// Per docs/rohit/05-customer-app-screen-list.md "Estimates & Payments" —
// Estimate Review & Approve/Reject.
class EstimateReviewScreen extends ConsumerStatefulWidget {
  final String requestId;
  /// A specific estimate from the booking's list; else the one waiting for
  /// the customer (or the latest).
  final String? estimateId;
  const EstimateReviewScreen({super.key, required this.requestId, this.estimateId});

  @override
  ConsumerState<EstimateReviewScreen> createState() => _EstimateReviewScreenState();
}

class _EstimateReviewScreenState extends ConsumerState<EstimateReviewScreen> {
  bool _submitting = false;

  Future<void> _respond(bool approve) async {
    if (!approve) {
      final sure = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Decline this estimate?'),
          content: const Text('The technician will not do this work. Our team may call you to talk it through.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep it')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Decline')),
          ],
        ),
      );
      if (sure != true) return;
    }
    setState(() => _submitting = true);
    try {
      final estimate = (await ref.read(_estimateProvider.future))!;
      if (approve) {
        await ref.read(financeRepositoryProvider).approveEstimate(estimate.id);
      } else {
        await ref.read(financeRepositoryProvider).rejectEstimate(estimate.id);
      }
      ref.invalidate(estimateForRequestProvider(widget.requestId));
      ref.invalidate(estimatesForRequestProvider(widget.requestId));
      ref.invalidate(serviceRequestDetailProvider(widget.requestId));
      ref.invalidate(myServiceRequestsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(approve
                ? 'Approved. Your technician can start the work.'
                : 'Estimate declined.')));
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(describeError(e))));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  /// The estimate this screen shows: the chosen one, else the actionable one.
  late final _estimateProvider = FutureProvider.autoDispose<Estimate?>((ref) async {
    final id = widget.estimateId;
    if (id == null) return ref.watch(estimateForRequestProvider(widget.requestId).future);
    final all = await ref.watch(estimatesForRequestProvider(widget.requestId).future);
    return all.where((e) => e.id == id).firstOrNull;
  });

  @override
  Widget build(BuildContext context) {
    final estimate = ref.watch(_estimateProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Review Estimate'), actions: [IconButton(tooltip: 'Download PDF', icon: const Icon(Icons.download_outlined), onPressed: estimate.asData?.value == null ? null : () async { try { final url = await ref.read(financeRepositoryProvider).documentUrl('ESTIMATE', estimate.asData!.value!.id); await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication); } catch (e) { if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not download PDF: $e'))); } })]),
      body: estimate.when(
        data: (e) {
          if (e == null) return const Center(child: Text('No estimate found for this request yet.', style: TextStyle(color: AppColors.neutral500)));
          final canRespond = e.status == 'SHARED';
          return Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
                        child: Icon(Icons.receipt_long_outlined, color: Theme.of(context).colorScheme.primary),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(e.number, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                            if (estimateNote(e) != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(estimateNote(e)!, style: const TextStyle(color: AppColors.neutral500, fontSize: 12)),
                              ),
                          ],
                        ),
                      ),
                      StatusBadge(status: e.status),
                    ],
                  ),
                ),
                if (canRespond) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: const Color(0xFFFFF7ED), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFFED7AA))),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.info_outline, size: 18, color: Color(0xFFC2410C)),
                        SizedBox(width: 8),
                        Expanded(child: Text('Your technician is waiting for your answer. Approve to let them start; the final bill follows this estimate.', style: TextStyle(fontSize: 13, color: Color(0xFF7C2D12)))),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: ListView.separated(
                      itemCount: e.items.length,
                      separatorBuilder: (_, __) => const Divider(height: 20, color: AppColors.neutral200),
                      itemBuilder: (context, i) {
                        final item = e.items[i];
                        return Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(item.description, style: const TextStyle(fontWeight: FontWeight.w600)),
                                  Text('${item.qty.toStringAsFixed(0)} x ₹${item.unitPrice.toStringAsFixed(0)}', style: const TextStyle(color: AppColors.neutral500, fontSize: 12)),
                                ],
                              ),
                            ),
                            Text('₹${item.lineTotal.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.w600)),
                          ],
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    children: [
                      _totalRow('Subtotal', e.subtotal),
                      if (e.discount > 0) _totalRow('Discount', -e.discount),
                      const Divider(color: AppColors.neutral200),
                      _totalRow('Total', e.total, bold: true),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                if (canRespond)
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(foregroundColor: Colors.red, side: const BorderSide(color: Colors.red), minimumSize: const Size.fromHeight(48)),
                          onPressed: _submitting ? null : () => _respond(false),
                          icon: const Icon(Icons.close, size: 18),
                          label: const Text('Reject'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _submitting ? null : () => _respond(true),
                          icon: _submitting
                              ? const SizedBox(height: 16, width: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : const Icon(Icons.check, size: 18),
                          label: Text(_submitting ? 'Submitting...' : 'Approve'),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: AppErrorView(
            error: err,
            onRetry: () {
              ref.invalidate(estimateForRequestProvider(widget.requestId));
              ref.invalidate(estimatesForRequestProvider(widget.requestId));
            },
          ),
        ),
      ),
    );
  }

  Widget _totalRow(String label, double value, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: bold ? AppColors.black : AppColors.neutral500, fontWeight: bold ? FontWeight.bold : FontWeight.normal)),
          Text(
            '₹${value.toStringAsFixed(0)}',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: bold ? 17 : 14, color: bold ? AppColors.black : AppColors.neutral900),
          ),
        ],
      ),
    );
  }
}

/// One line under the estimate number: extra work, and who approved it.
String? estimateNote(Estimate e) {
  final parts = <String>[
    if (e.kind == 'ADDITIONAL') 'Extra work',
    if (e.isApproved)
      switch (e.approvedVia) {
        'CUSTOMER_APP' => 'Approved by you in the app',
        'ON_SITE_SIGNATURE' => 'You signed on the technician\'s phone',
        _ => 'Approved',
      },
    if (e.status == 'SHARED') 'Waiting for your approval',
    if (e.status == 'REJECTED') 'Declined',
  ];
  return parts.isEmpty ? null : parts.join(' · ');
}
