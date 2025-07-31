import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class AuthService {
  static const String baseUrl = 'https://auroracities.com/api';
  static bool _isAuthenticated = false;
  static final Map<String, String> _cookies = {};
  static int? _userId;
  static double? _userLat;
  static double? _userLon;
  static int? _customerId;
  static String? _email;
  static String? _password;
  static int? _urbanops;
  static int? _urbantrack;

  // Nuevo: restaurar sesión al inicializar
  static Future<void> tryRestoreSession() async {
    final prefs = await SharedPreferences.getInstance();
    final email = prefs.getString('email');
    final password = prefs.getString('password');
    final userId = prefs.getInt('userId');
    final customerId = prefs.getInt('customerId');
    final urbanops = prefs.getInt('urbanops');
    final urbantrack = prefs.getInt('urbantrack');
    final userLat = prefs.getDouble('userLat');
    final userLon = prefs.getDouble('userLon');
    if (email != null && password != null) {
      _email = email;
      _password = password;
      _userId = (userId != null && userId > 0) ? userId : null;
      _customerId = (customerId != null && customerId > 0) ? customerId : null;
      _urbanops = (urbanops != null && urbanops > 0) ? urbanops : null;
      _urbantrack = (urbantrack != null && urbantrack > 0) ? urbantrack : null;
      _userLat = userLat;
      _userLon = userLon;
      _isAuthenticated = true;
    }
  }

  bool get isAuthenticated => _isAuthenticated;
  int? get userId => _userId;
  double? get userLat => _userLat;
  double? get userLon => _userLon;
  int? get customerId => _customerId;
  String? get email => _email;
  String? get password => _password;
  int? get urbanops => _urbanops;
  int? get urbantrack => _urbantrack;

  Future<Map<String, dynamic>> login(String email, String password) async {
    try {
      print('Intentando iniciar sesión con email: $email');
      
      final response = await http.post(
        Uri.parse('$baseUrl/login'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          if (_cookies.isNotEmpty) 'Cookie': _getCookieHeader(),
        },
        body: json.encode({
          'email': email,
          'password': password,
        }),
      );

      print('Login response status: ${response.statusCode}');
      print('Login response headers: ${response.headers}');
      
      if (response.headers['set-cookie'] != null) {
        _updateCookies(response.headers['set-cookie']!);
      }

      print('=== RESPUESTA COMPLETA DEL LOGIN ===');
      print(response.body);
      print('===================================');

      if (response.body.trim().startsWith('<!DOCTYPE') || response.body.trim().startsWith('<html')) {
        print('El servidor devolvió HTML en lugar de JSON. Posible error en las credenciales o la ruta.');
        throw Exception('Error de autenticación. Por favor, verifique sus credenciales.');
      }

      if (response.statusCode == 200) {
        try {
          final responseData = json.decode(response.body);
          print('Datos del usuario decodificados:');
          print(json.encode(responseData['success']));
          
          if (responseData['success'] != null) {
            final userData = responseData['success'];
            
            if (userData['id_user'] != null) {
              _userId = userData['id_user'];
              print('ID User guardado: $_userId');
            } else {
              print('No se encontró id_user en la respuesta');
              throw Exception('Error: No se encontró el ID del usuario');
            }

            // Guardar el customer_id si está disponible
            if (userData['id_customer'] != null) {
              _customerId = userData['id_customer'];
              print('Customer ID guardado: $_customerId');
            } else {
              print('No se encontró customer_id en la respuesta');
              _customerId = null;
            }

            // Guardar latitud y longitud si están disponibles
            if (userData['lat'] != null && userData['lon'] != null) {
              _userLat = double.tryParse(userData['lat'].toString());
              _userLon = double.tryParse(userData['lon'].toString());
              print('Coordenadas del usuario - Lat: $_userLat, Lon: $_userLon');
            } else {
              print('No se encontraron coordenadas en la respuesta');
              _userLat = null;
              _userLon = null;
            }
            
            // Guardar email y contraseña tras login exitoso
            _email = email;
            _password = password;
            // Guardar en SharedPreferences
            final prefs = await SharedPreferences.getInstance();
            await prefs.setString('email', email);
            await prefs.setString('password', password);
            if (_userId != null && _userId! > 0) await prefs.setInt('userId', _userId!);
            if (_customerId != null && _customerId! > 0) await prefs.setInt('customerId', _customerId!);
            if (_urbanops != null && _urbanops! > 0) await prefs.setInt('urbanops', _urbanops!);
            if (_urbantrack != null && _urbantrack! > 0) await prefs.setInt('urbantrack', _urbantrack!);
            if (_userLat != null) await prefs.setDouble('userLat', _userLat!);
            if (_userLon != null) await prefs.setDouble('userLon', _userLon!);
            _isAuthenticated = true;
            print('Sesión iniciada exitosamente');
            return responseData;
          } else {
            throw Exception('Credenciales inválidas');
          }
        } catch (e) {
          print('Error al procesar la respuesta: $e');
          throw Exception('Error al procesar la respuesta del servidor: $e');
        }
      } else {
        print('Error en la respuesta: ${response.statusCode}');
        switch (response.statusCode) {
          case 401:
            throw Exception('La contraseña ingresada es incorrecta. Por favor, verifique sus credenciales.');
          case 404:
            throw Exception('El usuario no existe. Por favor, verifique el correo electrónico.');
          case 403:
            throw Exception('No tienes permisos para acceder a esta app.');
          case 500:
            throw Exception('Error en el servidor. Por favor, intente más tarde.');
          default:
            throw Exception('Error de conexión. Por favor, intente nuevamente.');
        }
      }
    } catch (e) {
      print('Error en login: $e');
      rethrow;
    }
  }

  Future<void> cerrarSesion() async {
    print('Cerrando sesión localmente...');
    
    if (!_isAuthenticated) {
      throw Exception('No hay una sesión activa. Por favor, inicie sesión nuevamente.');
    }

    try {
      _isAuthenticated = false;
      _cookies.clear();
      _userId = null;
      _userLat = null;
      _userLon = null;
      _customerId = null;
      _email = null;
      _password = null;
      // Limpiar SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('email');
      await prefs.remove('password');
      await prefs.remove('userId');
      await prefs.remove('customerId');
      await prefs.remove('urbanops');
      await prefs.remove('urbantrack');
      await prefs.remove('userLat');
      await prefs.remove('userLon');
      print('Sesión cerrada exitosamente');
    } catch (e) {
      print('Error al cerrar sesión: $e');
      throw Exception('No se pudo cerrar sesión. Por favor, intente nuevamente.');
    }
  }

  void _updateCookies(String setCookieHeader) {
    setCookieHeader.split(',').forEach((cookie) {
      if (cookie.isNotEmpty) {
        _parseCookie(cookie.trim());
      }
    });
    print('Cookies actualizadas: $_cookies');
  }

  void _parseCookie(String cookieString) {
    final cookieParts = cookieString.split(';')[0].split('=');
    if (cookieParts.length == 2) {
      _cookies[cookieParts[0].trim()] = cookieParts[1].trim();
    }
  }

  String _getCookieHeader() {
    return _cookies.entries.map((e) => '${e.key}=${e.value}').join('; ');
  }
}