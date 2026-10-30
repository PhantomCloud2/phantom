import 'package:flutter/material.dart';

class UserAvatar extends StatefulWidget {
  final String? avatarUrl;
  final double radius;
  final Widget? fallback;
  final Color? backgroundColor;

  const UserAvatar({
    super.key,
    this.avatarUrl,
    this.radius = 20,
    this.fallback,
    this.backgroundColor,
  });

  @override
  State<UserAvatar> createState() => _UserAvatarState();
}

class _UserAvatarState extends State<UserAvatar> {
  bool _loadFailed = false;

  @override
  void didUpdateWidget(covariant UserAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.avatarUrl?.trim() != widget.avatarUrl?.trim()) {
      _loadFailed = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final effectiveUrl = widget.avatarUrl?.trim();
    final hasUrl = effectiveUrl != null && effectiveUrl.isNotEmpty;
    final showImage = hasUrl && !_loadFailed;
    final theme = Theme.of(context);

    return CircleAvatar(
      radius: widget.radius,
      backgroundColor: widget.backgroundColor ?? theme.colorScheme.primary.withValues(alpha: 0.1),
      backgroundImage: showImage ? NetworkImage(effectiveUrl) : null,
      onBackgroundImageError: showImage
          ? (exception, stackTrace) {
              if (mounted) {
                setState(() {
                  _loadFailed = true;
                });
              }
            }
          : null,
      child: !showImage
          ? (widget.fallback ??
              Icon(
                Icons.person_outline_rounded,
                size: widget.radius * 1.1,
                color: theme.colorScheme.onSurfaceVariant,
              ))
          : null,
    );
  }
}
