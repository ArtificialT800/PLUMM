import 'package:plumm/widgets/cached_artwork.dart';
import 'package:plumm/services/deezer_service.dart';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';

class ArtistAvatar extends StatefulWidget {
  final String artistName;
  final int fallbackSongId;
  final double size;
  final bool circular;
  final double radius;

  const ArtistAvatar({super.key, required this.artistName, required this.fallbackSongId, required this.size, this.circular = true, this.radius = 12});

  @override
  State<ArtistAvatar> createState() => _ArtistAvatarState();
}

class _ArtistAvatarState extends State<ArtistAvatar> {
  late Future<String?> _imageFuture;

  @override
  void initState() {
    super.initState();
    _imageFuture = DeezerService.getArtistImage(widget.artistName);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: _imageFuture,
      builder: (context, snapshot) {
        final url = snapshot.data;
        Widget image;
        if (url != null && url.isNotEmpty) {
          image = CachedNetworkImage(
            imageUrl: url,
            width: widget.size,
            height: widget.size,
            fit: BoxFit.cover,
            memCacheHeight: widget.size.isFinite ? (widget.size * MediaQuery.devicePixelRatioOf(context)).ceil() : null,
            fadeInDuration: const Duration(milliseconds: 300),
            placeholder: (context, url) => _fallback(),
            errorWidget: (context, url, error) => _fallback(),
          );
        } else {
          image = _fallback();
        }
        return widget.circular
            ? ClipOval(child: SizedBox(width: widget.size, height: widget.size, child: image))
            : ClipRRect(borderRadius: BorderRadius.circular(widget.radius), child: SizedBox(width: widget.size, height: widget.size, child: image));
      },
    );
  }

  Widget _fallback() => CachedArtwork(
    songId: widget.fallbackSongId,
    size: widget.size,
    borderRadius: 0,
  );
}