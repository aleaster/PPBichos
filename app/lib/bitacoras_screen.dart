import 'preferences.dart';
import 'api_config.dart';
import 'onboarding/interactive_tour.dart';
import 'dart:async';
import 'offline/offline_reports.dart';
import 'offline/notebook_store.dart';
import 'offline/local_reports_screen.dart';
import 'ui_components.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';
import 'detalle_bitacora_screen.dart';

class BitacorasScreen extends StatefulWidget {
  const BitacorasScreen({super.key});

  @override
  State<BitacorasScreen> createState() => _BitacorasScreenState();
}

class _BitacorasScreenState extends State<BitacorasScreen> {
  List<dynamic> _bitacoras = [];
  bool _isLoading = true;
  String? _loadError;

  // Cambia esta IP por la de tu backend
  final String _baseUrl = apiBaseUrl;

  @override
  void initState() {
    super.initState();
    offlineReports.addListener(_refrescarLocales);
    _cargarBitacoras();
  }

  @override
  void dispose() {
    offlineReports.removeListener(_refrescarLocales);
    super.dispose();
  }

  void _refrescarLocales() {
    unawaited(_actualizarLista());
  }

  Future<void> _actualizarLista({bool refresh = false}) async {
    try {
      final data = await loadNotebooks(refresh: refresh);
      if (mounted) {
        setState(() {
          _bitacoras = data;
          _isLoading = false;
          _loadError = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _loadError = 'No se pudieron leer las bitacoras locales.';
        });
      }
    }
  }

  Future<void> _cargarBitacoras() async {
    await _actualizarLista();
    unawaited(_actualizarLista(refresh: true));
  }

  // Función extraída para que la interfaz pueda acceder a ella
  Future<void> _eliminarBitacora(String idBitacora) async {
    bool confirmar =
        await showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(context.tr("Eliminar Bitácora", 'Delete notebook')),
            content: const Text(
              "Tus registros internos no se borrarán, pasarán a ser 'Registros Unitarios'.",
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

    if (!confirmar) return;

    try {
      String? token = await FirebaseAuth.instance.currentUser?.getIdToken();
      final response = await http.delete(
        Uri.parse('$_baseUrl/bitacoras/$idBitacora'),
        headers: {'Authorization': 'Bearer $token'},
      );

      if (response.statusCode == 200) {
        _cargarBitacoras();
      }
    } catch (e) {
      debugPrint(e.toString());
    }
  }

  Future<void> _mostrarDialogoEditarBitacora(
    Map<String, dynamic> bitacora,
  ) async {
    final TextEditingController nombreController = TextEditingController(
      text: bitacora['nombre'],
    );
    final TextEditingController descController = TextEditingController(
      text: bitacora['descripcion'],
    );
    bool guardando = false;

    await showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              scrollable: true,
              title: Text(context.tr("Editar Bitácora", 'Edit notebook')),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nombreController,
                    decoration: InputDecoration(
                      labelText: context.tr("Nombre", 'Name'),
                    ),
                  ),
                  TextField(
                    controller: descController,
                    decoration: InputDecoration(
                      labelText: context.tr("Descripción", 'Description'),
                    ),
                    maxLines: 2,
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(context.tr("Cancelar", 'Cancel')),
                ),
                ElevatedButton(
                  onPressed: guardando
                      ? null
                      : () async {
                          if (nombreController.text.trim().isEmpty) {
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  context.tr(
                                    'Escribe un nombre para la bitácora',
                                    'Enter a name for the notebook',
                                  ),
                                ),
                              ),
                            );
                            return;
                          }
                          setStateDialog(() => guardando = true);

                          try {
                            String? token = await FirebaseAuth
                                .instance
                                .currentUser
                                ?.getIdToken();
                            var request = http.MultipartRequest(
                              'PUT',
                              Uri.parse(
                                '$_baseUrl/bitacoras/${bitacora['id_bitacora']}',
                              ),
                            );
                            request.headers['Authorization'] = 'Bearer $token';
                            request.fields['nombre'] = nombreController.text
                                .trim();
                            request.fields['descripcion'] = descController.text
                                .trim();

                            final response = await request.send();
                            if (response.statusCode != 200) {
                              throw StateError('Update failed');
                            }
                            if (context.mounted) Navigator.pop(context);
                            if (mounted) _cargarBitacoras();
                          } catch (_) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    context.tr(
                                      'No se pudo actualizar la bitácora.',
                                      'Unable to update the notebook.',
                                    ),
                                  ),
                                ),
                              );
                            }
                          } finally {
                            if (context.mounted) {
                              setStateDialog(() => guardando = false);
                            }
                          }
                        },
                  child: guardando
                      ? const CircularProgressIndicator()
                      : Text(context.tr("Actualizar", 'Update')),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _mostrarDialogoNuevaBitacora() async {
    final TextEditingController nombreController = TextEditingController();
    final TextEditingController descController = TextEditingController();
    bool guardando = false;

    interactiveTour.action('notebook.opened');
    await showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              scrollable: true,
              title: Text(context.tr("Nueva Bitácora", 'New notebook')),
              content: TourAnchor(
                id: 'notebook.form',
                validateNext: () => validateNotebookName(nombreController.text),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: nombreController,
                      decoration: InputDecoration(
                        labelText: context.tr(
                          "Nombre (Ej: Salida Río Hacha)",
                          'Name (e.g. Río Hacha field trip)',
                        ),
                      ),
                    ),
                    TextField(
                      controller: descController,
                      decoration: InputDecoration(
                        labelText: context.tr(
                          "Descripción (Opcional)",
                          'Description (optional)',
                        ),
                      ),
                      maxLines: 2,
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(context.tr("Cancelar", 'Cancel')),
                ),
                TourAnchor(
                  id: 'notebook.save',
                  child: ElevatedButton(
                    onPressed: guardando
                        ? null
                        : () async {
                            final nameError = validateNotebookName(
                              nombreController.text,
                            );
                            if (nameError != null) {
                              interactiveTour.invalidInput(
                                'notebook.form',
                                nameError,
                              );
                              ScaffoldMessenger.of(this.context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    context.tr(
                                      'Escribe un nombre para la bitácora',
                                      'Enter a name for the notebook',
                                    ),
                                  ),
                                ),
                              );
                              return;
                            }

                            setStateDialog(() => guardando = true);

                            try {
                              await offlineReports.enqueueNotebook(
                                nombreController.text,
                                descController.text,
                              );
                              if (!context.mounted) return;
                              Navigator.pop(context);
                              interactiveTour.action('notebook.saved');
                              unawaited(_actualizarLista());
                            } catch (e) {
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    context.tr(
                                      'No se pudo guardar la bitácora.',
                                      'Unable to save the notebook.',
                                    ),
                                  ),
                                ),
                              );
                            } finally {
                              // Esto asegura que el botón deje de girar sin importar lo que pase
                              if (context.mounted) {
                                setStateDialog(() => guardando = false);
                              }
                            }
                          },
                    child: guardando
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(context.tr("Guardar", 'Save')),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
    interactiveTour.panelClosed('notebook.', 'notebook.create');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null
          ? ScreenMessage(
              icon: Icons.wifi_off_outlined,
              title: context.tr('No se pudo cargar', 'Unable to load'),
              message: _loadError!,
              onAction: _cargarBitacoras,
            )
          : _bitacoras.isEmpty
          ? ScreenMessage(
              icon: Icons.menu_book_outlined,
              title: context.tr(
                'Organiza tu próxima salida',
                'Plan your next field trip',
              ),
              message: context.tr(
                'Agrupa los hallazgos de un lugar o una jornada en una bitácora.',
                'Group findings from a site or field trip in a notebook.',
              ),
              action: context.tr(
                'Crear mi primera bitácora',
                'Create my first notebook',
              ),
              onAction: _mostrarDialogoNuevaBitacora,
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
              itemCount: _bitacoras.length,
              itemBuilder: (context, index) {
                final bitacora = _bitacoras[index];
                // Formatear la fecha para que sea legible
                DateTime fecha = DateTime.parse(bitacora['fecha_creacion']);
                String fechaStr = "${fecha.day}/${fecha.month}/${fecha.year}";

                return Card(
                  elevation: 2,
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Colors.green,
                      child: Icon(Icons.library_books, color: Colors.white),
                    ),
                    title: Text(
                      bitacora['nombre'],
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      "${bitacora['descripcion']}\nCreada: $fechaStr",
                    ),
                    isThreeLine: true,

                    // --- BOTÓN DE ELIMINAR AGREGADO AQUÍ ---
                    trailing: bitacora['local'] == true
                        ? const Icon(Icons.phone_android)
                        : Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: context.tr(
                                  'Editar bitácora',
                                  'Edit notebook',
                                ),
                                icon: const Icon(
                                  Icons.edit,
                                  color: Colors.blue,
                                ),
                                onPressed: () =>
                                    _mostrarDialogoEditarBitacora(bitacora),
                              ),
                              IconButton(
                                tooltip: context.tr(
                                  'Eliminar bitácora',
                                  'Delete notebook',
                                ),
                                icon: const Icon(
                                  Icons.delete,
                                  color: Colors.redAccent,
                                ),
                                onPressed: () =>
                                    _eliminarBitacora(bitacora['id_bitacora']),
                              ),
                            ],
                          ),

                    onTap: () {
                      if (bitacora['local'] == true) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => LocalReportsScreen(
                              notebookId: bitacora['id_bitacora'],
                              title: bitacora['nombre'],
                            ),
                          ),
                        );
                        return;
                      }
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => DetalleBitacoraScreen(
                            idBitacora: bitacora['id_bitacora'],
                            nombreBitacora: bitacora['nombre'],
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
      floatingActionButton: TourAnchor(
        id: 'notebook.create',
        child: FloatingActionButton.extended(
          heroTag: "btn_nueva_bitacora",
          onPressed: _mostrarDialogoNuevaBitacora,
          backgroundColor: Colors.green[700],
          icon: const Icon(Icons.add, color: Colors.white),
          label: Text(
            context.tr("Crear Bitácora", 'Create notebook'),
            style: TextStyle(color: Colors.white),
          ),
        ),
      ),
    );
  }
}
