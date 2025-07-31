import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';
import '../models/maintenance.dart';
import '../services/maintenance_service.dart';
import '../pages/maintenance_detail_page.dart';
import '../services/auth_service.dart';
import '../pages/login_page.dart';
import '../widgets/app_loading_screen.dart';
import '../pages/incident_page.dart';
import '../pages/incident_list_page.dart';

// Widget principal de la página de mantenimientos
class MaintenancePage extends StatefulWidget {
  const MaintenancePage({super.key});

  @override
  State<MaintenancePage> createState() => _MaintenancePageState();
}

class _MaintenancePageState extends State<MaintenancePage> {
  // Servicios y controladores
  final MaintenanceService _maintenanceService = MaintenanceService();
  final AuthService _authService = AuthService();
  List<Maintenance> _maintenances = [];
  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay;
  Map<DateTime, List<Maintenance>> _events = {};
  bool _isLoading = false;
  final TextEditingController _searchController = TextEditingController();
  List<Maintenance> _filteredMaintenances = [];
  bool _showCalendarView = true;
  final Map<int, String> _statusLabels = {
    0: 'Activo',
    1: 'Finalizado',
  };
  DateTime? _filterStartDate;
  DateTime? _filterEndDate;
  int? _selectedStatus;
  // Paginación
  int _currentPage = 0;
  static const int _itemsPerPage = 20;

  List<Maintenance> get _pagedMaintenances {
    final start = _currentPage * _itemsPerPage;
    final end = (start + _itemsPerPage).clamp(0, _filteredMaintenances.length);
    return _filteredMaintenances.sublist(start, end);
  }

  @override
  void initState() {
    super.initState();
    // Inicializar la localización en español
    initializeDateFormatting('es_ES', null);
    // Seleccionar el día actual por defecto
    _selectedDay = DateTime.now();
    // Cargar datos después de que el widget esté construido
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadMaintenances();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // Cargar mantenimientos desde el servicio
  Future<void> _loadMaintenances() async {
    if (_isLoading) return; // Evitar múltiples llamadas simultáneas
    setState(() {
      _isLoading = true;
      _currentPage = 0; // Reinicia la página al recargar
    });
    try {
      final urbanops = _authService.urbanops;
      final userId = _authService.userId;
      final userCustomerId = _authService.customerId;
      List<Maintenance> maintenances;
      if (urbanops != null && userId != null) {
        maintenances = await _maintenanceService.getMaintenancesForUser(urbanops: urbanops, userId: userId);
      } else {
        maintenances = await _maintenanceService.getMaintenances();
      }
      // Filtrar por id_customer 
      if (userCustomerId != null) {
        maintenances = maintenances.where((m) => m.item.idCustomer == userCustomerId).toList();
      }
      // Ordenar: activos (status 0) primero, luego finalizados (status 1)
      maintenances.sort((a, b) => a.status.compareTo(b.status));
      if (mounted) {
        setState(() {
          _maintenances = maintenances;
          _filteredMaintenances = maintenances;
          _events = _groupMaintenancesByDate(maintenances);
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  // Filtrar mantenimientos por búsqueda, estado y fechas
  void _filterMaintenances([String? query]) {
    setState(() {
      _currentPage = 0; // Reinicia la página al buscar o filtrar
      final search = (query ?? _searchController.text).toLowerCase();
      _filteredMaintenances = _maintenances.where((maintenance) {
        final matchesQuery = maintenance.name.toLowerCase().contains(search) ||
            maintenance.item.name.toLowerCase().contains(search);
        final matchesStatus = _selectedStatus == null || maintenance.status == _selectedStatus;
        final matchesStart = _filterStartDate == null || !maintenance.scheduledDate.isBefore(_filterStartDate!);
        final matchesEnd = _filterEndDate == null || !maintenance.scheduledDate.isAfter(_filterEndDate!);
        return matchesQuery && matchesStatus && matchesStart && matchesEnd;
      }).toList();
      // Ordenar también el filtrado
      _filteredMaintenances.sort((a, b) => a.status.compareTo(b.status));
    });
  }

  // Cambiar filtro de estado
  void _filterByStatus(int? status) {
    setState(() {
      _selectedStatus = status;
      _filterMaintenances();
    });
  }

  // Seleccionar fecha de inicio para el filtro
  Future<void> _selectStartDate(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _filterStartDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      locale: const Locale('es', 'ES'),
    );
    if (picked != null) {
      setState(() {
        _filterStartDate = picked;
        _filterMaintenances();
      });
    }
  }

  // Seleccionar fecha de fin para el filtro
  Future<void> _selectEndDate(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _filterEndDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      locale: const Locale('es', 'ES'),
    );
    if (picked != null) {
      setState(() {
        _filterEndDate = picked;
        _filterMaintenances();
      });
    }
  }

  // Limpiar filtros de fecha
  void _clearDateFilters() {
    setState(() {
      _filterStartDate = null;
      _filterEndDate = null;
      _filterMaintenances();
    });
  }

  // Agrupar mantenimientos por fecha para el calendario
  Map<DateTime, List<Maintenance>> _groupMaintenancesByDate(List<Maintenance> maintenances) {
    Map<DateTime, List<Maintenance>> events = {};
    for (var maintenance in maintenances) {
      final date = DateTime(
        maintenance.scheduledDate.year,
        maintenance.scheduledDate.month,
        maintenance.scheduledDate.day,
      );
      if (events[date] == null) events[date] = [];
      events[date]!.add(maintenance);
    }
    return events;
  }

  // Obtener mantenimientos para un día específico
  List<Maintenance> _getMaintenancesForDay(DateTime day) {
    return _events[DateTime(day.year, day.month, day.day)] ?? [];
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.calendar_today, size: 64, color: Colors.blue.shade200),
          const SizedBox(height: 16),
          const Text(
            'No hay mantenimientos programados',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Los mantenimientos aparecerán aquí cuando estén disponibles',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.grey,
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: _loadMaintenances,
            icon: const Icon(Icons.refresh),
            label: const Text('Actualizar'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue.shade800,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        title: const Text(
          'Mantenimientos',
          style: TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.blue.shade800,
        actions: [
          // Botón para alternar entre vista de calendario y lista
          IconButton(
            icon: Icon(_showCalendarView ? Icons.list : Icons.calendar_month, color: Colors.black,),
            tooltip: _showCalendarView ? 'Ver como lista' : 'Ver como calendario',
            onPressed: () {
              setState(() {
                _showCalendarView = !_showCalendarView;
              });
            },
          ),
          // Botón para refrescar los datos
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.black,),
            onPressed: _loadMaintenances,
          ),
        ],
      ),
      // Menú lateral (drawer)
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
            // Opciones del menú
            if (_authService.urbantrack != 0)
            ListTile(
              leading: const Icon(Icons.home),
              title: const Text("Urban Track"),
              onTap: () => Navigator.pushReplacementNamed(context, '/home'),
            ),
            if (_authService.urbanops != 0) // Solo mostrar si urbanops != 0
              ListTile(
                leading: const Icon(Icons.map),
                title: const Text("Urban Ops"),
                onTap: () {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (context) => const MaintenancePage()),
                  );
                },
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
      body: Stack(
        children: [
          // Fondo con gradiente azul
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
              onRefresh: _loadMaintenances,
              child: _maintenances.isEmpty
                  ? _buildEmptyState() // Estado vacío si no hay mantenimientos
                  : _showCalendarView
                      ? ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        // Tarjeta de calendario
                        Card(
                          elevation: 8,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    // Mes y año actual
                                    Text(
                                      DateFormat('MMMM yyyy', 'es_ES').format(_focusedDay),
                                      style: TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.blue.shade800,
                                      ),
                                    ),
                                    // Botones para cambiar de mes
                                    Row(
                                      children: [
                                        IconButton(
                                          icon: const Icon(Icons.chevron_left),
                                          onPressed: () {
                                            setState(() {
                                              _focusedDay = DateTime(
                                                _focusedDay.year,
                                                _focusedDay.month - 1,
                                              );
                                            });
                                          },
                                        ),
                                        IconButton(
                                          icon: const Icon(Icons.chevron_right),
                                          onPressed: () {
                                            setState(() {
                                              _focusedDay = DateTime(
                                                _focusedDay.year,
                                                _focusedDay.month + 1,
                                              );
                                            });
                                          },
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                // Calendario de mantenimientos
                                TableCalendar(
                                  locale: 'es_ES',
                                  firstDay: DateTime.utc(2024, 1, 1),
                                  lastDay: DateTime.utc(2055, 12, 31),
                                  focusedDay: _focusedDay,
                                  selectedDayPredicate: (day) {
                                    return isSameDay(_selectedDay, day);
                                  },
                                  onDaySelected: (selectedDay, focusedDay) {
                                    setState(() {
                                      _selectedDay = selectedDay;
                                      _focusedDay = focusedDay;
                                    });
                                  },
                                  eventLoader: _getMaintenancesForDay,
                                  calendarStyle: CalendarStyle(
                                    markersMaxCount: 1,
                                    markerDecoration: BoxDecoration(
                                      color: Colors.blue.shade800,
                                      shape: BoxShape.circle,
                                    ),
                                    selectedDecoration: BoxDecoration(
                                      color: Colors.blue.shade800,
                                      shape: BoxShape.circle,
                                    ),
                                    todayDecoration: BoxDecoration(
                                      color: Colors.blue.shade200,
                                      shape: BoxShape.circle,
                                    ),
                                    weekendTextStyle: TextStyle(color: Colors.red.shade300),
                                    outsideDaysVisible: false,
                                    cellMargin: const EdgeInsets.all(6),
                                    cellPadding: const EdgeInsets.all(0),
                                  ),
                                  headerStyle: HeaderStyle(
                                    formatButtonVisible: false,
                                    titleCentered: true,
                                    leftChevronVisible: false,
                                    rightChevronVisible: false,
                                    titleTextStyle: const TextStyle(
                                      fontSize: 0,
                                    ),
                                  ),
                                  calendarFormat: CalendarFormat.month,
                                  startingDayOfWeek: StartingDayOfWeek.monday,
                                  calendarBuilders: CalendarBuilders(
                                    dowBuilder: (context, day) {
                                      final text = DateFormat.E('es_ES').format(day);
                                      return Center(
                                        child: Text(
                                          text,
                                          style: TextStyle(
                                            color: day.weekday == DateTime.saturday || day.weekday == DateTime.sunday
                                                ? Colors.red.shade300
                                                : Colors.blue.shade800,
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                                const SizedBox(height: 16),
                                // Leyenda del calendario
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                  children: [
                                    _buildLegendItem(
                                      color: Colors.blue.shade800,
                                      label: 'Seleccionado',
                                    ),
                                    _buildLegendItem(
                                      color: Colors.blue.shade200,
                                      label: 'Hoy',
                                    ),
                                    _buildLegendItem(
                                      color: Colors.blue.shade800,
                                      label: 'Con eventos',
                                      isMarker: true,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        // Tarjeta de lista de mantenimientos para el día seleccionado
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
                                    const Text(
                                      "Mantenimientos",
                                      style: TextStyle(
                                        fontSize: 24,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 20),
                                // Buscador de mantenimientos
                                TextField(
                                  controller: _searchController,
                                  onChanged: _filterMaintenances,
                                  decoration: InputDecoration(
                                    hintText: "Buscar mantenimiento...",
                                    prefixIcon: const Icon(Icons.search),
                                    suffixIcon: _searchController.text.isNotEmpty
                                        ? IconButton(
                                            icon: const Icon(Icons.clear),
                                            onPressed: () {
                                              _searchController.clear();
                                              _filterMaintenances('');
                                            },
                                          )
                                        : null,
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
                                if (_selectedDay != null) ...[
                                  Text(
                                    'Mantenimientos para ${DateFormat('dd/MM/yyyy').format(_selectedDay!)}',
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  // Lista de mantenimientos para el día seleccionado
                                  ..._getMaintenancesForDay(_selectedDay!).map((maintenance) {
                                        Color color;
                                        String estado;
                                        IconData estadoIcon;
                                        switch (maintenance.status) {
                                          case 0:
                                            color = Colors.green;
                                            estado = 'Activo';
                                            estadoIcon = Icons.play_circle_fill;
                                            break;
                                          case 1:
                                            color = Colors.red;
                                            estado = 'Finalizado';
                                            estadoIcon = Icons.check_circle;
                                            break;
                                          default:
                                            color = Colors.grey;
                                            estado = 'Desconocido';
                                            estadoIcon = Icons.help;
                                        }
                                    return Card(
                                      margin: const EdgeInsets.only(bottom: 12),
                                      child: ListTile(
                                            title: Row(
                                              children: [
                                                Expanded(child: Text(maintenance.name ?? 'Sin nombre')),
                                                Icon(estadoIcon, color: color, size: 20),
                                                const SizedBox(width: 6),
                                                Text(
                                                  estado,
                                                  style: TextStyle(color: color, fontWeight: FontWeight.bold),
                                                ),
                                              ],
                                            ),
                                        subtitle: Text('Elemento: ${maintenance.item.name} Hora: ${DateFormat('HH:mm').format(maintenance.scheduledDate)}'),
                                            onTap: () {
                                              Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                  builder: (context) => MaintenanceDetailPage(maintenance: maintenance),
                                                ),
                                              );
                                            },
                                      ),
                                    );
                                  }).toList(),
                                ],
                              ],
                                ),
                              ),
                            ),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Filtros de estado y fecha en la vista de lista
                            Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              const Icon(Icons.filter_alt, color: Colors.white, size: 20),
                              DropdownButton<int?>(
                                value: _selectedStatus,
                                hint: const Text('Filtrar por estado'),
                                items: [
                                  const DropdownMenuItem<int?>(
                                  value: null,
                                  child: Text(
                                    'Todos',
                                    style: TextStyle(color: Color.fromARGB(255, 0, 0, 0)), 
                                  ),
                                ),
                                  ..._statusLabels.entries.map((entry) => DropdownMenuItem<int?>(
                                        value: entry.key,
                                        child: Text(entry.value),
                                      )),
                                ],
                                onChanged: _filterByStatus,
                              ),
                              OutlinedButton.icon(
                                icon: const Icon(Icons.date_range),
                                label: Text(_filterStartDate == null
                                    ? 'Desde'
                                    : DateFormat('dd/MM/yyyy').format(_filterStartDate!)),
                                onPressed: () => _selectStartDate(context),
                                style: OutlinedButton.styleFrom(foregroundColor: Colors.white),
                              ),
                              OutlinedButton.icon(
                                icon: const Icon(Icons.date_range),
                                label: Text(_filterEndDate == null
                                    ? 'Hasta'
                                    : DateFormat('dd/MM/yyyy').format(_filterEndDate!)),
                                onPressed: () => _selectEndDate(context),
                                style: OutlinedButton.styleFrom(foregroundColor: Colors.white),
                              ),
                              if (_filterStartDate != null || _filterEndDate != null)
                                IconButton(
                                  icon: const Icon(Icons.clear, color: Colors.red),
                                  tooltip: 'Limpiar fechas',
                                  onPressed: _clearDateFilters,
                                ),
                            ],
                          ),

                            const SizedBox(height: 12),
                            if (_pagedMaintenances.isEmpty)
                              _buildEmptyState()
                            else
                              Expanded(
                                child: ListView.builder(
                                  padding: const EdgeInsets.all(16),
                                  itemCount: _pagedMaintenances.length,
                                  itemBuilder: (context, index) {
                                    final maintenance = _pagedMaintenances[index];
                                    Color color;
                                    String estado;
                                    IconData estadoIcon;
                                    switch (maintenance.status) {
                                      case 0:
                                        color = Colors.green;
                                        estado = 'Activo';
                                        estadoIcon = Icons.play_circle_fill;
                                        break;
                                      case 1:
                                        color = Colors.red;
                                        estado = 'Finalizado';
                                        estadoIcon = Icons.check_circle;
                                        break;
                                      default:
                                        color = Colors.grey;
                                        estado = 'Desconocido';
                                        estadoIcon = Icons.help;
                                    }
                                    return Card(
                                      elevation: 8,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                      margin: const EdgeInsets.only(bottom: 16),
                                      child: Padding(
                                        padding: const EdgeInsets.all(16),
                                        child: Row(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.all(12),
                                              decoration: BoxDecoration(
                                                color: color.withOpacity(0.1),
                                                borderRadius: BorderRadius.circular(16),
                                              ),
                                              child: Icon(Icons.build, color: color, size: 32),
                                            ),
                                            const SizedBox(width: 16),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    children: [
                                                      Expanded(
                                                        child: Text(
                                                          maintenance.name,
                                                          style: const TextStyle(
                                                            fontSize: 20,
                                                            fontWeight: FontWeight.bold,
                                                          ),
                                                          overflow: TextOverflow.ellipsis,
                                                        ),
                                                      ),
                                                      const SizedBox(width: 8),
                                                      Icon(estadoIcon, color: color, size: 20),
                                                      const SizedBox(width: 4),
                                                      Text(
                                                        estado,
                                                        style: TextStyle(
                                                          color: color,
                                                          fontWeight: FontWeight.bold,
                                                          fontSize: 14,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 8),
                                                  Row(
                                                    children: [
                                                      Icon(Icons.calendar_today, size: 16, color: Colors.blueGrey),
                                                      const SizedBox(width: 4),
                                                      Text(
                                                        DateFormat('dd/MM/yyyy HH:mm').format(maintenance.scheduledDate),
                                                        style: const TextStyle(fontSize: 14, color: Colors.black87),
                                                      ),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 8),
                                                  Row(
                                                    children: [
                                                      Icon(Icons.inventory_2, size: 16, color: Colors.blueGrey),
                                                      const SizedBox(width: 4),
                                                      Expanded(
                                                        child: Text(
                                                        maintenance.item.name,
                                                        style: const TextStyle(fontSize: 14, color: Colors.black87),
                                                          overflow: TextOverflow.ellipsis,
                                                          maxLines: 1,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),
                                            IconButton(
                                              icon: const Icon(Icons.remove_red_eye, color: Colors.blue),
                                              tooltip: 'Ver detalles',
                                              onPressed: () {
                                                Navigator.push(
                                                  context,
                                                  MaterialPageRoute(
                                                    builder: (context) => MaintenanceDetailPage(maintenance: maintenance),
                                                  ),
                                                );
                                              },
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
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
                                Text('Página ${_currentPage + 1} de ${((_filteredMaintenances.length - 1) / _itemsPerPage).floor() + 1}'),
                                IconButton(
                                  icon: const Icon(Icons.arrow_forward),
                                  onPressed: (_currentPage + 1) * _itemsPerPage < _filteredMaintenances.length ? () {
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
          if (_isLoading)
            const AppLoadingScreen(),
        ],
      ),
    );
  }

  // Widget para la leyenda del calendario
  Widget _buildLegendItem({
    required Color color,
    required String label,
    bool isMarker = false,
  }) {
    return Row(
      children: [
        Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            color: color,
            shape: isMarker ? BoxShape.circle : BoxShape.rectangle,
            borderRadius: isMarker ? null : BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: TextStyle(
            color: Colors.grey.shade700,
            fontSize: 12,
          ),
        ),
      ],
    );
  }
}
