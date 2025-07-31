class NamedEntity {
  final int id;
  final String name;

  NamedEntity({
    required this.id,
    required this.name,
  });

  factory NamedEntity.fromJson(Map<String, dynamic> json) {
    return NamedEntity(
      id: json['id'],
      name: json['name'],
    );
  }
}
class UrbanTrackItem {
  final int id;
  final String name;
  final String description;
  final String mainImage;
  final double lat;
  final double lon;
  final int? itemCost;
  final String? technicalSheet;
  final String code;
  final NamedEntity type;
  final NamedEntity supplier;
  final NamedEntity installer;
  final NamedEntity customer;
  final int installationCost;
  final NamedEntity zone;
  final String? graphicSheet;
  final String? installationDate;
  final String? deletedAt;

  UrbanTrackItem({
    required this.id,
    required this.name,
    required this.description,
    required this.mainImage,
    required this.lat,
    required this.lon,
    this.itemCost,
    this.technicalSheet,
    required this.type,
    required this.supplier,
    required this.installer,
    required this.customer,
    required this.installationCost,
    required this.zone,
    required this.code,
    this.graphicSheet,
    this.installationDate,
    this.deletedAt,
  });

  factory UrbanTrackItem.fromJson(Map<String, dynamic> json) {
    return UrbanTrackItem(
      id: json['id'],
      name: json['name'],
      description: json['description'] ?? '',
      mainImage: json['main_image'] ?? '',
      lat: (json['lat'] as num).toDouble(),
      lon: (json['lon'] as num).toDouble(),
      itemCost: json['item_cost'] ?? 0,
      code: json['code'],
      technicalSheet: json['technical_sheet'] ?? '',
      type: NamedEntity.fromJson(json['type']),
      supplier: NamedEntity.fromJson(json['supplier']),
      installer: NamedEntity.fromJson(json['installer']),
      customer: NamedEntity.fromJson(json['customer']),
      installationCost: json['installation_cost'] ?? 0,
      zone: NamedEntity.fromJson(json['zone']),
      graphicSheet: json['graphic_sheet'],
      installationDate: json['installation_date'] ?? '',
      deletedAt: json['deleted_at'],
    );
  }
}