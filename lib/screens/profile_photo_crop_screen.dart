import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';

class ProfilePhotoCropScreen extends StatefulWidget {
  const ProfilePhotoCropScreen({required this.image, super.key});

  final ui.Image image;

  @override
  State<ProfilePhotoCropScreen> createState() => _ProfilePhotoCropScreenState();
}

class _ProfilePhotoCropScreenState extends State<ProfilePhotoCropScreen> {
  static const _viewportSize = 300.0;
  static const _outputSize = 512;

  late final double _pixelsToPreview;
  late final Size _previewSize;
  late final TransformationController _transform;
  bool _exporting = false;
  bool _exportFailed = false;

  @override
  void initState() {
    super.initState();
    final width = widget.image.width;
    final height = widget.image.height;
    _pixelsToPreview = _viewportSize / (width < height ? width : height);
    _previewSize = Size(width * _pixelsToPreview, height * _pixelsToPreview);
    _transform = TransformationController(
      Matrix4.translationValues(
        (_viewportSize - _previewSize.width) / 2,
        (_viewportSize - _previewSize.height) / 2,
        0,
      ),
    );
  }

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  Future<void> _applyCrop() async {
    setState(() {
      _exporting = true;
      _exportFailed = false;
    });

    final previewStart = _transform.toScene(Offset.zero);
    final previewEnd = _transform.toScene(
      const Offset(_viewportSize, _viewportSize),
    );
    final source = Rect.fromPoints(
      previewStart / _pixelsToPreview,
      previewEnd / _pixelsToPreview,
    );
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawImageRect(
      widget.image,
      source,
      const Rect.fromLTWH(0, 0, _outputSize * 1.0, _outputSize * 1.0),
      Paint()..filterQuality = FilterQuality.high,
    );
    final picture = recorder.endRecording();
    ui.Image? cropped;
    try {
      cropped = picture.toImageSync(_outputSize, _outputSize);
      final data = await cropped.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('Could not encode the cropped photo.');
      if (mounted) Navigator.pop(context, data.buffer.asUint8List());
    } catch (_) {
      if (mounted) {
        setState(() {
          _exporting = false;
          _exportFailed = true;
        });
      }
    } finally {
      cropped?.dispose();
      picture.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(strings.t('cropProfilePhoto'))),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                strings.t('profileCropInstructions'),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SizedBox.square(
                    dimension: _viewportSize,
                    child: ClipOval(
                      child: InteractiveViewer(
                        transformationController: _transform,
                        constrained: false,
                        minScale: 1,
                        maxScale: 4,
                        child: RawImage(
                          image: widget.image,
                          width: _previewSize.width,
                          height: _previewSize.height,
                          fit: BoxFit.fill,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (_exportFailed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    strings.t('profilePhotoError'),
                    style: TextStyle(color: colors.error),
                    textAlign: TextAlign.center,
                  ),
                ),
              ElevatedButton(
                onPressed: _exporting ? null : _applyCrop,
                child: Text(strings.t('useCroppedPhoto')),
              ),
              TextButton(
                onPressed: _exporting ? null : () => Navigator.pop(context),
                child: Text(strings.cancel),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
