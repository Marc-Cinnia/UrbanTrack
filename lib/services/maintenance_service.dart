import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/maintenance.dart';

class MaintenanceService {
  static const String baseUrl = 'https://auroracities.com/api/urbanops_maintenance';

  Future<List<Maintenance>> getMaintenances() async {
    try {
      final response = await http.get(Uri.parse(baseUrl));
      
      if (response.statusCode == 200) {
        final Map<String, dynamic> jsonResponse = json.decode(response.body);
        if (jsonResponse['status_code'] == 200) {
          final List<dynamic> data = jsonResponse['data'];
          return data.map((json) => Maintenance.fromJson(json)).toList();
        }
      }
      throw Exception('Failed to load maintenances');
    } catch (e) {
      throw Exception('Error: $e');
    }
  }

  Future<List<MaintenanceUser>> getMaintenancesByUser() async {
    const url = 'https://auroracities.com/api/urbanops_maintenanceuser';
    try {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        final Map<String, dynamic> jsonResponse = json.decode(response.body);
        if (jsonResponse['status_code'] == 200) {
          final List<dynamic> data = jsonResponse['data'];
          return data.map((json) => MaintenanceUser.fromJson(json)).toList();
        }
      }
      throw Exception('Failed to load user maintenances');
    } catch (e) {
      throw Exception('Error: $e');
    }
  }

  Future<List<Maintenance>> getMaintenancesForUser({required int urbanops, required int userId}) async {
    if (urbanops == 1) {
      // Mostrar todos los mantenimientos completos
      return await getMaintenances();
    } else if (urbanops == 2) {
      // Mostrar solo los del usuario
      final maintenanceUsers = await getMaintenancesByUser();
      final userMaintenanceIds = maintenanceUsers
        .where((mu) => mu.user.id == userId)
        .map((mu) => mu.maintenance.id)
        .toSet();
      final allMaintenances = await getMaintenances();
      return allMaintenances.where((m) => userMaintenanceIds.contains(m.id)).toList();
    } else {
      throw Exception('Tipo de usuario urbanops no soportado');
    }
  }
} 