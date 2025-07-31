import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import '../services/auth_service.dart';
import '../services/incident_service.dart';
import '../models/incident.dart';

class IncidentPage extends StatefulWidget {
  const IncidentPage({Key? key}) : super(key: key);

  @override
  State<IncidentPage> createState() => _IncidentPageState();
}

class _IncidentPageState extends State<IncidentPage> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  IncidentReason? _selectedReason;
  LatLng? _selectedLocation;
  File? _selectedImage;

  List<IncidentReason> _types = [];
  bool _loadingTypes = true;
  String? _errorTypes;

  final IncidentService _incidentService = IncidentService();
  final AuthService _authService = AuthService();

  @override
  void initState() {
    super.initState();
    _loadTypes();
  }

  Future<void> _loadTypes() async {
    setState(() {
      _loadingTypes = true;
      _errorTypes = null;
    });
    try {
      final customerId = _authService.customerId;
      if (customerId == null) throw Exception('No hay customerId');
      final types = await _incidentService.getIncidentTypesForCustomer(customerId);
      setState(() {
        _types = types;
        _loadingTypes = false;
      });
    } catch (e) {
      setState(() {
        _errorTypes = e.toString();
        _loadingTypes = false;
      });
    }
  }

  LatLng get _initialMapCenter {
    final lat = _authService.userLat;
    final lon = _authService.userLon;
    if (lat != null && lon != null) {
      return LatLng(lat, lon);
    }
    return LatLng(40.4168, -3.7038); // Madrid por defecto
  }

  void _pickLocation(LatLng latlng) {
    setState(() {
      _selectedLocation = latlng;
    });
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.camera);
    if (pickedFile != null) {
      setState(() {
        _selectedImage = File(pickedFile.path);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        title: const Text(
          'Incidencias',
          style: TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.blue.shade800,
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
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Card(
              elevation: 8,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.report_problem, color: Colors.blue.shade800, size: 28),
                          const SizedBox(width: 12),
                          const Text(
                            "Nueva Incidencia",
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      TextFormField(
                        controller: _nameController,
                        decoration: InputDecoration(
                          labelText: 'Nombre',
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
                        validator: (value) => value == null || value.isEmpty ? 'Introduce un nombre' : null,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _descriptionController,
                        decoration: InputDecoration(
                          labelText: 'Descripción',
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
                        maxLines: 3,
                        validator: (value) => value == null || value.isEmpty ? 'Introduce una descripción' : null,
                      ),
                      const SizedBox(height: 16),
                      _loadingTypes
                        ? const Center(child: CircularProgressIndicator())
                        : _errorTypes != null
                          ? Text('Error al cargar tipos: $_errorTypes', style: TextStyle(color: Colors.red))
                          : DropdownButtonFormField<IncidentReason>(
                              value: _selectedReason,
                              items: _types.map((reason) => DropdownMenuItem(
                                value: reason,
                                child: Text(reason.name),
                              )).toList(),
                              onChanged: (value) => setState(() => _selectedReason = value),
                              decoration: InputDecoration(
                                labelText: 'Tipo',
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
                              validator: (value) => value == null ? 'Selecciona un tipo' : null,
                            ),
                      const SizedBox(height: 16),
                      Text('Ubicación:', style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: SizedBox(
                          height: 200,
                          child: FlutterMap(
                            options: MapOptions(
                              center: _initialMapCenter,
                              zoom: 13.0,
                              onTap: (tapPosition, latlng) => _pickLocation(latlng),
                            ),
                            children: [
                              TileLayer(
                                urlTemplate: "https://api.maptiler.com/maps/streets/{z}/{x}/{y}.png?key=jlWjW9wA9738VYgBHNDf",
                                userAgentPackageName: 'com.tuempresa.tuapp',
                              ),
                              if (_selectedLocation != null)
                                MarkerLayer(
                                  markers: [
                                    Marker(
                                      point: _selectedLocation!,
                                      width: 40,
                                      height: 40,
                                      child: const Icon(Icons.location_on, color: Colors.red, size: 40),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ),
                      if (_selectedLocation != null)
                      const SizedBox(height: 16),
                      Text('Foto:', style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          ElevatedButton.icon(
                            onPressed: _pickImage,
                            icon: const Icon(Icons.camera_alt),
                            label: const Text('Tomar foto'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.blue.shade800,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          if (_selectedImage != null)
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.file(_selectedImage!, width: 100, height: 100, fit: BoxFit.cover),
                            ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Center(
                        child: ElevatedButton(
                          onPressed: () async {
                            if (_formKey.currentState!.validate() && _selectedLocation != null && _selectedReason != null) {
                              try {
                                final customerId = _authService.customerId;
                                await _incidentService.createIncident(
                                  name: _nameController.text,
                                  description: _descriptionController.text,
                                  incidence_type: _selectedReason!.id,
                                  lat: _selectedLocation!.latitude,
                                  lon: _selectedLocation!.longitude,
                                  imagePath: _selectedImage?.path,
                                  customer: customerId,
                                  email: _authService.email ?? '',
                                  password: _authService.password ?? '',
                                );
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('Incidencia creada correctamente')),
                                  );
                                  Navigator.pop(context);
                                }
                              } catch (e) {
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Error al crear incidencia: ${e.toString()}'), backgroundColor: Colors.red),
                                  );
                                }
                              }
                            } else if (_selectedLocation == null) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Selecciona una ubicación en el mapa')),
                              );
                            } else if (_selectedReason == null) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Selecciona un tipo de incidencia')),
                              );
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blue.shade800,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: const Text('Crear Incidencia', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
} 