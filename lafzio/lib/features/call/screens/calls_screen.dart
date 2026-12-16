import 'package:flutter/material.dart';
import '../../../core/services/local_db_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/widgets/app_avatar.dart';
import '../call_service.dart';
import '../models/call_record.dart';

/// Calls tab showing 1-to-1 video call history (SRDS LFR-015).
class CallsScreen extends StatefulWidget {
  const CallsScreen({
    super.key,
    required this.db,
    required this.onCallPeer,
    this.callService,
    this.myUserId,
  });

  final LocalDbService db;
  final void Function(String peerId, String peerName) onCallPeer;
  final CallService? callService;
  final String? myUserId;

  @override
  State<CallsScreen> createState() => _CallsScreenState();
}

class _CallsScreenState extends State<CallsScreen> {
  List<CallRecord> _calls = [];
  bool _loading = true;
  int _lastHistoryVersion = -1;

  @override
  void initState() {
    super.initState();
    _lastHistoryVersion = widget.callService?.historyVersion ?? -1;
    widget.callService?.addListener(_onCallServiceChanged);
    _load();
  }

  @override
  void dispose() {
    widget.callService?.removeListener(_onCallServiceChanged);
    super.dispose();
  }

  void _onCallServiceChanged() {
    final ver = widget.callService?.historyVersion ?? -1;
    if (ver != _lastHistoryVersion) {
      _lastHistoryVersion = ver;
      _loadLocalOnly();
    }
  }

  Future<void> _loadLocalOnly() async {
    final rows = await widget.db.getCalls();
    final hydrated = await _hydrateMissingAvatars(rows);
    if (mounted) {
      setState(() {
        _calls = hydrated;
        _loading = false;
      });
    }
  }

  Future<void> _load() async {
    await _loadLocalOnly();
    final svc = widget.callService;
    final uid = widget.myUserId;
    if (svc != null && uid != null && uid.isNotEmpty) {
      final synced = await svc.syncCallHistory(uid);
      if (mounted) {
        setState(() {
          _calls = synced;
          _loading = false;
        });
      }
    }
  }

  Future<List<CallRecord>> _hydrateMissingAvatars(List<CallRecord> rows) async {
    final cache = <String, String?>{};
    final out = <CallRecord>[];
    for (final r in rows) {
      if ((r.peerAvatarUrl != null && r.peerAvatarUrl!.isNotEmpty) ||
          r.peerId.isEmpty) {
        out.add(r);
        continue;
      }
      final url = cache.containsKey(r.peerId)
          ? cache[r.peerId]
          : (cache[r.peerId] = await widget.db.getPeerAvatarUrl(r.peerId));
      out.add(
        url == null
            ? r
            : CallRecord(
                id: r.id,
                peerId: r.peerId,
                peerName: r.peerName,
                direction: r.direction,
                startedAt: r.startedAt,
                duration: r.duration,
                paletteIndex: r.paletteIndex,
                peerAvatarUrl: url,
              ),
      );
    }
    return out;
  }

  String _formatDuration(Duration d) {
    final secs = d.inSeconds;
    if (secs <= 0) return '';
    final mins = secs ~/ 60;
    final rem = secs % 60;
    if (mins == 0) return ' · ${rem}s';
    return ' · ${mins}m ${rem}s';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: _load,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 24, 18, 12),
                child: Text('Calls', style: AppTextStyles.largeTitle(c.text)),
              ),
            ),
            if (_loading)
              const SliverFillRemaining(
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_calls.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(32, 32, 32, 110),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.videocam_outlined,
                        size: 46,
                        color: c.secFaint,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'No calls yet',
                        style: AppTextStyles.bodyBold(c.text),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Open any chat and tap the camera icon to place a WhatsApp-style video call.',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.secondary(c.sec),
                      ),
                    ],
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.only(bottom: 110),
                sliver: SliverList.builder(
                  itemCount: _calls.length,
                  itemBuilder: (_, i) {
                    final call = _calls[i];
                    final isAlertState = call.direction == CallDirection.missed ||
                        call.direction == CallDirection.declined;
                    final (icon, iconColor, label) = switch (call.direction) {
                      CallDirection.incoming => (
                        Icons.call_received_rounded,
                        c.green,
                        'Incoming',
                      ),
                      CallDirection.outgoing => (
                        Icons.call_made_rounded,
                        c.green,
                        'Outgoing',
                      ),
                      CallDirection.missed => (
                        Icons.call_missed_rounded,
                        c.danger,
                        'Missed',
                      ),
                      CallDirection.declined => (
                        Icons.call_missed_outgoing_rounded,
                        c.danger,
                        'Declined',
                      ),
                    };

                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 4,
                      ),
                      leading: AppAvatar(
                        name: call.peerName,
                        size: 48,
                        paletteIndex: call.paletteIndex,
                        avatarUrl: call.peerAvatarUrl,
                      ),
                      title: Text(
                        call.peerName,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: isAlertState ? c.danger : c.text,
                        ),
                      ),
                      subtitle: Row(
                        children: [
                          Icon(icon, size: 15, color: iconColor),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              '$label · ${DateFormatter.chatTime(call.startedAt)}${_formatDuration(call.duration)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 13, color: c.sec),
                            ),
                          ),
                        ],
                      ),
                      trailing: IconButton(
                        icon: Icon(Icons.videocam_outlined, color: c.accent),
                        onPressed: () {
                          if (call.peerId.isNotEmpty) {
                            widget.onCallPeer(call.peerId, call.peerName);
                          }
                        },
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
