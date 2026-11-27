import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'preferences.dart';

ImageProvider? reportPhoto(Object? encoded) {
  if (encoded is! String || encoded.isEmpty) return null;
  try {
    return MemoryImage(base64Decode(encoded));
  } on FormatException {
    return null;
  }
}

void showReportPhoto(
  BuildContext context,
  ImageProvider photo, {
  bool requiresSession = false,
}) {
  final auth = requiresSession ? FirebaseAuth.instance : null;
  final uid = auth?.currentUser?.uid;
  if (requiresSession && uid == null) return;

  showDialog<void>(
    context: context,
    builder: (context) {
      final viewer = _ReportPhotoDialog(photo: photo);
      if (auth == null) return viewer;
      return StreamBuilder<User?>(
        stream: auth.authStateChanges(),
        initialData: auth.currentUser,
        builder: (context, snapshot) => snapshot.data?.uid == uid
            ? viewer
            : AlertDialog(
                content: Text(
                  context.tr(
                    'Inicia sesión para ver la fotografía.',
                    'Sign in to view the photo.',
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(
                      MaterialLocalizations.of(context).closeButtonLabel,
                    ),
                  ),
                ],
              ),
      );
    },
  );
}

class _ReportPhotoDialog extends StatefulWidget {
  const _ReportPhotoDialog({required this.photo});

  final ImageProvider photo;

  @override
  State<_ReportPhotoDialog> createState() => _ReportPhotoDialogState();
}

class _ReportPhotoDialogState extends State<_ReportPhotoDialog> {
  final _transform = TransformationController();
  static const _maxScale = 5.0;

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  void _zoom(double factor, Size size) {
    final matrix = _transform.value;
    final current = matrix.getMaxScaleOnAxis();
    final target = (current * factor).clamp(1.0, _maxScale);
    if (target == 1) {
      _transform.value = Matrix4.identity();
      return;
    }
    final ratio = target / current;
    final center = size.center(Offset.zero);
    final x = (center.dx + (matrix.storage[12] - center.dx) * ratio).clamp(
      size.width * (1 - target),
      0.0,
    );
    final y = (center.dy + (matrix.storage[13] - center.dy) * ratio).clamp(
      size.height * (1 - target),
      0.0,
    );
    final next = Matrix4.identity();
    next.storage[0] = next.storage[5] = next.storage[10] = target;
    next.storage[12] = x;
    next.storage[13] = y;
    _transform.value = next;
  }

  @override
  Widget build(BuildContext context) {
    return Dialog.fullscreen(
      child: Scaffold(
        appBar: AppBar(
          title: Text(context.tr('Fotografía del reporte', 'Report photo')),
        ),
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => Stack(
              fit: StackFit.expand,
              children: [
                InteractiveViewer(
                  transformationController: _transform,
                  maxScale: _maxScale,
                  child: SizedBox.expand(
                    child: Image(
                      image: widget.photo,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => Center(
                        child: Text(
                          context.tr(
                            'No se pudo abrir la fotografía.',
                            'Unable to open the photo.',
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 12,
                  right: 12,
                  child: Material(
                    color: Theme.of(context).colorScheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(24),
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: context.tr('Alejar', 'Zoom out'),
                          onPressed: () => _zoom(1 / 1.5, constraints.biggest),
                          icon: const Icon(Icons.zoom_out),
                        ),
                        IconButton(
                          tooltip: context.tr('Acercar', 'Zoom in'),
                          onPressed: () => _zoom(1.5, constraints.biggest),
                          icon: const Icon(Icons.zoom_in),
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
    );
  }
}
