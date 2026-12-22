import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/finance_models.dart';
import '../models/reopen_models.dart';
import '../models/service_request_models.dart';
import '../models/realtime_models.dart';
import '../providers/service_request_providers.dart';
import '../providers/realtime_providers.dart';
import '../providers/finance_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/status_badge.dart';
import '../widgets/live_map_section.dart';
import '../widgets/state_views.dart';
import '../widgets/ui_kit.dart';
import 'service_visits_screen.dart';
import 'reschedule_screen.dart';
import 'cancel_request_screen.dart';
import 'estimate_review_screen.dart';
import '../widgets/gate_invite_card.dart';
import 'proforma_review_screen.dart';
import 'invoice_view_screen.dart';
import 'reopen_request_screen.dart';
import 'feedback_screen.dart';

// Per docs/rohit/05-customer-app-screen-list.md "Tracking" — Service Request
// Detail (status timeline, technician info, live map).
class ServiceRequestDetailScreen extends ConsumerStatefulWidget {
  final String requestId;
  const ServiceRequestDetailScreen({super.key, required this.requestId});

  @override
  ConsumerState<ServiceRequestDetailScreen> createState() =>
      _ServiceRequestDetailScreenState();
}

class _ServiceRequestDetailScreenState
    extends ConsumerState<ServiceRequestDetailScreen> {
  String get requestId => widget.requestId;
  bool _confirming = false;

  Future<void> _confirmCompletion() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Completion'),
        content: const Text(
            'Confirm that the technician has completed this service? This moves your request forward to payment.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Not Yet')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Confirm')),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _confirming = true);
    try {
      await ref
          .read(serviceRequestRepositoryProvider)
          .confirmCompletion(requestId);
      ref.invalidate(serviceRequestDetailProvider(requestId));
      ref.invalidate(activityLogProvider(requestId));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Could not confirm: $e')));
      }
    } finally {
      if (mounted) setState(() => _confirming = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(serviceRequestDetailProvider(requestId));

    // Status/assignment changes arrive over the same socket room the Live
    // Map section listens on (serviceRequestRealtimeProvider) — refetching
    // the REST detail/history here instead of trying to patch the socket
    // payload directly into state keeps a single source of truth for what's
    // actually shown (the full ServiceRequestDetail/ActivityLogEntry
    // shapes), rather than juggling two representations of the same data.
    ref.listen(serviceRequestRealtimeProvider(requestId), (previous, next) {
      final event = next.valueOrNull;
      if (event?.type == RealtimeEventType.gateAccessChanged) {
        ref.invalidate(gateInviteProvider(requestId));
        return;
      }
      if (event != null && event.type != RealtimeEventType.locationUpdated) {
        ref.invalidate(gateInviteProvider(requestId));
        ref.invalidate(serviceRequestDetailProvider(requestId));
        ref.invalidate(activityLogProvider(requestId));
        ref.invalidate(serviceVisitsProvider(requestId));
        ref.invalidate(estimatesForRequestProvider(requestId));
        ref.invalidate(estimateForRequestProvider(requestId));
      }
    });

    return Scaffold(
      appBar: AppBar(title: const Text('Booking details')),
      body: detail.when(
        data: (sr) {
          final activityLog = ref.watch(activityLogProvider(requestId));
          final hasVisits = ref.watch(serviceVisitsProvider(requestId))
                  .valueOrNull?.isNotEmpty ?? false;
          final reopenHistory = ref.watch(reopenHistoryProvider(requestId))
                  .valueOrNull ?? const <ReopenRecord>[];
          final estimates = ref.watch(estimatesForRequestProvider(requestId))
                  .valueOrNull ?? const <Estimate>[];
          final waitingEstimate =
              estimates.where((e) => e.waitingForYou).firstOrNull;
          final proformaAwaitingAcceptance = sr.status == 'PAYMENT_PENDING' &&
              ref.watch(proformaForRequestProvider(requestId))
                      .valueOrNull?.status == 'SHARED';
          final invoice = (sr.status == 'PAYMENT_PENDING' ||
                  sr.status == 'PARTIALLY_PAID')
              ? ref.watch(invoiceForRequestProvider(requestId)).valueOrNull
              : null;
          final amountDue = invoice != null &&
                  invoice.status != 'CANCELLED' &&
                  invoice.outstanding > 0
              ? invoice.outstanding
              : null;
          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(serviceRequestDetailProvider(requestId));
              ref.invalidate(activityLogProvider(requestId));
              ref.invalidate(serviceVisitsProvider(requestId));
              ref.invalidate(reopenHistoryProvider(requestId));
              ref.invalidate(gateInviteProvider(requestId));
              ref.invalidate(estimatesForRequestProvider(requestId));
              ref.invalidate(estimateForRequestProvider(requestId));
              ref.invalidate(proformaForRequestProvider(requestId));
              ref.invalidate(invoiceForRequestProvider(requestId));
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              children: [
                _headerCard(context, sr),
                const SizedBox(height: 16),
                if (waitingEstimate != null) ...[
                  _estimateWaitingBanner(context, waitingEstimate),
                  const SizedBox(height: 16),
                ],
                if (sr.assignee != null) _technicianCard(context, sr.assignee!),
                if (sr.isActive && sr.assignee?.type == 'VENDOR')
                  GateInviteCard(requestId: requestId),
                if (sr.assignee != null && sr.isActive)
                  LiveMapSection(requestId: requestId),
                const UiSectionLabel('Booking details'),
                UiCard(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  child: Column(
                    children: [
                      if (sr.bookingPrice != null)
                        _infoCard(
                            context,
                            Icons.currency_rupee,
                            sr.bookingPrice!['mode'] == 'ESTIMATE'
                                ? 'Visit / inspection amount'
                                : 'Agreed booking price',
                            '₹${sr.bookingPrice!['total']} · ${sr.bookingPrice!['mode'] == 'HOURLY' ? '${sr.bookingPrice!['hours']} hours × ${sr.bookingPrice!['helpers']} helpers' : sr.bookingPrice!['mode']}'),
                      _infoCard(context, Icons.location_on_outlined, 'Address',
                          sr.addressLine),
                      if (sr.symptoms.isNotEmpty) ...[
                        const Divider(height: 1),
                        _infoCard(context, Icons.report_gmailerrorred_outlined,
                            'Issue', sr.symptoms.join(', ')),
                      ],
                      if (sr.notes != null && sr.notes!.isNotEmpty) ...[
                        const Divider(height: 1),
                        _infoCard(
                            context, Icons.notes_outlined, 'Notes', sr.notes!),
                      ],
                      if (sr.status == 'CANCELLED' &&
                          sr.cancelReason != null) ...[
                        const Divider(height: 1),
                        _infoCard(context, Icons.cancel_outlined,
                            'Cancellation reason', sr.cancelReason!),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                if (reopenHistory.isNotEmpty) ...[
                  _reopenHistoryCard(reopenHistory),
                  const SizedBox(height: 18),
                ],
                if (estimates.isNotEmpty) ...[
                  UiSectionLabel('Estimates (${estimates.length})'),
                  UiCard(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    child: Column(children: [
                      for (var i = 0; i < estimates.length; i++) ...[
                        if (i > 0) const Divider(height: 1),
                        _estimateRow(context, estimates[i]),
                      ],
                    ]),
                  ),
                  const SizedBox(height: 18),
                ],
                const UiSectionLabel('Booking timeline'),
                UiCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      activityLog.when(
                        data: (all) {
                          final entries = _customerTimeline(all);
                          return entries.isEmpty
                              ? const Text('No updates yet.',
                                  style: TextStyle(color: kMuted))
                              : Column(children: [
                                  for (var i = 0; i < entries.length; i++)
                                    _timelineEntry(entries[i],
                                        isLast: i == entries.length - 1,
                                        isFirst: i == 0)
                                ]);
                        },
                        loading: () =>
                            const Center(child: CircularProgressIndicator()),
                        error: (err, __) => AppErrorView(
                          error: err,
                          compact: true,
                          onRetry: () =>
                              ref.invalidate(activityLogProvider(requestId)),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                // The technician's own record of the job — diagnosis, parts
                // fitted, work notes and before/after photos. Previously none
                // of this reached the customer at all, even though they get
                // billed for the parts listed in it.
                if (hasVisits)
                  _actionButton(
                    context,
                    Icons.assignment_outlined,
                    'View Work Details',
                    () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => ServiceVisitsScreen(
                          requestId: requestId, requestNumber: sr.number),
                    )),
                  ),
                if (waitingEstimate != null ||
                    sr.status == 'ESTIMATE_SHARED' ||
                    sr.status == 'AWAITING_CUSTOMER_APPROVAL')
                  _actionButton(
                      context,
                      Icons.receipt_long_outlined,
                      'Review Estimate',
                      () => _openEstimate(context, waitingEstimate)),
                // The actual "move this request forward" action for this
                // status — previously the only thing offered here was "Rate
                // Your Experience", which submits feedback but never confirms
                // completion, so the request could sit stuck on this status
                // forever with no way for the customer to advance it.
                if (sr.status == 'CUSTOMER_CONFIRMATION_PENDING')
                  _actionButton(
                      context,
                      Icons.check_circle_outline,
                      _confirming ? 'Confirming...' : 'Confirm Completion',
                      _confirming ? () {} : _confirmCompletion),
                // The bill is auto-generated from the already-approved Estimate
                // (no re-typed amounts) but still needs this one explicit tap —
                // same reasoning as Confirm Completion above: a financial
                // commitment shouldn't advance silently without the customer
                // seeing it.
                if (sr.status == 'PAYMENT_PENDING' && proformaAwaitingAcceptance)
                  _actionButton(
                      context,
                      Icons.request_quote_outlined,
                      'Review Bill',
                      () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) =>
                              ProformaReviewScreen(requestId: requestId)))),
                // The money step, front and centre: once the invoice is out,
                // paying is one tap from the booking (it used to hide behind
                // View Invoice, so customers saw nothing to pay).
                if (amountDue != null)
                  _actionButton(
                      context,
                      Icons.payment_rounded,
                      'Pay ₹${amountDue.toStringAsFixed(0)}',
                      () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) =>
                              InvoiceViewScreen(requestId: requestId)))),
                if (sr.status == 'PAYMENT_PENDING' ||
                    sr.status == 'PARTIALLY_PAID' ||
                    sr.status == 'PAID')
                  _actionButton(
                      context,
                      Icons.receipt_outlined,
                      'View Invoice',
                      () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) =>
                              InvoiceViewScreen(requestId: requestId)))),
                if (sr.status == 'SERVICE_COMPLETED' ||
                    sr.status == 'CUSTOMER_CONFIRMATION_PENDING')
                  _actionButton(
                      context,
                      Icons.star_outline,
                      'Rate Your Experience',
                      () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => FeedbackScreen(requestId: requestId)))),
                if (sr.status == 'APPOINTMENT_SCHEDULED')
                  _actionButton(
                      context,
                      Icons.event_repeat,
                      'Reschedule',
                      () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) =>
                              RescheduleScreen(requestId: requestId)))),
                if (isCancellableStatus(sr.status))
                  _actionButton(
                    context,
                    Icons.close,
                    'Cancel Request',
                    () async {
                      final cancelled = await Navigator.of(context).push<bool>(
                        MaterialPageRoute(
                            builder: (_) =>
                                CancelRequestScreen(requestId: requestId)),
                      );
                      if (cancelled == true) {
                        ref.invalidate(serviceRequestDetailProvider(requestId));
                        ref.invalidate(activityLogProvider(requestId));
                        ref.invalidate(myServiceRequestsProvider);
                      }
                    },
                    destructive: true,
                  ),
                if (sr.status == 'CLOSED' || sr.status == 'PAID')
                  _actionButton(
                      context,
                      Icons.replay,
                      'Reopen Request',
                      () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) =>
                              ReopenRequestScreen(requestId: requestId)))),
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: AppErrorView(
            error: err,
            onRetry: () =>
                ref.invalidate(serviceRequestDetailProvider(requestId)),
          ),
        ),
      ),
    );
  }

  // Status hero: service, booking number and the current status in its colour.
  void _openEstimate(BuildContext context, Estimate? estimate) {
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => EstimateReviewScreen(
            requestId: requestId, estimateId: estimate?.id)));
  }

  /// Shown at the top while the technician waits for the customer's answer.
  Widget _estimateWaitingBanner(BuildContext context, Estimate e) {
    const amber = Color(0xFFC2410C);
    return UiCard(
      color: const Color(0xFFFFF7ED),
      onTap: () => _openEstimate(context, e),
      child: Row(children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
              color: amber.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12)),
          child: const Icon(Icons.receipt_long_rounded, color: amber),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                  e.kind == 'ADDITIONAL'
                      ? 'Extra work needs your approval'
                      : 'Estimate needs your approval',
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, color: kInk, fontSize: 15)),
              const SizedBox(height: 2),
              Text('${e.number} · ₹${e.total.toStringAsFixed(0)} · ${e.items.length} item${e.items.length == 1 ? '' : 's'}',
                  style: const TextStyle(color: kMuted, fontSize: 12.5)),
            ],
          ),
        ),
        const SizedBox(width: 8),
        FilledButton(
          onPressed: () => _openEstimate(context, e),
          style: FilledButton.styleFrom(
              backgroundColor: amber,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              minimumSize: const Size(0, 38)),
          child: const Text('Review'),
        ),
      ]),
    );
  }

  Widget _estimateRow(BuildContext context, Estimate e) {
    final (label, color) = switch (e.status) {
      'SHARED' => ('Waiting for you', const Color(0xFFC2410C)),
      'APPROVED' || 'CONVERTED' => switch (e.approvedVia) {
          'CUSTOMER_APP' => ('Approved in app', kGreen),
          'ON_SITE_SIGNATURE' => ('Signed on site', kGreen),
          _ => ('Approved', kGreen),
        },
      'REJECTED' => ('Declined', const Color(0xFFDC2626)),
      'EXPIRED' => ('Expired', kMuted),
      _ => ('Being prepared', kMuted),
    };
    return InkWell(
      onTap: () => _openEstimate(context, e),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Flexible(
                    child: Text(e.number,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, color: kInk)),
                  ),
                  if (e.kind == 'ADDITIONAL') ...[
                    const SizedBox(width: 6),
                    const UiPill(text: 'Extra work', color: Color(0xFF7C3AED)),
                  ],
                ]),
                const SizedBox(height: 2),
                Text('${e.items.length} item${e.items.length == 1 ? '' : 's'} · ₹${e.total.toStringAsFixed(0)}',
                    style: const TextStyle(color: kMuted, fontSize: 12.5)),
              ],
            ),
          ),
          UiPill(text: label, color: color),
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right_rounded, color: kMuted, size: 20),
        ]),
      ),
    );
  }

  Widget _headerCard(BuildContext context, ServiceRequestDetail sr) {
    final color = StatusBadge.colorFor(sr.status);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: kLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              UiIconTile(
                  icon: Icons.home_repair_service_rounded,
                  color: color,
                  size: 46),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(sr.serviceName ?? 'Service request',
                        style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: kInk)),
                    const SizedBox(height: 3),
                    Text('Booking #${sr.number}',
                        style: const TextStyle(fontSize: 12.5, color: kMuted)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(Icons.radio_button_checked_rounded,
                    size: 16, color: color),
                const SizedBox(width: 8),
                const Text('Status: ',
                    style: TextStyle(fontSize: 13, color: kMuted)),
                Expanded(
                  child: Text(customerStatusLabel(sr.status),
                      style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: color)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _technicianCard(
      BuildContext context, ServiceRequestAssignee assignee) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: UiCard(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration:
                  const BoxDecoration(color: kInk, shape: BoxShape.circle),
              child: const Icon(Icons.engineering_rounded,
                  color: Colors.white, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Your professional',
                      style: TextStyle(fontSize: 11.5, color: kMuted)),
                  const SizedBox(height: 2),
                  Text(assignee.name ?? 'Technician assigned',
                      style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: kInk)),
                ],
              ),
            ),
            const UiPill(
                text: 'Assigned', color: kGreen, icon: Icons.verified_rounded),
          ],
        ),
      ),
    );
  }

  Widget _infoCard(
      BuildContext context, IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: kFaint),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(color: kMuted, fontSize: 12)),
                const SizedBox(height: 3),
                Text(value,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13.5,
                        color: kInk,
                        height: 1.35)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Newest first. A step with the same label and no note as the one just
  // above it (automatic retries, several hops at once) adds nothing, so it
  // is dropped.
  static List<ActivityLogEntry> _customerTimeline(List<ActivityLogEntry> all) {
    final out = <ActivityLogEntry>[];
    for (final e in all) {
      final prev = out.isEmpty ? null : out.last;
      if (prev != null &&
          e.customerNote == null &&
          prev.customerNote == null &&
          _entryLabel(prev) == _entryLabel(e)) {
        continue;
      }
      out.add(e);
    }
    return out;
  }

  static String _entryLabel(ActivityLogEntry e) =>
      e.action == 'STATUS_CHANGED' && e.toStatus != null
          ? _timelineLabel(e.toStatus!)
          : _timelineLabel(e.action);

  static String _timelineLabel(String action) {
    if (action == 'CREATED') return 'Request received';
    if (action == 'CANCELLED') return 'Booking cancelled';
    if (action == 'ASSIGNED_TO_BRANCH' ||
        action == 'ASSIGNED_TO_SUB_BRANCH' ||
        action == 'ASSIGNED_TO_TEAM' ||
        action == 'OUTSOURCED' ||
        action == 'REASSIGNMENT_REQUIRED') {
      return 'Finding technician';
    }
    final friendly = customerStatusLabel(action);
    if (friendly != action.replaceAll('_', ' ')) return friendly;
    final words = action.replaceAll('_', ' ').toLowerCase();
    return words.isEmpty ? words : words[0].toUpperCase() + words.substring(1);
  }

  Widget _timelineEntry(ActivityLogEntry entry,
      {required bool isLast, bool isFirst = false}) {
    return IntrinsicHeight(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Column(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  margin: const EdgeInsets.only(top: 3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isFirst ? kGreen : Colors.white,
                    border: Border.all(
                        color: isFirst ? kGreen : const Color(0xFFCBD5E1),
                        width: 2),
                  ),
                ),
                if (!isLast)
                  Expanded(
                      child:
                          Container(width: 2, color: const Color(0xFFE2E8F0))),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_entryLabel(entry),
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                            color: isFirst ? kInk : const Color(0xFF334155))),
                    if (entry.customerNote != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(entry.customerNote!,
                            style: const TextStyle(fontSize: 12)),
                      ),
                    const SizedBox(height: 2),
                    Text(
                      formatDisplayDateTime(entry.timestamp),
                      style: const TextStyle(color: kFaint, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // A customer-initiated reopen starts PENDING and needs staff approval
  // (reopenRecords.model.ts), so without this the customer tapped "Reopen",
  // got a success toast, and then had no way to learn whether it was ever
  // approved. The /reopen-requests list endpoint is happyCalls-gated, but
  // this per-request history is serviceRequests:view at OWN scope.
  Widget _reopenHistoryCard(List<ReopenRecord> records) {
    return UiCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Reopen requests',
              style: TextStyle(
                  fontWeight: FontWeight.w700, fontSize: 15, color: kInk)),
          const SizedBox(height: 12),
          for (final record in records) _reopenRow(record),
        ],
      ),
    );
  }

  Widget _reopenRow(ReopenRecord record) {
    final color = switch (record.status) {
      'APPROVED' => const Color(0xFF16A34A),
      'REJECTED' => Colors.red,
      _ => const Color(0xFFF59E0B),
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Reopen #${record.reopenCount}',
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                ),
                Text(
                  reopenStatusLabel(record.status),
                  style: TextStyle(
                      color: color,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Text(record.reason,
                style: const TextStyle(fontSize: 12.5, height: 1.4)),
            if (record.status == 'REJECTED' &&
                record.rejectionReason != null) ...[
              const SizedBox(height: 5),
              Text(
                'Reason: ${record.rejectionReason}',
                style: const TextStyle(
                    fontSize: 12, color: AppColors.neutral500, height: 1.4),
              ),
            ],
            if (!record.withinPolicyWindow) ...[
              const SizedBox(height: 5),
              const Text(
                'Raised outside the standard reopen window',
                style: TextStyle(fontSize: 11.5, color: AppColors.neutral500),
              ),
            ],
            if (record.reopenedAt != null) ...[
              const SizedBox(height: 5),
              Text(
                '${record.reopenedAt!.day.toString().padLeft(2, '0')}/${record.reopenedAt!.month.toString().padLeft(2, '0')}/${record.reopenedAt!.year}',
                style:
                    const TextStyle(fontSize: 11, color: AppColors.neutral500),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _actionButton(
      BuildContext context, IconData icon, String label, VoidCallback onTap,
      {bool destructive = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SizedBox(
        width: double.infinity,
        child: destructive
            ? OutlinedButton.icon(
                onPressed: onTap,
                icon: Icon(icon, size: 18),
                label: Text(label),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFDC2626),
                  backgroundColor: const Color(0xFFFEF2F2),
                  side: const BorderSide(color: Color(0xFFFECACA)),
                  minimumSize: const Size.fromHeight(50),
                ),
              )
            : FilledButton.icon(
                onPressed: onTap,
                icon: Icon(icon, size: 18),
                label: Text(label)),
      ),
    );
  }
}
