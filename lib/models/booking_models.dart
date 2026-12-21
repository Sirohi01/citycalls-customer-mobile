// Booking-flow-specific shapes. Reuses ServiceCategory (models/catalog_models.dart)
// as a generic {id, label} shape for Brand/ProductType/Symptom Masters too —
// all Master entities return the same shape regardless of masterType.

class CustomerProductSummary {
  final String id;
  final String brandLabel;
  final String productTypeLabel;
  final String? productTypeId;
  final String? modelNumber;

  CustomerProductSummary({
    required this.id,
    required this.brandLabel,
    required this.productTypeLabel,
    this.productTypeId,
    this.modelNumber,
  });

  factory CustomerProductSummary.fromJson(Map<String, dynamic> json) {
    final brand = json['brandId'] as Map<String, dynamic>?;
    final type = json['productTypeId'];
    final productType = type is Map<String, dynamic> ? type : null;
    return CustomerProductSummary(
      id: json['_id'] as String,
      brandLabel: brand?['label'] as String? ?? 'Unknown brand',
      productTypeLabel: productType?['label'] as String? ?? 'Unknown type',
      productTypeId: type is String ? type : productType?['_id'] as String?,
      modelNumber: json['modelNumber'] as String?,
    );
  }
}

class AddressDraft {
  final String? label;
  final String line1;
  final String? line2;
  final String? landmark;
  final String city;
  final String state;
  final String pinCode;
  // Map pin, when the address came from the phone's location: lets the
  // technician navigate and the API alert you when they are close.
  final double? lat;
  final double? lng;

  AddressDraft({
    this.label,
    required this.line1,
    this.line2,
    this.landmark,
    required this.city,
    required this.state,
    required this.pinCode,
    this.lat,
    this.lng,
  });

  Map<String, dynamic> toAddressSnapshotJson() => {
    'line1': line1,
    if (line2 != null && line2!.isNotEmpty) 'line2': line2,
    if (landmark != null && landmark!.isNotEmpty) 'landmark': landmark,
    'city': city,
    'state': state,
    'pinCode': pinCode,
    'country': 'India',
    if (lat != null && lng != null) 'geo': {'lat': lat, 'lng': lng},
  };

  Map<String, dynamic> toAddAddressJson() => {
    if (label != null && label!.isNotEmpty) 'label': label,
    'line1': line1,
    if (line2 != null && line2!.isNotEmpty) 'line2': line2,
    if (landmark != null && landmark!.isNotEmpty) 'landmark': landmark,
    'city': city,
    'state': state,
    'pinCode': pinCode,
    'country': 'India',
    if (lat != null && lng != null) 'geo': {'lat': lat, 'lng': lng},
  };
}

// Threaded forward through the booking wizard's screens (Product -> Address ->
// Issue -> Slot -> Review), one copyWith per step rather than a global
// Riverpod state — this flow is strictly linear, so navigation args are
// simpler to reason about than provider lifecycle.
class BookingDraft {
  final String pricingMode;

  /// Fixed: the price (of the picked option); hourly: the rate per helper.
  final double unitPrice;

  /// Appliance repairs: the service charge per appliance (parts come later
  /// as an estimate the customer approves).
  final double serviceCharge;
  final int hours;
  final int helpers;

  /// Admin-set option the customer picked (e.g. "2 BHK"), if the service has options.
  final String? optionKey;
  final String? optionLabel;

  /// Appliances booked in this visit; each one adds a service charge.
  final List<String> customerProductIds;

  /// The appliance type in words ("AC"), for "Add new AC".
  final String? applianceLabel;

  /// Appliance repairs need the appliance count; everything else is one unit.
  int get quantity => pricingMode == 'ESTIMATE' && customerProductIds.isNotEmpty
      ? customerProductIds.length
      : 1;

  /// The full price is known now, so it can be paid online while booking.
  bool get prepayable => pricingMode != 'ESTIMATE';

  /// Price before tax as the app knows it; the review screen shows the
  /// server's quote (with GST) and books at that.
  double get total {
    final amount = switch (pricingMode) {
      'ESTIMATE' => serviceCharge * quantity,
      'HOURLY' => unitPrice * hours * helpers,
      _ => unitPrice,
    };
    return (amount * 100).roundToDouble() / 100;
  }

  final String serviceId;
  final String serviceName;
  final List<String> applicableProductTypeIds;

  bool acceptsProductType(String? typeId) =>
      applicableProductTypeIds.contains(typeId);
  final String pinCode;

  /// The first booked appliance (older API field).
  String? get customerProductId => customerProductIds.firstOrNull;
  final AddressDraft? address;
  // Plain symptom label strings, NOT Master _ids — serviceRequests.model.ts
  // stores `symptoms: string[]` as free descriptive text, not a Master
  // reference, even though the picker UI sources its options from the
  // SYMPTOM master list.
  final List<String> symptoms;
  final String? notes;
  final List<String> imageUrls;
  final DateTime? scheduledDate;
  final String? scheduledSlot;
  // The "which appliance" step only exists for Home Appliances services; every
  // other category goes straight to the address step, so the wizard is one
  // step shorter and the step labels have to follow.
  final bool hasProductStep;

  /// Only appliance repairs ask for photos of the problem.
  bool get hasPhotoStep => hasProductStep;
  // What the customer chose as "where" on the service page, so the address
  // step opens with the same place selected instead of asking again.
  final String? preferredAddressId;
  final bool preferCurrentLocation;

  BookingDraft({
    this.pricingMode = 'FIXED',
    this.unitPrice = 0,
    this.serviceCharge = 0,
    this.hours = 1,
    this.helpers = 1,
    this.optionKey,
    this.optionLabel,
    this.customerProductIds = const [],
    this.applianceLabel,
    required this.serviceId,
    required this.serviceName,
    this.applicableProductTypeIds = const [],
    required this.pinCode,
    this.hasProductStep = true,
    this.preferredAddressId,
    this.preferCurrentLocation = false,
    this.address,
    this.symptoms = const [],
    this.notes,
    this.imageUrls = const [],
    this.scheduledDate,
    this.scheduledSlot,
  });

  BookingDraft copyWith({
    int? hours,
    int? helpers,
    List<String>? customerProductIds,
    String? applianceLabel,
    AddressDraft? address,
    List<String>? symptoms,
    String? notes,
    List<String>? imageUrls,
    DateTime? scheduledDate,
    String? scheduledSlot,
  }) {
    return BookingDraft(
      pricingMode: pricingMode,
      unitPrice: unitPrice,
      serviceCharge: serviceCharge,
      hours: hours ?? this.hours,
      helpers: helpers ?? this.helpers,
      optionKey: optionKey,
      optionLabel: optionLabel,
      customerProductIds: customerProductIds ?? this.customerProductIds,
      applianceLabel: applianceLabel ?? this.applianceLabel,
      serviceId: serviceId,
      serviceName: serviceName,
      applicableProductTypeIds: applicableProductTypeIds,
      pinCode: pinCode,
      address: address ?? this.address,
      symptoms: symptoms ?? this.symptoms,
      notes: notes ?? this.notes,
      imageUrls: imageUrls ?? this.imageUrls,
      scheduledDate: scheduledDate ?? this.scheduledDate,
      scheduledSlot: scheduledSlot ?? this.scheduledSlot,
      hasProductStep: hasProductStep,
      preferredAddressId: preferredAddressId,
      preferCurrentLocation: preferCurrentLocation,
    );
  }

  /// What the booking API needs to price and identify this booking.
  Map<String, dynamic> choiceJson() => {
    'hours': hours,
    'helpers': helpers,
    if (pricingMode == 'ESTIMATE') 'quantity': quantity,
    if (optionKey != null) 'optionKey': optionKey,
  };

  int get totalSteps => hasProductStep ? 5 : 4;

  /// Position of a screen in the wizard, given its place in the full
  /// 5-step order (product 1, address 2, issue 3, slot 4, review 5).
  int stepNumber(int fullStep) => hasProductStep ? fullStep : fullStep - 1;
}

// Real per-branch capacity-checked slots — GET /appointment-slots, per
// docs/manish/08-customer-app-functional-plan.md §2. `label` is what gets
// submitted/persisted as ServiceRequest.scheduledSlot (a free string on the
// backend, same convention as symptoms: label text, not a Master _id).
class AppointmentSlot {
  final String key;
  final String label;
  final String? startTime;
  final String? endTime;
  final int remaining;
  final bool available;

  AppointmentSlot({
    required this.key,
    required this.label,
    this.startTime,
    this.endTime,
    required this.remaining,
    required this.available,
  });

  factory AppointmentSlot.fromJson(Map<String, dynamic> json) {
    return AppointmentSlot(
      key: json['key'] as String,
      label: json['label'] as String,
      startTime: json['startTime'] as String?,
      endTime: json['endTime'] as String?,
      remaining: (json['remaining'] as num?)?.toInt() ?? 0,
      available: json['available'] as bool? ?? false,
    );
  }
}

class AppointmentSlotsResult {
  final bool dayClosed;
  final List<AppointmentSlot> slots;

  AppointmentSlotsResult({required this.dayClosed, required this.slots});

  factory AppointmentSlotsResult.fromJson(Map<String, dynamic> json) {
    return AppointmentSlotsResult(
      dayClosed: json['dayClosed'] as bool? ?? false,
      slots: (json['slots'] as List? ?? [])
          .map((s) => AppointmentSlot.fromJson(s as Map<String, dynamic>))
          .toList(),
    );
  }
}

/// An online payment for a fixed-price booking.
/// PENDING: pay [amountPaise] on Razorpay order [orderId].
/// BOOKED: paid and the booking exists ([serviceRequestId]).
/// REVIEW: paid, but the office must confirm the booking ([message]).
class BookingCheckout {
  final String status;
  final String? orderId;
  final String? keyId;
  final int amountPaise;
  final String? description;
  final String? serviceRequestId;
  final String? number;
  final String? message;

  const BookingCheckout({
    required this.status,
    this.orderId,
    this.keyId,
    this.amountPaise = 0,
    this.description,
    this.serviceRequestId,
    this.number,
    this.message,
  });

  bool get booked => status == 'BOOKED';
  bool get pending => status == 'PENDING';
  bool get inReview => status == 'REVIEW';

  factory BookingCheckout.fromJson(
    Map<String, dynamic> json, {
    String? orderId,
  }) => BookingCheckout(
    status: json['status'] as String? ?? 'PENDING',
    orderId: json['orderId'] as String? ?? orderId,
    keyId: json['keyId'] as String?,
    amountPaise: (json['amount'] as num?)?.toInt() ?? 0,
    description: json['description'] as String?,
    serviceRequestId: json['serviceRequestId'] as String?,
    number: json['number'] as String?,
    message: json['message'] as String?,
  );
}
