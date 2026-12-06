import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../services/reports/report_repository.dart';

class ReportEvidenceImage extends StatefulWidget {
  const ReportEvidenceImage({
    required this.evidencePath,
    required this.reportRepository,
    required this.width,
    required this.height,
    this.borderRadius = 18,
    this.placeholderIcon = Icons.build_outlined,
    super.key,
  });

  final String? evidencePath;
  final ReportRepository reportRepository;
  final double width;
  final double height;
  final double borderRadius;
  final IconData placeholderIcon;

  @override
  State<ReportEvidenceImage> createState() => _ReportEvidenceImageState();
}

class _ReportEvidenceImageState extends State<ReportEvidenceImage> {
  Uint8List? _bytes;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant ReportEvidenceImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.evidencePath != widget.evidencePath ||
        oldWidget.reportRepository != widget.reportRepository) {
      _load();
    }
  }

  Future<void> _load() async {
    final path = widget.evidencePath;
    if (path == null || path.isEmpty) {
      setState(() {
        _bytes = null;
        _loading = false;
      });
      return;
    }
    setState(() {
      _loading = true;
      _bytes = null;
    });
    try {
      final bytes = await widget.reportRepository.fetchEvidence(path);
      if (mounted && widget.evidencePath == path) {
        setState(() => _bytes = bytes);
      }
    } on ReportRepositoryException {
      // A missing or inaccessible image falls back to the report icon.
    } finally {
      if (mounted && widget.evidencePath == path) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.borderRadius),
      child: Container(
        width: widget.width,
        height: widget.height,
        color: colors.surfaceContainerHighest,
        child: _bytes != null
            ? Image.memory(_bytes!, fit: BoxFit.cover, gaplessPlayback: true)
            : _loading
            ? Center(
                child: SizedBox.square(
                  dimension: widget.height > 60 ? 28 : 18,
                  child: const CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            : Icon(widget.placeholderIcon, color: colors.primary),
      ),
    );
  }
}
