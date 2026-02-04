// Importa librerías necesarias para la app.
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart'; // Para mostrar mapas
import 'package:latlong2/latlong.dart'; // Para coordenadas del mapa
import 'package:http/http.dart' as http; // Para hacer peticiones HTTP
import 'dart:convert'; // Para decodificar JSON
import 'item_detail_page.dart';
import 'EditItemPage.dart'; 
import 'models/item.dart';
//import 'pages/create_item_page.dart'; 
import 'pages/login_page.dart'; 
import 'services/auth_service.dart';
import 'pages/maintenance.dart'; 
import 'package:flutter_localizations/flutter_localizations.dart';
import '../pages/incident_page.dart';
import '../pages/incident_list_page.dart';
import 'package:url_launcher/url_launcher.dart';

// Punto de entrada principal de la app
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AuthService.tryRestoreSession();
  runApp(const UrbanTrackApp());
}

// Widget principal de la aplicación que define el tema y la página inicial
class UrbanTrackApp extends StatelessWidget {
  const UrbanTrackApp({super.key});

  @override
  Widget build(BuildContext context) {
    final authService = AuthService();
    Widget initialPage;
    if (authService.isAuthenticated) {
      if (authService.urbantrack == 0) {
        initialPage = const MaintenancePage();
      } else {
        initialPage = const SplashScreen();
      }
    } else {
      initialPage = const LoginPage();
    }
    return MaterialApp(
      title: 'Urban Track',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        visualDensity: VisualDensity.adaptivePlatformDensity,
      ),
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('es', 'ES'),
        Locale('en', 'US'),
      ],
      home: initialPage,
      routes: {
        '/home': (context) => const SplashScreen(),
        '/maintenance': (context) => const MaintenancePage(),
      },
      debugShowCheckedModeBanner: false,
    );
  }
}

// Pantalla de carga inicial que muestra un splash screen mientras carga los datos
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  final _authService = AuthService();
  bool _isLoading = true;
  String _errorMessage = '';
  List<UrbanTrackItem> _items = [];

  @override
  void initState() {
    super.initState();
    _initializeApp();
  }

  Future<void> _initializeApp() async {
    try {
      final items = await fetchItems();
      setState(() {
        _items = items;
        _isLoading = false;
      });
      
      if (mounted) {
        if (_authService.urbantrack == 0) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (context) => const MaintenancePage()),
          );
        } else {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (context) => HomePage(initialItems: _items),
            ),
          );
        }
      }
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<List<UrbanTrackItem>> fetchItems() async {
    try {
      final userId = _authService.userId;
      print('ID del usuario actual: $userId');

      if (userId == null) {
        print('ADVERTENCIA: No se encontró id_user para el usuario');
        return []; // Retornamos lista vacía si no hay id_user
      }

      final response = await http.get(
        Uri.parse('${AuthService.baseUrl}/urbantrack_item'),
        headers: {
          'Accept': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final jsonBody = json.decode(response.body);
        print('Respuesta completa de items: ${response.body}');
        
        final List items = jsonBody['data'] ?? [];
        if (items.isEmpty) {
          print('No se encontraron items en la respuesta');
          return [];
        }

        // Convertir y mostrar información de cada item
        final allItems = items.map((e) => UrbanTrackItem.fromJson(e)).toList();
        print('Todos los items encontrados:');
        for (var item in allItems) {
          print('Item ID: ${item.id}, Nombre: ${item.name}, Customer ID: ${item.customer.id}');
        }

        // Obtener el customer_id del usuario actual
        final userCustomerId = _authService.customerId;
        
        print('Customer ID del usuario actual: $userCustomerId');

        // Filtrar los items por customer_id y excluir los que tienen deleted_at
        final filteredItems = allItems.where((item) {
          final matches = item.customer.id == userCustomerId;
          final notDeleted = item.deletedAt == null || item.deletedAt!.isEmpty;
          print('Comparando item ${item.id} - Customer ID: ${item.customer.id} con User Customer ID: $userCustomerId - Coincide: $matches, No eliminado: $notDeleted');
          return matches && notDeleted;
        }).toList();
        
        print('Items filtrados para el customer_id $userCustomerId: ${filteredItems.length}');
        if (filteredItems.isEmpty) {
          print('ADVERTENCIA: No se encontraron items para el customer_id $userCustomerId');
        }
        
        return filteredItems;
      } else {
        print('Error en la respuesta: ${response.statusCode}');
        print('Cuerpo de la respuesta: ${response.body}');
        throw Exception('Error al cargar los datos de la API: ${response.statusCode}');
      }
    } catch (e) {
      print('Error en fetchItems: $e');
      throw Exception('Error de conexión: $e');
    }
  }

  // Construye la interfaz de la pantalla de carga
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        // Fondo con gradiente azul
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.blue.shade800, Colors.blue.shade500],
          ),
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Icono de la app
              SizedBox(
                height: 100,
                child: Image.asset('assets/icon/LogoUrban.png'),
              ),
              const SizedBox(height: 24),
              // Título de la app
              const Text(
                'Urban Track',
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 48),
              // Muestra el indicador de carga o mensaje de error según el estado
              if (_isLoading) ...[
                const CircularProgressIndicator(color: Colors.white),
                const SizedBox(height: 24),
                const Text(
                  'Cargando datos...',
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.white,
                  ),
                ),
              ] else if (_errorMessage.isNotEmpty) ...[
                Icon(Icons.error_outline, size: 48, color: Colors.red.shade300),
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(
                    _errorMessage,
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.red.shade300,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 24),
                // Botón para reintentar la carga
                ElevatedButton(
                  onPressed: _initializeApp,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.blue.shade800,
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  ),
                  child: const Text('Reintentar'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// Página principal que muestra el mapa y la lista de items
class HomePage extends StatefulWidget {
  final List<UrbanTrackItem>? initialItems;

  const HomePage({super.key, this.initialItems});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _authService = AuthService();
  List<UrbanTrackItem> items = [];
  List<UrbanTrackItem> filteredItems = [];
  bool isRefreshing = false;
  final TextEditingController _searchController = TextEditingController(); // Controlador para la búsqueda
  bool _isLoading = false;
  String? _errorMessage;

  // Paginación
  int _currentPage = 0;
  static const int _itemsPerPage = 20;

  // Filtro por zona
  NamedEntity? _selectedZone;

  // Item seleccionado en el mapa
  UrbanTrackItem? _selectedItem;

  // Controlador para el scroll de la lista
  final ScrollController _listScrollController = ScrollController();

  List<UrbanTrackItem> get _pagedItems {
    final start = _currentPage * _itemsPerPage;
    final end = (start + _itemsPerPage).clamp(0, filteredItems.length);
    return filteredItems.sublist(start, end);
  }

  // Obtener zonas únicas de los items
  List<NamedEntity> get _uniqueZones {
    final Map<int, NamedEntity> uniqueZonesMap = {};
    
    for (var item in items) {
      if (!uniqueZonesMap.containsKey(item.zone.id)) {
        uniqueZonesMap[item.zone.id] = item.zone;
      }
    }
    
    final zones = uniqueZonesMap.values.toList();
    zones.sort((a, b) => a.name.compareTo(b.name));
    return zones;
  }

  @override
  void initState() {
    super.initState();
    if (widget.initialItems != null) {
      items = widget.initialItems!;
      filteredItems = items;
    } else {
      _loadItems();
    }
    _searchController.addListener(_filterItems);
  }

  @override
  void dispose() {
    _searchController.dispose(); // Limpia el controlador cuando se destruye el widget
    _listScrollController.dispose();
    super.dispose();
  }

  // Función para filtrar items según el texto de búsqueda y zona seleccionada
  void _filterItems() {
    final String searchTerm = _searchController.text.toLowerCase();
    setState(() {
      _currentPage = 0; // Reinicia la página al buscar
      
      // Filtrar por zona primero
      List<UrbanTrackItem> zoneFiltered = items;
      if (_selectedZone != null) {
        zoneFiltered = items.where((item) => item.zone.id == _selectedZone!.id).toList();
      }
      
      // Luego filtrar por texto de búsqueda
      if (searchTerm.isEmpty) {
        filteredItems = zoneFiltered; // Si no hay texto, muestra solo los de la zona seleccionada
      } else {
        filteredItems = zoneFiltered.where((item) => 
          item.name.toLowerCase().contains(searchTerm)
        ).toList();
      }
    });
  }

  // Función para hacer scroll al item seleccionado en la lista
  void _scrollToSelectedItem() {
    if (_selectedItem == null) return;
    
    // Buscar el índice del item seleccionado en la lista filtrada
    final index = filteredItems.indexWhere((item) => item.id == _selectedItem!.id);
    if (index == -1) return;
    
    // Calcular la página donde está el item
    final targetPage = index ~/ _itemsPerPage;
    
    // Si el item está en una página diferente, cambiar de página
    if (targetPage != _currentPage) {
      setState(() {
        _currentPage = targetPage;
      });
    }
    
    // Hacer scroll suave a la tabla
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_listScrollController.hasClients) {
        _listScrollController.animateTo(
          _listScrollController.position.maxScrollExtent * 0.7, // Scroll hacia la tabla
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeInOut,
        );
      }
    });
  }

  // Función para actualizar los datos desde la API
  Future<void> _refreshData() async {
    setState(() {
      isRefreshing = true;
      _currentPage = 0; // Reinicia la página al refrescar
    });

    try {
      // Verificar que tenemos un id_user
      final userId = _authService.userId;
      if (userId == null) {
        throw Exception('No se encontró la información del usuario');
      }

      final response = await http.get(
        Uri.parse('${AuthService.baseUrl}/urbantrack_item'),
        headers: {
          'Accept': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final jsonBody = json.decode(response.body);
        final List newItems = jsonBody['data'] ?? [];
        
        // Convertir y filtrar los items
        final allItems = newItems.map((e) => UrbanTrackItem.fromJson(e)).toList();
        print('Items encontrados en la actualización:');
        for (var item in allItems) {
          print('Item ID: ${item.id}, Nombre: ${item.name}, Customer ID: ${item.customer.id}');
        }

        // Obtener el customer_id del usuario actual
        final userCustomerId = _authService.customerId;
        
        print('Customer ID del usuario actual: $userCustomerId');

        setState(() {
          // Filtrar los items por customer_id y excluir los que tienen deleted_at
          items = allItems.where((item) {
            final matches = item.customer.id == userCustomerId;
            final notDeleted = item.deletedAt == null || item.deletedAt!.isEmpty;
            print('Comparando item ${item.id} - Customer ID: ${item.customer.id} con User Customer ID: $userCustomerId - Coincide: $matches, No eliminado: $notDeleted');
            return matches && notDeleted;
          }).toList();
          
          print('Items filtrados para el customer_id $userCustomerId: ${items.length}');
          if (items.isEmpty) {
            print('ADVERTENCIA: No se encontraron items para el customer_id $userCustomerId');
          }
          
          _filterItems();
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al actualizar: $e')),
      );
    } finally {
      setState(() {
        isRefreshing = false;
      });
    }
  }

  Future<void> _handleCerrarSesion() async {
    try {
      setState(() => _isLoading = true);
      await _authService.cerrarSesion();
      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => const LoginPage()),
          (route) => false,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception: ', '')),
            backgroundColor: Colors.red.shade700,
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.all(16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _loadItems() async {
    setState(() {
      _isLoading = true;
      _currentPage = 0; // Reinicia la página al cargar
    });
    try {
      final userId = _authService.userId;
      if (userId == null) throw Exception('No se encontró la información del usuario');
      final response = await http.get(
        Uri.parse('${AuthService.baseUrl}/urbantrack_item'),
        headers: {'Accept': 'application/json'},
      );
      if (response.statusCode == 200) {
        final jsonBody = json.decode(response.body);
        final List newItems = jsonBody['data'] ?? [];
        final allItems = newItems.map((e) => UrbanTrackItem.fromJson(e)).toList();
        final userCustomerId = _authService.customerId;
        setState(() {
          items = allItems.where((item) {
            final matches = item.customer.id == userCustomerId;
            final notDeleted = item.deletedAt == null || item.deletedAt!.isEmpty;
            return matches && notDeleted;
          }).toList();
          filteredItems = items;
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al cargar los datos: $e')),
      );
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  // Widget que muestra el estado cuando no hay items
  Widget _buildEmptyState() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.blue.shade800, Colors.blue.shade50],
        ),
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.inventory_2, size: 64, color: Colors.blue.shade200),
            const SizedBox(height: 16),
            const Text(
              'No hay elementos disponibles para tu cuenta',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Verifica con tu administrador si deberías tener acceso a algún elemento.',
              textAlign: TextAlign.center,
              style: TextStyle(
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _refreshData,
              icon: const Icon(Icons.refresh),
              label: const Text('Actualizar'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue.shade800,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Devuelve el centro inicial del mapa de forma segura
  LatLng _getInitialCenter() {
    if (_authService.userLat != null && _authService.userLon != null) {
      print('Centrando mapa en ubicación del usuario: ${_authService.userLat}, ${_authService.userLon}');
      return LatLng(_authService.userLat!, _authService.userLon!);
    } else {
      // Si no hay coordenadas del usuario, usar Barcelona por defecto
      print('No hay coordenadas del usuario, usando Barcelona por defecto');
      return LatLng(41.3851, 2.1734);
    }
  }

  // Construye la interfaz principal de la app
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        title: const Text(
          'Urban Track',
          style: TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.blue.shade800,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: _refreshData,
            tooltip: 'Actualizar datos',
          ),
        ],
      ),
      // Menú lateral
      drawer: Drawer(
        child: ListView(
          children: [
            DrawerHeader(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Colors.blue.shade800, Colors.blue.shade500],
                ),
              ),
              margin: EdgeInsets.zero,
              padding: EdgeInsets.zero,
              child: Container(
                width: double.infinity,
                height: double.infinity,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                    SizedBox(
                      height: 60,
                      child: Image.asset('assets/icon/LogoUrban.png'),
                    ),
                  const SizedBox(height: 10),
                  const Text(
                    "Urban Track",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.home),
              title: const Text("Urban Track"),
              onTap: () {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (context) => const HomePage()),
                );
              },
            ),
            if (_authService.urbanops != 0) // Solo mostrar si urbanops != 0
            ListTile(
              leading: const Icon(Icons.map),
              title: const Text("Urban Ops"),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const MaintenancePage())),
            ),
            ListTile(
              leading: const Icon(Icons.report_problem),
              title: const Text("Incidencias"),
              onTap: () {
                Navigator.pop(context); 
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const IncidentListPage()),
                );
              },
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text("Cerrar Sesión"),
              onTap: () {
                Navigator.pop(context); // Cierra el drawer
                _handleCerrarSesion(); // Maneja el cierre de sesión
              },
            ),
          ],
        ),
      ),
      body: items.isEmpty
          ? _buildEmptyState()
          : Stack(
              children: [
                // Contenedor principal con gradiente
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.blue.shade800, Colors.blue.shade50],
                      stops: const [0.0, 0.3],
                    ),
                  ),
                  child: RefreshIndicator(
                    onRefresh: _refreshData,
                    child: ListView(
                      controller: _listScrollController,
                      padding: const EdgeInsets.all(16),
                      children: [
                        // Tarjeta del mapa
                        Card(
                          elevation: 8,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(20),
                            child: SizedBox(
                              height: 300,
                              child: items.isEmpty
                                  ? const Center(child: Text('No hay elementos para mostrar'))
                                  : FlutterMap(
                                      options: MapOptions(
                                        center: _getInitialCenter(),
                                        zoom: 13.0,
                                      ),
                                      children: [
                                        // Capa de tiles del mapa
                                        TileLayer(
                                          urlTemplate: "https://api.maptiler.com/maps/streets/{z}/{x}/{y}.png?key=jlWjW9wA9738VYgBHNDf",
                                          userAgentPackageName: 'com.example.app',
                                        ),
                                        // Capa de marcadores
                                        MarkerLayer(
                                          markers: items.map((item) {
                                            final isSelected = _selectedItem?.id == item.id;
                                            return Marker(
                                              point: LatLng(item.lat, item.lon),
                                              width: 40,
                                              height: 40,
                                              child: GestureDetector(
                                                onTap: () {
                                                  setState(() {
                                                    _selectedItem = item;
                                                  });
                                                  _scrollToSelectedItem();
                                                },
                                              child: Icon(
                                                Icons.location_on,
                                                  color: isSelected ? Colors.red : Colors.blue.shade800,
                                                  size: isSelected ? 50 : 40,
                                                ),
                                              ),
                                            );
                                          }).toList(),
                                        ),
                                      ],
                                    ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 20),

                        // Botón para añadir nuevo item
                        /*Center(
                          child: ElevatedButton.icon(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => const CreateItemPage(),
                                ),
                              );
                            },
                            icon: const Icon(Icons.add, color: Colors.white),
                            label: const Text(
                              'Añadir nuevo item',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.blue.shade800,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 12,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(25),
                              ),
                              elevation: 8,
                            ),
                          ),
                        ),*/

                        const SizedBox(height: 24),

                        // Tarjeta de inventario
                        Card(
                          elevation: 8,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Encabezado de la sección de inventario
                                Row(
                                  children: [
                                    Icon(Icons.inventory_2, color: Colors.blue.shade800, size: 28),
                                    const SizedBox(width: 12),
                                    const Text(
                                      "Inventario",
                                      style: TextStyle(
                                        fontSize: 24,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 20),
                                // Filtro por zona
                                Row(
                                  children: [
                                    Icon(Icons.location_on, color: Colors.blue.shade800, size: 24),
                                    const SizedBox(width: 12),
                                    const Text(
                                      "Filtrar por zona:",
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Container(
                                  width: double.infinity,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(15),
                                    border: Border.all(color: Colors.blue.shade200),
                                    color: Colors.blue.shade50,
                                  ),
                                  child: DropdownButtonFormField<NamedEntity>(
                                    value: _selectedZone,
                                    decoration: const InputDecoration(
                                      border: InputBorder.none,
                                      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                      hintText: "Seleccionar zona...",
                                    ),
                                    items: [
                                      const DropdownMenuItem<NamedEntity>(
                                        value: null,
                                        child: Text("Todas las zonas"),
                                      ),
                                      ..._uniqueZones.map((zone) => DropdownMenuItem<NamedEntity>(
                                        value: zone,
                                        child: Text(zone.name),
                                      )),
                                    ],
                                    onChanged: (NamedEntity? newValue) {
                                      setState(() {
                                        _selectedZone = newValue;
                                        _filterItems(); // Aplicar filtro inmediatamente
                                      });
                                    },
                                  ),
                                ),
                                const SizedBox(height: 20),
                                // Campo de búsqueda
                                TextField(
                                  controller: _searchController, // Asigna el controlador
                                  decoration: InputDecoration(
                                    hintText: "Buscar por nombre...",
                                    prefixIcon: const Icon(Icons.search),
                                    suffixIcon: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (_searchController.text.isNotEmpty)
                                          IconButton( // Botón para limpiar la búsqueda
                                          icon: const Icon(Icons.clear),
                                          onPressed: () {
                                            _searchController.clear();
                                            _filterItems();
                                          },
                                          ),
                                        if (_selectedZone != null || _searchController.text.isNotEmpty)
                                          IconButton( // Botón para limpiar todos los filtros
                                            icon: const Icon(Icons.filter_alt_off),
                                            tooltip: 'Limpiar filtros',
                                            onPressed: () {
                                              _searchController.clear();
                                              setState(() {
                                                _selectedZone = null;
                                              });
                                              _filterItems();
                                            },
                                          ),
                                      ],
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(15),
                                      borderSide: BorderSide(color: Colors.blue.shade200),
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(15),
                                      borderSide: BorderSide(color: Colors.blue.shade200),
                                    ),
                                    focusedBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(15),
                                      borderSide: BorderSide(color: Colors.blue.shade800, width: 2),
                                    ),
                                    filled: true,
                                    fillColor: Colors.blue.shade50,
                                  ),
                                ),
                                const SizedBox(height: 20),
                                // Información de filtros aplicados
                                if (_selectedZone != null || _searchController.text.isNotEmpty)
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: Colors.blue.shade100,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(color: Colors.blue.shade300),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(Icons.info_outline, color: Colors.blue.shade700, size: 20),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            'Mostrando ${filteredItems.length} de ${items.length} elementos',
                                            style: TextStyle(
                                              color: Colors.blue.shade700,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ),
                                      ],
                                  ),
                                ),
                                const SizedBox(height: 20),
                                // Tabla de inventario
                                SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: ConstrainedBox(
                                    constraints: BoxConstraints(
                                      minWidth: MediaQuery.of(context).size.width - 40, // 40 es el padding total
                                    ),
                                    child: DataTable(
                                      columnSpacing: 20,
                                      horizontalMargin: 20,
                                      columns: [
                                        /*DataColumn(
                                          label: Expanded(
                                            child: Padding(
                                              padding: EdgeInsets.only(right: 40),
                                              child: Text(
                                                "Codigo",
                                                style: TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 16,
                                                ),
                                                textAlign: TextAlign.left,
                                              ),
                                            ),
                                          ),
                                        ),*/
                                        DataColumn(
                                          label: Expanded(
                                            child: Padding(
                                              padding: EdgeInsets.only(right: 40),
                                              child: Text(
                                                "Nombre",
                                                style: TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 16,
                                                ),
                                                textAlign: TextAlign.left,
                                              ),
                                            ),
                                          ),
                                        ),
                                        DataColumn(
                                          label: Expanded(
                                            child: Text(
                                              "Acciones",
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 16,
                                              ),
                                              textAlign: TextAlign.center,
                                            ),
                                          ),
                                        ),
                                      ],
                                      rows: _pagedItems.map((item) {
                                        final isSelected = _selectedItem?.id == item.id;
                                        return DataRow(
                                          color: MaterialStateProperty.resolveWith<Color?>(
                                            (Set<MaterialState> states) {
                                              if (isSelected) {
                                                return Colors.blue.shade100;
                                              }
                                              return null; // Color por defecto
                                            },
                                          ),
                                          cells: [
                                            // Primera celda: Nombre del item
                                            DataCell(
                                              Container(
                                                width: (MediaQuery.of(context).size.width - 80) / 2,
                                                child: Text(
                                                  item.name,
                                                  style: const TextStyle(
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                                ),
                                              ),
                                            // Segunda celda: Acciones
                                            DataCell(
                                              Container(
                                                width: (MediaQuery.of(context).size.width - 80) / 2,
                                                child: Row(
                                                  mainAxisAlignment: MainAxisAlignment.center,
                                                  children: [
                                                    IconButton(
                                                      icon: const Icon(Icons.remove_red_eye),
                                                      color: Colors.green,
                                                      tooltip: 'Ver detalles',
                                                      iconSize: 20,
                                                      padding: EdgeInsets.zero,
                                                      constraints: BoxConstraints(),
                                                      onPressed: () {
                                                        Navigator.push(
                                                          context,
                                                          MaterialPageRoute(
                                                            builder: (context) => ItemDetailPage(item: item),
                                                          ),
                                                        );
                                                      },
                                                    ),
                                                    const SizedBox(width: 1),
                                                    IconButton(
                                                      icon: const Icon(Icons.edit),
                                                      color: Colors.blue,
                                                      tooltip: 'Editar',
                                                      iconSize: 20,
                                                      padding: EdgeInsets.zero,
                                                      constraints: BoxConstraints(),
                                                      onPressed: () {
                                                        Navigator.push(
                                                          context,
                                                          MaterialPageRoute(
                                                            builder: (context) => EditItemPage(
                                                              itemId: item.id,
                                                              initialLat: item.lat,
                                                              initialLon: item.lon,
                                                              initialImage: item.mainImage,
                                                            ),
                                                          ),
                                                        );
                                                      },
                                                    ),
                                                    const SizedBox(width: 1),
                                                    IconButton(
                                                      icon: const Icon(Icons.directions),
                                                      color: Colors.red,
                                                      tooltip: 'Abrir en Google Maps',
                                                      iconSize: 20,
                                                      padding: EdgeInsets.zero,
                                                      constraints: BoxConstraints(),
                                                      onPressed: () async {
                                                        final lat = item.lat;
                                                        final lon = item.lon;
                                                        final Uri googleMapsUrl = Uri.parse('https://www.google.com/maps/search/?api=1&query=$lat,$lon');

                                                        if (await canLaunchUrl(googleMapsUrl)) {
                                                          await launchUrl(googleMapsUrl, mode: LaunchMode.externalApplication);
                                                        } else {
                                                          ScaffoldMessenger.of(context).showSnackBar(
                                                            const SnackBar(content: Text('No se pudo abrir Google Maps')),
                                                          );
                                                        }
                                                      },
                                                    )
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ],
                                        );
                                      }).toList(),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    IconButton(
                                      icon: const Icon(Icons.arrow_back),
                                      onPressed: _currentPage > 0 ? () {
                                        setState(() {
                                          _currentPage--;
                                        });
                                      } : null,
                                    ),
                                    Text('Página ${_currentPage + 1} de ${((filteredItems.length - 1) / _itemsPerPage).floor() + 1}'),
                                    IconButton(
                                      icon: const Icon(Icons.arrow_forward),
                                      onPressed: (_currentPage + 1) * _itemsPerPage < filteredItems.length ? () {
                                        setState(() {
                                          _currentPage++;
                                        });
                                      } : null,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // Overlay de carga durante la actualización
                if (isRefreshing)
                  Container(
                    color: Colors.black26,
                    child: const Center(
                      child: CircularProgressIndicator(color: Colors.white),
                    ),
                  ),
              ],
            ),
    );
  }
}

