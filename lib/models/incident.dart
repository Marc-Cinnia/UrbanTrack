class Incident {
  final int id;
  final String name;
  final String description;
  final int status;
  final double lat;
  final double lon;
  final String? image;
  final DateTime dateIncidence;
  final IncidentCustomer customer;
  final IncidentReason? reason;

  Incident({
    required this.id,
    required this.name,
    required this.description,
    required this.status,
    required this.lat,
    required this.lon,
    this.image,
    required this.dateIncidence,
    required this.customer,
    this.reason,
  });

  factory Incident.fromJson(Map<String, dynamic> json) {
    return Incident(
      id: int.tryParse(json['id'].toString()) ?? 0,
      name: json['name'] ?? '',
      description: json['description'] ?? '',
      status: int.tryParse(json['status'].toString()) ?? 0,
      lat: double.tryParse(json['lat'].toString()) ?? 0.0,
      lon: double.tryParse(json['lon'].toString()) ?? 0.0,
      image: json['image'],
      dateIncidence: DateTime.tryParse(json['date_incidence'] ?? '') ?? DateTime.now(),
      customer: json['customer'] != null ? IncidentCustomer.fromJson(json['customer']) : IncidentCustomer(id: 0, name: ''),
      reason: json['reason'] != null ? IncidentReason.fromJson(json['reason']) : null,
    );
  }
}

class IncidentCustomer {
  final int id;
  final String name;

  IncidentCustomer({
    required this.id,
    required this.name,
  });

  factory IncidentCustomer.fromJson(Map<String, dynamic> json) {
    return IncidentCustomer(
      id: int.tryParse(json['id'].toString()) ?? 0,
      name: json['name'] ?? '',
    );
  }
}

class IncidentReason {
  final int id; // id de la relación (el que hay que enviar)
  final String name;

  IncidentReason({
    required this.id,
    required this.name,
  });

  factory IncidentReason.fromJson(Map<String, dynamic> json) {
    return IncidentReason(
      id: int.tryParse(json['id'].toString()) ?? 0, // id de la relación
      name: json['type']?['name'] ?? '',
    );
  }
} 