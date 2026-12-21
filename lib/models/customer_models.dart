class CustomerAddress {
  final String id;
  final String? label;
  final String? line1;
  final String? line2;
  final String? landmark;
  final String city;
  final String state;
  final String pinCode;
  final bool isDefault;

  /// Map pin saved with the address (from the phone's location). It travels
  /// in the background — never shown to the customer.
  final double? lat;
  final double? lng;

  CustomerAddress({
    required this.id,
    this.label,
    this.line1,
    this.line2,
    this.landmark,
    required this.city,
    required this.state,
    required this.pinCode,
    required this.isDefault,
    this.lat,
    this.lng,
  });

  factory CustomerAddress.fromJson(Map<String, dynamic> json) {
    final geo = json['geo'];
    return CustomerAddress(
      id: json['_id'] as String,
      label: json['label'] as String?,
      line1: json['line1'] as String?,
      line2: json['line2'] as String?,
      landmark: json['landmark'] as String?,
      city: json['city'] as String,
      state: json['state'] as String,
      pinCode: json['pinCode'] as String,
      isDefault: json['isDefault'] as bool? ?? false,
      lat: geo is Map ? (geo['lat'] as num?)?.toDouble() : null,
      lng: geo is Map ? (geo['lng'] as num?)?.toDouble() : null,
    );
  }
}

final _coordinatesOnly = RegExp(
  r'^-?\d{1,3}\.\d+\s*,\s*-?\d{1,3}\.\d+$',
);

/// The landmark as the customer typed it. Older app builds wrote the map pin
/// there ("Map: 28.61390, 77.20900"); the pin now travels separately as geo,
/// so such a value is hidden and the field is left for the customer.
String? visibleLandmark(String? landmark) {
  final text = landmark?.trim();
  if (text == null || text.isEmpty) return null;
  if (text.toLowerCase().startsWith('map:')) return null;
  if (_coordinatesOnly.hasMatch(text)) return null;
  return text;
}

class Customer {
  final String id;
  final String name;
  final String? email;
  final List<CustomerAddress> addresses;
  final Map<String, String> consent;
  final String? mobile;

  Customer({
    required this.id,
    required this.name,
    this.email,
    required this.addresses,
    required this.consent,
    this.mobile,
  });

  factory Customer.fromJson(Map<String, dynamic> json) {
    final contacts = (json['contacts'] as List? ?? []).cast<Map<String, dynamic>>();
    final primaryContact = contacts.isEmpty
        ? null
        : (contacts.firstWhere((c) => c['isPrimary'] == true, orElse: () => contacts.first));
    return Customer(
      id: json['_id'] as String,
      name: json['name'] as String,
      email: json['email'] as String?,
      addresses: (json['addresses'] as List? ?? [])
          .map((a) => CustomerAddress.fromJson(a as Map<String, dynamic>))
          .toList(),
      consent: Map<String, String>.from(json['consent'] as Map? ?? {}),
      mobile: primaryContact?['mobile'] as String?,
    );
  }
  bool get needsProfileSetup => name == 'Customer';
}
