import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'models/item.dart'; // Importa el modelo que contiene la clase UrbanTrackItem

// Widget que representa la página de detalle de un ítem
class ItemDetailPage extends StatelessWidget {
  final UrbanTrackItem item; // Recibe el ítem a mostrar

  const ItemDetailPage({Key? key, required this.item}) : super(key: key); // Constructor

  @override
  Widget build(BuildContext context) {
    print('mainImage: ${item.mainImage}');
    print('URL final imagen: ${item.mainImage.startsWith('http') ? item.mainImage : 'https://auroracities.com/storage/${item.mainImage}'}');
    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        title: Text(item.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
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
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Imagen principal del item
            if (item.mainImage.isNotEmpty)
            //ponemos un inkwell para que se pueda hacer zoom en la imagen
              InkWell(
                onTap: () {
                  showDialog(
                    context: context,
                    builder: (_) => Dialog(
                      backgroundColor: Colors.transparent,
                      insetPadding: const EdgeInsets.all(10),
                      child: InteractiveViewer(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(20),
                          child: Image.network(
                            item.mainImage.startsWith('http')
                                ? item.mainImage
                                : 'https://auroracities.com/themes/demo/assets/aurora/urbantrackv2/item/images/main/${item.mainImage}',
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                    ),
                  );
                },
                child: Card(
                  elevation: 8,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: Image.network(
                      item.mainImage.startsWith('http')
                          ? item.mainImage
                          : 'https://auroracities.com/themes/demo/assets/aurora/urbantrackv2/item/images/main/${item.mainImage}',
                      height: 220,
                      width: double.infinity,
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) => Container(
                        color: Colors.grey[200],
                        child: const Center(
                          child: Icon(Icons.broken_image, size: 60, color: Colors.grey),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 24),
            Card(
              elevation: 8,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  color: Colors.white,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeader("Información General"),
                    const SizedBox(height: 16),
                    _buildInfoRow(Icons.label_important, "Nombre", item.name),
                    _buildInfoRow(Icons.description_outlined, "Descripción", item.description),
                    _buildInfoRow(Icons.calendar_today_outlined, "Fecha de instalación", 
                        item.installationDate ?? 'No especificada'),
                    
                    const SizedBox(height: 24),
                    _buildHeader("Ubicación y Responsables"),
                    const SizedBox(height: 16),
                    _buildInfoRow(Icons.location_city_outlined, "Zona", item.zone.name),
                    _buildInfoRow(Icons.business_outlined, "Proveedor", item.supplier.name),
                    _buildInfoRow(Icons.engineering_outlined, "Instalador", item.installer.name),
                    
                    const SizedBox(height: 24),
                    _buildHeader("Costes"),
                    const SizedBox(height: 16),
                    _buildInfoRow(Icons.attach_money, "Coste del ítem", "\$${item.itemCost}"),
                    _buildInfoRow(Icons.attach_money, "Coste de instalación", "\$${item.installationCost}"),

                    const SizedBox(height: 24),
                    _buildHeader("Ubicación"),
                    const SizedBox(height: 16),
                    _buildCoordinates(item.lat, item.lon),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(String title) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.blue.shade50,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: Colors.blue.shade800,
        ),
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: Colors.blue.shade800, size: 22),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey.shade600,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCoordinates(double lat, double lon) {
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(15),
          child: SizedBox(
            height: 200,
            child: FlutterMap(
              options: MapOptions(
                center: LatLng(lat, lon),
                zoom: 15.0,
                interactiveFlags: InteractiveFlag.all,
              ),
              children: [
                TileLayer(
                  urlTemplate: "https://api.maptiler.com/maps/streets/{z}/{x}/{y}.png?key=jlWjW9wA9738VYgBHNDf",
                  userAgentPackageName: 'com.example.app',
                ),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: LatLng(lat, lon),
                      width: 40,
                      height: 40,
                      child: Icon(
                        Icons.location_on,
                        color: Colors.blue.shade800,
                        size: 40,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.blue.shade50,
            borderRadius: BorderRadius.circular(15),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.location_on, color: Colors.blue.shade800, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    "Coordenadas GPS",
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.blue.shade800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildCoordinateBox("Latitud", lat.toString()),
                  _buildCoordinateBox("Longitud", lon.toString()),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCoordinateBox(String label, String value) {
    // Formatear el número para mostrar solo 6 decimales
    String formattedValue = double.parse(value).toStringAsFixed(6);
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
            color: Colors.blue.shade100,
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: Colors.grey,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            formattedValue,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
