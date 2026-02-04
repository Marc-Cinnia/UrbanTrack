import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/maintenance.dart';
import '../models/Item.dart';
//import '../models/urbanops_task.dart';
import '../services/item_service.dart';
import '../services/urbanops_task_service.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../services/auth_service.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../services/incident_service.dart';
import '../models/incident.dart';
import 'incident_detail_page.dart';
import 'package:url_launcher/url_launcher.dart';


// Página de detalle de un mantenimiento
class MaintenanceDetailPage extends StatefulWidget {
  final Maintenance maintenance;

  const MaintenanceDetailPage({
    super.key,
    required this.maintenance,
  });

  @override
  State<MaintenanceDetailPage> createState() => _MaintenanceDetailPageState();
}

class _MaintenanceDetailPageState extends State<MaintenanceDetailPage> {
  // Variables para el item, tareas y estado de carga
  UrbanTrackItem? _itemCompleto;
  bool _isLoadingItem = true;
  List<Task> _tasks = [];
  bool _isLoadingTasks = true;
  final Map<int, bool> _taskChecked = {}; // Estado local de los checkboxes
  final Map<int, int> _taskRelationId = {}; // taskId -> relationId (guardado al cargar)
  File? imageBefore;
  File? imageAfter;
  String? base64ImageBefore;
  String? base64ImageAfter;
  bool _isUploading = false;
  bool _imagesUploaded = false;
  String? _incidentName; // Nombre real de la incidencia
  Incident? _incident; // Objeto completo de la incidencia para navegación
  final IncidentService _incidentService = IncidentService();
  final AuthService _authService = AuthService();
  
  // Materiales
  List<Map<String, dynamic>> _materials = []; // Lista de materiales: [{id: int?, name: 'nombre', quantity: 'cantidad', price: 'precio'}]
  final TextEditingController _materialNameController = TextEditingController();
  final TextEditingController _materialQuantityController = TextEditingController();
  final TextEditingController _materialPriceController = TextEditingController();
  List<Map<String, dynamic>> _availableMaterials = []; // Materiales disponibles en la BD
  bool _isLoadingMaterials = false;
  String? _selectedMaterialId; // ID del material seleccionado del dropdown
  
  // Minutos trabajados
  final TextEditingController _minutesWorkedController = TextEditingController();
  bool _isSavingMinutes = false;
  
  // Observaciones
  final TextEditingController _observationsController = TextEditingController();
  bool _isSavingObservations = false;

  @override
  void initState() {
    super.initState();
    
    
    // Cargar las relaciones de tareas (esto carga los relationId y el estado del check)
    _loadCheckedTasks(widget.maintenance.id);
  
  // Cargar el nombre de la incidencia si existe
  if (widget.maintenance.incident != null) {
    _loadIncidentName(widget.maintenance.incident!.id);
  }
  
  // Inicializar minutos trabajados
  // duration_minutes contiene horas en la BD, convertir a minutos para mostrar
  if (widget.maintenance.durationMinutes > 0) {
    final minutes = (widget.maintenance.durationMinutes * 60).toInt();
    _minutesWorkedController.text = minutes.toString();
  }
  
  // Cargar observaciones existentes
  if (widget.maintenance.comment != null && widget.maintenance.comment!.isNotEmpty) {
    _observationsController.text = widget.maintenance.comment!;
  }
  
  // Cargar materiales
  _loadMaterials();

  }
  
  @override
  void dispose() {
    _materialNameController.dispose();
    _materialQuantityController.dispose();
    _materialPriceController.dispose();
    _minutesWorkedController.dispose();
    _observationsController.dispose();
    super.dispose();
  }
  
  // Cargar materiales desde la API
  Future<void> _loadMaterials() async {
    setState(() => _isLoadingMaterials = true);
    try {
      // PRIMERO: Cargar materiales disponibles desde la API
      final materialsUrl = Uri.parse('https://auroracities.com/api/urbanops_material');
      final materialsResponse = await http.get(materialsUrl);
      if (materialsResponse.statusCode == 200) {
        final materialsJson = json.decode(materialsResponse.body);
        if (materialsJson['status_code'] == 200 && materialsJson['data'] != null) {
          final customerId = _authService.customerId;
          final allMaterials = (materialsJson['data'] as List);
          
          // Filtrar por customer y materiales no eliminados
          final filteredMaterials = allMaterials.where((m) {
            if (m['deleted_at'] != null) return false;
            if (customerId != null && m['id_customer'] != null) {
              return m['id_customer'] == customerId;
            }
            return true;
          }).toList();
          
          setState(() {
            _availableMaterials = filteredMaterials.map<Map<String, dynamic>>((m) {
              return {
                'id': m['id'],
                'code': m['code'] ?? '',
                'description': m['description'] ?? '',
                  'name': m['code'] ?? '',
                'unit_measurement': m['unit_measurement'] ?? '',
                'price': m['price'] ?? 0.0,
              };
            }).toList();
          });
        }
      }
      
      // SEGUNDO: Cargar materiales del mantenimiento actual desde el endpoint específico
      final listMaterialsUrl = Uri.parse('https://auroracities.com/api/urbanops_listmaterial');
      final listMaterialsResponse = await http.get(listMaterialsUrl);
      if (listMaterialsResponse.statusCode == 200) {
        final listMaterialsJson = json.decode(listMaterialsResponse.body);
        if (listMaterialsJson['status_code'] == 200 && listMaterialsJson['data'] != null) {
          final allRelations = (listMaterialsJson['data'] as List);
          // Filtrar solo los materiales de este mantenimiento
          final maintenanceMaterials = allRelations.where((relation) {
            return relation['maintenance'] != null && 
                   relation['maintenance']['id'] == widget.maintenance.id;
          }).toList();
          
          setState(() {
            _materials = maintenanceMaterials.map<Map<String, dynamic>>((relation) {
              final materialData = relation['material'] ?? {};
              final materialId = materialData['id'];
              
              // Buscar el material completo en la lista de disponibles para obtener descripción y precio
              final fullMaterial = _availableMaterials.firstWhere(
                (am) => am['id'] == materialId,
                orElse: () => {},
              );
              
                return {
                  'id': relation['id'], // ID de la relación
                  'material_id': materialId,
                  'code': materialData['code'] ?? fullMaterial['code'] ?? '',
                  'description': fullMaterial.isNotEmpty ? fullMaterial['description'] : materialData['description'] ?? '',
                  'name': materialData['code'] ?? fullMaterial['code'] ?? '', // Solo mostrar el code
                  'quantity': relation['quantity']?.toString() ?? '',
                  'isNew': false, // Si viene de la BD, no es nuevo
                };
            }).toList();
          });
        }
      }
    } catch (e) {
      // Error silencioso - los materiales se cargarán vacíos
    } finally {
      setState(() => _isLoadingMaterials = false);
    }
  }
  
  // Guardar observaciones
  Future<void> _saveObservations() async {
    setState(() => _isSavingObservations = true);
    try {
      final url = Uri.parse('https://auroracities.com/api/urbanops_maintenance/${widget.maintenance.id}');
      final response = await http.put(
        url,
        headers: {"Content-Type": "application/json"},
        body: json.encode({
          "comment": _observationsController.text.trim(),
          "email": AuthService().email ?? '',
          "password": AuthService().password ?? '',
        }),
      );
      
      if (response.statusCode == 200 || response.statusCode == 201) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Observaciones guardadas correctamente')),
        );
      } else {
        String errorMessage = 'Error al guardar: ${response.statusCode}';
        try {
          // Intentar parsear como JSON
          final errorBody = json.decode(response.body);
          errorMessage = errorBody['message'] ?? errorMessage;
        } catch (e) {
          // Si la respuesta es HTML, intentar extraer el mensaje
          if (response.body.contains('<!DOCTYPE html>')) {
            final match = RegExp(r'<div[^>]*class="exception-name-block"[^>]*>.*?<div>(.*?)</div>', dotAll: true).firstMatch(response.body);
            if (match != null) {
              errorMessage = match.group(1)?.replaceAll(RegExp(r'<[^>]*>'), '').trim() ?? errorMessage;
            } else {
              final titleMatch = RegExp(r'<title>(.*?)</title>', dotAll: true).firstMatch(response.body);
              if (titleMatch != null) {
                errorMessage = titleMatch.group(1) ?? errorMessage;
              }
            }
          } else if (response.body.length < 500) {
            errorMessage = '${errorMessage}\n${response.body}';
          }
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(errorMessage), duration: const Duration(seconds: 5)),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), duration: const Duration(seconds: 5)),
      );
    } finally {
      setState(() => _isSavingObservations = false);
    }
  }

  // Guardar minutos trabajados 
  Future<void> _saveMinutesWorked() async {
    final minutesText = _minutesWorkedController.text.trim();
    if (minutesText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Por favor, ingresa los minutos trabajados')),
      );
      return;
    }
    
    final minutes = double.tryParse(minutesText);
    if (minutes == null || minutes < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Por favor, ingresa un número válido')),
      );
      return;
    }
    
    // Convertir minutos a horas (dividir entre 60)
    final hours = minutes / 60.0;
    
    setState(() => _isSavingMinutes = true);
    try {
      final url = Uri.parse('https://auroracities.com/api/urbanops_maintenance/${widget.maintenance.id}');
      final response = await http.put(
        url,
        headers: {"Content-Type": "application/json"},
        body: json.encode({
          "duration_minutes": hours, // Se guarda en horas en la base de datos
          "email": AuthService().email ?? '',
          "password": AuthService().password ?? '',
        }),
      );
      
      if (response.statusCode == 200 || response.statusCode == 201) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Minutos trabajados guardados correctamente')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al guardar: ${response.statusCode}')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    } finally {
      setState(() => _isSavingMinutes = false);
    }
  }
  
  // Añadir material a la lista
  Future<void> _addMaterial() async {
    final name = _materialNameController.text.trim();
    final quantity = _materialQuantityController.text.trim();
    final price = _materialPriceController.text.trim();
    
    // Validaciones
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Por favor, ingresa el nombre del material'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }
    
    if (_selectedMaterialId != null) {
      // Material existente: requiere cantidad
      if (quantity.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Por favor, ingresa la cantidad'),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }
    } else {
      // Material nuevo: requiere precio y cantidad
      if (price.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Por favor, ingresa el precio del material'),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }
      if (quantity.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Por favor, ingresa la cantidad'),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }
    }
    
    // Verificar si es un material existente o nuevo
    final existingMaterial = _selectedMaterialId != null
        ? _availableMaterials.firstWhere((m) => m['id'].toString() == _selectedMaterialId)
        : _availableMaterials.firstWhere(
            (m) => (m['code'] != null && m['code'] == name) || 
                   (m['description'] != null && m['description'] == name),
            orElse: () => {},
          );
    
    final isNew = _selectedMaterialId == null && existingMaterial.isEmpty;
    
    // Mostrar indicador de carga
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: CircularProgressIndicator(),
      ),
    );
    
    try {
      // Guardar el material en la base de datos primero
      await _saveMaterial(name, quantity, price, isNew);
      
      // Limpiar campos después de guardar
      setState(() {
        _materialNameController.clear();
        _materialQuantityController.clear();
        _materialPriceController.clear();
        _selectedMaterialId = null;
      });
      
      // Recargar materiales para obtener los datos actualizados de la BD
      await _loadMaterials();
      
      // Cerrar indicador de carga
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      // Cerrar indicador de carga si hay error
      if (mounted) {
        Navigator.of(context).pop();
      }
      // El error ya se mostró en _saveMaterial
    }
  }
  
  // Guardar material en la base de datos
  Future<void> _saveMaterial(String name, String quantity, String price, bool isNew) async {
    try {
      int? materialId;
      
      if (isNew) {
        // Crear nuevo material de forma simple
        final customerId = _authService.customerId;
        if (customerId == null) {
          throw Exception('No se pudo obtener el ID del cliente. Por favor, inicia sesión nuevamente.');
        }
        
        final priceValue = double.tryParse(price) ?? 0.0;
        final createUrl = Uri.parse('https://auroracities.com/api/urbanops_material');
        

        final requestBody = {
          "code": name,
          "description": name, // Usar el mismo nombre como descripción (obligatorio)
          "unit_measurement": "u",
          "price": priceValue,
          "id_customer": customerId,
        };
        
        final bodyJson = json.encode(requestBody);
        
        final createResponse = await http.post(
          createUrl,
          headers: {"Content-Type": "application/json"},
          body: bodyJson,
        );
        
        if (createResponse.statusCode == 200 || createResponse.statusCode == 201) {
          final responseData = json.decode(createResponse.body);
          if (responseData['data'] != null && responseData['data']['id'] != null) {
            materialId = responseData['data']['id'];
            // Actualizar la lista de materiales disponibles
            setState(() {
              _availableMaterials.add({
                'id': materialId,
                'code': name,
                'description': name,
                'name': name,
                'unit_measurement': 'u',
                'price': priceValue,
              });
            });
          } else {
            throw Exception('No se pudo obtener el ID del material creado');
          }
        } else {
          // Intentar parsear el error como JSON, si falla usar el body completo
          String errorMessage;
          try {
            final errorBody = json.decode(createResponse.body);
            errorMessage = errorBody['message'] ?? createResponse.body;
          } catch (e) {
            // Si la respuesta no es JSON (por ejemplo, HTML de error), usar el body completo
            errorMessage = createResponse.body.length > 200 
                ? '${createResponse.body.substring(0, 200)}...' 
                : createResponse.body;
          }
          throw Exception('Error al crear material: ${createResponse.statusCode} - $errorMessage');
        }
      } else {
        // Material existente - obtener su ID del material seleccionado
        if (_selectedMaterialId != null) {
          final existingMaterial = _availableMaterials.firstWhere(
            (m) => m['id'].toString() == _selectedMaterialId,
          );
          materialId = existingMaterial['id'];
        } else {
          // Si no hay ID seleccionado, buscar por nombre
          final existingMaterial = _availableMaterials.firstWhere(
            (m) => (m['code'] != null && m['code'] == name) || 
                   (m['description'] != null && m['description'] == name),
          );
          materialId = existingMaterial['id'];
        }
      }
      
      // Asociar material al mantenimiento
      if (materialId != null) {
        final associateUrl = Uri.parse('https://auroracities.com/api/urbanops_listmaterial');
        
        // Convertir quantity a int
        final quantityInt = int.tryParse(quantity) ?? 1;
        
        final requestBody = {
          "id_maintenance": widget.maintenance.id,
          "id_material": materialId,
          "quantity": quantityInt,
          "email": AuthService().email ?? '',
          "password": AuthService().password ?? '',
        };
        
        final associateResponse = await http.post(
          associateUrl,
          headers: {"Content-Type": "application/json"},
          body: json.encode(requestBody),
        );
        
        if (associateResponse.statusCode == 200 || associateResponse.statusCode == 201) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Material añadido correctamente'),
              backgroundColor: Colors.green,
            ),
          );
        } else {
          // Intentar parsear el error como JSON, si falla usar el body completo
          String errorMessage;
          try {
            final errorBody = json.decode(associateResponse.body);
            errorMessage = errorBody['message'] ?? associateResponse.body;
          } catch (e) {
            // Si la respuesta no es JSON (por ejemplo, HTML de error), truncar si es muy largo
            errorMessage = associateResponse.body.length > 200 
                ? '${associateResponse.body.substring(0, 200)}...' 
                : associateResponse.body;
          }
          throw Exception('Error al asociar material: ${associateResponse.statusCode} - $errorMessage');
        }
      } else {
        throw Exception('No se pudo obtener el ID del material');
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al guardar material: $e')),
      );
    }
  }
  
  // Eliminar material de la lista
  void _removeMaterial(int index) async {
    final material = _materials[index];
    setState(() {
      _materials.removeAt(index);
    });
    
    // Eliminar de la base de datos si tiene ID
    if (material['id'] != null) {
      try {
        final url = Uri.parse('https://auroracities.com/api/urbanops_maintenance_material/${material['id']}/delete');
        await http.get(url);
      } catch (e) {
      }
    }
  }
  
  // Cargar el nombre real de la incidencia
  Future<void> _loadIncidentName(int incidentId) async {
    try {
      final allIncidents = await _incidentService.getIncidents();
      final customerId = _authService.customerId;
      if (customerId != null) {
        final customerIncidents = allIncidents.where((i) => i.customer.id == customerId).toList();
        final incident = customerIncidents.firstWhere(
          (i) => i.id == incidentId,
          orElse: () => Incident(
            id: 0,
            name: 'Incidencia no encontrada',
            description: '',
            status: 0,
            lat: 0.0,
            lon: 0.0,
            dateIncidence: DateTime.now(),
            customer: IncidentCustomer(id: 0, name: ''),
          ),
        );
        if (mounted) {
          setState(() {
            _incidentName = incident.name;
            _incident = incident; // Guardar el objeto completo para navegación
          });
        }
      }
    } catch (e) {
      // Si no se encuentra la incidencia, mantener el nombre por defecto
    }
  }

// Cargar tareas ya asociadas a este mantenimiento
  Future<void> _loadCheckedTasks(int maintenanceId) async {
  try {
    final url = Uri.parse('https://auroracities.com/api/urbanops_listtask');
    final response = await http.get(url);
    if (response.statusCode == 200) {
      final decoded = json.decode(response.body);
      final data = decoded['data'];

      // Limpiar mapas antes de cargar nuevas tareas
      _taskChecked.clear();
      _taskRelationId.clear();

      if (data is List) {
        for (var entry in data) {
          final maintenanceData = entry['maintenance'];
          if (maintenanceData != null && maintenanceData is Map) {
            // Comparar IDs de forma segura (pueden ser int o string)
            final maintIdValue = maintenanceData['id'];
            final maintIdInt = maintIdValue is int 
                ? maintIdValue 
                : (maintIdValue is String ? int.tryParse(maintIdValue) : (maintIdValue != null ? int.tryParse(maintIdValue.toString()) : null));
            
            if (maintIdInt != null && maintIdInt == maintenanceId) {
              final taskData = entry['task'];
              if (taskData != null && taskData is Map) {
                final taskIdValue = taskData['id'];
                final relationIdValue = entry['id'];
                
                if (taskIdValue != null && relationIdValue != null) {
                  final int taskId = taskIdValue is int ? taskIdValue : int.tryParse(taskIdValue.toString()) ?? 0;
                  final int relationId = relationIdValue is int ? relationIdValue : int.tryParse(relationIdValue.toString()) ?? 0;
                  
                  if (taskId > 0 && relationId > 0) {
                    // El campo check: null o 0 = false, 1 = true
                    final checkValue = entry['check'];
                    _taskChecked[taskId] = (checkValue == 1);
                    _taskRelationId[taskId] = relationId;
                  }
                }
              }
            }
          }
        }
      }
      setState(() {});
    }
  } catch (e) {
    // Error silencioso - las tareas se mostrarán sin estado de check
  }
}


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        title: const Text(
          'Detalles del Mantenimiento',
          style: TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.blue.shade800,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.blue.shade800, Colors.blue.shade50],
            stops: const [0.0, 0.3],
          ),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Card(
                elevation: 8,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                margin: const EdgeInsets.only(bottom: 24),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: SizedBox(
                    height: 220,
                    child: FlutterMap(
                      options: MapOptions(
                        center: LatLng(widget.maintenance.item.lat, widget.maintenance.item.lon),
                        zoom: 16.0,
                      ),
                      children: [
                        TileLayer(
                          urlTemplate: "https://api.maptiler.com/maps/streets/{z}/{x}/{y}.png?key=jlWjW9wA9738VYgBHNDf",
                          userAgentPackageName: 'com.example.app',
                        ),
                        MarkerLayer(
                          markers: [
                            Marker(
                              point: LatLng(widget.maintenance.item.lat, widget.maintenance.item.lon),
                              width: 40,
                              height: 40,
                              child: Icon(Icons.location_on, color: Colors.blue.shade800, size: 40),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              // Botón para abrir Google Maps
              Padding(
                padding: const EdgeInsets.only(bottom: 24),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      final lat = widget.maintenance.item.lat;
                      final lon = widget.maintenance.item.lon;
                      final Uri googleMapsUrl = Uri.parse('https://www.google.com/maps/dir/?api=1&destination=$lat,$lon');
                      
                      if (await canLaunchUrl(googleMapsUrl)) {
                        await launchUrl(googleMapsUrl, mode: LaunchMode.externalApplication);
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('No se pudo abrir Google Maps')),
                        );
                      }
                    },
                    icon: const Icon(Icons.directions),
                    label: const Text('Abrir en Google Maps'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue.shade800,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ),
              // Tarjeta principal con info básica
              Card(
                elevation: 8,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.build, color: Colors.blue.shade800, size: 28),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              widget.maintenance.name,
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      // Fechas (Fecha y Hora juntas)
                      Row(
                        children: [
                          Icon(Icons.calendar_today, color: Colors.blue.shade800, size: 20),
                          const SizedBox(width: 12),
                          Text(
                            'Fecha: ${DateFormat('dd/MM/yyyy').format(widget.maintenance.scheduledDate)}',
                            style: const TextStyle(fontSize: 16),
                          ),
                          const SizedBox(width: 16),
                          Icon(Icons.access_time, color: Colors.blue.shade800, size: 20),
                          const SizedBox(width: 8),
                          Text(
                            'Hora: ${DateFormat('HH:mm').format(widget.maintenance.scheduledDate)}',
                            style: const TextStyle(fontSize: 16),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _buildInfoRow(
                        icon: Icons.description_outlined,
                        title: 'Descripcion',
                        value: widget.maintenance.description,
                      ),
                      const SizedBox(height: 12),
                      _buildInfoRow(
                        icon: Icons.inventory_2,
                        title: 'Elemento',
                        value: widget.maintenance.item.name,
                      ),
                      if (widget.maintenance.incident != null) ...[
                        const SizedBox(height: 12),
                        InkWell(
                          onTap: _incident != null ? () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => IncidentDetailPage(incident: _incident!),
                              ),
                            );
                          } : null,
                          child: _buildInfoRow(
                            icon: Icons.report_problem,
                            title: 'Incidencia',
                            value: _incidentName ?? widget.maintenance.incident!.name,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              // FOTO ANTES
              Card(
                elevation: 6,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                margin: const EdgeInsets.symmetric(vertical: 10),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.photo_library, color: Colors.blue.shade800, size: 26),
                          const SizedBox(width: 10),
                          Text(
                            'Foto antes',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.blue.shade800),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: widget.maintenance.status == 1 ? null : () => _pickImage(true),
                        child: Container(
                          height: 200,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            color: Colors.blue.shade50,
                            border: Border.all(color: Colors.blue.shade100),
                          ),
                          child: imageBefore != null
                              ? ClipRRect(
                                  borderRadius: BorderRadius.circular(14),
                                  child: Image.file(imageBefore!, fit: BoxFit.cover, width: double.infinity),
                                )
                              : (widget.maintenance.imageBefore != null && widget.maintenance.imageBefore!.isNotEmpty)
                                  ? ClipRRect(
                                      borderRadius: BorderRadius.circular(14),
                                      child: Image.network(
                                        getImageUrl(widget.maintenance.imageBefore, isBefore: true),
                                        fit: BoxFit.cover,
                                        width: double.infinity,
                                      ),
                                    )
                                  : Center(
                                      child: Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Icon(Icons.add_a_photo, color: Colors.blue.shade200, size: 48),
                                          const SizedBox(height: 8),
                                          Text('Toca para seleccionar', style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                                        ],
                                      ),
                                    ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      // Botón para subir imágenes (sube ambas: antes y después)
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: (widget.maintenance.status == 1 || _isUploading) ? null : () => _uploadImages(widget.maintenance.id),
                          icon: const Icon(Icons.cloud_upload, color: Colors.blue),
                          label: Text(_isUploading ? 'Subiendo...' : 'Subir imágenes', style: TextStyle(color: Colors.blue.shade800),),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blue.shade50,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              // TAREAS asociadas (directamente desde widget.maintenance)
              widget.maintenance.tasks.isNotEmpty
                ? Card(
                    elevation: 6,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                    margin: const EdgeInsets.symmetric(vertical: 10),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.task, color: Colors.blue.shade800, size: 26),
                              const SizedBox(width: 10),
                              Text(
                                'Tareas',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.blue.shade800,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          // Lista de tareas
                          ...widget.maintenance.tasks.map((task) => Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Contenido principal de la tarea
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Text(
                                                'Tarea: ',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.blue.shade800,
                                                  fontSize: 16,
                                                ),
                                              ),
                                              Expanded(
                                                child: Text(
                                                  task.name,
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 16,
                                                  ),
                                                  overflow: TextOverflow.ellipsis,
                                                  maxLines: 5,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            task.description,
                                            style: const TextStyle(
                                              fontSize: 14,
                                              color: Colors.black87,
                                            ),
                                            maxLines: 10,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ],
                                      ),
                                    ),
                                   Checkbox(
                                      value: _taskChecked[task.id] ?? false,
                                      onChanged: (widget.maintenance.status == 1)
                                          ? null
                                          : (checked) {
                                              setState(() {
                                                _taskChecked[task.id] = checked ?? false;
                                              });
                                              if (checked == true) {
                                                _addTaskToMaintenance(task.id, widget.maintenance.id);
                                              } else {
                                                _removeTaskFromMaintenance(task.id, widget.maintenance.id);
                                              }
                                            },
                                      activeColor: Colors.blue.shade800,
                                    )
                                  ],
                                ),
                              )),
                        ],
                      ),
                    ),
                  )
                : const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Text('No hay tareas asociadas a este mantenimiento.'),
                  ),
              const SizedBox(height: 24),
              // FOTO DESPUÉS con botón de subir
              Card(
                elevation: 6,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                margin: const EdgeInsets.symmetric(vertical: 10),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.photo_library, color: Colors.blue.shade800, size: 26),
                          const SizedBox(width: 10),
                          Text(
                            'Foto después',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.blue.shade800),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: widget.maintenance.status == 1 ? null : () => _pickImage(false),
                        child: Container(
                          height: 200,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            color: Colors.blue.shade50,
                            border: Border.all(color: Colors.blue.shade100),
                          ),
                          child: imageAfter != null
                              ? ClipRRect(
                                  borderRadius: BorderRadius.circular(14),
                                  child: Image.file(imageAfter!, fit: BoxFit.cover, width: double.infinity),
                                )
                              : (widget.maintenance.imageAfter != null && widget.maintenance.imageAfter!.isNotEmpty)
                                  ? ClipRRect(
                                      borderRadius: BorderRadius.circular(14),
                                      child: Image.network(
                                        getImageUrl(widget.maintenance.imageAfter, isBefore: false),
                                        fit: BoxFit.cover,
                                        width: double.infinity,
                                      ),
                                    )
                                  : Center(
                                      child: Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Icon(Icons.add_a_photo, color: Colors.blue.shade200, size: 48),
                                          const SizedBox(height: 8),
                                          Text('Toca para seleccionar', style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                                        ],
                                      ),
                                    ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      // Botón para subir imágenes (sube ambas: antes y después)
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: (widget.maintenance.status == 1 || _isUploading) ? null : () => _uploadImages(widget.maintenance.id),
                          icon: const Icon(Icons.cloud_upload, color: Colors.blue),
                          label: Text(_isUploading ? 'Subiendo...' : 'Subir imágenes', style: TextStyle(color: Colors.blue.shade800),),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blue.shade50,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              // MINUTOS TRABAJADOS (Campo editable)
              Card(
                elevation: 6,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                margin: const EdgeInsets.symmetric(vertical: 10),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.timer, color: Colors.blue.shade800, size: 26),
                          const SizedBox(width: 10),
                          Text(
                            'Minutos trabajados',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.blue.shade800,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.access_time, color: Colors.blue.shade800, size: 24),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Minutos trabajados',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    Expanded(
                                      child: TextField(
                                        controller: _minutesWorkedController,
                                        decoration: InputDecoration(
                                          hintText: 'Ej: 120',
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                          suffixText: 'minutos',
                                        ),
                                        keyboardType: TextInputType.numberWithOptions(decimal: true),
                                        enabled: widget.maintenance.status != 1,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    if (widget.maintenance.status != 1)
                                      IconButton(
                                        onPressed: _isSavingMinutes ? null : _saveMinutesWorked,
                                        icon: _isSavingMinutes
                                            ? const SizedBox(
                                                width: 20,
                                                height: 20,
                                                child: CircularProgressIndicator(strokeWidth: 2),
                                              )
                                            : const Icon(Icons.save, color: Colors.blue),
                                        tooltip: 'Guardar minutos',
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              // MATERIALES ASIGNADOS
              Card(
                elevation: 8,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                margin: const EdgeInsets.symmetric(vertical: 10),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.inventory, color: Colors.blue.shade800, size: 28),
                          const SizedBox(width: 12),
                          Text(
                            'Materiales asignados',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Colors.blue.shade800,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      // Lista de materiales asignados
                      if (_materials.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: Text(
                            'No hay materiales asignados',
                            style: TextStyle(
                              color: Colors.grey.shade600,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        )
                      else
                        ..._materials.asMap().entries.map((entry) {
                          final index = entry.key;
                          final material = entry.value;
                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            elevation: 2,
                            color: Colors.blue.shade50,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          material['name'] ?? material['code'] ?? '',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 16,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Cantidad: ${material['quantity'] ?? ''}',
                                          style: TextStyle(
                                            color: Colors.grey.shade700,
                                            fontSize: 14,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (widget.maintenance.status != 1)
                                    IconButton(
                                      icon: const Icon(Icons.delete, color: Colors.red),
                                      onPressed: () => _removeMaterial(index),
                                      tooltip: 'Eliminar material',
                                    ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                    ],
                  ),
                ),
              ),
              // AÑADIR MATERIALES
              if (widget.maintenance.status != 1)
                Card(
                  elevation: 8,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  margin: const EdgeInsets.symmetric(vertical: 10),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.add_circle, color: Colors.blue.shade800, size: 28),
                            const SizedBox(width: 12),
                            Text(
                              'Añadir material',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: Colors.blue.shade800,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        // Seleccionar material existente
                        DropdownButtonFormField<String>(
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: 'Seleccionar material ya creado',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                            filled: true,
                            fillColor: Colors.blue.shade50,
                          ),
                          items: _availableMaterials.map((material) {
                            return DropdownMenuItem<String>(
                              value: material['id'].toString(),
                              child: Text(
                                material['code'] ?? '',
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                              ),
                            );
                          }).toList(),
                          onChanged: (value) {
                            setState(() {
                              _selectedMaterialId = value;
                              if (value != null) {
                                final material = _availableMaterials.firstWhere((m) => m['id'].toString() == value);
                                _materialNameController.text = material['code'] ?? '';
                                // Auto-llenar cantidad con 1 por defecto
                                if (_materialQuantityController.text.isEmpty) {
                                  _materialQuantityController.text = '1';
                                }
                                // Limpiar precio si es material existente
                                _materialPriceController.clear();
                              }
                            });
                          },
                        ),
                        // Campo de cantidad para materiales existentes
                        if (_selectedMaterialId != null) ...[
                          const SizedBox(height: 12),
                          TextField(
                            controller: _materialQuantityController,
                            decoration: InputDecoration(
                              labelText: 'Cantidad',
                              hintText: 'Ej: 5',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                              filled: true,
                              fillColor: Colors.blue.shade50,
                            ),
                            keyboardType: TextInputType.number,
                          ),
                        ],
                        const SizedBox(height: 16),
                        // Separador
                        Row(
                          children: [
                            Expanded(child: Divider(color: Colors.blue.shade300)),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              child: Text(
                                'O crear un material nuevo',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.blue.shade700,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            Expanded(child: Divider(color: Colors.blue.shade300)),
                          ],
                        ),
                        const SizedBox(height: 16),
                        // Campos para material nuevo
                        TextField(
                          controller: _materialNameController,
                          decoration: InputDecoration(
                            labelText: 'Nombre del material',
                            hintText: 'Ej: Tornillos, Pintura...',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                            filled: true,
                            fillColor: Colors.blue.shade50,
                          ),
                          onChanged: (value) {
                            // Si se escribe manualmente, limpiar la selección del dropdown
                            if (_selectedMaterialId != null && value != _availableMaterials.firstWhere((m) => m['id'].toString() == _selectedMaterialId)['code']) {
                              setState(() {
                                _selectedMaterialId = null;
                                _materialQuantityController.clear();
                              });
                            }
                          },
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _materialPriceController,
                                decoration: InputDecoration(
                                  labelText: 'Precio (€)',
                                  hintText: 'Ej: 10.50',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                                  filled: true,
                                  fillColor: Colors.blue.shade50,
                                ),
                                keyboardType: TextInputType.numberWithOptions(decimal: true),
                                enabled: _selectedMaterialId == null, // Solo habilitado para materiales nuevos
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextField(
                                controller: _materialQuantityController,
                                decoration: InputDecoration(
                                  labelText: 'Cantidad',
                                  hintText: 'Ej: 5',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                                  filled: true,
                                  fillColor: Colors.blue.shade50,
                                ),
                                keyboardType: TextInputType.number,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        // Botón de añadir
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: () => _addMaterial(),
                            icon: const Icon(Icons.add_circle, color: Colors.white),
                            label: const Text(
                              'Añadir material',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.blue.shade800,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 24),
              // OBSERVACIONES
              Card(
                elevation: 6,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                margin: const EdgeInsets.symmetric(vertical: 10),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.note, color: Colors.blue.shade800, size: 26),
                          const SizedBox(width: 10),
                          Text(
                            'Observaciones',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.blue.shade800,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _observationsController,
                        decoration: InputDecoration(
                          hintText: 'Escribe tus observaciones sobre el mantenimiento...',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          contentPadding: const EdgeInsets.all(16),
                        ),
                        maxLines: 5,
                        enabled: widget.maintenance.status != 1,
                      ),
                      const SizedBox(height: 12),
                      if (widget.maintenance.status != 1)
                        Align(
                          alignment: Alignment.centerRight,
                          child: ElevatedButton.icon(
                            onPressed: _isSavingObservations ? null : _saveObservations,
                            icon: _isSavingObservations
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                  )
                                : const Icon(Icons.save),
                            label: const Text('Guardar observaciones'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.blue.shade800,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              // Tarjeta de estado
              Card(
                elevation: 8,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.info_outline, color: Colors.blue.shade800, size: 28),
                          const SizedBox(width: 12),
                          const Text(
                            'Estado',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      _buildStatusIndicator(widget.maintenance.status),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              // Botón de completar
              Row(
                children: [
                  const SizedBox(width: 16),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: (widget.maintenance.status == 1) ? null : (_canCompleteMaintenance ? () async {
                        final url = Uri.parse('https://auroracities.com/api/urbanops_maintenance/${widget.maintenance.id}');
                        final response = await http.put(
                          url,
                          headers: {"Content-Type": "application/json"},
                          body: json.encode({
                            "status": 1,
                            "email": AuthService().email ?? '',
                            "password": AuthService().password ?? '',
                            }),
                        );
                        if (response.statusCode == 200 || response.statusCode == 201) {
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Mantenimiento finalizado.')),
                            );
                            Navigator.pop(context, true);
                          }
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Error al finalizar: \\${response.statusCode}')),
                          );
                        }
                      } : null),
                      icon: const Icon(Icons.check_circle),
                      label: const Text('Completar'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Fila de información con icono
  Widget _buildInfoRow({
    required IconData icon,
    required String title,
    required String value,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: Colors.blue.shade800, size: 24),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey.shade600,
                ),
              ),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
                softWrap: true,
                overflow: TextOverflow.visible,
              ),
            ],
          ),
        ),
      ],
    );
  }

  // Indicador visual del estado del mantenimiento
  Widget _buildStatusIndicator(int status) {
    Color color;
    String text;
    IconData icon;

    switch (status) {
      case 0:
        color = Colors.green;
        text = 'Activo';
        icon = Icons.pending;
        break;
      case 1:
        color = Colors.red;
        text = 'Finalizado';
        icon = Icons.check_circle;
        break;
      default:
        color = Colors.grey;
        text = 'Desconocido';
        icon = Icons.help;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 8),
          Text(
            text,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }

  // Selección de imagen (antes o después)
  Future<void> _pickImage(bool isBefore) async {
    final source = await showDialog<ImageSource>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Seleccionar origen de la imagen'),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.camera_alt, color: Colors.blue),
            label: const Text('Cámara', style: TextStyle(color: Colors.blue,)),
            onPressed: () => Navigator.pop(context, ImageSource.camera),
          ),
          TextButton.icon(
            icon: const Icon(Icons.photo_library, color: Colors.blue),
            label: const Text('Galería',style: TextStyle(color: Colors.blue,)),
            onPressed: () => Navigator.pop(context, ImageSource.gallery),
          ),
        ],
      ),
    );
    if (source == null) return;
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: source, imageQuality: 70, maxWidth: 1024);
    if (picked != null) {
      final file = File(picked.path);
      final bytes = await file.readAsBytes();
      setState(() {
        if (isBefore) {
          imageBefore = file;
          base64ImageBefore = 'data:image/jpeg;base64,${base64Encode(bytes)}';
        } else {
          imageAfter = file;
          base64ImageAfter = 'data:image/jpeg;base64,${base64Encode(bytes)}';
        }
        _imagesUploaded = false; // Obliga a volver a subir si se cambia una imagen
      });
    }
  }

  // Subida de imágenes al backend
  Future<void> _uploadImages(int maintenanceId) async {
    setState(() { _isUploading = true; });
    final url = Uri.parse('https://auroracities.com/api/urbanops_maintenance/$maintenanceId');
    final Map<String, dynamic> body = {
      "email": AuthService().email ?? '',
      "password": AuthService().password ?? '',
    };
    if (base64ImageBefore != null) {
      body['image_before'] = base64ImageBefore;
    }
    if (base64ImageAfter != null) {
      body['image_after'] = base64ImageAfter;
    }
    final response = await http.put(
      url,
      headers: {"Content-Type": "application/json"},
      body: json.encode(body),
    );
    setState(() { _isUploading = false; });
    if (response.statusCode == 200 || response.statusCode == 201) {
      setState(() { _imagesUploaded = true; });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Imágenes subidas correctamente.')));
    } else {
      setState(() { _imagesUploaded = false; });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Error al subir imágenes.')));
    }
  }

  // Marcar tarea como completada (actualizar check a 1)
  Future<void> _addTaskToMaintenance(int taskId, int maintenanceId) async {
    try {
      // Usar el relationId guardado al cargar las tareas
      int? relationId = _taskRelationId[taskId];
      
      // Si no tenemos el relationId, intentar recargar las tareas primero
      if (relationId == null) {
        await _loadCheckedTasks(maintenanceId);
        relationId = _taskRelationId[taskId];
      }
      
      // Si no tenemos el relationId, la relación no existe o no se cargó correctamente
      if (relationId == null || relationId <= 0) {
        // Revertir el estado del checkbox
        setState(() {
          _taskChecked[taskId] = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Error: La tarea no está relacionada con este mantenimiento.')),
        );
        return;
      }
      
      // Actualizar el campo check a 1
      final updateUrl = Uri.parse('https://auroracities.com/api/urbanops_listtask/$relationId');
      final requestBody = {
        "check": 1,
        "email": AuthService().email ?? '',
        "password": AuthService().password ?? '',
      };
      final response = await http.put(
        updateUrl,
        headers: {"Content-Type": "application/json"},
        body: json.encode(requestBody),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        setState(() {
          _taskChecked[taskId] = true;
        });
        // Recargar las tareas para asegurar que el estado esté sincronizado
        await _loadCheckedTasks(maintenanceId);
      } else {
        // Revertir el estado del checkbox
        setState(() {
          _taskChecked[taskId] = false;
        });
        String errorMessage = 'Error al marcar la tarea: ${response.statusCode}';
        try {
          final errorBody = json.decode(response.body);
          errorMessage = errorBody['message'] ?? errorMessage;
        } catch (e) {
          // Si la respuesta es HTML, intentar extraer el mensaje de error
          if (response.body.contains('<!DOCTYPE html>')) {
            final match = RegExp(r'<title>(.*?)</title>', dotAll: true).firstMatch(response.body);
            if (match != null) {
              errorMessage = match.group(1) ?? errorMessage;
            } else {
              errorMessage = 'Error del servidor (${response.statusCode})';
            }
          } else if (response.body.length < 500) {
            errorMessage = '${errorMessage}\n${response.body}';
          }
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(errorMessage), duration: const Duration(seconds: 4)),
        );
      }
    } catch (e) {
      // Revertir el estado del checkbox
      setState(() {
        _taskChecked[taskId] = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error inesperado: $e'), duration: const Duration(seconds: 4)),
      );
    }
  }


  // Desmarcar tarea (actualizar check a 0)
  Future<void> _removeTaskFromMaintenance(int taskId, int maintenanceId) async {
    try {
      // Usar el relationId guardado al cargar las tareas
      int? relationId = _taskRelationId[taskId];
      
      // Si no tenemos el relationId, intentar recargar las tareas primero
      if (relationId == null) {
        await _loadCheckedTasks(maintenanceId);
        relationId = _taskRelationId[taskId];
      }
      
      // Si no existe la relación, crearla primero (aunque esto no debería pasar al desmarcar)
      if (relationId == null) {
        // Revertir el estado del checkbox
        setState(() {
          _taskChecked[taskId] = true;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Error: No se encontró la relación de la tarea')),
        );
        return;
      }
      
      // Actualizar el campo check a 0
      final updateUrl = Uri.parse('https://auroracities.com/api/urbanops_listtask/$relationId');
      final requestBody = {
        "check": 0,
        "email": AuthService().email ?? '',
        "password": AuthService().password ?? '',
      };
      final response = await http.put(
        updateUrl,
        headers: {"Content-Type": "application/json"},
        body: json.encode(requestBody),
      );
      
      if (response.statusCode == 200 || response.statusCode == 201) {
        setState(() {
          _taskChecked[taskId] = false;
        });
        // Recargar las tareas para asegurar que el estado esté sincronizado
        await _loadCheckedTasks(maintenanceId);
      } else {
        // Revertir el estado del checkbox
        setState(() {
          _taskChecked[taskId] = true;
        });
        String errorMessage = 'Error al desmarcar la tarea: ${response.statusCode}';
        try {
          final errorBody = json.decode(response.body);
          errorMessage = errorBody['message'] ?? errorMessage;
        } catch (e) {
          // Si la respuesta es HTML, intentar extraer el mensaje de error
          if (response.body.contains('<!DOCTYPE html>')) {
            final match = RegExp(r'<title>(.*?)</title>', dotAll: true).firstMatch(response.body);
            if (match != null) {
              errorMessage = match.group(1) ?? errorMessage;
            } else {
              errorMessage = 'Error del servidor (${response.statusCode})';
            }
          } else if (response.body.length < 500) {
            errorMessage = '${errorMessage}\n${response.body}';
          }
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(errorMessage), duration: const Duration(seconds: 4)),
        );
      }
    } catch (e) {
      // Revertir el estado del checkbox
      setState(() {
        _taskChecked[taskId] = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error inesperado: $e'), duration: const Duration(seconds: 4)),
      );
    }
  }


  // Lógica para habilitar el botón de completar
  bool get _canCompleteMaintenance {
    // Ambas imágenes deben estar presentes (locales o ya guardadas en el backend)
    final hasBefore = base64ImageBefore != null || (widget.maintenance.imageBefore != null && widget.maintenance.imageBefore!.isNotEmpty);
    final hasAfter = base64ImageAfter != null || (widget.maintenance.imageAfter != null && widget.maintenance.imageAfter!.isNotEmpty);
    final imagesOk = hasBefore && hasAfter && _imagesUploaded;
    // Todas las tareas deben estar marcadas (asociadas)
     final allTasksChecked = widget.maintenance.tasks.isEmpty ||
      widget.maintenance.tasks.every((task) => _taskChecked[task.id] == true);
    return imagesOk && allTasksChecked;
  }

  // Función utilitaria para obtener la URL completa de la imagen
  String getImageUrl(String? image, {required bool isBefore}) {
    if (image == null || image.isEmpty) return '';
    if (image.startsWith('http')) return image;
    final base = isBefore
        ? 'https://auroracities.com/themes/demo/assets/aurora/urbanops/maintenance/images/before/'
        : 'https://auroracities.com/themes/demo/assets/aurora/urbanops/maintenance/images/after/';
    return '$base$image';
  }
} 