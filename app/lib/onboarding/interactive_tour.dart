import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../preferences.dart';

class TourStep {
  const TourStep(
    this.target,
    this.title,
    this.message,
    this.englishTitle,
    this.englishMessage, {
    this.event,
  });
  final String target;
  final String title;
  final String message;
  final String englishTitle;
  final String englishMessage;
  final String? event;
}

const interactiveSteps = [
  TourStep(
    'login.guest',
    'Empecemos en la app',
    'Toca “Continuar sin sesión” para entrar. Vas a utilizar los controles reales; tus capturas y bitácoras quedarán guardadas en el teléfono.',
    'Get started in Bichos',
    'Tap “Continue as a guest”. You will use the real controls, and your findings and notebooks will be saved on this device.',
    event: 'login.entered',
  ),
  TourStep(
    'nav.notebooks',
    'Organiza una salida',
    'Toca “Bitácoras” en la barra inferior. Aquí agrupas los reportes de un lugar o una jornada.',
    'Plan a field trip',
    'Tap “Notebooks” in the bottom bar. Notebooks group reports from a site or field trip.',
    event: 'nav.notebooks',
  ),
  TourStep(
    'notebook.create',
    'Crea tu bitácora',
    'Toca “Crear Bitácora” para abrir el formulario. Puedes hacerlo sin Internet ni sesión.',
    'Create your notebook',
    'Tap “Create notebook” to open the form. You can do this while offline or signed out.',
    event: 'notebook.opened',
  ),
  TourStep(
    'notebook.form',
    'Ponle un nombre',
    'Escribe el nombre de tu salida y, si quieres, una descripción. Puedes tocar y escribir en los campos resaltados. Después pulsa “Continuar”.',
    'Name your notebook',
    'Enter a field trip name and an optional description. Tap the highlighted fields to type, then tap “Continue”.',
  ),
  TourStep(
    'notebook.save',
    'Guárdala en el teléfono',
    'Toca “Guardar”. El recorrido avanzará cuando tu bitácora quede guardada correctamente.',
    'Save it on your device',
    'Tap “Save”. The guide advances when your notebook is saved.',
    event: 'notebook.saved',
  ),
  TourStep(
    'nav.map',
    'Vamos a registrar un hallazgo',
    'Toca “Mapa” para volver a la captura. Para guardar las coordenadas necesitarás activar el GPS y permitir el acceso a la ubicación.',
    'Record a finding',
    'Tap “Map” to return to capture. Turn on GPS and grant location permission to save coordinates.',
    event: 'nav.map',
  ),
  TourStep(
    'capture.new',
    'Abre la captura',
    'Toca “Nuevo hallazgo”. Si aparece una solicitud de ubicación, permite el acceso para poder continuar.',
    'Open the capture form',
    'Tap “New finding”. Grant location access if prompted.',
    event: 'capture.opened',
  ),
  TourStep(
    'capture.photo',
    'Añade una foto',
    'Toca el área resaltada y elige cámara o galería. La guía continuará al volver con una foto seleccionada.',
    'Add a photo',
    'Tap the highlighted area and choose the camera or gallery. The guide resumes after selecting a photo.',
    event: 'capture.photoChosen',
  ),
  TourStep(
    'capture.site',
    'Describe lo que encontraste',
    'Escribe el lugar de la observación. Los demás datos del formulario son opcionales. Pulsa “Continuar” cuando estés listo.',
    'Describe your finding',
    'Enter the observation site. The other fields are optional. Tap “Continue” when ready.',
  ),
  TourStep(
    'capture.notebook',
    'Agrupa este reporte',
    'Abre este selector y elige la bitácora que creaste. También puedes dejarlo sin bitácora para guardarlo como registro unitario. Después pulsa “Continuar”.',
    'Group this report',
    'Open the selector and choose your notebook, or leave it empty for a standalone record. Then tap “Continue”.',
  ),
  TourStep(
    'capture.save',
    'Guarda tu hallazgo',
    'Toca “Guardar reporte”. La foto, los datos y las coordenadas se guardan localmente. Avanzaremos cuando el guardado termine.',
    'Save your finding',
    'Tap “Save report”. The photo, details, and coordinates are saved on this device. The guide advances when saving finishes.',
    event: 'capture.saved',
  ),
  TourStep(
    'nav.records',
    'Consulta tus registros',
    'Toca “Registros” para consultar los hallazgos sin bitácora. Los reportes agrupados se consultan dentro de su bitácora.',
    'Browse your records',
    'Tap “Records” to view standalone findings. Grouped reports are available in their notebook.',
    event: 'nav.records',
  ),
  TourStep(
    'sync.open',
    'Revisa el envío',
    'Toca “Sincronizar” para ver tus pendientes, los intentos y los errores de envío.',
    'Review synchronization',
    'Tap “Sync” to see pending records, attempts, and upload errors.',
    event: 'sync.opened',
  ),
  TourStep(
    'sync.summary',
    'Ya sabes usar Bichos',
    'Aquí ves el estado real de tus datos. Con conexión y sesión activa se enviarán primero las bitácoras y después sus reportes. La app reintenta cada 30 segundos mientras está activa; al cerrarla, retoma cuando la abras.',
    'You are ready to use Bichos',
    'Review the status of your data here. When online and signed in, notebooks upload before their reports. The app retries every 30 seconds while open and resumes when reopened.',
  ),
];

class InteractiveTourController extends ChangeNotifier {
  final Map<String, GlobalKey> anchors = {};
  final Map<String, String? Function()> validators = {};
  int index = 0;
  bool active = false;
  bool paused = false;
  bool finishing = false;
  String? error;
  Future<void> Function()? onComplete;
  TourStep get step => interactiveSteps[index];
  bool get canGoBack => const {
    'notebook.save',
    'capture.site',
    'capture.notebook',
    'capture.save',
  }.contains(step.target);

  void back() {
    if (active && !finishing && canGoBack) {
      index--;
      error = null;
      notifyListeners();
    }
  }

  void start({bool fromHome = false}) {
    index = fromHome ? 1 : 0;
    active = true;
    paused = false;
    error = null;
    notifyListeners();
  }

  void action(String event) {
    if (!active || finishing || step.event != event) return;
    index++;
    paused = false;
    error = null;
    notifyListeners();
  }

  void next() {
    if (!active || finishing || step.event != null) return;
    final validationError = validators[step.target]?.call();
    if (validationError != null) {
      error = validationError;
      notifyListeners();
      return;
    }
    error = null;
    if (index == interactiveSteps.length - 1) {
      unawaited(finish());
    } else {
      index++;
      notifyListeners();
    }
  }

  void invalidInput(String target, String message) {
    if (!active || finishing) return;
    final position = interactiveSteps.indexWhere(
      (step) => step.target == target,
    );
    if (position < 0) return;
    index = position;
    error = message;
    paused = false;
    notifyListeners();
  }

  void pause() {
    paused = true;
    notifyListeners();
  }

  void resume() {
    if (paused) {
      paused = false;
      notifyListeners();
    }
  }

  void panelClosed(String prefix, String fallback) {
    if (active && step.target.startsWith(prefix)) {
      index = interactiveSteps.indexWhere((step) => step.target == fallback);
      paused = false;
      notifyListeners();
    }
  }

  Future<void> finish() async {
    if (finishing) return;
    finishing = true;
    notifyListeners();
    try {
      await onComplete?.call();
      active = false;
      error = null;
    } catch (_) {
      error = 'No pudimos guardar tu preferencia. Inténtalo de nuevo.';
    } finally {
      finishing = false;
      notifyListeners();
    }
  }

  void anchorChanged() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (active) notifyListeners();
    });
  }
}

final interactiveTour = InteractiveTourController();

/// Wraps a real control: the spotlight never replaces its event handler.
class TourAnchor extends StatefulWidget {
  const TourAnchor({
    super.key,
    required this.id,
    required this.child,
    this.validateNext,
  });
  final String id;
  final Widget child;
  final String? Function()? validateNext;
  @override
  State<TourAnchor> createState() => _TourAnchorState();
}

class _TourAnchorState extends State<TourAnchor> {
  final _anchor = GlobalKey();
  @override
  void initState() {
    super.initState();
    interactiveTour.anchors[widget.id] = _anchor;
    interactiveTour.validators[widget.id] = () => widget.validateNext?.call();
    interactiveTour.anchorChanged();
  }

  @override
  void dispose() {
    if (interactiveTour.anchors[widget.id] == _anchor) {
      interactiveTour.anchors.remove(widget.id);
      interactiveTour.validators.remove(widget.id);
    }
    interactiveTour.anchorChanged();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      SizedBox(key: _anchor, child: widget.child);
}

class TourRouteObserver extends NavigatorObserver {
  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    interactiveTour.resume();
    interactiveTour.anchorChanged();
  }
}

class InteractiveTourHost extends StatefulWidget {
  const InteractiveTourHost({
    super.key,
    required this.child,
    this.showOnStart = false,
    this.onComplete,
  });
  final Widget child;
  final bool showOnStart;
  final Future<void> Function()? onComplete;
  @override
  State<InteractiveTourHost> createState() => _InteractiveTourHostState();
}

class _InteractiveTourHostState extends State<InteractiveTourHost>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  final _surface = GlobalKey();
  late final AnimationController _pulse;
  Rect? _target;
  int _measuredStep = -1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    interactiveTour.onComplete = widget.onComplete;
    interactiveTour.addListener(_update);
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.showOnStart) interactiveTour.start();
    });
  }

  @override
  void didChangeMetrics() => _scheduleMeasure();

  void _update() {
    if (!mounted) return;
    if (_measuredStep != interactiveTour.index) _target = null;
    if (interactiveTour.active && !interactiveTour.paused) {
      if (!_pulse.isAnimating) _pulse.repeat(reverse: true);
    } else {
      _pulse.stop();
    }
    setState(() {});
    _scheduleMeasure();
  }

  void _scheduleMeasure() {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || !interactiveTour.active) return;
      final targetContext =
          interactiveTour.anchors[interactiveTour.step.target]?.currentContext;
      if (targetContext != null && _measuredStep != interactiveTour.index) {
        _measuredStep = interactiveTour.index;
        await Scrollable.ensureVisible(
          targetContext,
          duration: const Duration(milliseconds: 250),
          alignment: 0.4,
        );
      }
      if (!mounted || !interactiveTour.active) return;
      final box = interactiveTour
          .anchors[interactiveTour.step.target]
          ?.currentContext
          ?.findRenderObject();
      final surface = _surface.currentContext?.findRenderObject();
      Rect? target;
      if (box is RenderBox && box.hasSize && surface is RenderBox) {
        final origin = box.localToGlobal(Offset.zero, ancestor: surface);
        target = (origin & box.size).inflate(6);
      }
      if (mounted && target != _target) setState(() => _target = target);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void dispose() {
    interactiveTour.removeListener(_update);
    WidgetsBinding.instance.removeObserver(this);
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(
    BuildContext context,
  ) => NotificationListener<ScrollNotification>(
    onNotification: (_) {
      if (interactiveTour.active) _scheduleMeasure();
      return false;
    },
    child: Stack(
      key: _surface,
      fit: StackFit.expand,
      children: [
        widget.child,
        if (interactiveTour.active && !interactiveTour.paused)
          LayoutBuilder(
            builder: (context, constraints) {
              final size = constraints.biggest;
              final safe = MediaQuery.paddingOf(context);
              final keyboard = MediaQuery.viewInsetsOf(context).bottom;
              final availableBottom =
                  size.height - math.max(keyboard, safe.bottom) - 12;
              final hole = _target?.intersect(
                Rect.fromLTWH(
                  0,
                  safe.top,
                  size.width,
                  math.max(0, availableBottom - safe.top),
                ),
              );
              final rect = hole != null && hole.width > 0 && hole.height > 0
                  ? hole
                  : null;
              final below =
                  rect != null &&
                  availableBottom - rect.bottom > rect.top - safe.top;
              final room = rect == null
                  ? availableBottom - safe.top
                  : below
                  ? availableBottom - rect.bottom - 14
                  : rect.top - safe.top - 22;
              final maxHeight = math.max(100.0, math.min(300.0, room));
              return Stack(
                children: [
                  Positioned.fill(
                    child: IgnorePointer(
                      child: AnimatedBuilder(
                        animation: _pulse,
                        builder: (_, _) => CustomPaint(
                          painter: _SpotlightPainter(rect, _pulse.value),
                        ),
                      ),
                    ),
                  ),
                  // Four barriers leave a true hole for taps on the underlying widget.
                  if (rect == null)
                    Positioned.fill(child: _barrier())
                  else ...[
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      height: rect.top,
                      child: _barrier(),
                    ),
                    Positioned(
                      top: rect.bottom,
                      bottom: 0,
                      left: 0,
                      right: 0,
                      child: _barrier(),
                    ),
                    Positioned(
                      top: rect.top,
                      left: 0,
                      width: rect.left.clamp(0, size.width),
                      height: rect.height,
                      child: _barrier(),
                    ),
                    Positioned(
                      top: rect.top,
                      left: rect.right,
                      right: 0,
                      height: rect.height,
                      child: _barrier(),
                    ),
                  ],
                  Positioned(
                    left: 16,
                    right: 16,
                    top: rect == null
                        ? safe.top + 24
                        : below
                        ? rect.bottom + 12
                        : null,
                    bottom: rect != null && !below
                        ? size.height - rect.top + 12
                        : null,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxHeight: maxHeight),
                      child: Material(
                        color: Theme.of(context).colorScheme.surface,
                        elevation: 12,
                        borderRadius: BorderRadius.circular(20),
                        clipBehavior: Clip.antiAlias,
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${context.tr('Guía interactiva', 'Interactive guide')} · ${interactiveTour.index + 1}/${interactiveSteps.length}',
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                context.tr(
                                  interactiveTour.step.title,
                                  interactiveTour.step.englishTitle,
                                ),
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                context.tr(
                                  interactiveTour.step.message,
                                  interactiveTour.step.englishMessage,
                                ),
                              ),
                              if (rect == null)
                                Padding(
                                  padding: EdgeInsets.only(top: 8),
                                  child: Text(
                                    context.tr(
                                      'Esperando el control. Si cerraste esa pantalla, puedes salir de la guía y volver a iniciarla desde Ayuda.',
                                      'Waiting for the control. If you closed the screen, exit the guide and restart it from Help.',
                                    ),
                                  ),
                                ),
                              if (interactiveTour.error != null)
                                Text(
                                  context.tr(
                                    interactiveTour.error!,
                                    'Complete the highlighted step and try again.',
                                  ),
                                  style: TextStyle(
                                    color: Theme.of(context).colorScheme.error,
                                  ),
                                ),
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  if (interactiveTour.canGoBack)
                                    TextButton(
                                      onPressed: interactiveTour.finishing
                                          ? null
                                          : interactiveTour.back,
                                      child: Text(
                                        context.tr('Anterior', 'Previous'),
                                      ),
                                    ),
                                  TextButton(
                                    onPressed: interactiveTour.finishing
                                        ? null
                                        : () => interactiveTour.finish(),
                                    child: Text(
                                      context.tr(
                                        'Salir de la guía',
                                        'Exit guide',
                                      ),
                                    ),
                                  ),
                                  if (interactiveTour.step.event == null &&
                                      rect != null)
                                    FilledButton(
                                      onPressed: interactiveTour.finishing
                                          ? null
                                          : () {
                                              FocusManager.instance.primaryFocus
                                                  ?.unfocus();
                                              interactiveTour.next();
                                            },
                                      child: Text(
                                        interactiveTour.index ==
                                                interactiveSteps.length - 1
                                            ? context.tr('Terminar', 'Finish')
                                            : context.tr(
                                                'Continuar',
                                                'Continue',
                                              ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
      ],
    ),
  );

  Widget _barrier() =>
      GestureDetector(behavior: HitTestBehavior.opaque, onTap: () {});
}

class _SpotlightPainter extends CustomPainter {
  _SpotlightPainter(this.target, this.pulse);
  final Rect? target;
  final double pulse;
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size);
    if (target != null) {
      path.addRRect(
        RRect.fromRectAndRadius(target!, const Radius.circular(14)),
      );
    }
    canvas.drawPath(path, Paint()..color = const Color(0xB8000000));
    if (target != null) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          target!.inflate(pulse * 3),
          const Radius.circular(14),
        ),
        Paint()
          ..color = const Color(0xFF8CE6BF).withValues(alpha: 0.6 + pulse * 0.4)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }
  }

  @override
  bool shouldRepaint(_SpotlightPainter oldDelegate) =>
      oldDelegate.target != target || oldDelegate.pulse != pulse;
}
