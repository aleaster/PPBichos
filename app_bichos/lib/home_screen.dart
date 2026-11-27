import 'api_config.dart';
import 'preferences.dart';
import 'consolidated_reports_screen.dart';
import 'report_photo.dart';
import 'dart:io';
import 'dart:async';
import 'offline/offline_reports.dart';
import 'offline/sync_screen.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'login_screen.dart';
import 'bitacoras_screen.dart';
import 'offline/local_reports_screen.dart';
import 'offline/notebook_store.dart';
import 'onboarding/interactive_tour.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  final MapController _mapController = MapController();
  Position? _posicionActual;
  int _indiceNavegacion = 0;
  int _pendientesAnteriores = 0;

  final ImagePicker _picker = ImagePicker();
  List<dynamic> _listaBitacoras = [];

  // IP para el Emulador de Android. Si usas un celular físico, cámbiala por tu IPv4 local (ej. 192.168.1.X)
  final String _baseUrl = apiBaseUrl;

  final List<Widget> _vistas = [
    const SizedBox(),
    const BitacorasScreen(),
    const LocalReportsScreen(),
  ];

  List<dynamic> _registrosRealesMap = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    offlineReports.addListener(_actualizarPendientes);
    offlineReports.start();
    _cargarBitacorasParaSelector();

    // Esperar a que la UI esté lista antes de invocar la ventana nativa de permisos
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _obtenerUbicacion(centrarMapa: true);
    });
  }

  // --- LÓGICA DE UBICACIÓN ---
  void _actualizarPendientes() {
    if (!mounted) return;
    final enviados = offlineReports.pending < _pendientesAnteriores;
    _pendientesAnteriores = offlineReports.pending;
    setState(() {});
    unawaited(
      loadNotebooks().then((data) {
        if (mounted) setState(() => _listaBitacoras = data);
      }),
    );
    if (enviados && _posicionActual != null) {
      unawaited(
        _cargarBichosEnMapa(
          _posicionActual!.latitude,
          _posicionActual!.longitude,
        ),
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(offlineReports.sync());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    offlineReports.removeListener(_actualizarPendientes);
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _obtenerUbicacion({bool centrarMapa = false}) async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      // --- MODIFICACIÓN: Avisar al usuario sin romper la app ---
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.tr(
                "GPS desactivado. Modo de solo lectura activado.",
                'GPS is off. You can browse in read-only mode.',
              ),
            ),
            duration: Duration(seconds: 3),
          ),
        );
      }
      return; // Detenemos la ejecución de forma segura
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return;
    }

    Position posicion = await Geolocator.getCurrentPosition();
    if (!mounted) return;
    setState(() {
      _posicionActual = posicion;
    });

    // Disparar la carga de pines reales basados en tu ubicación
    _cargarBichosEnMapa(posicion.latitude, posicion.longitude);

    if (centrarMapa && _indiceNavegacion == 0) {
      _mapController.move(LatLng(posicion.latitude, posicion.longitude), 15.0);
    }
  }

  // --- OBTENER BITÁCORAS PARA EL DROPDOWN ---
  Future<void> _cargarBitacorasParaSelector() async {
    final data = await loadNotebooks();
    if (mounted) setState(() => _listaBitacoras = data);
    unawaited(
      loadNotebooks(refresh: true).then((remote) {
        if (mounted) setState(() => _listaBitacoras = remote);
      }),
    );
  }

  // --- BOTTOM SHEET DE CAPTURA ---
  // --- BOTTOM SHEET DE CAPTURA ---
  void _mostrarBottomSheetCaptura() {
    if (_posicionActual == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(
              "Esperando señal GPS. Intenta de nuevo en unos segundos.",
              'Waiting for GPS. Try again in a few seconds.',
            ),
          ),
        ),
      );
      _obtenerUbicacion();
      return;
    }

    // 1. Variables movidas AFUERA del builder para que sobrevivan a los redibujados
    File? imagenSeleccionada;
    String? idBitacoraSeleccionada;
    bool procesando = false;

    final TextEditingController sitioController = TextEditingController();
    final TextEditingController nombreComunController = TextEditingController();
    final TextEditingController descController = TextEditingController();
    final TextEditingController climaController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext context) {
        // El builder ahora solo construye la interfaz, no reinicia las variables
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setStateSheet) {
            Future<void> obtenerImagen(ImageSource fuente) async {
              final XFile? foto = await _picker.pickImage(source: fuente);
              if (foto != null && context.mounted) {
                setStateSheet(() {
                  imagenSeleccionada = File(foto.path);
                });
                interactiveTour.action('capture.photoChosen');
              }
            }

            Future<void> mostrarOpcionesImagen() async {
              interactiveTour.pause();
              try {
                final source = await showModalBottomSheet<ImageSource>(
                  context: context,
                  builder: (sheetContext) => SafeArea(
                    child: Wrap(
                      children: [
                        ListTile(
                          leading: const Icon(Icons.camera_alt),
                          title: Text(context.tr('Tomar foto', 'Take photo')),
                          onTap: () =>
                              Navigator.pop(sheetContext, ImageSource.camera),
                        ),
                        ListTile(
                          leading: const Icon(Icons.photo_library),
                          title: Text(
                            context.tr(
                              'Elegir de la galeria',
                              'Choose from gallery',
                            ),
                          ),
                          onTap: () =>
                              Navigator.pop(sheetContext, ImageSource.gallery),
                        ),
                      ],
                    ),
                  ),
                );
                if (source != null) await obtenerImagen(source);
              } finally {
                interactiveTour.resume();
              }
            }

            Future<void> enviarReporte() async {
              if (imagenSeleccionada == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      context.tr("Debes adjuntar una imagen", 'Attach a photo'),
                    ),
                  ),
                );
                return;
              }

              setStateSheet(() => procesando = true);

              try {
                await offlineReports.enqueue({
                  'latitud': _posicionActual!.latitude.toString(),
                  'longitud': _posicionActual!.longitude.toString(),
                  'altura': _posicionActual!.altitude.toString(),
                  'nombre_sitio': sitioController.text.trim(),
                  'nombre_comun': nombreComunController.text.trim(),
                  'descripcion': descController.text.trim(),
                  'clima': climaController.text.trim(),
                  if (idBitacoraSeleccionada != null)
                    'id_bitacora': idBitacoraSeleccionada!,
                }, imagenSeleccionada!);
                if (!context.mounted || !mounted) return;
                Navigator.pop(context);
                interactiveTour.action('capture.saved');
                ScaffoldMessenger.of(this.context).showSnackBar(
                  SnackBar(
                    content: Text(
                      context.tr(
                        'Reporte guardado. Se enviará automáticamente con conexión.',
                        'Report saved. It will upload automatically when online.',
                      ),
                    ),
                  ),
                );
              } catch (e) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      context.tr(
                        'No se pudo guardar el reporte.',
                        'Unable to save the report.',
                      ),
                    ),
                    backgroundColor: Colors.red,
                  ),
                );
              } finally {
                if (context.mounted) setStateSheet(() => procesando = false);
              }
            }

            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
                left: 20,
                right: 20,
                top: 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      context.tr("Nuevo hallazgo", 'New finding'),
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),

                    TourAnchor(
                      id: 'capture.photo',
                      child: GestureDetector(
                        onTap: procesando ? null : mostrarOpcionesImagen,
                        child: Container(
                          height: 180,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: Theme.of(
                              context,
                            ).colorScheme.surfaceContainerHigh,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Theme.of(
                                context,
                              ).colorScheme.outlineVariant,
                            ),
                          ),
                          child: imagenSeleccionada != null
                              ? ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: Material(
                                    child: InkWell(
                                      onTap: () => showReportPhoto(
                                        context,
                                        FileImage(imagenSeleccionada!),
                                      ),
                                      child: Image.file(
                                        imagenSeleccionada!,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                  ),
                                )
                              : Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.add_a_photo,
                                      size: 40,
                                      color: Colors.grey,
                                    ),
                                    SizedBox(height: 8),
                                    Text(
                                      context.tr(
                                        'Añadir foto (obligatoria)',
                                        'Add photo (required)',
                                      ),
                                      style: TextStyle(
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    TourAnchor(
                      id: 'capture.site',
                      child: TextField(
                        controller: sitioController,
                        decoration: InputDecoration(
                          labelText: context.tr(
                            "Nombre del Sitio de Muestra",
                            'Sampling site name',
                          ),
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    TextField(
                      controller: nombreComunController,
                      decoration: InputDecoration(
                        labelText: context.tr('Nombre común', 'Common name'),
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 12),

                    TextField(
                      controller: descController,
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText: context.tr(
                          "Descripción de la observación",
                          'Observation description',
                        ),
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 16),

                    TextField(
                      controller: climaController,
                      decoration: InputDecoration(
                        labelText: context.tr('Clima', 'Weather'),
                        border: OutlineInputBorder(),
                        isDense: true,
                        prefixIcon: Icon(Icons.cloud_queue),
                      ),
                    ),
                    const SizedBox(height: 16),

                    TourAnchor(
                      id: 'capture.notebook',
                      child: DropdownButtonFormField<String>(
                        onTap: () => interactiveTour.pause(),
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: context.tr(
                            'Bitácora (opcional)',
                            'Notebook (optional)',
                          ),
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        initialValue: idBitacoraSeleccionada,
                        items: [
                          DropdownMenuItem(
                            value: null,
                            child: Text(
                              context.tr('Sin bitácora', 'Without notebook'),
                            ),
                          ),
                          ..._listaBitacoras.map((bitacora) {
                            return DropdownMenuItem<String>(
                              value: bitacora['id_bitacora'],
                              child: Text(
                                bitacora['nombre'],
                                overflow: TextOverflow.ellipsis,
                              ),
                            );
                          }),
                        ],
                        onChanged: (String? newValue) {
                          interactiveTour.resume();
                          setStateSheet(() {
                            idBitacoraSeleccionada = newValue;
                          });
                        },
                      ),
                    ),
                    const SizedBox(height: 24),

                    SizedBox(
                      width: double.infinity,
                      child: TourAnchor(
                        id: 'capture.save',
                        child: ElevatedButton.icon(
                          onPressed: (imagenSeleccionada == null || procesando)
                              ? null
                              : enviarReporte,
                          icon: procesando
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.cloud_upload),
                          label: Text(
                            procesando
                                ? context.tr(
                                    'Guardando reporte…',
                                    'Saving report…',
                                  )
                                : context.tr('Guardar reporte', 'Save report'),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green,
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(
      () => interactiveTour.panelClosed('capture.', 'capture.new'),
    );
    interactiveTour.action('capture.opened');
  }

  // --- LÓGICA DE COLORES POR ESPECIE ---
  Color _obtenerColorPorBicho(String nombreBicho) {
    switch (nombreBicho.toLowerCase()) {
      case "abeja":
        return Colors.amber;
      case "escarabajo":
        return Colors.brown;
      case "mariposa":
        return Colors.blueAccent;
      default:
        return Colors.red;
    }
  }

  void _alCambiarPestana(int index) {
    setState(() {
      _indiceNavegacion = index;
    });

    interactiveTour.action(['nav.map', 'nav.notebooks', 'nav.records'][index]);

    // NUEVO: Si el usuario vuelve a la pestaña del Mapa (índice 0),
    // recargamos los pines desde la base de datos para borrar los eliminados.
    if (index == 0 && _posicionActual != null) {
      _cargarBichosEnMapa(
        _posicionActual!.latitude,
        _posicionActual!.longitude,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          [
            context.tr('Explorar el mapa', 'Explore the map'),
            context.tr('Mis bitácoras', 'My notebooks'),
            context.tr('Mis registros', 'My records'),
          ][_indiceNavegacion],
        ),

        actions: [
          IconButton(
            tooltip: context.tr('Registro consolidado', 'Consolidated records'),
            icon: const Icon(Icons.table_rows_outlined),
            onPressed: () => Navigator.push<void>(
              context,
              MaterialPageRoute(
                builder: (_) => const ConsolidatedReportsScreen(),
              ),
            ),
          ),
          PopupMenuButton<String>(
            tooltip: context.tr('Más opciones', 'More options'),
            onSelected: (option) {
              if (option == 'preferences') {
                Navigator.push<void>(
                  context,
                  MaterialPageRoute(builder: (_) => const PreferencesScreen()),
                );
              } else {
                interactiveTour.start(fromHome: true);
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'preferences',
                child: Text(context.tr('Preferencias', 'Preferences')),
              ),
              PopupMenuItem(
                value: 'guide',
                child: Text(
                  context.tr('Ver guía paso a paso', 'Open step-by-step guide'),
                ),
              ),
            ],
          ),
          TourAnchor(
            id: 'sync.open',
            child: IconButton(
              onPressed: () {
                interactiveTour.action('sync.opened');
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => SyncScreen(queue: offlineReports),
                  ),
                ).whenComplete(
                  () =>
                      interactiveTour.panelClosed('sync.summary', 'sync.open'),
                );
              },
              icon: Badge(
                isLabelVisible: offlineReports.pending > 0,
                label: Text('${offlineReports.pending}'),
                child: const Icon(Icons.sync),
              ),
              tooltip: context.tr('Sincronizar', 'Sync'),
            ),
          ),
          IconButton(
            tooltip: FirebaseAuth.instance.currentUser == null
                ? context.tr('Iniciar sesi\u00f3n', 'Sign in')
                : context.tr('Cerrar sesión', 'Sign out'),
            icon: Icon(
              FirebaseAuth.instance.currentUser == null
                  ? Icons.login
                  : Icons.logout,
            ),
            onPressed: () async {
              if (FirebaseAuth.instance.currentUser != null) {
                await FirebaseAuth.instance.signOut();
              }
              if (context.mounted) {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (context) => const LoginScreen()),
                );
              }
            },
          ),
        ],
      ),

      body: _indiceNavegacion == 0
          ? FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                // --- MODIFICACIÓN: Coordenada de respaldo (Florencia, Caquetá) ---
                initialCenter: _posicionActual != null
                    ? LatLng(
                        _posicionActual!.latitude,
                        _posicionActual!.longitude,
                      )
                    : const LatLng(1.61438, -75.60623),
                initialZoom: 14.0,
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.bichos.app',
                ),
                MarkerLayer(
                  markers: [
                    // 1. Tu marcador de ubicación actual (el punto azul)
                    if (_posicionActual != null &&
                        !_posicionActual!.latitude.isNaN)
                      Marker(
                        point: LatLng(
                          _posicionActual!.latitude,
                          _posicionActual!.longitude,
                        ),
                        width: 50,
                        height: 50,
                        child: const Icon(
                          Icons.my_location,
                          color: Colors.blue,
                          size: 30,
                        ),
                      ),

                    // 2. Marcadores de la base de datos (Protegidos matemáticamente)
                    ..._registrosRealesMap
                        .where((registro) {
                          if (registro['latitud'] == null ||
                              registro['longitud'] == null) {
                            return false;
                          }

                          double lat = (registro['latitud'] is num)
                              ? (registro['latitud'] as num).toDouble()
                              : double.tryParse(
                                      registro['latitud'].toString(),
                                    ) ??
                                    0.0;

                          double lon = (registro['longitud'] is num)
                              ? (registro['longitud'] as num).toDouble()
                              : double.tryParse(
                                      registro['longitud'].toString(),
                                    ) ??
                                    0.0;

                          // --- FILTRO DE SEGURIDAD EXTREMA ---
                          // Evita que un cálculo infinito o NaN destruya el mapa
                          if (lat.isNaN ||
                              lon.isNaN ||
                              lat.isInfinite ||
                              lon.isInfinite) {
                            return false;
                          }
                          // Evita coordenadas que no existen en el planeta Tierra
                          if (lat < -90 ||
                              lat > 90 ||
                              lon < -180 ||
                              lon > 180) {
                            return false;
                          }

                          return true; // Solo pasan los reportes 100% seguros
                        })
                        .map((registro) {
                          // Extraemos nuevamente las coordenadas ya validadas
                          double lat = (registro['latitud'] is num)
                              ? (registro['latitud'] as num).toDouble()
                              : double.tryParse(
                                      registro['latitud'].toString(),
                                    ) ??
                                    0.0;
                          double lon = (registro['longitud'] is num)
                              ? (registro['longitud'] as num).toDouble()
                              : double.tryParse(
                                      registro['longitud'].toString(),
                                    ) ??
                                    0.0;
                          String nombreBicho =
                              registro['bicho_ia']?.toString() ??
                              registro['bicho']?.toString() ??
                              'Desconocido';

                          return Marker(
                            point: LatLng(lat, lon),
                            width: 40,
                            height: 40,
                            child: GestureDetector(
                              onTap: () {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      "Insecto: $nombreBicho | ID: ${registro['id_reporte']}",
                                    ),
                                  ),
                                );
                              },
                              child: Icon(
                                Icons.location_on,
                                color: _obtenerColorPorBicho(nombreBicho),
                                size: 40,
                              ),
                            ),
                          );
                        }),
                  ],
                ),
              ],
            )
          : _vistas[_indiceNavegacion],

      floatingActionButton: _indiceNavegacion == 0
          ? Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                // Botón 1: Centrar Ubicación (Blanco)
                FloatingActionButton(
                  heroTag: "btn_loc",
                  tooltip: context.tr(
                    "Centrar en mi ubicaci?n",
                    'Center on my location',
                  ),
                  backgroundColor: Colors.white,
                  onPressed: () => _obtenerUbicacion(centrarMapa: true),
                  child: const Icon(Icons.my_location, color: Colors.blue),
                ),
                const SizedBox(height: 16),
                // Botón 2: Capturar Insecto (Verde)
                TourAnchor(
                  id: 'capture.new',
                  child: FloatingActionButton.extended(
                    heroTag: "btn_add",
                    label: Text(
                      context.tr("Nuevo hallazgo", 'New finding'),
                      style: TextStyle(color: Colors.white),
                    ),
                    backgroundColor: Colors.green,
                    onPressed: () async {
                      bool gpsActivo =
                          await Geolocator.isLocationServiceEnabled();

                      if (!context.mounted) return;
                      if (!gpsActivo) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              context.tr(
                                'Activa el GPS para registrar un hallazgo.',
                                'Turn on GPS to record a finding.',
                              ),
                            ),
                            backgroundColor: Colors.red,
                          ),
                        );
                        return;
                      }

                      if (_posicionActual == null) {
                        await _obtenerUbicacion();
                        if (_posicionActual == null) return;
                      }

                      _mostrarBottomSheetCaptura();
                    },
                    icon: const Icon(Icons.camera_alt, color: Colors.white),
                  ),
                ),
              ],
            )
          : null,

      bottomNavigationBar: NavigationBar(
        selectedIndex: _indiceNavegacion,
        onDestinationSelected: _alCambiarPestana,
        destinations: [
          TourAnchor(
            id: 'nav.map',
            child: NavigationDestination(
              icon: Icon(Icons.map),
              label: context.tr('Mapa', 'Map'),
            ),
          ),
          TourAnchor(
            id: 'nav.notebooks',
            child: NavigationDestination(
              icon: Icon(Icons.library_books),
              label: context.tr('Bitácoras', 'Notebooks'),
            ),
          ),
          TourAnchor(
            id: 'nav.records',
            child: NavigationDestination(
              icon: Icon(Icons.format_list_bulleted),
              label: context.tr('Registros', 'Records'),
            ),
          ),
        ],
      ),
    );
  }

  // --- CARGAR PUNTOS REALES DEL BACKEND ---
  Future<void> _cargarBichosEnMapa(double lat, double lon) async {
    try {
      String? token = await FirebaseAuth.instance.currentUser?.getIdToken();
      if (token == null) return;

      // Consulta al endpoint espacial con un radio de 10 kilómetros (10000 metros)
      final response = await http.get(
        Uri.parse(
          '$_baseUrl/bichos-cercanos?lat=$lat&lon=$lon&radio_metros=10000',
        ),
        headers: {'Authorization': 'Bearer $token'},
      );

      if (response.statusCode == 200) {
        final data = json.decode(utf8.decode(response.bodyBytes));
        if (!mounted) return;
        setState(() {
          _registrosRealesMap = data['data'] ?? [];
        });
      }
    } catch (e) {
      debugPrint("Error cargando puntos del mapa: $e");
    }
  }
}
