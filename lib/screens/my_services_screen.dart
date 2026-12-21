import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/service_request_models.dart';
import '../providers/service_request_providers.dart';
import '../storefront/pricing.dart';
import '../storefront/store_icons.dart';
import '../widgets/state_views.dart';
import '../widgets/status_badge.dart';
import '../widgets/ui_kit.dart';
import 'service_browse_screen.dart';
import 'service_request_detail_screen.dart';

const _page = Color(0xFFF6F8FA);

// Bookings tab: the customer's service requests, split into Active and
// History, newest first.
class MyServicesScreen extends ConsumerWidget {
  const MyServicesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final requests = ref.watch(myServiceRequestsProvider);
    final items = requests.valueOrNull ?? const <ServiceRequestSummary>[];
    final active = items.where((r) => r.isActive).toList();
    final history = items.where((r) => !r.isActive).toList();

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: _page,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 16, 12),
                child: Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'My Bookings',
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              color: kInk,
                              letterSpacing: -0.5,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Track visits, experts and payments',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: kMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const ServiceBrowseScreen(),
                        ),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: kGreen,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        minimumSize: const Size(0, 40),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Book'),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                child: Container(
                  height: 46,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE9EEF3),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: TabBar(
                    indicatorSize: TabBarIndicatorSize.tab,
                    dividerColor: Colors.transparent,
                    splashBorderRadius: BorderRadius.circular(10),
                    indicator: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.07),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    labelColor: kInk,
                    unselectedLabelColor: kMuted,
                    labelStyle: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                    unselectedLabelStyle: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                    tabs: [
                      _CountTab(
                        label: 'Active',
                        count: requests.hasValue ? active.length : null,
                      ),
                      _CountTab(
                        label: 'History',
                        count: requests.hasValue ? history.length : null,
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: requests.when(
                  data: (_) => TabBarView(
                    children: [
                      _RequestList(
                        items: active,
                        emptyIcon: Icons.event_available_rounded,
                        emptyTitle: 'No active bookings',
                        emptyMessage:
                            'Book a service and track your expert right here.',
                        showBookCta: true,
                      ),
                      _RequestList(
                        items: history,
                        emptyIcon: Icons.history_rounded,
                        emptyTitle: 'No past bookings yet',
                        emptyMessage:
                            'Completed and cancelled bookings show up here.',
                      ),
                    ],
                  ),
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (err, _) => Center(
                    child: AppErrorView(
                      error: err,
                      onRetry: () => ref.invalidate(myServiceRequestsProvider),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CountTab extends StatelessWidget {
  final String label;
  final int? count;
  const _CountTab({required this.label, this.count});

  @override
  Widget build(BuildContext context) => Tab(
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
        if (count != null) ...[
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
            decoration: BoxDecoration(
              color: const Color(0xFFDCFCE7),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$count',
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: Color(0xFF15803D),
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

class _RequestList extends ConsumerWidget {
  final List<ServiceRequestSummary> items;
  final IconData emptyIcon;
  final String emptyTitle;
  final String emptyMessage;
  final bool showBookCta;
  const _RequestList({
    required this.items,
    required this.emptyIcon,
    required this.emptyTitle,
    required this.emptyMessage,
    this.showBookCta = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Future<void> refresh() async => ref.invalidate(myServiceRequestsProvider);

    if (items.isEmpty) {
      return RefreshIndicator(
        onRefresh: refresh,
        child: ListView(
          children: [
            SizedBox(
              height: MediaQuery.of(context).size.height * 0.55,
              child: UiEmptyState(
                icon: emptyIcon,
                title: emptyTitle,
                message: emptyMessage,
                actionLabel: showBookCta ? 'Book a service' : null,
                onAction: showBookCta
                    ? () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const ServiceBrowseScreen(),
                        ),
                      )
                    : null,
              ),
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: refresh,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) => _BookingCard(request: items[index]),
      ),
    );
  }
}

class _BookingCard extends StatelessWidget {
  final ServiceRequestSummary request;
  const _BookingCard({required this.request});

  @override
  Widget build(BuildContext context) {
    final r = request;
    final color = StatusBadge.colorFor(r.status);
    final urgent = r.priority.toUpperCase() == 'URGENT';
    final cancelled = color == Colors.red;
    final needsYou = r.isActive && color == Colors.orange;
    final name = r.serviceName ?? 'Service request';
    final tint = storeTint(name);
    final when = formatVisitDay(r.scheduledDate);
    final payment = _payment(r);

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ServiceRequestDetailScreen(requestId: r.id),
          ),
        ),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: needsYou ? const Color(0xFFFDBA74) : kLine,
              width: needsYou ? 1.4 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (needsYou)
                Container(
                  color: const Color(0xFFFFF7ED),
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.notifications_active_rounded,
                        size: 15,
                        color: Color(0xFFEA580C),
                      ),
                      SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          'Needs your response — tap to review',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF9A3412),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: tint.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Icon(storeIcon(name), color: tint, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 15,
                                  height: 1.25,
                                  fontWeight: FontWeight.w800,
                                  color: cancelled ? kMuted : kInk,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Flexible(
                                    child: UiPill(
                                      text: customerStatusLabel(r.status),
                                      color: color,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '#${r.number}',
                                    maxLines: 1,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: kFaint,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (when != null || r.scheduledSlot != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: cancelled
                              ? const Color(0xFFF8FAFC)
                              : const Color(0xFFF0FDF4),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            if (when != null)
                              _Fact(
                                icon: Icons.event_rounded,
                                text: when,
                                strong: true,
                                muted: cancelled,
                              ),
                            if (when != null && r.scheduledSlot != null)
                              Container(
                                width: 1,
                                height: 16,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                                color: const Color(0xFFCBD5E1),
                              ),
                            if (r.scheduledSlot != null)
                              Flexible(
                                child: _Fact(
                                  icon: Icons.schedule_rounded,
                                  text: compactSlot(r.scheduledSlot!),
                                  strong: true,
                                  muted: cancelled,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                    if (when == null && r.scheduledSlot == null) ...[
                      const SizedBox(height: 10),
                      _Fact(
                        icon: Icons.calendar_today_rounded,
                        text: 'Booked on ${formatDisplayDate(r.createdAt)}',
                      ),
                    ],
                    if (r.addressLine != null) ...[
                      const SizedBox(height: 10),
                      _Fact(icon: Icons.place_outlined, text: r.addressLine!),
                    ],
                    if (r.expertName != null) ...[
                      const SizedBox(height: 8),
                      _Fact(
                        icon: Icons.engineering_outlined,
                        text: '${r.expertName} · your expert',
                      ),
                    ] else if (r.isActive && !needsYou) ...[
                      const SizedBox(height: 8),
                      const _Fact(
                        icon: Icons.person_search_outlined,
                        text: 'Assigning the best expert near you',
                      ),
                    ],
                    if (urgent) ...[
                      const SizedBox(height: 10),
                      const UiPill(
                        text: 'Urgent',
                        color: Color(0xFFDC2626),
                        icon: Icons.bolt_rounded,
                      ),
                    ],
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
                decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: Color(0xFFF1F5F9))),
                ),
                child: Row(
                  children: [
                    Expanded(child: _PriceLine(request: r)),
                    if (payment != null) ...[
                      UiPill(
                        text: payment.$1,
                        color: payment.$2,
                        icon: payment.$3,
                      ),
                      const SizedBox(width: 2),
                    ],
                    const Icon(Icons.chevron_right_rounded, color: kFaint),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PriceLine extends StatelessWidget {
  final ServiceRequestSummary request;
  const _PriceLine({required this.request});

  @override
  Widget build(BuildContext context) {
    final r = request;
    final total = r.priceTotal;
    if (total == null || total <= 0) {
      return const Text(
        'View details',
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: kGreen,
        ),
      );
    }
    final note = r.isEstimate ? '+ parts, if needed' : r.priceNote;
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: formatRupees(total),
            style: const TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: kInk,
            ),
          ),
          if (note != null)
            TextSpan(
              text: '  $note',
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: kMuted,
              ),
            ),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

class _Fact extends StatelessWidget {
  final IconData icon;
  final String text;
  final bool strong;
  final bool muted;
  const _Fact({
    required this.icon,
    required this.text,
    this.strong = false,
    this.muted = false,
  });

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(
        icon,
        size: 15,
        color: strong && !muted ? kGreen : const Color(0xFF94A3B8),
      ),
      const SizedBox(width: 7),
      Flexible(
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: strong ? 13 : 12.5,
            fontWeight: strong ? FontWeight.w700 : FontWeight.w500,
            color: muted
                ? kMuted
                : strong
                ? kInk
                : const Color(0xFF475569),
          ),
        ),
      ),
    ],
  );
}

/// "10:00 AM - 12:00 PM" → "10 AM – 12 PM", so it fits small phones.
String compactSlot(String slot) => slot
    .replaceAll(':00', '')
    .replaceAllMapped(_leadingZero, (m) => m[1]!)
    .replaceAll(' - ', ' – ');

final _leadingZero = RegExp(r'\b0(\d)');

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// "Today", "Tomorrow" or "Tue, 23 Dec".
String? formatVisitDay(String? iso) {
  final d = DateTime.tryParse(iso ?? '')?.toLocal();
  if (d == null) return null;
  final now = DateTime.now();
  final day = DateTime(d.year, d.month, d.day);
  final diff = day.difference(DateTime(now.year, now.month, now.day)).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Tomorrow';
  final year = d.year == now.year ? '' : ' ${d.year}';
  return '${_weekdays[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]}$year';
}

const _settledStatuses = {
  'SERVICE_COMPLETED',
  'FOLLOW_UP_PENDING',
  'HAPPY_CALL_PENDING',
  'ESTIMATE_REJECTED',
};

/// The payment chip: paid online at booking, paid, or due after the visit.
(String, Color, IconData)? _payment(ServiceRequestSummary r) {
  if (r.isPaidOnline) {
    return ('Paid online', const Color(0xFF15803D), Icons.verified_rounded);
  }
  if (r.status == 'PAID' || r.status == 'CLOSED') {
    return ('Paid', const Color(0xFF15803D), Icons.check_circle_rounded);
  }
  if (r.status == 'PAYMENT_PENDING' || r.status == 'PARTIALLY_PAID') {
    return ('Payment due', const Color(0xFFEA580C), Icons.payments_outlined);
  }
  if (r.status == 'CANCELLED' || _settledStatuses.contains(r.status)) {
    return null;
  }
  return (
    'Pay after service',
    const Color(0xFF475569),
    Icons.payments_outlined,
  );
}
