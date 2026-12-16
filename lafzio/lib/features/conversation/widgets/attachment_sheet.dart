import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:photo_manager/photo_manager.dart';
import '../../../core/theme/app_colors.dart';
import '../models/message.dart';

class PickedAttachment {
  const PickedAttachment({
    required this.mediaType,
    required this.bytes,
    required this.fileName,
    this.caption = '',
    this.localFilePath,
    this.thumbnailBytes,
    this.durationSecs = 0,
  });

  final MessageMediaType mediaType;
  final Uint8List bytes;
  final String fileName;
  final String caption;
  final String? localFilePath;
  final Uint8List? thumbnailBytes;
  final int durationSecs;
}

@visibleForTesting
class DebugGalleryItem {
  const DebugGalleryItem({
    required this.id,
    required this.bytes,
    this.isVideo = false,
    this.durationSecs = 0,
  });

  final String id;
  final Uint8List bytes;
  final bool isVideo;
  final int durationSecs;
}

/// WhatsApp-style draggable attachment sheet with 3 action tiles (Gallery,
/// Camera, Document), scrollable Recents gallery grid, numbered group
/// multi-selection (1, 2, 3...), and a bottom caption + Send bar.
class AttachmentSheet extends StatefulWidget {
  const AttachmentSheet({
    super.key,
    required this.onPicked,
    this.debugGalleryItems,
  });

  final void Function(List<PickedAttachment> attachments) onPicked;
  @visibleForTesting
  final List<DebugGalleryItem>? debugGalleryItems;

  static Future<void> show(
    BuildContext context, {
    required void Function(List<PickedAttachment> attachments) onPicked,
    List<DebugGalleryItem>? debugGalleryItems,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AttachmentSheet(
        onPicked: onPicked,
        debugGalleryItems: debugGalleryItems,
      ),
    );
  }

  @override
  State<AttachmentSheet> createState() => _AttachmentSheetState();
}

class _AttachmentSheetState extends State<AttachmentSheet> {
  static const _mediaChannel = MethodChannel('com.lafzio.media');
  static const int _pageSize = 28;

  final DraggableScrollableController _sheetCtrl =
      DraggableScrollableController();
  final ImagePicker _imagePicker = ImagePicker();
  final TextEditingController _captionCtrl = TextEditingController();
  final Map<String, Uint8List> _thumbCache = {};
  final Map<String, Future<Uint8List?>> _thumbFutures = {};

  List<AssetPathEntity> _albums = [];
  AssetPathEntity? _selectedAlbum;
  List<AssetEntity> _assets = [];
  final List<String> _selectedIds = [];
  bool _loadingGallery = true;
  bool _hasAccess = false;
  bool _loadingMore = false;
  bool _hasMore = true;
  int _page = 0;
  bool _isExpanded = false;
  bool _preparingBatch = false;

  bool get _isMobile =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  @override
  void initState() {
    super.initState();
    _sheetCtrl.addListener(_onSheetExtentChanged);
    final debugItems = widget.debugGalleryItems;
    if (debugItems != null) {
      for (final item in debugItems) {
        _thumbCache[item.id] = item.bytes;
      }
      _hasAccess = true;
      _loadingGallery = false;
    } else {
      _loadInitialGallery();
    }
  }

  @override
  void dispose() {
    _sheetCtrl.removeListener(_onSheetExtentChanged);
    _sheetCtrl.dispose();
    _captionCtrl.dispose();
    super.dispose();
  }

  void _onSheetExtentChanged() {
    final expanded = _sheetCtrl.isAttached && _sheetCtrl.size >= 0.78;
    if (expanded != _isExpanded && mounted) {
      setState(() => _isExpanded = expanded);
    }
  }

  Future<void> _loadInitialGallery() async {
    if (!_isMobile) {
      if (mounted) setState(() => _loadingGallery = false);
      return;
    }
    try {
      final perm = await PhotoManager.requestPermissionExtend();
      if (!mounted) return;
      if (!perm.hasAccess) {
        setState(() {
          _hasAccess = false;
          _loadingGallery = false;
        });
        return;
      }
      final albums = await PhotoManager.getAssetPathList(
        type: RequestType.common,
        filterOption: FilterOptionGroup(
          orders: [
            const OrderOption(type: OrderOptionType.createDate, asc: false),
          ],
        ),
      );
      if (!mounted) return;
      _albums = albums;
      _selectedAlbum = albums.isNotEmpty ? albums.first : null;
      _hasAccess = true;
      await _loadAlbumPage(reset: true);
    } catch (_) {
      if (mounted) setState(() => _loadingGallery = false);
    }
  }

  Future<void> _loadAlbumPage({required bool reset}) async {
    final album = _selectedAlbum;
    if (album == null) {
      if (mounted) {
        setState(() {
          _assets = [];
          _hasMore = false;
          _loadingGallery = false;
        });
      }
      return;
    }
    if (reset) {
      _page = 0;
      _hasMore = true;
    }
    if (!_hasMore || _loadingMore) return;
    _loadingMore = true;
    try {
      final items = await album.getAssetListPaged(page: _page, size: _pageSize);
      if (!mounted) return;
      setState(() {
        if (reset) {
          _assets = items;
          _thumbFutures.clear();
        } else {
          _assets = [..._assets, ...items];
        }
        _page++;
        _hasMore = items.length == _pageSize;
        _loadingGallery = false;
      });
    } finally {
      _loadingMore = false;
    }
  }

  Future<Uint8List?> _getThumbFuture(AssetEntity asset) {
    return _thumbFutures[asset.id] ??= _fetchThumb(asset);
  }

  Future<Uint8List?> _fetchThumb(AssetEntity asset) async {
    final cached = _thumbCache[asset.id];
    if (cached != null) return cached;
    final bytes = await asset.thumbnailDataWithSize(
      const ThumbnailSize.square(180),
      quality: 70,
    );
    if (bytes != null) {
      if (_thumbCache.length > 200) {
        _thumbCache.remove(_thumbCache.keys.first);
      }
      _thumbCache[asset.id] = bytes;
    }
    return bytes;
  }

  Future<(Uint8List?, int)> _extractVideoMeta(String path) async {
    if (!_isMobile) return (null, 0);
    try {
      final raw = await _mediaChannel
          .invokeMapMethod<Object?, Object?>('extractVideoInfo', {'path': path});
      if (raw == null) return (null, 0);
      final thumb = raw['thumb'];
      final dur = (raw['duration_secs'] as num?)?.toInt() ?? 0;
      return (thumb is Uint8List && thumb.isNotEmpty ? thumb : null, dur);
    } catch (_) {
      return (null, 0);
    }
  }

  Future<void> _pickSystemGallery() async {
    try {
      final pickedList = await _imagePicker.pickMultipleMedia(
        maxWidth: 1280,
        imageQuality: 82,
      );
      if (pickedList.isEmpty || !mounted) return;

      final built = <PickedAttachment>[];
      for (int i = 0; i < pickedList.length; i++) {
        final picked = pickedList[i];
        final bytes = await picked.readAsBytes();
        final lower = picked.name.toLowerCase();
        final isVideo = lower.endsWith('.mp4') ||
            lower.endsWith('.mov') ||
            lower.endsWith('.mkv') ||
            lower.endsWith('.webm');
        Uint8List? thumb;
        int dur = 0;
        if (isVideo) {
          (thumb, dur) = await _extractVideoMeta(picked.path);
        }
        built.add(
          PickedAttachment(
            mediaType: isVideo ? MessageMediaType.video : MessageMediaType.image,
            bytes: bytes,
            fileName: picked.name,
            localFilePath: picked.path,
            thumbnailBytes: thumb,
            durationSecs: dur,
          ),
        );
      }
      if (!mounted) return;
      if (built.length == 1) {
        await _confirmSingleAndSend(built.first);
      } else {
        Navigator.of(context).pop();
        widget.onPicked(built);
      }
    } catch (_) {}
  }

  Future<void> _pickCamera() async {
    try {
      final photo = await _imagePicker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1440,
        imageQuality: 82,
      );
      if (photo == null || !mounted) return;
      final bytes = await photo.readAsBytes();
      if (!mounted) return;
      await _confirmSingleAndSend(
        PickedAttachment(
          mediaType: MessageMediaType.image,
          bytes: bytes,
          fileName: photo.name,
          localFilePath: photo.path,
        ),
      );
    } catch (_) {}
  }

  Future<void> _pickDocument() async {
    try {
      final files = await FilePicker.pickFiles();
      if (files.isEmpty || !mounted) return;
      final out = <PickedAttachment>[];
      for (final f in files) {
        final bytes = await f.readAsBytes();
        out.add(
          PickedAttachment(
            mediaType: MessageMediaType.document,
            bytes: bytes,
            fileName: f.name,
            localFilePath: f.path,
          ),
        );
      }
      if (out.isEmpty || !mounted) return;
      Navigator.of(context).pop();
      widget.onPicked(out);
    } catch (_) {}
  }

  void _toggleSelection(String id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
    });
  }

  Future<void> _sendSelectedGroup() async {
    if (_selectedIds.isEmpty || _preparingBatch) return;
    setState(() => _preparingBatch = true);
    try {
      final caption = _captionCtrl.text.trim();
      final out = <PickedAttachment>[];
      final debugItems = widget.debugGalleryItems;

      if (debugItems != null) {
        final byId = {for (final item in debugItems) item.id: item};
        for (int i = 0; i < _selectedIds.length; i++) {
          final item = byId[_selectedIds[i]];
          if (item == null) continue;
          final isLast = i == _selectedIds.length - 1;
          out.add(
            PickedAttachment(
              mediaType:
                  item.isVideo ? MessageMediaType.video : MessageMediaType.image,
              bytes: item.bytes,
              fileName:
                  item.isVideo ? 'video_${item.id}.mp4' : 'photo_${item.id}.jpg',
              caption: isLast ? caption : '',
              thumbnailBytes: item.isVideo ? item.bytes : null,
              durationSecs: item.durationSecs,
            ),
          );
        }
      } else {
        final byId = {for (final a in _assets) a.id: a};
        for (int i = 0; i < _selectedIds.length; i++) {
          final asset = byId[_selectedIds[i]];
          if (asset == null) continue;
          final attachment = await _buildAssetAttachment(
            asset,
            caption: i == _selectedIds.length - 1 ? caption : '',
          );
          if (attachment != null) out.add(attachment);
        }
      }

      if (!mounted || out.isEmpty) return;
      Navigator.of(context).pop();
      widget.onPicked(out);
    } finally {
      if (mounted) setState(() => _preparingBatch = false);
    }
  }

  Future<PickedAttachment?> _buildAssetAttachment(
    AssetEntity asset, {
    required String caption,
  }) async {
    try {
      final isVideo = asset.type == AssetType.video;
      Uint8List? bytes;
      String? localPath;

      if (!isVideo) {
        bytes = await asset.thumbnailDataWithSize(
          const ThumbnailSize(1280, 1280),
          quality: 82,
        );
      }
      if (bytes == null) {
        final file = await asset.file;
        if (file == null) return null;
        localPath = file.path;
        bytes = await file.readAsBytes();
      }
      Uint8List? thumbBytes;
      int dur = 0;
      if (isVideo) {
        dur = asset.duration;
        thumbBytes = _thumbCache[asset.id] ??
            await asset.thumbnailDataWithSize(
              const ThumbnailSize(540, 540),
              quality: 80,
            );
      }
      final name = asset.title ??
          (isVideo ? 'video_${asset.id}.mp4' : 'photo_${asset.id}.jpg');
      return PickedAttachment(
        mediaType: isVideo ? MessageMediaType.video : MessageMediaType.image,
        bytes: bytes,
        fileName: name,
        caption: caption,
        localFilePath: localPath,
        thumbnailBytes: thumbBytes,
        durationSecs: dur,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _confirmSingleAndSend(PickedAttachment attachment) async {
    final captionCtrl = TextEditingController();
    final send = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final c = ctx.colors;
        final previewBytes = attachment.mediaType == MessageMediaType.video
            ? attachment.thumbnailBytes
            : attachment.bytes;
        return Dialog(
          backgroundColor: c.card,
          insetPadding: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (attachment.mediaType == MessageMediaType.image)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 300),
                      child: Image.memory(
                        attachment.bytes,
                        fit: BoxFit.contain,
                        cacheWidth: 720,
                      ),
                    ),
                  )
                else if (attachment.mediaType == MessageMediaType.video &&
                    previewBytes != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 280),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Image.memory(
                            previewBytes,
                            fit: BoxFit.cover,
                            cacheWidth: 720,
                          ),
                          Container(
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
                          if (attachment.durationSecs > 0)
                            Positioned(
                              left: 10,
                              bottom: 10,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black54,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  _formatVideoDuration(attachment.durationSecs),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 28),
                    child: Column(
                      children: [
                        Icon(
                          Icons.videocam_rounded,
                          size: 56,
                          color: c.accent,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          attachment.fileName,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: c.text,
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 14),
                TextField(
                  controller: captionCtrl,
                  style: TextStyle(color: c.text),
                  decoration: InputDecoration(
                    hintText: 'Add a caption...',
                    hintStyle: TextStyle(color: c.sec),
                    filled: true,
                    fillColor: c.bg,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(20),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(false),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      onPressed: () => Navigator.of(ctx).pop(true),
                      icon: const Icon(Icons.send_rounded, size: 18),
                      label: const Text('Send'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );

    final caption = captionCtrl.text.trim();
    captionCtrl.dispose();
    if (send != true || !mounted) return;
    Navigator.of(context).pop();
    widget.onPicked([
      PickedAttachment(
        mediaType: attachment.mediaType,
        bytes: attachment.bytes,
        fileName: attachment.fileName,
        caption: caption,
        localFilePath: attachment.localFilePath,
        thumbnailBytes: attachment.thumbnailBytes,
        durationSecs: attachment.durationSecs,
      ),
    ]);
  }

  Future<void> _pickAlbum() async {
    if (_albums.isEmpty) return;
    final chosen = await showModalBottomSheet<AssetPathEntity>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final album in _albums)
              ListTile(
                title: Text(album.name),
                trailing: album.id == _selectedAlbum?.id
                    ? Icon(Icons.check_rounded, color: ctx.colors.accent)
                    : null,
                onTap: () => Navigator.of(ctx).pop(album),
              ),
          ],
        ),
      ),
    );
    if (chosen != null && chosen.id != _selectedAlbum?.id && mounted) {
      setState(() {
        _selectedAlbum = chosen;
        _selectedIds.clear();
        _loadingGallery = true;
      });
      await _loadAlbumPage(reset: true);
    }
  }

  String _formatVideoDuration(int secs) {
    final m = secs ~/ 60;
    final s = (secs % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final debugItems = widget.debugGalleryItems;
    final itemCount = debugItems != null ? debugItems.length : _assets.length;
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: keyboardInset),
      child: DraggableScrollableSheet(
        controller: _sheetCtrl,
        initialChildSize: 0.62,
        minChildSize: 0.42,
        maxChildSize: 0.94,
        expand: false,
        builder: (context, scrollController) {
          final headerBar = _RecentsHeaderBar(
            bg: c.bgGrouped,
            textColor: c.text,
            albumName: _selectedAlbum?.name ?? 'Recents',
            showClose: _isExpanded,
            onClose: () => Navigator.of(context).pop(),
            onPickAlbum: _pickAlbum,
          );

          return Container(
            decoration: BoxDecoration(
              color: c.bgGrouped,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(26)),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                Expanded(
                  child: Stack(
                    children: [
                      NotificationListener<ScrollNotification>(
                  onNotification: (n) {
                    if (debugItems == null &&
                        n.metrics.pixels >= n.metrics.maxScrollExtent - 320) {
                      _loadAlbumPage(reset: false);
                    }
                    return false;
                  },
                  child: CustomScrollView(
                    controller: scrollController,
                    slivers: [
                      SliverToBoxAdapter(
                        child: Column(
                          children: [
                            const SizedBox(height: 10),
                            Container(
                              width: 40,
                              height: 4,
                              decoration: BoxDecoration(
                                color: c.sep,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                            const SizedBox(height: 16),
                            _buildActionGrid(c),
                            const SizedBox(height: 10),
                            _RecentsHeaderBar(
                              bg: c.bgGrouped,
                              textColor: c.text,
                              albumName: _selectedAlbum?.name ?? 'Recents',
                              showClose: false,
                              onClose: () => Navigator.of(context).pop(),
                              onPickAlbum: _pickAlbum,
                            ),
                          ],
                        ),
                      ),
                      if (_loadingGallery)
                        const SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.all(36),
                            child: Center(child: CircularProgressIndicator()),
                          ),
                        )
                      else if (!_hasAccess || itemCount == 0)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(24, 24, 24, 48),
                            child: Column(
                              children: [
                                Icon(
                                  Icons.photo_library_outlined,
                                  size: 42,
                                  color: c.secFaint,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  _hasAccess
                                      ? 'No recent photos or videos found'
                                      : 'Allow photo access to browse Recents here',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 14, color: c.sec),
                                ),
                                const SizedBox(height: 12),
                                OutlinedButton(
                                  onPressed: _pickSystemGallery,
                                  child: const Text('Browse Gallery'),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        SliverPadding(
                          padding: EdgeInsets.fromLTRB(
                            2,
                            2,
                            2,
                            _selectedIds.isEmpty ? 84 : 16,
                          ),
                          sliver: SliverGrid.builder(
                            itemCount: itemCount,
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 4,
                              crossAxisSpacing: 2,
                              mainAxisSpacing: 2,
                            ),
                            itemBuilder: (_, index) {
                              if (debugItems != null) {
                                final item = debugItems[index];
                                final selIdx = _selectedIds.indexOf(item.id);
                                return RepaintBoundary(
                                  child: GestureDetector(
                                    onTap: () => _toggleSelection(item.id),
                                    child: _buildTileStack(
                                      c,
                                      bytes: item.bytes,
                                      isVideo: item.isVideo,
                                      durationSecs: item.durationSecs,
                                      selectionNumber:
                                          selIdx >= 0 ? selIdx + 1 : null,
                                    ),
                                  ),
                                );
                              }
                              final asset = _assets[index];
                              final memBytes = _thumbCache[asset.id];
                              final selIdx = _selectedIds.indexOf(asset.id);
                              final selNum = selIdx >= 0 ? selIdx + 1 : null;
                              return RepaintBoundary(
                                child: GestureDetector(
                                  onTap: () => _toggleSelection(asset.id),
                                  child: memBytes != null
                                      ? _buildTileStack(
                                          c,
                                          bytes: memBytes,
                                          isVideo:
                                              asset.type == AssetType.video,
                                          durationSecs: asset.duration,
                                          selectionNumber: selNum,
                                        )
                                      : FutureBuilder<Uint8List?>(
                                          future: _getThumbFuture(asset),
                                          builder: (_, snap) => _buildTileStack(
                                            c,
                                            bytes: snap.data,
                                            isVideo:
                                                asset.type == AssetType.video,
                                            durationSecs: asset.duration,
                                            selectionNumber: selNum,
                                          ),
                                        ),
                                ),
                              );
                            },
                          ),
                        ),
                    ],
                  ),
                ),
                if (_isExpanded)
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: headerBar,
                  ),
                if (_selectedIds.isEmpty)
                  Positioned(
                    right: 16,
                    bottom: 20,
                    child: Material(
                      color: c.raised,
                      elevation: 4,
                      borderRadius: BorderRadius.circular(18),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: _pickSystemGallery,
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Icon(
                            Icons.photo_library_outlined,
                            color: c.text,
                            size: 24,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
                if (_selectedIds.isNotEmpty) _buildGroupCaptionBar(c),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildGroupCaptionBar(LafzioColors c) {
    final lastThumb =
        _selectedIds.isNotEmpty ? _thumbCache[_selectedIds.last] : null;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
      decoration: BoxDecoration(
        color: c.bgGrouped,
        border: Border(top: BorderSide(color: c.sep, width: 0.5)),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 44,
              height: 44,
              child: lastThumb != null
                  ? Image.memory(
                      lastThumb,
                      fit: BoxFit.cover,
                      cacheWidth: 120,
                    )
                  : Container(
                      color: c.card,
                      child: Icon(Icons.photo_rounded, color: c.sec),
                    ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Container(
              height: 46,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: c.card,
                borderRadius: BorderRadius.circular(23),
                border: Border.all(color: c.sep, width: 0.5),
              ),
              alignment: Alignment.center,
              child: TextField(
                controller: _captionCtrl,
                style: TextStyle(fontSize: 15, color: c.text),
                decoration: InputDecoration(
                  isCollapsed: true,
                  border: InputBorder.none,
                  hintText: 'Add a caption...',
                  hintStyle: TextStyle(fontSize: 15, color: c.sec),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: _sendSelectedGroup,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: c.accent,
                  ),
                  child: _preparingBatch
                      ? Padding(
                          padding: const EdgeInsets.all(14),
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: c.onAccent,
                          ),
                        )
                      : Icon(
                          Icons.send_rounded,
                          color: c.onAccent,
                          size: 22,
                        ),
                ),
                Positioned(
                  right: -2,
                  top: -4,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 20),
                    height: 20,
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    decoration: BoxDecoration(
                      color: c.bg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: c.sep, width: 0.8),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '${_selectedIds.length}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: c.text,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTileStack(
    LafzioColors c, {
    required Uint8List? bytes,
    required bool isVideo,
    required int durationSecs,
    int? selectionNumber,
  }) {
    final isSelected = selectionNumber != null;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (bytes != null)
          Image.memory(
            bytes,
            fit: BoxFit.cover,
            cacheWidth: 200,
            gaplessPlayback: true,
          )
        else
          Container(color: c.card),
        if (isSelected)
          Container(
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.22),
              border: Border.all(color: c.accent, width: 2.5),
            ),
          ),
        if (isSelected)
          Positioned(
            top: 6,
            right: 6,
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: c.accent,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 1.5),
              ),
              alignment: Alignment.center,
              child: Text(
                '$selectionNumber',
                style: TextStyle(
                  color: c.onAccent,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        if (isVideo)
          Positioned(
            left: 5,
            bottom: 4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.videocam_rounded,
                    size: 12,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 3),
                  Text(
                    _formatVideoDuration(durationSecs),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildActionGrid(LafzioColors c) {
    final items = [
      (
        label: 'Gallery',
        icon: Icons.photo_outlined,
        color: const Color(0xFF0A6CF5),
        onTap: _pickSystemGallery,
      ),
      (
        label: 'Camera',
        icon: Icons.camera_alt_rounded,
        color: const Color(0xFFE91E63),
        onTap: _pickCamera,
      ),
      (
        label: 'Document',
        icon: Icons.description_rounded,
        color: const Color(0xFF6C5CE7),
        onTap: _pickDocument,
      ),
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          for (final item in items)
            Expanded(
              child: _AttachmentOptionTile(
                label: item.label,
                icon: item.icon,
                iconColor: item.color,
                onTap: item.onTap,
              ),
            ),
        ],
      ),
    );
  }
}

class _AttachmentOptionTile extends StatelessWidget {
  const _AttachmentOptionTile({
    required this.label,
    required this.icon,
    required this.iconColor,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color iconColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 68,
              height: 50,
              decoration: BoxDecoration(
                color: c.card,
                borderRadius: BorderRadius.circular(25),
                border: Border.all(color: c.sep, width: 0.5),
              ),
              alignment: Alignment.center,
              child: Icon(icon, size: 24, color: iconColor),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: c.sec,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentsHeaderBar extends StatelessWidget {
  const _RecentsHeaderBar({
    required this.bg,
    required this.textColor,
    required this.albumName,
    required this.showClose,
    required this.onClose,
    required this.onPickAlbum,
  });

  final Color bg;
  final Color textColor;
  final String albumName;
  final bool showClose;
  final VoidCallback onClose;
  final VoidCallback onPickAlbum;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 48,
      color: bg,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          if (showClose)
            IconButton(
              icon: Icon(Icons.close_rounded, color: textColor),
              onPressed: onClose,
            )
          else
            const SizedBox(width: 8),
          Expanded(
            child: InkWell(
              onTap: onPickAlbum,
              borderRadius: BorderRadius.circular(12),
              child: Row(
                mainAxisAlignment: showClose
                    ? MainAxisAlignment.center
                    : MainAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    albumName,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(Icons.arrow_drop_down_rounded, color: textColor),
                ],
              ),
            ),
          ),
          if (showClose) const SizedBox(width: 48),
        ],
      ),
    );
  }
}
