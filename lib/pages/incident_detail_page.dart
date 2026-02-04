import 'package:flutter/material.dart';
import '../models/incident.dart';
import 'package:intl/intl.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'dart:convert';
import 'dart:typed_data';

class IncidentDetailPage extends StatelessWidget {
  final Incident incident;
  const IncidentDetailPage({Key? key, required this.incident}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        title: const Text('Detalle de Incidencia',
        style: TextStyle(
            color: Colors.white,
            fontSize: 20,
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (incident.image != null && incident.image!.isNotEmpty)
                      Center(
                        child: GestureDetector(
                          onTap: () => _showImageDialog(context, incident.image!),
                          child: _buildIncidentImage(incident.image),
                        ),
                      ),
                    const SizedBox(height: 24),
                    Text(
                      incident.name,
                      style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Icon(
                          incident.status == 0
                              ? Icons.report_problem
                              : incident.status == 1
                                  ? Icons.hourglass_top
                                  : Icons.check_circle,
                          color: incident.status == 0
                              ? Colors.orange
                              : incident.status == 1
                                  ? Colors.blue
                                  : Colors.green,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          incident.status == 0
                              ? 'Pendiente'
                              : incident.status == 1
                                  ? 'En resolución'
                                  : 'Finalizada',
                          style: TextStyle(
                            color: incident.status == 0
                                ? Colors.orange
                                : incident.status == 1
                                    ? Colors.blue
                                    : Colors.green,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          DateFormat('dd/MM/yyyy').format(incident.dateIncidence),
                          style: const TextStyle(color: Colors.black54),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      incident.description,
                      style: const TextStyle(fontSize: 16),
                    ),
                    const SizedBox(height: 24),
                    if (incident.reason != null)
                      Row(
                        children: [
                          const Icon(Icons.info_outline, size: 20, color: Colors.blueGrey),
                          const SizedBox(width: 8),
                          Text('Motivo: ${incident.reason!.name}'),
                        ],
                      ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Icon(Icons.location_on, size: 20, color: Colors.blueGrey),
                        const SizedBox(width: 8),
                        Text('Ubicación: (${incident.lat.toStringAsFixed(5)}, ${incident.lon.toStringAsFixed(5)})'),
                      ],
                    ),
                    const SizedBox(height: 16),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: SizedBox(
                        height: 200,
                        child: FlutterMap(
                          options: MapOptions(
                            center: LatLng(incident.lat, incident.lon),
                            zoom: 15.0,
                          ),
                          children: [
                            TileLayer(
                              urlTemplate: "https://api.maptiler.com/maps/streets/{z}/{x}/{y}.png?key=jlWjW9wA9738VYgBHNDf",
                              userAgentPackageName: 'com.tuempresa.tuapp',
                            ),
                            MarkerLayer(
                              markers: [
                                Marker(
                                  point: LatLng(incident.lat, incident.lon),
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
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

const String _imageBaseUrl = 'https://auroracities.com/themes/demo/assets/aurora/urbanops/incidence/images/';

Widget? _buildIncidentImage(String? image) {
  if (image == null || image.isEmpty) return null;
  if (image.startsWith('http')) {
    // Es una URL completa
    return _networkImage(image);
  } else if (image.endsWith('.png') || image.endsWith('.jpg') || image.endsWith('.jpeg')) {
    // Es un nombre de archivo, construimos la URL
    return _networkImage(_imageBaseUrl + image);
  } else {
    // Intentar decodificar como base64
    try {
      Uint8List bytes = base64Decode(image);
      return _memoryImage(bytes);
    } catch (e) {
      return const Text('Imagen no válida');
    }
  }
}

Widget _networkImage(String url) => ClipRRect(
  borderRadius: BorderRadius.circular(16),
  child: Image.network(
    url,
    height: 200,
    width: double.infinity,
    fit: BoxFit.cover,
    errorBuilder: (context, error, stackTrace) => const Text('No se pudo cargar la imagen'),
  ),
);

Widget _memoryImage(Uint8List bytes) => ClipRRect(
  borderRadius: BorderRadius.circular(16),
  child: Image.memory(
    bytes,
    height: 200,
    width: double.infinity,
    fit: BoxFit.cover,
    errorBuilder: (context, error, stackTrace) => const Text('No se pudo cargar la imagen'),
  ),
); 

void _showImageDialog(BuildContext context, String image) {
  String imageUrl;
  
  // Determinar la URL de la imagen
  if (image.startsWith('http')) {
    imageUrl = image;
  } else if (image.endsWith('.png') || image.endsWith('.jpg') || image.endsWith('.jpeg')) {
    imageUrl = _imageBaseUrl + image;
  } else {
    // Es base64, se manejará diferente
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(10),
          child: Stack(
            children: [
              Center(
                child: InteractiveViewer(
                  minScale: 0.5,
                  maxScale: 4.0,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.memory(
                      base64Decode(image),
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 10,
                right: 10,
                child: IconButton(
                  icon: const Icon(Icons.close, color: Colors.white, size: 30),
                  onPressed: () => Navigator.of(context).pop(),
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.black54,
                    shape: const CircleBorder(),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
    return;
  }
  
  // Para imágenes de red
  showDialog(
    context: context,
    builder: (BuildContext context) {
      return Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(10),
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                minScale: 0.5,
                maxScale: 4.0,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.network(
                    imageUrl,
                    fit: BoxFit.contain,
                    loadingBuilder: (context, child, loadingProgress) {
                      if (loadingProgress == null) return child;
                      return Center(
                        child: CircularProgressIndicator(
                          value: loadingProgress.expectedTotalBytes != null
                              ? loadingProgress.cumulativeBytesLoaded /
                                  loadingProgress.expectedTotalBytes!
                              : null,
                        ),
                      );
                    },
                    errorBuilder: (context, error, stackTrace) {
                      return const Center(
                        child: Text(
                          'No se pudo cargar la imagen',
                          style: TextStyle(color: Colors.white),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
            Positioned(
              top: 10,
              right: 10,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white, size: 30),
                onPressed: () => Navigator.of(context).pop(),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.black54,
                  shape: const CircleBorder(),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
} 