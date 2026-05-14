import 'package:plumm/theme.dart';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'dart:io';

class PlaylistCover extends StatelessWidget {
  final String? path;
  final double size;
  final double borderRadius;
  final bool topOnly;

  const PlaylistCover({super.key, required this.path, this.size=90, this.borderRadius=AppTheme.radiusMedium, this.topOnly=false});

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      width: size, height: size, decoration: BoxDecoration(
        borderRadius: _borderRadius,
        gradient: LinearGradient(
          colors: [AppTheme.primary.withOpacity(0.8), AppTheme.secondary.withOpacity(0.6)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Icon(Icons.queue_music_rounded, color: Colors.white, size: size * 0.4),
    );

    if (path == null) return fallback;

    final isNetwork = path!.startsWith('http://') || path!.startsWith('https://');
    final Widget image = isNetwork
        ? CachedNetworkImage(imageUrl: path!, width: size, height: size, fit: BoxFit.cover, placeholder: (context, url) => Container(width: size, height: size, color: Colors.white10), errorWidget: (context, url, error) => fallback)
        : Image.file(File(path!), width: size, height: size, fit: BoxFit.cover);

    return ClipRRect(
      borderRadius: _borderRadius,
      child: image,
    );
  }

  BorderRadius get _borderRadius => topOnly ? BorderRadius.vertical(top: Radius.circular(borderRadius)) : BorderRadius.circular(borderRadius);
}