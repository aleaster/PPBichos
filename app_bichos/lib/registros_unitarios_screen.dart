import 'species_report_view.dart';
import 'api_config.dart';
import 'consolidated_report_source.dart';
import 'preferences.dart';
import 'ui_components.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';

class RegistrosUnitariosScreen extends StatelessWidget {
  const RegistrosUnitariosScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = FirebaseAuth.instance;
    return StreamBuilder<User?>(
      stream: auth.authStateChanges(),
      initialData: auth.currentUser,
      builder: (context, snapshot) {
        final user = auth.currentUser;
        if (user == null) {
          return Scaffold(
            appBar: AppBar(
              title: Text(
                context.tr('Registros del servidor', 'Server records'),
              ),
            ),
            body: ScreenMessage(
              icon: Icons.lock_outline,
              title: context.tr('Inicia sesión', 'Sign in'),
              message: context.tr(
                'Necesitas una sesión activa para ver los registros del servidor.',
                'Sign in to view server records.',
              ),
            ),
          );
        }
        return _RegistrosDeUsuario(key: ValueKey(user.uid), user: user);
      },
    );
  }
}

class _RegistrosDeUsuario extends StatefulWidget {
  const _RegistrosDeUsuario({super.key, required this.user});

  final User user;

  @override
  State<_RegistrosDeUsuario> createState() => _RegistrosDeUsuarioState();
}

enum _Reconocimiento { todos, reconocido, sinReconocer }

class _RegistrosDeUsuarioState extends State<_RegistrosDeUsuario> {
  final String _baseUrl = apiBaseUrl;
  List<ReportFields> _reportes = [];
  bool _cargando = true;
  String? _loadError;
  final Map<String, Map<String, dynamic>> _cacheTaxonomia = {};
  final _nombre = TextEditingController();
  _Reconocimiento _reconocimiento = _Reconocimiento.todos;
  int _pestana = 0;
  int _porPagina = 10;
  int _pagina = 0;

  @override
  void initState() {
    super.initState();
    _cargarRegistros();
  }

  @override
  void dispose() {
    _nombre.dispose();
    super.dispose();
  }

  Future<void> _cargarRegistros() async {
    setState(() {
      _cargando = true;
      _loadError = null;
    });
    try {
      final token = await widget.user.getIdToken();
      if (token == null ||
          FirebaseAuth.instance.currentUser?.uid != widget.user.uid) {
        return;
      }
      final source = ConsolidatedReportSource((
        path, {
        query,
        timeout = const Duration(seconds: 20),
      }) async {
        final response = await http
            .get(
              Uri.parse('$_baseUrl/$path').replace(queryParameters: query),
              headers: {'Authorization': 'Bearer $token'},
            )
            .timeout(timeout);
        if (response.statusCode != 200) {
          throw ReportHttpException(response.statusCode);
        }
        return jsonDecode(utf8.decode(response.bodyBytes)) as ReportFields;
      });
      final reports = await source.loadServerRecords();
      if (!mounted ||
          FirebaseAuth.instance.currentUser?.uid != widget.user.uid) {
        return;
      }
      setState(() {
        _reportes = reports;
        _pagina = 0;
      });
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

  Future<void> _eliminarReporte(String idReporte) async {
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

        _cargarRegistros();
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
                                  if (mounted) _cargarRegistros();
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

  String _nombreNormalizado(String nombre) =>
      nombre.toLowerCase().replaceAll(RegExp(r'[-_\s]+'), ' ').trim();

  List<ReportFields> _filtrarRegistros(String nombre) {
    return _reportes.where((reporte) {
      final especie = reporte['bicho_ia']?.toString();
      final reconocido = hasKnownSpecies(especie);
      final coincideReconocimiento = switch (_reconocimiento) {
        _Reconocimiento.todos => true,
        _Reconocimiento.reconocido => reconocido,
        _Reconocimiento.sinReconocer => !reconocido,
      };
      return coincideReconocimiento &&
          (nombre.isEmpty ||
              _nombreNormalizado(especie ?? '').contains(nombre) ||
              _nombreNormalizado(
                reporte['nombre_comun']?.toString() ?? '',
              ).contains(nombre));
    }).toList();
  }

  Widget _controles(BuildContext context) {
    final tr = context.tr;
    if (_pestana == 1) {
      return Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final cantidad in [10, 25, 50])
            ChoiceChip(
              label: Text('$cantidad'),
              selected: _porPagina == cantidad,
              onSelected: (_) => setState(() {
                _porPagina = cantidad;
                _pagina = 0;
              }),
            ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _nombre,
          textInputAction: TextInputAction.search,
          onChanged: (_) => setState(() => _pagina = 0),
          decoration: InputDecoration(
            labelText: tr(
              'Nombre común o científico',
              'Common or scientific name',
            ),
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _nombre.text.isEmpty
                ? null
                : IconButton(
                    tooltip: tr('Borrar nombre', 'Clear name'),
                    onPressed: () => setState(() {
                      _nombre.clear();
                      _pagina = 0;
                    }),
                    icon: const Icon(Icons.clear),
                  ),
          ),
        ),
        DropdownButton<_Reconocimiento>(
          value: _reconocimiento,
          isExpanded: true,
          items: [
            DropdownMenuItem(
              value: _Reconocimiento.todos,
              child: Text(tr('Todos los estados', 'All statuses')),
            ),
            DropdownMenuItem(
              value: _Reconocimiento.reconocido,
              child: Text(tr('Reconocidos', 'Identified')),
            ),
            DropdownMenuItem(
              value: _Reconocimiento.sinReconocer,
              child: Text(tr('Sin reconocer', 'Unidentified')),
            ),
          ],
          onChanged: (estado) {
            if (estado == null) return;
            setState(() {
              _reconocimiento = estado;
              _pagina = 0;
            });
          },
        ),
      ],
    );
  }

  Widget _lista(BuildContext context) {
    final tr = context.tr;
    final nombre = _nombreNormalizado(_nombre.text);
    final filtrados = _filtrarRegistros(nombre);
    final inicio = _pagina * _porPagina;
    final visibles = filtrados.skip(inicio).take(_porPagina).toList();
    final totalPaginas = (filtrados.length / _porPagina).ceil();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: _controles(context),
        ),
        if (visibles.isNotEmpty)
          Text(
            '${inicio + 1}–${inicio + visibles.length} '
            '${tr('de', 'of')} ${filtrados.length} '
            '${tr('registros', 'records')}',
          ),
        Expanded(
          child: visibles.isEmpty
              ? ScreenMessage(
                  icon: Icons.search_off,
                  title: tr('No hay coincidencias', 'No matches'),
                  message: tr(
                    'Cambia el nombre o el estado de reconocimiento.',
                    'Change the name or identification status.',
                  ),
                )
              : SpeciesReportList(
                  key: ValueKey((nombre, _reconocimiento, _porPagina, _pagina)),
                  reports: visibles,
                  loadTaxonomy: _obtenerFichaTaxonomica,
                  onEdit: _mostrarBottomSheetEditarReporte,
                  onDelete: _eliminarReporte,
                ),
        ),
        if (totalPaginas > 1)
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.center,
            children: [
              TextButton(
                onPressed: _pagina == 0
                    ? null
                    : () => setState(() => _pagina--),
                child: Text(tr('Anterior', 'Previous')),
              ),
              Text('${_pagina + 1} / $totalPaginas'),
              TextButton(
                onPressed: _pagina + 1 >= totalPaginas
                    ? null
                    : () => setState(() => _pagina++),
                child: Text(tr('Siguiente', 'Next')),
              ),
            ],
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final Widget body;
    if (_cargando) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_loadError != null) {
      body = ScreenMessage(
        icon: Icons.wifi_off_outlined,
        title: context.tr('No se pudo cargar', 'Unable to load'),
        message: _loadError!,
        onAction: _cargarRegistros,
      );
    } else if (_reportes.isEmpty) {
      body = ScreenMessage(
        icon: Icons.bug_report_outlined,
        title: context.tr(
          'Tu primer hallazgo te espera',
          'Your first finding awaits',
        ),
        message: context.tr(
          'Ve al mapa y pulsa Nuevo hallazgo. Aquí aparecerán los registros guardados en el servidor.',
          'Open the map and tap New finding. Records saved on the server appear here.',
        ),
      );
    } else {
      body = _lista(context);
    }
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(context.tr('Registros del servidor', 'Server records')),
          bottom: !_cargando && _loadError == null && _reportes.isNotEmpty
              ? TabBar(
                  onTap: (indice) => setState(() => _pestana = indice),
                  tabs: [
                    Tab(text: context.tr('Filtros', 'Filters')),
                    Tab(text: context.tr('Por página', 'Per page')),
                  ],
                )
              : null,
        ),
        body: SafeArea(child: body),
      ),
    );
  }
}
