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
  final Map<int, int> _taskRelationId = {}; // taskId -> relationId
  File? imageBefore;
  File? imageAfter;
  String? base64ImageBefore;
  String? base64ImageAfter;
  bool _isUploading = false;
  bool _imagesUploaded = false;
  

  @override
  void initState() {
    super.initState();
    
    
    // Inicializa _taskChecked según las tareas que ya vienen asociadas
  for (var task in widget.maintenance.tasks) {
    _taskChecked[task.id] = false;
  }
  _loadCheckedTasks(widget.maintenance.id);

  }

// Cargar tareas ya asociadas a este mantenimiento
  Future<void> _loadCheckedTasks(int maintenanceId) async {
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
        if (entry['maintenance']['id'] == maintenanceId) {
          final int taskId = entry['task']['id'];
          final int relationId = entry['id'];
          _taskChecked[taskId] = true;
          _taskRelationId[taskId] = relationId;
        }
      }
    }
    setState(() {});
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
                      _buildInfoRow(
                        icon: Icons.description_outlined,
                        title: 'Descripcion',
                        value: widget.maintenance.description,
                      ),
                      const SizedBox(height: 12),
                      _buildInfoRow(
                        icon: Icons.calendar_today,
                        title: 'Fecha',
                        value: DateFormat('dd/MM/yyyy').format(widget.maintenance.scheduledDate),
                      ),
                      const SizedBox(height: 12),
                      _buildInfoRow(
                        icon: Icons.access_time,
                        title: 'Hora',
                        value: DateFormat('HH:mm').format(widget.maintenance.scheduledDate),
                      ),
                      const SizedBox(height: 12),
                      _buildInfoRow(
                        icon: Icons.timer,
                        title: 'Duración',
                        value: '${widget.maintenance.durationMinutes} minutos',
                      ),
                      const SizedBox(height: 12),
                      _buildInfoRow(
                        icon: Icons.inventory_2,
                        title: 'Elemento',
                        value: widget.maintenance.item.name,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              // SELECCIÓN Y SUBIDA DE IMÁGENES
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
                            'Imágenes del mantenimiento',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.blue.shade800),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          // Imagen antes
                          Expanded(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: widget.maintenance.status == 1 ? null : () => _pickImage(true),
                              child: Column(
                                children: [
                                  Text('Foto antes', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.blue.shade800)),
                                  const SizedBox(height: 8),
                                  Container(
                                    height: 120,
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
                                                child: Icon(Icons.add_a_photo, color: Colors.blue.shade200, size: 48),
                                              ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text('Toca para seleccionar', style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          // Imagen después
                          Expanded(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: widget.maintenance.status == 1 ? null : () => _pickImage(false),
                              child: Column(
                                children: [
                                  Text('Foto después', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.blue.shade800)),
                                  const SizedBox(height: 8),
                                  Container(
                                    height: 120,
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
                                                child: Icon(Icons.add_a_photo, color: Colors.blue.shade200, size: 48),
                                              ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text('Toca para seleccionar', style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      // Botón para subir imágenes
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: (widget.maintenance.status == 1 || _isUploading) ? null : () => _uploadImages(widget.maintenance.id),
                          icon: const Icon(Icons.cloud_upload, color: Colors.blue),
                          label: Text(_isUploading ? 'Subiendo...' : 'Subir imágenes', style: TextStyle(color: Colors.blue.shade800),),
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
                                                final relationId = _taskRelationId[task.id];
                                                if (relationId != null) {
                                                  _removeTaskFromMaintenance(relationId, task.id);
                                                }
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
      debugPrint('Imagen seleccionada (${isBefore ? 'antes' : 'después'}): ${file.path}, tamaño: ${bytes.length} bytes');
      setState(() {
        if (isBefore) {
          imageBefore = file;
          base64ImageBefore = 'data:image/jpeg;base64,${base64Encode(bytes)}';
          debugPrint('Base64 antes (primeros 100): \${base64ImageBefore!.substring(0, base64ImageBefore!.length > 100 ? 100 : base64ImageBefore!.length)}...');
        } else {
          imageAfter = file;
          base64ImageAfter = 'data:image/jpeg;base64,${base64Encode(bytes)}';
          debugPrint('Base64 después (primeros 100): \${base64ImageAfter!.substring(0, base64ImageAfter!.length > 100 ? 100 : base64ImageAfter!.length)}...');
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
    debugPrint('Body enviado: \\x1B[32m${json.encode(body)}\\x1B[0m');
    final response = await http.put(
      url,
      headers: {"Content-Type": "application/json"},
      body: json.encode(body),
    );
    debugPrint('POST urbanops_maintenance (imágenes): status=\\${response.statusCode}, body=\\${response.body}');
    setState(() { _isUploading = false; });
    if (response.statusCode == 200 || response.statusCode == 201) {
      setState(() { _imagesUploaded = true; });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Imágenes subidas correctamente.')));
    } else {
      setState(() { _imagesUploaded = false; });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Error al subir imágenes.')));
    }
  }

  // Asociar tarea al mantenimiento
  Future<void> _addTaskToMaintenance(int taskId, int maintenanceId) async {
  final url = Uri.parse('https://auroracities.com/api/urbanops_listtask');
  final response = await http.post(
    url,
    headers: {"Content-Type": "application/json"},
    body: json.encode({
      "id_task": taskId,
      "id_maintenance": maintenanceId,
      "email": AuthService().email ?? '',
      "password": AuthService().password ?? '',
    }),
  );

  debugPrint('POST urbanops_listtask: status=${response.statusCode}, body=${response.body}');

  if (response.statusCode == 200 || response.statusCode == 201) {
    final jsonResp = json.decode(response.body);
    if (jsonResp['data'] != null && jsonResp['data']['id'] != null) {
      int relationId = jsonResp['data']['id'];
      _taskRelationId[taskId] = relationId;
    }
    setState(() {
      _taskChecked[taskId] = true;
    });
  } else {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Error al asociar la tarea: ${response.statusCode}\n${response.body}')),
    );
  }
}


  // Eliminar tarea asociada
  Future<void> _removeTaskFromMaintenance(int relationId, int taskId) async {
  final url = Uri.parse('https://auroracities.com/api/urbanops_listtask/$relationId/delete');
  final response = await http.get(url);
  debugPrint('GET urbanops_listtask delete: status=${response.statusCode}, body=${response.body}');
  
  if (response.statusCode == 200) {
    setState(() {
      _taskChecked[taskId] = false;
      _taskRelationId.remove(taskId);
    });
  } else {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Error al eliminar la tarea: ${response.statusCode}\n${response.body}')),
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