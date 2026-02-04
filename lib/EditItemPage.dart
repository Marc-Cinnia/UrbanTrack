import 'dart:io';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:mime/mime.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'services/auth_service.dart';

class EditItemPage extends StatefulWidget {
  final int itemId;
  final double initialLat;
  final double initialLon;
  final String initialImage;

  const EditItemPage({
    super.key,
    required this.itemId,
    required this.initialLat,
    required this.initialLon,
    required this.initialImage,
  });

  @override
  State<EditItemPage> createState() => _EditItemPageState();
}

class _EditItemPageState extends State<EditItemPage> {
  late TextEditingController latController;
  late TextEditingController lonController;
  late TextEditingController imageController;
  late final MapController mapController;

  File? selectedImage;
  String? base64Image;
  bool isLoading = false;

  // Listas para múltiples imágenes en galería
  List<File> galleryImages = [];
  List<String> galleryBase64 = [];

  @override
  void initState() {
    super.initState();
    latController = TextEditingController(text: widget.initialLat.toString());
    lonController = TextEditingController(text: widget.initialLon.toString());
    imageController = TextEditingController(text: widget.initialImage);
    mapController = MapController();
    latController.addListener(_updateMapFromTextFields);
  lonController.addListener(_updateMapFromTextFields);
  }

  @override
void dispose() {
  latController.removeListener(_updateMapFromTextFields);
  lonController.removeListener(_updateMapFromTextFields);
  super.dispose();
}

  void _updateMapFromTextFields() {
  final lat = double.tryParse(latController.text);
  final lon = double.tryParse(lonController.text);

  if (lat != null && lon != null) {
    final newPoint = LatLng(lat, lon);
    mapController.move(newPoint, mapController.zoom);
    setState(() {}); // redibuixa el marcador
  }
}

  Future<void> _getCurrentLocation() async {
    try {
      // Verificar si el servicio de ubicación está habilitado
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _showLocationServiceDialog();
        return;
      }

      // Verificar permisos de ubicación
      LocationPermission permission = await Geolocator.checkPermission();
      
      if (permission == LocationPermission.denied) {
        // Solicitar permiso
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          _showPermissionDeniedDialog();
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        _showPermissionDeniedForeverDialog();
        return;
      }

      // Si tenemos permiso, obtener la ubicación
      if (permission == LocationPermission.whileInUse || 
          permission == LocationPermission.always) {
        
        setState(() {
          isLoading = true;
        });

        try {
          Position position = await Geolocator.getCurrentPosition(
            desiredAccuracy: LocationAccuracy.high,
            timeLimit: const Duration(seconds: 10),
          );

          setState(() {
            latController.text = position.latitude.toString();
            lonController.text = position.longitude.toString();
            isLoading = false;
          });

          final newPoint = LatLng(position.latitude, position.longitude);
          mapController.move(newPoint, mapController.zoom);
          setState(() {}); // redibuixa el marcador

          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Ubicación actualizada correctamente'),
              backgroundColor: Colors.green,
            ),
          );
        } catch (e) {
          setState(() {
            isLoading = false;
          });
          _showLocationErrorDialog();
        }
      }
    } catch (e) {
      setState(() {
        isLoading = false;
      });
      _showLocationErrorDialog();
    }
  }

  // Función para mostrar diálogo cuando el servicio de ubicación está deshabilitado
  void _showLocationServiceDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Servicio de ubicación deshabilitado'),
        content: const Text(
          'El servicio de ubicación de tu dispositivo está deshabilitado. '
          'Habilítalo en Configuración > Ubicación para usar esta función.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }

  // Función para mostrar diálogo cuando se deniega el permiso
  void _showPermissionDeniedDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Permiso de ubicación denegado'),
        content: const Text(
          'Necesitamos acceso a tu ubicación para actualizar las coordenadas del elemento. '
          'Puedes conceder el permiso cuando se solicite.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }

  // Función para mostrar diálogo cuando se deniega permanentemente el permiso
  void _showPermissionDeniedForeverDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Permiso de ubicación denegado permanentemente'),
        content: const Text(
          'Has denegado permanentemente el permiso de ubicación. '
          'Para usar esta función, ve a Configuración > Aplicaciones > UrbanTrack > Permisos > Ubicación '
          'y habilítalo manualmente.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }

  // Función para mostrar diálogo de error al obtener ubicación
  void _showLocationErrorDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Error al obtener ubicación'),
        content: const Text(
          'No se pudo obtener tu ubicación actual. '
          'Verifica que tengas conexión a internet y que el GPS esté funcionando. '
          'Puedes ingresar las coordenadas manualmente.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }

  Future<void> _pickImage(ImageSource source, {CameraDevice preferredCameraDevice = CameraDevice.rear}) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: source,
      imageQuality: 70,
      maxWidth: 1024,
      preferredCameraDevice: preferredCameraDevice,
    );
    if (picked != null) {
      final file = File(picked.path);
      final bytes = await file.readAsBytes();
      setState(() {
        selectedImage = file;
        imageController.text = picked.name;
        base64Image = base64Encode(bytes);
      });
    }
  }

  Future<void> _pickGalleryImages() async {
    final picker = ImagePicker();
    final pickedImages = await picker.pickMultiImage(imageQuality: 70, maxWidth: 1024);

    if (pickedImages.isNotEmpty) {
      List<File> files = [];
      List<String> encoded = [];

      for (var picked in pickedImages) {
        final file = File(picked.path);
        final bytes = await file.readAsBytes();
        final mimeType = lookupMimeType(file.path);
        if (mimeType != null) {
          final encodedImage = 'data:$mimeType;base64,${base64Encode(bytes)}';
          files.add(file);
          encoded.add(encodedImage);
        }
      }

      setState(() {
        galleryImages = files;
        galleryBase64 = encoded;
      });
    }
  }

  Future<void> _uploadGalleryImages() async {
    debugPrint('Iniciando _uploadGalleryImages');
    debugPrint('Galería Base64: ${galleryBase64.length} imágenes');

    if (galleryBase64.isEmpty) {
      debugPrint('Galería vacía, no se sube nada');
      return;
    }

    try {
      final url = Uri.parse('https://auroracities.com/api/urbantrack_imagegallery');

      final body = json.encode({
        "id_item": widget.itemId,
        "gallery": galleryBase64,
        "email": AuthService().email ?? '',
        "password": AuthService().password ?? '',
      });

      debugPrint("Enviando imágenes de galería:");
      debugPrint("URL: $url");
      debugPrint("Body: ${body.substring(0, 200)}..."); 

      final response = await http.post(
        url,
        headers: {
          "Content-Type": "application/json",
        },
        body: body,
      );

      debugPrint('Respuesta del servidor: ${response.statusCode} ${response.body}');

      if (response.statusCode != 200 && response.statusCode != 201) {
        throw Exception("Error al subir la galería: ${response.statusCode} - ${response.body}");
      }
    } catch (e) {
      debugPrint('Error en _uploadGalleryImages: $e');
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Error al subir galería'),
          content: Text('$e'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cerrar'),
            ),
          ],
        ),
      );
    }
  }

  Future<void> _saveAndUpdate() async {
    setState(() {
      isLoading = true;
    });

    final updatedLat = double.tryParse(latController.text) ?? widget.initialLat;
    final updatedLon = double.tryParse(lonController.text) ?? widget.initialLon;

    try {
      final url = Uri.parse('https://auroracities.com/api/urbantrack_item/${widget.itemId}');

      String? imageBase64;
      if (selectedImage != null) {
        final bytes = await selectedImage!.readAsBytes();
        final mimeType = lookupMimeType(selectedImage!.path);
        if (mimeType != null) {
          imageBase64 = 'data:$mimeType;base64,${base64Encode(bytes)}';
        }
      }

      Map<String, dynamic> bodyMap = {
        "lat": updatedLat,
        "lon": updatedLon,
        "email": AuthService().email ?? '',
        "password": AuthService().password ?? '',
      };

      if (imageBase64 != null) {
        bodyMap["main_image"] = imageBase64;
      }

      final body = json.encode(bodyMap);

      debugPrint("Enviando datos al servidor:");
      debugPrint("URL: $url");
      debugPrint("Body: $body");

      final response = await http.put(
        url,
        headers: {"Content-Type": "application/json"},
        body: body,
      );

      if (response.statusCode == 200) {
        await _uploadGalleryImages(); 
        if (mounted) Navigator.pop(context, true);
      }
      else {
        throw Exception("Error del servidor: ${response.statusCode} - ${response.body}");
      }
    } catch (e) {
      setState(() {
        isLoading = false;
      });

      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Error'),
          content: Text('No se pudo actualizar el ítem:\n$e'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cerrar'),
            ),
          ],
        ),
      );
    }
  }

  

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        title: const Text('Editar ítem', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        backgroundColor: Colors.blue.shade800,
      ),
      body: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.blue.shade800, Colors.blue.shade50],
                stops: const [0.0, 0.3],
              ),
            ),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  elevation: 8,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.location_on, color: Colors.blue.shade800),
                            const SizedBox(width: 8),
                            const Text(
                              'Ubicación',
                              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(15),
                          child: SizedBox(
                            height: 200,
                            child: FlutterMap(
                              mapController: mapController,
                              options: MapOptions(
                                center: LatLng(
                                  double.tryParse(latController.text) ?? widget.initialLat,
                                  double.tryParse(lonController.text) ?? widget.initialLon,
                                ),
                                zoom: 15.0,
                                onTap: (tapPosition, point) {
                                  setState(() {
                                    latController.text = point.latitude.toString();
                                    lonController.text = point.longitude.toString();
                                    mapController.move(point, mapController.zoom);
                                  });
                                },
                              ),
                              children: [
                                TileLayer(
                                  urlTemplate: "https://api.maptiler.com/maps/streets/{z}/{x}/{y}.png?key=jlWjW9wA9738VYgBHNDf",
                                  userAgentPackageName: 'com.example.app',
                                ),
                                MarkerLayer(
                                  markers: [
                                    Marker(
                                      point: LatLng(
                                        double.tryParse(latController.text) ?? widget.initialLat,
                                        double.tryParse(lonController.text) ?? widget.initialLon,
                                      ),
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
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: latController,
                                keyboardType: TextInputType.number,
                                decoration: InputDecoration(
                                  labelText: 'Latitud',
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: TextField(
                                controller: lonController,
                                keyboardType: TextInputType.number,
                                decoration: InputDecoration(
                                  labelText: 'Longitud',
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton(
                              icon: isLoading 
                                ? SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.blue.shade800,
                                    ),
                                  )
                                : Icon(Icons.my_location, color: Colors.blue.shade800),
                              onPressed: isLoading ? null : _getCurrentLocation,
                              tooltip: 'Obtener ubicación actual',
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 20),
                Card(
                  elevation: 8,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.photo_camera, color: Colors.blue.shade800),
                            const SizedBox(width: 8),
                            const Text(
                              'Imagen principal',
                              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        if (selectedImage != null)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(15),
                            child: Image.file(selectedImage!, height: 200, width: double.infinity, fit: BoxFit.cover),
                          )
                        else
                          Container(
                            height: 200,
                            decoration: BoxDecoration(
                              color: Colors.grey[200],
                              borderRadius: BorderRadius.circular(15),
                              border: Border.all(color: Colors.grey[300]!),
                            ),
                            child: const Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.add_photo_alternate, size: 50, color: Colors.grey),
                                  SizedBox(height: 8),
                                  Text('No hay imagen seleccionada'),
                                ],
                              ),
                            ),
                          ),
                        const SizedBox(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            ElevatedButton.icon(
                              onPressed: () => _pickImage(ImageSource.camera, preferredCameraDevice: CameraDevice.front),
                              icon: const Icon(Icons.camera_alt),
                              label: const Text('Cámara'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                            ElevatedButton.icon(
                              onPressed: () => _pickImage(ImageSource.gallery),
                              icon: const Icon(Icons.photo_library),
                              label: const Text('Galería'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.blue,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 20),
                Card(
                  elevation: 8,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.collections, color: Colors.blue.shade800),
                            const SizedBox(width: 8),
                            const Text(
                              'Galería de imágenes',
                              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Container(
                          height: 120,
                          decoration: BoxDecoration(
                            color: Colors.grey[100],
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: galleryImages.isNotEmpty
                              ? ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  padding: const EdgeInsets.all(10),
                                  itemCount: galleryImages.length,
                                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                                  itemBuilder: (context, index) => Stack(
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(12),
                                        child: Image.file(
                                          galleryImages[index],
                                          width: 100,
                                          height: 100,
                                          fit: BoxFit.cover,
                                        ),
                                      ),
                                      // Botón de eliminar
                                      Positioned(
                                        right: 0,
                                        top: 0,
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color: Colors.red.withOpacity(0.8),
                                            borderRadius: const BorderRadius.only(
                                              bottomLeft: Radius.circular(12),
                                              topRight: Radius.circular(12),
                                            ),
                                          ),
                                          child: IconButton(
                                            icon: const Icon(Icons.close, color: Colors.white, size: 20),
                                            padding: const EdgeInsets.all(4),
                                            constraints: const BoxConstraints(),
                                            onPressed: () {
                                              // Muestra un diálogo de confirmación
                                              showDialog(
                                                context: context,
                                                builder: (context) => AlertDialog(
                                                  title: const Text('Eliminar imagen'),
                                                  content: const Text('¿Estás seguro de que quieres eliminar esta imagen?'),
                                                  actions: [
                                                    TextButton(
                                                      onPressed: () => Navigator.pop(context),
                                                      child: const Text('Cancelar'),
                                                    ),
                                                    TextButton(
                                                      onPressed: () {
                                                        setState(() {
                                                          // Elimina la imagen de ambas listas
                                                          galleryImages.removeAt(index);
                                                          galleryBase64.removeAt(index);
                                                        });
                                                        Navigator.pop(context);
                                                      },
                                                      style: TextButton.styleFrom(
                                                        foregroundColor: Colors.red,
                                                      ),
                                                      child: const Text('Eliminar'),
                                                    ),
                                                  ],
                                                ),
                                              );
                                            },
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              : const Center(
                                  child: Text('No hay imágenes en la galería',
                                    style: TextStyle(color: Colors.grey),
                                  ),
                                ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            ElevatedButton.icon(
                              onPressed: () async {
                                final picker = ImagePicker();
                                final XFile? image = await picker.pickImage(
                                  source: ImageSource.camera,
                                  preferredCameraDevice: CameraDevice.front,
                                );
                                if (image != null) {
                                  final file = File(image.path);
                                  final bytes = await file.readAsBytes();
                                  final mimeType = lookupMimeType(file.path);
                                  if (mimeType != null) {
                                    setState(() {
                                      galleryImages.add(file);
                                      galleryBase64.add('data:$mimeType;base64,${base64Encode(bytes)}');
                                    });
                                  }
                                }
                              },
                              icon: const Icon(Icons.camera_alt),
                              label: const Text('Cámara'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                            ElevatedButton.icon(
                              onPressed: _pickGalleryImages,
                              icon: const Icon(Icons.photo_library),
                              label: const Text('Galería'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.blue,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 30),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue.shade800,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                  ),
                  onPressed: _saveAndUpdate,
                  icon: const Icon(Icons.save, color: Colors.white),
                  label: const Text('Guardar cambios',
                    style: TextStyle(fontSize: 18, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),

          if (isLoading)
            Container(
              color: Colors.black45,
              child: const Center(
                child: CircularProgressIndicator(color: Colors.white),
              ),
            ),
        ],
      ),
    );
  }
}




