import 'preferences.dart';
import 'api_config.dart';
import 'species_report_view.dart';
import 'ui_components.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';

class DetalleBitacoraScreen extends StatefulWidget {
  final String idBitacora;
  final String nombreBitacora;

  const DetalleBitacoraScreen({
    super.key,
    required this.idBitacora,
    required this.nombreBitacora,
  });

  @override
  State<DetalleBitacoraScreen> createState() => _DetalleBitacoraScreenState();
}

class _DetalleBitacoraScreenState extends State<DetalleBitacoraScreen> {
  final String _baseUrl = apiBaseUrl;
  List<dynamic> _reportes = [];
  bool _cargando = true;
  String? _loadError;
  final Map<String, Map<String, dynamic>> _cacheTaxonomia = {};

  @override
  void initState() {
    super.initState();
    _cargarReportes();
  }

  Future<void> _cargarReportes() async {
    setState(() {
      _cargando = true;
      _loadError = null;
    });
    try {
      String? token = await FirebaseAuth.instance.currentUser?.getIdToken();
      final response = await http.get(
        Uri.parse(
          '$_baseUrl/reportes/bitacora/${widget.idBitacora}',
        ).replace(queryParameters: {'limite': '$reportListLimit'}),
        headers: {'Authorization': 'Bearer $token'},
      );

      if (response.statusCode == 200) {
        final data = json.decode(utf8.decode(response.bodyBytes));
        if (!mounted) return;
        setState(() {
          _reportes = ((data['data'] as List?) ?? [])
              .take(reportListLimit)
              .toList();
          _cargando = false;
        });
      } else {
        throw Exception('No se pudo cargar la información');
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => _loadError = context.tr(
            'No pudimos cargar tus datos. Revisa tu conexión e inténtalo de nuevo.',
            'Unable to load your data. Check your connection and try again.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  // Función extraída para que la interfaz pueda acceder a ella correctamente
  Future<void> _eliminarReporteBitacora(String idReporte) async {
    bool confirmar =
        await showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(context.tr("Eliminar Reporte", 'Delete report')),
            content: Text(
              context.tr(
                "¿Estás seguro? Esta acción no se puede deshacer.",
                'Delete this record permanently?',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(context.tr("Cancelar", 'Cancel')),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(
                  context.tr("Eliminar", 'Delete'),
                  style: TextStyle(color: Colors.red),
                ),
              ),
            ],
          ),
        ) ??
        false;

    if (!mounted || !confirmar) return;

    try {
      String? token = await FirebaseAuth.instance.currentUser?.getIdToken();
      final response = await http.delete(
        Uri.parse('$_baseUrl/reportes/$idReporte'),
        headers: {'Authorization': 'Bearer $token'},
      );

      if (response.statusCode != 200) throw StateError('Delete failed');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.tr("Reporte eliminado", 'Report deleted')),
          ),
        );

        _cargarReportes();
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(
              'No se pudo eliminar el reporte.',
              'Unable to delete the report.',
            ),
          ),
        ),
      );
    }
  }

  // Método que consulta a Fuseki solo si el bicho fue identificado
  Future<Map<String, dynamic>> _obtenerFichaTaxonomica(
    String nombreBichoIa,
  ) async {
    // 1. Limpiamos guiones y eliminamos espacios accidentales al inicio o final
    String nombreLimpio = nombreBichoIa
        .replaceAll('-', ' ')
        .replaceAll('_', ' ')
        .trim();

    // 2. Filtro de caché: si ya consultamos este insecto, devolvemos el dato guardado
    if (_cacheTaxonomia.containsKey(nombreLimpio)) {
      return _cacheTaxonomia[nombreLimpio]!;
    }

    try {
      String? token = await FirebaseAuth.instance.currentUser?.getIdToken();

      // 3. Codificamos la URL (Uri.encodeComponent) para procesar los espacios correctamente
      final response = await http.get(
        Uri.parse(
          '$_baseUrl/detalle-bicho/${Uri.encodeComponent(nombreLimpio)}',
        ),
        headers: {'Authorization': 'Bearer $token'},
      );

      if (response.statusCode == 200) {
        var data = json.decode(utf8.decode(response.bodyBytes));
        _cacheTaxonomia[nombreLimpio] = data; // Guardamos en memoria
        return data;
      }
      return {'exito': false};
    } catch (e) {
      return {'exito': false};
    }
  }

  void _mostrarBottomSheetEditarReporte(Map<String, dynamic> reporte) {
    final TextEditingController sitioController = TextEditingController(
      text: reporte['nombre_sitio'],
    );
    final TextEditingController nombreComunController = TextEditingController(
      text: reporte['nombre_comun'],
    );
    final TextEditingController descController = TextEditingController(
      text: reporte['descripcion'],
    );
    final TextEditingController climaController = TextEditingController(
      text: reporte['clima'],
    );
    bool procesando = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setStateSheet) {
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
                      context.tr("Editar Hallazgo", 'Edit finding'),
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: sitioController,
                      decoration: InputDecoration(
                        labelText: context.tr("Sitio", 'Site'),
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: nombreComunController,
                      decoration: InputDecoration(
                        labelText: context.tr("Nombre Común", 'Common name'),
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: descController,
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText: context.tr("Descripción", 'Description'),
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: climaController,
                      decoration: InputDecoration(
                        labelText: context.tr("Clima", 'Weather'),
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: procesando
                            ? null
                            : () async {
                                setStateSheet(() => procesando = true);
                                try {
                                  String? token = await FirebaseAuth
                                      .instance
                                      .currentUser
                                      ?.getIdToken();
                                  var request = http.MultipartRequest(
                                    'PUT',
                                    Uri.parse(
                                      '$_baseUrl/reportes/${reporte['id_reporte']}',
                                    ),
                                  );
                                  request.headers['Authorization'] =
                                      'Bearer $token';
                                  request.fields['nombre_sitio'] =
                                      sitioController.text.trim();
                                  request.fields['nombre_comun'] =
                                      nombreComunController.text.trim();
                                  request.fields['descripcion'] = descController
                                      .text
                                      .trim();
                                  request.fields['clima'] = climaController.text
                                      .trim();
                                  // Mantenemos la bitácora actual
                                  if (reporte['id_bitacora'] != null) {
                                    request.fields['id_bitacora'] =
                                        reporte['id_bitacora'];
                                  }

                                  final response = await request.send();
                                  if (response.statusCode != 200) {
                                    throw StateError('Update failed');
                                  }
                                  if (context.mounted) Navigator.pop(context);
                                  if (mounted) _cargarReportes();
                                } catch (_) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          context.tr(
                                            'No se pudo actualizar el reporte.',
                                            'Unable to update the report.',
                                          ),
                                        ),
                                      ),
                                    );
                                  }
                                } finally {
                                  if (context.mounted) {
                                    setStateSheet(() => procesando = false);
                                  }
                                }
                              },
                        icon: procesando
                            ? const CircularProgressIndicator(
                                color: Colors.white,
                              )
                            : const Icon(Icons.save),
                        label: Text(
                          procesando
                              ? context.tr("Guardando...", 'Saving…')
                              : context.tr(
                                  "Actualizar Datos",
                                  'Update details',
                                ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue,
                          foregroundColor: Colors.white,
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
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.nombreBitacora)),
      body: _cargando
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null
          ? ScreenMessage(
              icon: Icons.wifi_off_outlined,
              title: context.tr('No se pudo cargar', 'Unable to load'),
              message: _loadError!,
              onAction: _cargarReportes,
            )
          : _reportes.isEmpty
          ? ScreenMessage(
              icon: Icons.menu_book_outlined,
              title: context.tr(
                'Una salida por documentar',
                'A field trip to document',
              ),
              message: context.tr(
                'Crea un hallazgo desde el mapa y selecciona esta bitácora para incluirlo aquí.',
                'Create a finding from the map and select this notebook to include it here.',
              ),
            )
          : SpeciesReportList(
              reports: _reportes,
              loadTaxonomy: _obtenerFichaTaxonomica,
              onEdit: _mostrarBottomSheetEditarReporte,
              onDelete: _eliminarReporteBitacora,
            ),
    );
  }
}
