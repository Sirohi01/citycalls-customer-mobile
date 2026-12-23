String? _idOf(Object? value) =>
    value is Map ? value['_id'] as String? : value as String?;

class ServiceCategory {
  final String id;
  final String label;
  final String? key;

  /// Set on a sub-category (e.g. "Facials" under Beauty Saloon).
  final String? parentId;
  final int sortOrder;

  ServiceCategory({
    required this.id,
    required this.label,
    this.key,
    this.parentId,
    this.sortOrder = 0,
  });

  bool get isTopLevel => parentId == null;

  factory ServiceCategory.fromJson(Map<String, dynamic> json) {
    return ServiceCategory(
      id: json['_id'] as String,
      label: json['label'] as String,
      key: json['key'] as String?,
      parentId: _idOf(json['parentId']),
      sortOrder: (json['sortOrder'] as num?)?.toInt() ?? 0,
    );
  }
}

/// An admin-set variant with its own fixed price, e.g. pest control for a
/// "2 BHK" flat.
class PriceOption {
  final String key;
  final String label;
  final double price;
  final double? mrp;

  const PriceOption({required this.key, required this.label, required this.price, this.mrp});

  static PriceOption? fromJson(Object? json) {
    if (json is! Map) return null;
    final key = json['key'] as String?;
    final price = (json['price'] as num?)?.toDouble() ?? 0;
    if (key == null || price <= 0) return null;
    final mrp = (json['mrp'] as num?)?.toDouble();
    return PriceOption(
      key: key,
      label: json['label'] as String? ?? key,
      price: price,
      mrp: mrp != null && mrp > price ? mrp : null,
    );
  }
}

class ServicePricing {
  final String mode;
  final double hourlyRate;
  final double basePrice;

  /// Old records only; no booking adds a visiting charge any more.
  final double visitingCharge;

  /// Appliance repairs: the service charge per appliance.
  final double inspectionCharge;

  /// List price before discount (struck through next to the real price).
  final double? mrp;

  /// Variants with their own price (BHK sizes…); one must be picked to book.
  final List<PriceOption> options;

  ServicePricing({
    this.mode = 'FIXED',
    this.hourlyRate = 0,
    required this.basePrice,
    this.visitingCharge = 0,
    required this.inspectionCharge,
    this.mrp,
    this.options = const [],
  });

  /// Appliance repairs: what each appliance costs before any parts.
  double get serviceCharge => inspectionCharge > 0 ? inspectionCharge : basePrice;

  PriceOption? option(String? key) =>
      key == null ? null : options.where((o) => o.key == key).firstOrNull;

  factory ServicePricing.fromJson(Map<String, dynamic> json) {
    final mrp = (json['mrp'] as num?)?.toDouble() ??
        (json['compareAtPrice'] as num?)?.toDouble();
    return ServicePricing(
      mode: json['mode'] as String? ?? 'FIXED',
      hourlyRate:
          (json['hourlyRate'] as num?)?.toDouble() ??
          (json['basePrice'] as num?)?.toDouble() ??
          0,
      basePrice: (json['basePrice'] as num?)?.toDouble() ?? 0,
      visitingCharge: (json['visitingCharge'] as num?)?.toDouble() ?? 0,
      inspectionCharge: (json['inspectionCharge'] as num?)?.toDouble() ?? 0,
      mrp: mrp != null && mrp > 0 ? mrp : null,
      options: (json['options'] as List? ?? const [])
          .map(PriceOption.fromJson)
          .whereType<PriceOption>()
          .toList(),
    );
  }
}

class Service {
  final String id;
  final String name;
  final String? description;
  final String categoryId;

  /// Admin-picked sub-category; when empty the app groups by name.
  final String? subCategoryId;
  final List<String> applicableProductTypeIds;
  final ServicePricing pricing;
  final int expectedDurationMinutes;
  final int warrantyPeriodDays;

  Service({
    required this.id,
    required this.name,
    this.description,
    required this.categoryId,
    this.subCategoryId,
    this.applicableProductTypeIds = const [],
    required this.pricing,
    required this.expectedDurationMinutes,
    required this.warrantyPeriodDays,
  });

  factory Service.fromJson(Map<String, dynamic> json) {
    return Service(
      id: json['_id'] as String,
      name: json['name'] as String,
      description: json['description'] as String?,
      categoryId: _idOf(json['categoryId'])!,
      subCategoryId: _idOf(json['subCategoryId']),
      applicableProductTypeIds:
          (json['applicableProductTypeIds'] as List? ?? const [])
              .map((value) => value is Map ? value['_id'] : value)
              .whereType<String>()
              .toList(),
      pricing: ServicePricing.fromJson(
        json['pricing'] as Map<String, dynamic>? ?? {},
      ),
      expectedDurationMinutes:
          (json['expectedDurationMinutes'] as num?)?.toInt() ?? 60,
      warrantyPeriodDays: (json['warrantyPeriodDays'] as num?)?.toInt() ?? 0,
    );
  }
}

class CoverageResult {
  final bool serviceable;
  final String? reason;
  final String? branchId;

  CoverageResult({required this.serviceable, this.reason, this.branchId});

  factory CoverageResult.fromJson(Map<String, dynamic> json) {
    return CoverageResult(
      serviceable: json['serviceable'] as bool,
      reason: json['reason'] as String?,
      branchId: json['branchId'] as String?,
    );
  }
}

// One slide of an admin-managed top banner (admin → Customer App → Salon /
// HelpNow Banner; citycalls-api src/modules/customer-app/*-banners).
class AppBanner {
  final String id;
  final String tagLine;
  final String titleLine1;
  final String titleLine2;
  final String description;
  final String buttonText;
  final String imageUrl;

  /// Service the banner opens; null = matched from the title in the app.
  final String? serviceId;

  AppBanner({
    required this.id,
    required this.tagLine,
    required this.titleLine1,
    required this.titleLine2,
    required this.description,
    required this.buttonText,
    required this.imageUrl,
    this.serviceId,
  });

  factory AppBanner.fromJson(Map<String, dynamic> json, String imageUrl) {
    return AppBanner(
      id: json['_id'] as String,
      tagLine: json['tagLine'] as String? ?? '',
      titleLine1: json['titleLine1'] as String? ?? '',
      titleLine2: json['titleLine2'] as String? ?? '',
      description: json['description'] as String? ?? '',
      // Admin "Show button" off = no button on the slide (empty text hides it).
      buttonText: json['showButton'] == false
          ? ''
          : (json['buttonText'] as String? ?? 'Book a Service'),
      imageUrl: imageUrl,
      serviceId: _idOf(json['serviceId']),
    );
  }
}

// CityCalls' public contact details (admin → SEO Section → Social Media).
class SupportContact {
  final String callNumber; // e.g. +917428808884
  final String whatsappNumber; // digits with country code, e.g. 917428808884
  final String whatsappMessage;
  final String email;

  const SupportContact({
    required this.callNumber,
    required this.whatsappNumber,
    required this.whatsappMessage,
    required this.email,
  });

  // Used until the API answers, or if it has nothing set.
  static const fallback = SupportContact(
    callNumber: '+917428808884',
    whatsappNumber: '917428808884',
    whatsappMessage: 'Hi CityCalls, I need help with a booking.',
    email: 'support@citycalls.in',
  );

  factory SupportContact.fromJson(Map<String, dynamic> json) {
    String pick(String key, String fallbackValue) {
      final v = (json[key] as String?)?.trim();
      return v == null || v.isEmpty ? fallbackValue : v;
    }

    return SupportContact(
      callNumber: pick('callNumber', fallback.callNumber),
      whatsappNumber: pick('whatsappNumber', fallback.whatsappNumber),
      whatsappMessage: pick('whatsappMessage', fallback.whatsappMessage),
      email: pick('email', fallback.email),
    );
  }

  /// "+91 74288 08884" for display.
  String get displayCallNumber {
    final digits = callNumber.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 12 && digits.startsWith('91')) {
      return '+91 ${digits.substring(2, 7)} ${digits.substring(7)}';
    }
    return callNumber;
  }
}

/// Older catalog entries may have no product type links. Resolve only known
/// appliance families from the master catalog, leaving unknown services empty.
List<String> legacyApplianceTypeIds(
  String serviceName,
  List<ServiceCategory> masters,
) {
  const families = <List<String>>[
    ['ac', 'air conditioner', 'air conditioning'],
    ['washing machine', 'washer'],
    ['refrigerator', 'fridge'],
    ['ro', 'water purifier'],
    ['geyser', 'water heater'],
    ['chimney'],
    ['microwave'],
    ['dishwasher'],
    ['led tv', 'tv', 'television'],
    ['inverter'],
    ['air cooler'],
  ];
  String normalize(String value) =>
      value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
  final name = normalize(serviceName);
  final family = families
      .where(
        (aliases) =>
            aliases.any((alias) => name == alias || name.startsWith('$alias ')),
      )
      .firstOrNull;
  if (family == null) return const [];
  return masters
      .where((master) {
        final label = ' ${normalize(master.label)} ';
        final key = ' ${normalize(master.key ?? '')} ';
        return family.any(
          (alias) => label.contains(' $alias ') || key.contains(' $alias '),
        );
      })
      .map((master) => master.id)
      .toList();
}
