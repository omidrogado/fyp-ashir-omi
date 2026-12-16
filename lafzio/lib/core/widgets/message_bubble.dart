import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../features/conversation/models/message.dart';
import '../../features/conversation/screens/video_player_screen.dart';
import '../theme/app_colors.dart';

/// Chat message bubble supporting text, images, videos, and documents.
class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.text,
    required this.isMine,
    this.messageId,
    this.timeLabel,
    this.statusLabel,
    this.mediaType = MessageMediaType.text,
    this.mediaUrl,
    this.mediaName,
    this.durationSecs = 0,
  });

  final String text;
  final bool isMine;
  final String? messageId;
  final String? timeLabel;
  final String? statusLabel;
  final MessageMediaType mediaType;
  final String? mediaUrl;
  final String? mediaName;
  final int durationSecs;

  static const _mediaChannel = MethodChannel('com.lafzio.media');
  static final Map<String, Uint8List> _previewBytesCache = {};
  static final Map<String, int> _extractedDurationCache = {};

  static void cachePreviewBytes(String key, Uint8List bytes) {
    if (_previewBytesCache.length >= 40) {
      _previewBytesCache.remove(_previewBytesCache.keys.first);
    }
    _previewBytesCache[key] = bytes;
  }

  void _openFullImage(BuildContext context) {
    final url = mediaUrl;
    if (url == null || url.isEmpty) return;
    showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (ctx) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                child: _buildImageWidget(url, fit: BoxFit.contain),
              ),
            ),
            Positioned(
              top: 16,
              right: 16,
              child: SafeArea(
                child: IconButton(
                  icon: const Icon(
                    Icons.close_rounded,
                    color: Colors.white,
                    size: 28,
                  ),
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openInAppVideo(BuildContext context) {
    final url = mediaUrl;
    if (url == null || url.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VideoPlayerScreen(source: url, caption: text),
      ),
    );
  }

  Future<void> _openDocumentOnDevice(BuildContext context) async {
    final url = mediaUrl;
    if (url == null || url.isEmpty) return;
    if (!kIsWeb && Platform.isAndroid) {
      try {
        final opened = await _mediaChannel.invokeMethod<bool>('openDocument', {
              'url': url,
              'name': mediaName ?? 'document',
            }) ??
            false;
        if (opened) return;
      } catch (_) {}
    }
    if (url.startsWith('http://') || url.startsWith('https://')) {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    }
  }

  Widget _buildImageWidget(String url, {BoxFit fit = BoxFit.cover}) {
    final decodeWidth = fit == BoxFit.cover ? 560 : null;
    final cachedBytes = messageId != null ? _previewBytesCache[messageId] : null;
    if (cachedBytes != null) {
      return Image.memory(
        cachedBytes,
        fit: fit,
        cacheWidth: decodeWidth,
        gaplessPlayback: true,
      );
    }
    if (url.startsWith('http://') || url.startsWith('https://')) {
      return Image.network(
        url,
        fit: fit,
        cacheWidth: decodeWidth,
        gaplessPlayback: true,
        loadingBuilder: (_, child, progress) {
          if (progress == null) return child;
          return const SizedBox(
            width: 220,
            height: 180,
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          );
        },
        errorBuilder: (_, __, ___) => const SizedBox(
          width: 220,
          height: 120,
          child: Center(child: Icon(Icons.broken_image_outlined, size: 32)),
        ),
      );
    }
    return Image.file(
      File(url),
      fit: fit,
      cacheWidth: decodeWidth,
      gaplessPlayback: true,
      errorBuilder: (_, __, ___) => const SizedBox(
        width: 220,
        height: 120,
        child: Center(child: Icon(Icons.broken_image_outlined, size: 32)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fg = isMine ? c.onAccent : c.text;
    final hasMedia =
        mediaType != MessageMediaType.text && (mediaUrl?.isNotEmpty ?? false);
    final isVisualMedia = hasMedia &&
        (mediaType == MessageMediaType.image ||
            mediaType == MessageMediaType.video);

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Column(
        crossAxisAlignment:
            isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Container(
            constraints: const BoxConstraints(maxWidth: 276),
            padding: EdgeInsets.all(isVisualMedia ? 5 : 9).copyWith(
              left: isVisualMedia ? 5 : 14,
              right: isVisualMedia ? 5 : 14,
            ),
            decoration: BoxDecoration(
              color: isMine ? null : c.bubbleIn,
              gradient: isMine
                  ? LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [c.outA, c.outB],
                    )
                  : null,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(20),
                topRight: const Radius.circular(20),
                bottomLeft: Radius.circular(isMine ? 20 : 6),
                bottomRight: Radius.circular(isMine ? 6 : 20),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (hasMedia && mediaType == MessageMediaType.image)
                  RepaintBoundary(
                    child: GestureDetector(
                      onTap: () => _openFullImage(context),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(15),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            maxWidth: 266,
                            maxHeight: 260,
                          ),
                          child: _buildImageWidget(mediaUrl!),
                        ),
                      ),
                    ),
                  )
                else if (hasMedia && mediaType == MessageMediaType.video)
                  RepaintBoundary(
                    child: _VideoThumbCard(
                      cacheKey: messageId ?? mediaUrl!,
                      videoUrl: mediaUrl!,
                      durationSecs: durationSecs,
                      onTap: () => _openInAppVideo(context),
                    ),
                  )
                else if (hasMedia && mediaType == MessageMediaType.document)
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => _openDocumentOnDevice(context),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: fg.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            Icons.description_rounded,
                            size: 20,
                            color: fg,
                          ),
                        ),
                        const SizedBox(width: 9),
                        Flexible(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                mediaName?.isNotEmpty == true
                                    ? mediaName!
                                    : 'Document',
                                softWrap: true,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: fg,
                                  height: 1.25,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Tap to open on device',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: fg.withValues(alpha: 0.78),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                if (text.isNotEmpty)
                  Padding(
                    padding: EdgeInsets.only(
                      top: hasMedia ? 6 : 0,
                      left: isVisualMedia ? 8 : 0,
                      right: isVisualMedia ? 8 : 0,
                      bottom: isVisualMedia ? 4 : 0,
                    ),
                    child: Text(
                      text,
                      style: TextStyle(fontSize: 16, height: 1.3, color: fg),
                    ),
                  ),
              ],
            ),
          ),
          if (statusLabel != null || timeLabel != null)
            Padding(
              padding: const EdgeInsets.only(top: 3, left: 4, right: 4),
              child: Text(
                [if (timeLabel != null) timeLabel, if (statusLabel != null) statusLabel]
                    .join(' · '),
                style: TextStyle(fontSize: 11, color: c.sec),
              ),
            ),
        ],
      ),
    );
  }
}

class _VideoThumbCard extends StatefulWidget {
  const _VideoThumbCard({
    required this.cacheKey,
    required this.videoUrl,
    required this.durationSecs,
    required this.onTap,
  });

  final String cacheKey;
  final String videoUrl;
  final int durationSecs;
  final VoidCallback onTap;

  @override
  State<_VideoThumbCard> createState() => _VideoThumbCardState();
}

class _VideoThumbCardState extends State<_VideoThumbCard> {
  bool _extractAttempted = false;

  void _triggerFallbackExtraction() {
    if (_extractAttempted || kIsWeb || !Platform.isAndroid) return;
    _extractAttempted = true;
    MessageBubble._mediaChannel
        .invokeMapMethod<Object?, Object?>(
          'extractVideoInfo',
          {'path': widget.videoUrl},
        )
        .then((raw) {
          if (raw == null || !mounted) return;
          final thumb = raw['thumb'];
          final dur = (raw['duration_secs'] as num?)?.toInt() ?? 0;
          if (thumb is Uint8List && thumb.isNotEmpty) {
            MessageBubble.cachePreviewBytes(widget.cacheKey, thumb);
          }
          if (dur > 0) {
            MessageBubble._extractedDurationCache[widget.cacheKey] = dur;
          }
          if (mounted) setState(() {});
        })
        .catchError((_) {});
  }

  String _formatDuration(int secs) {
    final m = secs ~/ 60;
    final s = (secs % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final cachedThumb = MessageBubble._previewBytesCache[widget.cacheKey];
    final effectiveDuration = widget.durationSecs > 0
        ? widget.durationSecs
        : (MessageBubble._extractedDurationCache[widget.cacheKey] ?? 0);
    final thumbUrl = widget.videoUrl.startsWith('http')
        ? '${widget.videoUrl}.thumb.jpg'
        : null;

    if (cachedThumb == null && thumbUrl == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _triggerFallbackExtraction();
      });
    }

    return GestureDetector(
      onTap: widget.onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: SizedBox(
          width: 244,
          height: 220,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (cachedThumb != null)
                Image.memory(
                  cachedThumb,
                  fit: BoxFit.cover,
                  cacheWidth: 560,
                  gaplessPlayback: true,
                )
              else if (thumbUrl != null)
                Image.network(
                  thumbUrl,
                  fit: BoxFit.cover,
                  cacheWidth: 560,
                  gaplessPlayback: true,
                  errorBuilder: (_, __, ___) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      _triggerFallbackExtraction();
                    });
                    return Container(color: const Color(0xFF1A1C20));
                  },
                )
              else
                Container(color: const Color(0xFF1A1C20)),
              Container(color: Colors.black.withValues(alpha: 0.14)),
              Center(
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: const BoxDecoration(
                    color: Colors.black54,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: 34,
                  ),
                ),
              ),
              Positioned(
                left: 8,
                bottom: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.videocam_rounded,
                        size: 14,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        effectiveDuration > 0
                            ? _formatDuration(effectiveDuration)
                            : 'Video',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
