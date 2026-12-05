import 'package:flutter/material.dart';
import '../../../core/services/local_db_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/widgets/app_avatar.dart';
import '../models/call_record.dart';

/// Calls tab showing 1-to-1 video call history (SRDS LFR-015).
class CallsScreen extends StatefulWidget {
  const CallsScreen({
    super.key,
    required this.db,
    required this.onCallPeer,
  });

  final LocalDbService db;
  final void Function(String peerId, String peerName) onCallPeer;

  @override
  State<CallsScreen> createState() => _CallsScreenState();
}

class _CallsScreenState extends State<CallsScreen> {
  List<CallRecord> _calls = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final rows = await widget.db.getCalls();
    if (mounted) {
      setState(() {
        _calls = rows;
        _loading = false;
      });
    }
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
                    final isMissed = call.direction == CallDirection.missed;
                    final label = switch (call.direction) {
                      CallDirection.incoming => 'Incoming video call',
                      CallDirection.outgoing => 'Outgoing video call',
                      CallDirection.missed => 'Missed video call',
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
                      ),
                      title: Text(
                        call.peerName,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: isMissed ? c.danger : c.text,
                        ),
                      ),
                      subtitle: Text(
                        '$label · ${DateFormatter.chatTime(call.startedAt)}',
                        style: TextStyle(fontSize: 13, color: c.sec),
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
