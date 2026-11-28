import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../services/auth/auth_repository.dart';
import '../auth/auth_scope.dart';

class ProfileAvatar extends StatefulWidget {
  const ProfileAvatar({
    required this.fullName,
    required this.avatarPath,
    super.key,
    this.radius = 35,
    this.previewBytes,
  });

  final String fullName;
  final String? avatarPath;
  final double radius;
  final Uint8List? previewBytes;

  @override
  State<ProfileAvatar> createState() => _ProfileAvatarState();
}

class _ProfileAvatarState extends State<ProfileAvatar> {
  Future<Uint8List?>? _imageFuture;
  String? _loadedPath;

  String get _initials {
    final parts = widget.fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  void _loadIfNeeded(AuthRepository repository) {
    if (_loadedPath == widget.avatarPath && _imageFuture != null) return;
    _loadedPath = widget.avatarPath;
    _imageFuture = repository.loadProfileImage(widget.avatarPath);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final previewBytes = widget.previewBytes;
    if (previewBytes != null) {
      return _AvatarCircle(
        radius: widget.radius,
        bytes: previewBytes,
        initials: _initials,
      );
    }

    _loadIfNeeded(AuthScope.read(context));
    return FutureBuilder<Uint8List?>(
      future: _imageFuture,
      builder: (context, snapshot) => _AvatarCircle(
        radius: widget.radius,
        bytes: snapshot.data,
        initials: _initials,
        backgroundColor: colors.surfaceContainerHighest,
      ),
    );
  }
}

class _AvatarCircle extends StatelessWidget {
  const _AvatarCircle({
    required this.radius,
    required this.initials,
    this.bytes,
    this.backgroundColor,
  });

  final double radius;
  final String initials;
  final Uint8List? bytes;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: radius * 2,
      height: radius * 2,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: backgroundColor ?? colors.surfaceContainerHighest,
      ),
      clipBehavior: Clip.antiAlias,
      child: bytes == null
          ? Center(
              child: Text(
                initials,
                style: TextStyle(
                  color: colors.onSurface,
                  fontSize: radius * 0.7,
                  fontWeight: FontWeight.w400,
                ),
              ),
            )
          : Image.memory(
              bytes!,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Center(
                child: Text(
                  initials,
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: radius * 0.7,
                  ),
                ),
              ),
            ),
    );
  }
}
