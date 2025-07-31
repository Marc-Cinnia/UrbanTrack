import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/urbanops_task.dart';

class UrbanOpsTaskService {
  static const String baseUrl = 'https://auroracities.com/api/urbanops_task';

  Future<List<UrbanOpsTask>> fetchTasks() async {
    final response = await http.get(Uri.parse(baseUrl));
    if (response.statusCode == 200) {
      final jsonBody = json.decode(response.body);
      final List data = jsonBody['data'];
      return data.map((json) => UrbanOpsTask.fromJson(json)).toList();
    } else {
      throw Exception('Error al cargar las tareas');
    }
  }
}