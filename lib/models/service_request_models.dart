// Mirrors citycalls-api's ServiceRequest shape (serviceRequests.model.ts).
// The list endpoint doesn't populate the service name (only customer/assignee) —
// so `serviceName` is nullable and only ever set from the detail endpoint.

// Internal statuses cover org-assignment mechanics (which branch/team/vendor
// picked it up) that mean nothing to a customer — collapsed to customer-
// friendly phrasing here rather than showing the raw enum. Keep in sync with
// citycalls-api's SERVICE_REQUEST_STATUSES (serviceRequests.model.ts).
const _customerStatusLabels = {
  'NEW': 'Request Received',
  'NEEDS_MANUAL_BRANCH_ASSIGNMENT': 'Request Received',
  'ASSIGNED_TO_BRANCH': 'Finding Technician',
  'ASSIGNED_TO_SUB_BRANCH': 'Finding Technician',
  'ASSIGNED_TO_TEAM': 'Finding Technician',
  'ASSIGNED_TO_EMPLOYEE': 'Technician Assigned',
  'ASSIGNED_TO_VENDOR': 'Technician Assigned',
  'OUTSOURCED': 'Finding Technician',
  'REASSIGNMENT_REQUIRED': 'Finding Technician',
  'ACCEPTED': 'Request Accepted',
  'APPOINTMENT_SCHEDULED': 'Appointment Scheduled',
  'RESCHEDULED': 'Rescheduled',
  'CUSTOMER_UNAVAILABLE': 'Reschedule Needed',
  'TECHNICIAN_EN_ROUTE': 'Technician On The Way',
  'TECHNICIAN_ARRIVED': 'Technician Arrived',
  'INSPECTION_STARTED': 'Inspection In Progress',
  'INSPECTION_COMPLETED': 'Inspection Completed',
  'ESTIMATE_PENDING': 'Preparing Estimate',
  'ESTIMATE_SHARED': 'Estimate Ready',
  'AWAITING_CUSTOMER_APPROVAL': 'Awaiting Your Approval',
  'ESTIMATE_APPROVED': 'Estimate Approved',
  'ESTIMATE_REJECTED': 'Estimate Rejected',
  'PARTS_PENDING': 'Waiting For Parts',
  'WORK_STARTED': 'Work Started',
  'WORK_IN_PROGRESS': 'Work In Progress',
  'ON_HOLD': 'On Hold',
  'SERVICE_COMPLETED': 'Service Completed',
  'CUSTOMER_CONFIRMATION_PENDING': 'Awaiting Your Confirmation',
  'PAYMENT_PENDING': 'Payment Pending',
  'PARTIALLY_PAID': 'Partially Paid',
  'PAID': 'Paid',
  'FOLLOW_UP_PENDING': 'Service Completed',
  'HAPPY_CALL_PENDING': 'Service Completed',
  'CLOSED': 'Closed',
  'REOPENED': 'Reopened',
  'CANCELLED': 'Cancelled',
};

String customerStatusLabel(String status) =>
    _customerStatusLabels[status] ?? status.replaceAll('_', ' ');

// Mirrors scripts/seed.ts's PRE_PAID_STATUSES exactly — every status the
// backend's status-transition engine actually allows a CANCELLED transition
// from. Showing "Cancel Request" for any other status (e.g. PARTIALLY_PAID,
// PAID, FOLLOW_UP_PENDING, CLOSED, REOPENED) would let the customer tap a
// button that's guaranteed to fail server-side with a transition error.
const _cancellableStatuses = {
  'NEW',
  'NEEDS_MANUAL_BRANCH_ASSIGNMENT',
  'ASSIGNED_TO_BRANCH',
  'ASSIGNED_TO_SUB_BRANCH',
  'ASSIGNED_TO_TEAM',
  'ASSIGNED_TO_EMPLOYEE',
  'ASSIGNED_TO_VENDOR',
  'OUTSOURCED',
  'REASSIGNMENT_REQUIRED',
  'ACCEPTED',
  'APPOINTMENT_SCHEDULED',
  'RESCHEDULED',
  'CUSTOMER_UNAVAILABLE',
};
bool isCancellableStatus(String status) =>
    _cancellableStatuses.contains(status);

class ServiceRequestSummary {
  final String id;
  final String number;
  final String status;
  final String priority;
  final String createdAt;
  final String? serviceName;

  /// The visit the customer picked while booking.
  final String? scheduledDate;
  final String? scheduledSlot;

  /// House / area and city, e.g. "B-204, Sector 62, Noida".
  final String? addressLine;

  /// The technician or partner on the job (branch / team routing is not
  /// shown — the customer only cares once a person is assigned).
  final String? expertName;

  /// What the customer agreed to pay at booking (`bookingPrice.total`), and
  /// whether that is a fixed total or a visiting charge with parts on top.
  final num? priceTotal;
  final String? priceMode;
  final String? optionLabel;
  final num? hours;
  final num? helpers;

  /// 'ONLINE' or 'AFTER_SERVICE'.
  final String? paymentMode;
  final num? prepaidAmount;

  ServiceRequestSummary({
    required this.id,
    required this.number,
    required this.status,
    required this.priority,
    required this.createdAt,
    this.serviceName,
    this.scheduledDate,
    this.scheduledSlot,
    this.addressLine,
    this.expertName,
    this.priceTotal,
    this.priceMode,
    this.optionLabel,
    this.hours,
    this.helpers,
    this.paymentMode,
    this.prepaidAmount,
  });

  bool get isActive => status != 'CLOSED' && status != 'CANCELLED';

  bool get isPaidOnline => (prepaidAmount ?? 0) > 0;

  /// Appliance repairs book a visiting charge; parts are quoted later.
  bool get isEstimate => priceMode == 'ESTIMATE';

  /// "4 hrs · 2 helpers" for hourly help, else the picked option.
  String? get priceNote {
    if (priceMode == 'HOURLY' && (hours ?? 0) > 0) {
      final h = hours!;
      final n = helpers ?? 1;
      final hrs = h == h.roundToDouble() ? h.toInt().toString() : '$h';
      return '$hrs hr${h == 1 ? '' : 's'} · $n helper${n == 1 ? '' : 's'}';
    }
    final o = optionLabel?.trim();
    return o == null || o.isEmpty ? null : o;
  }

  factory ServiceRequestSummary.fromJson(Map<String, dynamic> json) {
    final address = json['addressSnapshot'];
    String? addressLine;
    if (address is Map) {
      final parts = <String>[];
      for (final key in const ['line1', 'line2', 'city']) {
        final v = address[key];
        if (v is String && v.trim().isNotEmpty && !parts.contains(v.trim())) {
          parts.add(v.trim());
        }
      }
      if (parts.isNotEmpty) addressLine = parts.join(', ');
    }
    final assignee = json['assignee'];
    String? expertName;
    if (assignee is Map &&
        const {'EMPLOYEE', 'VENDOR', 'OUTSOURCED_PARTNER'}
            .contains(assignee['type'])) {
      final name = assignee['name'];
      if (name is String && name.trim().isNotEmpty) expertName = name.trim();
    }
    final price = json['bookingPrice'];
    final option = price is Map ? price['option'] : null;
    final prepayment = json['prepayment'];
    final slot = json['scheduledSlot'];
    return ServiceRequestSummary(
      id: json['_id'] as String,
      number: json['number'] as String,
      status: json['status'] as String,
      priority: json['priority'] as String? ?? 'NORMAL',
      createdAt: json['createdAt'] as String,
      serviceName:
          (json['service'] as Map<String, dynamic>?)?['name'] as String?,
      scheduledDate: json['scheduledDate'] as String?,
      scheduledSlot: slot is String && slot.trim().isNotEmpty ? slot : null,
      addressLine: addressLine,
      expertName: expertName,
      priceTotal: price is Map ? price['total'] as num? : null,
      priceMode: price is Map ? price['mode'] as String? : null,
      optionLabel: option is Map ? option['label'] as String? : null,
      hours: price is Map ? price['hours'] as num? : null,
      helpers: price is Map ? price['helpers'] as num? : null,
      paymentMode: json['paymentMode'] as String?,
      prepaidAmount: prepayment is Map ? prepayment['amount'] as num? : null,
    );
  }
}

class ServiceRequestAssignee {
  final String type;
  final String? name;
  ServiceRequestAssignee({required this.type, this.name});

  factory ServiceRequestAssignee.fromJson(Map<String, dynamic> json) {
    return ServiceRequestAssignee(
        type: json['type'] as String, name: json['name'] as String?);
  }
}

class ServiceRequestDetail {
  final Map<String, dynamic>? bookingPrice;
  final String id;
  final String number;
  final String status;
  final String priority;
  final String createdAt;
  final String? completedAt;
  final String? cancelReason;
  final String? serviceName;
  final List<String> symptoms;
  final String? notes;
  final String addressLine;
  final ServiceRequestAssignee? assignee;
  final String? branchId;

  ServiceRequestDetail({
    this.bookingPrice,
    required this.id,
    required this.number,
    required this.status,
    required this.priority,
    required this.createdAt,
    this.completedAt,
    this.cancelReason,
    this.serviceName,
    required this.symptoms,
    this.notes,
    required this.addressLine,
    this.assignee,
    this.branchId,
  });

  bool get isActive => status != 'CLOSED' && status != 'CANCELLED';

  factory ServiceRequestDetail.fromJson(Map<String, dynamic> json) {
    final address = json['addressSnapshot'] as Map<String, dynamic>?;
    final addressParts = [
      address?['line1'],
      address?['line2'],
      address?['city'],
      address?['state'],
      address?['pinCode']
    ].where((s) => s != null && (s as String).isNotEmpty).join(', ');
    final assigneeJson = json['assignee'] as Map<String, dynamic>?;
    return ServiceRequestDetail(
      bookingPrice: json['bookingPrice'] as Map<String, dynamic>?,
      id: json['_id'] as String,
      number: json['number'] as String,
      status: json['status'] as String,
      priority: json['priority'] as String? ?? 'NORMAL',
      createdAt: json['createdAt'] as String,
      completedAt: json['completedAt'] as String?,
      cancelReason: json['cancelReason'] as String?,
      serviceName:
          (json['service'] as Map<String, dynamic>?)?['name'] as String?,
      symptoms: (json['symptoms'] as List? ?? []).cast<String>(),
      notes: json['notes'] as String?,
      addressLine: addressParts,
      assignee: assigneeJson == null
          ? null
          : ServiceRequestAssignee.fromJson(assigneeJson),
      branchId: json['branchId'] as String?,
    );
  }
}

class AssignmentHistoryEntry {
  final String id;
  final String action;
  final String? toAssigneeType;
  final String method;
  final String? reason;
  final String timestamp;
  final String? actorName;

  AssignmentHistoryEntry({
    required this.id,
    required this.action,
    this.toAssigneeType,
    required this.method,
    this.reason,
    required this.timestamp,
    this.actorName,
  });

  factory AssignmentHistoryEntry.fromJson(Map<String, dynamic> json) {
    return AssignmentHistoryEntry(
      id: json['_id'] as String,
      action: json['action'] as String,
      toAssigneeType: json['toAssigneeType'] as String?,
      method: json['method'] as String? ?? 'MANUAL',
      reason: json['reason'] as String?,
      timestamp: json['timestamp'] as String,
      actorName: (json['actorId'] as Map<String, dynamic>?)?['name'] as String?,
    );
  }
}

// Backed by GET /service-requests/:id/activity-log — the real per-request
// timeline (every status change etc.), not just assignment events. See
// ServiceRequestRepository.getActivityLog.
class ActivityLogEntry {
  final String id;
  final String action;
  final String? reason;
  final String timestamp;
  final String? actorName;

  /// The status a STATUS_CHANGED step moved to (newer servers send it).
  final String? toStatus;

  /// An automatic step: its note is for the office, not the customer.
  final bool system;

  ActivityLogEntry({
    required this.id,
    required this.action,
    this.reason,
    required this.timestamp,
    this.actorName,
    this.toStatus,
    this.system = false,
  });

  /// Note to show the customer, if any. Automatic-step notes (estimate sync
  /// "Automatic recovery from estimate …") are hidden, old entries included.
  String? get customerNote {
    final r = reason?.trim();
    if (r == null || r.isEmpty || system) return null;
    if (r.startsWith('Automatic recovery')) return null;
    return r;
  }

  factory ActivityLogEntry.fromJson(Map<String, dynamic> json) {
    return ActivityLogEntry(
      id: json['id'] as String,
      action: json['action'] as String,
      reason: json['reason'] as String?,
      timestamp: json['timestamp'] as String,
      actorName: json['actorName'] as String?,
      toStatus: json['toStatus'] as String?,
      system: json['system'] == true,
    );
  }
}
