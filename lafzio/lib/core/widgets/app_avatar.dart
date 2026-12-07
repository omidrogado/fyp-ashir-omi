import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Gradient circular avatar with initials, optional photo (`avatarUrl`), and optional online dot.
class AppAvatar extends StatelessWidget {
  const AppAvatar({
    super.key,
    required this.name,
    this.size = 52,
    this.isOnline = false,
    this.paletteIndex = 0,
    this.avatarUrl,
  });

  final String name;
  final double size;
  final bool isOnline;
  final int paletteIndex;
  final String? avatarUrl;

  static final Map<String, Uint8List> _memoryCache = {};

  static Uint8List? _decodeDataUri(String uri) {
    final cached = _memoryCache[uri];
    if (cached != null) return cached;
    final comma = uri.indexOf(',');
    if (comma < 0) return null;
    try {
      final bytes = base64Decode(uri.substring(comma + 1));
      if (_memoryCache.length >= 60) {
        _memoryCache.remove(_memoryCache.keys.first);
      }
      _memoryCache[uri] = bytes;
      return bytes;
    } catch (_) {
      return null;
    }
  }

  String get _initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  Widget _buildPhotoOrFallback(Widget fallback) {
    final url = avatarUrl?.trim();
    if (url == null || url.isEmpty) return fallback;

    if (url.startsWith('data:image/')) {
      final bytes = _decodeDataUri(url);
      if (bytes == null) return fallback;
      return ClipOval(
        child: Image.memory(
          bytes,
          width: size,
          height: size,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) => fallback,
        ),
      );
    }

    if (url.startsWith('http://') || url.startsWith('https://')) {
      return ClipOval(
        child: Image.network(
          url,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => fallback,
        ),
      );
    }

    final file = File(url);
    if (!file.existsSync()) return fallback;
    return ClipOval(
      child: Image.file(
        file,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => fallback,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final gradients = [
      [const Color(0xFFA5CDFF), const Color(0xFF5B8EE0)],
      [const Color(0xFF7FE0CF), const Color(0xFF2E9487)],
      [const Color(0xFFFFB093), const Color(0xFFD4573F)],
      [const Color(0xFFC9B3FF), const Color(0xFF7B5CD6)],
      [c.avGoldA, c.avGoldB],
    ];
    final colors = gradients[paletteIndex.abs() % gradients.length];

    final initialsCircle = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.white.withValues(alpha: 0.35),
            blurRadius: 1,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: Text(
        _initials,
        style: TextStyle(
          fontSize: size * 0.34,
          fontWeight: FontWeight.w700,
          color: c.avatarText,
        ),
      ),
    );

    return Stack(
      clipBehavior: Clip.none,
      children: [
        SizedBox(
          width: size,
          height: size,
          child: _buildPhotoOrFallback(initialsCircle),
        ),
        if (isOnline)
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: size * 0.25,
              height: size * 0.25,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: c.green,
                border: Border.all(color: c.bg, width: 2),
              ),
            ),
          ),
      ],
    );
  }
}
