import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../models/incident.dart';
import 'dart:io';

class IncidentService {
  static const String baseUrl = 'https://auroracities.com/api/urbanops_incidence';

  Future<List<Incident>> getIncidents() async {
    final response = await http.get(Uri.parse(baseUrl));
    if (response.statusCode == 200) {
      final Map<String, dynamic> jsonResponse = json.decode(response.body);
      if (jsonResponse['status_code'] == 200) {
        final List<dynamic> data = jsonResponse['data'];
        return data.map((json) => Incident.fromJson(json)).toList();
      }
    }
    throw Exception('Error al cargar incidencias');
  }

  Future<List<IncidentReason>> getIncidentTypesForCustomer(int customerId) async {
    const url = 'https://auroracities.com/api/urbanops_incidencetype';
    final response = await http.get(Uri.parse(url));
    if (response.statusCode == 200) {
      final Map<String, dynamic> jsonResponse = json.decode(response.body);
      if (jsonResponse['status_code'] == 200) {
        final List<dynamic> data = jsonResponse['data'];
        return data
          .where((json) => json['customer'] != null && int.tryParse(json['customer']['id'].toString()) == customerId)
          .map<IncidentReason>((json) => IncidentReason.fromJson(json))
          .toList();
      }
    }
    throw Exception('Error al cargar los tipos de incidencia');
  }

  Future<void> createIncident({
    required String name,
    required String description,
    required int incidence_type,
    required double lat,
    required double lon,
    String? imagePath,
    int? customer,
    required String email,
    required String password,
  }) async {
    final url = Uri.parse('https://auroracities.com/api/urbanops_incidence');
    String? imageBase64;
    if (imagePath != null) {
      final bytes = await File(imagePath).readAsBytes();
      // Usa el prefijo adecuado según el tipo de imagen
      imageBase64 = 'data:image/png;base64,' + base64Encode(bytes);
      // O para JPG: imageBase64 = 'data:image/jpeg;base64,' + base64Encode(bytes);
    }

    final body = {
      'name': name,
      'description': description,
      'incidence_type': incidence_type,
      'lat': lat,
      'lon': lon,
      if (customer != null) 'id_customer': customer,
      if (imageBase64 != null) 'image': imageBase64,
      'email': email,
      'password': password,
    };
    print('BODY ENVIADO: ${jsonEncode(body)}');
    final response = await http.post(
      url,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );
    if (response.statusCode != 200 && response.statusCode != 201) {
      print('==== ERROR BODY ====');
      debugPrint(response.body, wrapWidth: 1024); 
      print('====================');
      throw Exception('Error al crear la incidencia: ${response.body}');
    }
    print('Status: ${response.statusCode}');
    print('Body: ${response.body}');
    print('name: $name');
    print('description: $description');
    print('lat: $lat');
    print('lon: $lon');
    print('customer: $customer');
    print('imageBase64: ${imageBase64 != null ? 'sí' : 'no'}');
    print('email: $email');
    print('password: $password');
    
  }
} 