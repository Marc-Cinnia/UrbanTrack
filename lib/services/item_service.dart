import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/Item.dart';

class ItemService {
  static const String baseUrl = 'https://auroracities.com/api/urbantrack_item';

  Future<UrbanTrackItem> fetchItemById(int id) async {
    final response = await http.get(Uri.parse('$baseUrl/$id'));
    if (response.statusCode == 200) {
      final jsonBody = json.decode(response.body);
      return UrbanTrackItem.fromJson(jsonBody['data']);
    } else {
      throw Exception('No se pudo cargar el item');
    }
  }
}