class Maintenance {
  final int id;
  final String name;
  final String description;
  final int status;
  final int type;
  final int durationMinutes;
  final DateTime scheduledDate;
  final MaintenanceItem item;
  final String? imageBefore;
  final String? imageAfter;
  final List<Task> tasks;
  final MaintenanceIncident? incident;
  final String? comment;

  Maintenance({
    required this.id,
    required this.name,
    required this.description,
    required this.status,
    required this.type,
    required this.durationMinutes,
    required this.scheduledDate,
    required this.item,
    this.imageBefore,
    this.imageAfter,
    required this.tasks,
    this.incident,
    this.comment,
  });

  factory Maintenance.fromJson(Map<String, dynamic> json) {
    return Maintenance(
      id: int.tryParse(json['id'].toString()) ?? 0,
      name: json['name'] ?? '',
      description: json['description'] ?? '',
      status: int.tryParse(json['status'].toString()) ?? 0,
      type: int.tryParse(json['type'].toString()) ?? 0,
      durationMinutes: int.tryParse(json['duration_minutes'].toString()) ?? 0,
      scheduledDate: DateTime.tryParse(json['scheduled_date'] ?? '') ?? DateTime.now(),
      item: json['item'] != null ? MaintenanceItem.fromJson(json['item']) : MaintenanceItem(id: 0, name: '', idCustomer: 0, lat: 0.0, lon: 0.0),
      imageBefore: json['image_before'],
      imageAfter: json['image_after'],
       tasks: (json['tasks'] != null && json['tasks'] is List)
          ? (json['tasks'] as List).map((t) => Task.fromJson(t)).toList()
          : [],
      incident: _parseIncident(json),
      comment: json['comment'],
    );
  }

  // Método auxiliar para parsear la incidencia con diferentes nombres posibles
  static MaintenanceIncident? _parseIncident(Map<String, dynamic> json) {
    // Intentar diferentes nombres posibles para el campo de incidencia
    if (json['incident'] != null) {
      try {
        return MaintenanceIncident.fromJson(json['incident']);
      } catch (e) {
        print('Error al parsear incident: $e');
      }
    }
    if (json['incidence'] != null) {
      try {
        return MaintenanceIncident.fromJson(json['incidence']);
      } catch (e) {
        print('Error al parsear incidence: $e');
      }
    }
    // El campo id_incidence contiene solo el ID de la incidencia
    if (json['id_incidence'] != null) {
      final incidentId = json['id_incidence'];
      if (incidentId != null) {
        // Por ahora usamos "Incidencia #ID", luego podemos obtener el nombre real
        return MaintenanceIncident(
          id: int.tryParse(incidentId.toString()) ?? 0,
          name: 'Incidencia #$incidentId',
        );
      }
    }
    // También puede venir como id_incident o incidence_id con el nombre en otro campo
    if (json['id_incident'] != null || json['incidence_id'] != null) {
      final incidentId = json['id_incident'] ?? json['incidence_id'];
      final incidentName = json['incidence_name'] ?? json['incident_name'] ?? 'Incidencia #$incidentId';
      return MaintenanceIncident(
        id: int.tryParse(incidentId.toString()) ?? 0,
        name: incidentName.toString(),
      );
    }
    return null;
  }
}

class MaintenanceIncident {
  final int id;
  final String name;

  MaintenanceIncident({
    required this.id,
    required this.name,
  });

  factory MaintenanceIncident.fromJson(Map<String, dynamic> json) {
    return MaintenanceIncident(
      id: int.tryParse(json['id'].toString()) ?? 0,
      name: json['name'] ?? '',
    );
  }
}

class MaintenanceItem {
  final int id;
  final String name;
  final int idCustomer;
  final double lat;
  final double lon;

  MaintenanceItem({
    required this.id,
    required this.name,
    required this.idCustomer,
    required this.lat,
    required this.lon,
  });

  factory MaintenanceItem.fromJson(Map<String, dynamic> json) {
    return MaintenanceItem(
      id: int.tryParse(json['id'].toString()) ?? 0,
      name: json['name'] ?? '',
      idCustomer: int.tryParse(json['id_customer'].toString()) ?? 0,
      lat: double.tryParse(json['lat'].toString()) ?? 0.0,
      lon: double.tryParse(json['lon'].toString()) ?? 0.0,
    );
  }
}

class MaintenanceUser {
  final MaintenanceSimple maintenance;
  final User user;

  MaintenanceUser({
    required this.maintenance,
    required this.user,
  });

  factory MaintenanceUser.fromJson(Map<String, dynamic> json) {
    return MaintenanceUser(
      maintenance: MaintenanceSimple.fromJson(json['maintenance']),
      user: User.fromJson(json['user']),
    );
  }
}

class MaintenanceSimple {
  final int id;
  final String name;

  MaintenanceSimple({
    required this.id,
    required this.name,
  });

  factory MaintenanceSimple.fromJson(Map<String, dynamic> json) {
    return MaintenanceSimple(
      id: int.tryParse(json['id'].toString()) ?? 0,
      name: json['name'],
    );
  }
}

class User {
  final int id;
  final String name;

  User({
    required this.id,
    required this.name,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: int.tryParse(json['id'].toString()) ?? 0,
      name: json['name'],
    );
  }
} 

class Task {
  final int id;
  final String name;
  final String description;
  final int taskType;
  final String typeName;

  Task({
    required this.id,
    required this.name,
    required this.description,
    required this.taskType,
    required this.typeName,
  });

  factory Task.fromJson(Map<String, dynamic> json) {
    return Task(
      id: int.tryParse(json['id'].toString()) ?? 0,
      name: json['name'] ?? '',
      description: json['description'] ?? '',
      taskType: int.tryParse(json['task_type'].toString()) ?? 0,
      typeName: json['type_name'] ?? '',
    );
  }
}
