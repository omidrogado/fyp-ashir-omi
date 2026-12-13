import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import '../../../core/services/push_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/glass_container.dart';
import '../../danger_alerts/danger_alert_service.dart';
import '../call_service.dart';
import '../widgets/call_controls.dart';

/// Normal WhatsApp-style 1-to-1 video call screen (no 3D avatars in 30% scope).
/// Keeps on-device danger sound monitoring mandatory during the call (SRDS LFR-020).
class CallScreen extends StatefulWidget {
  const CallScreen({
    super.key,
    required this.callService,
    required this.dangerService,
  });

  final CallService callService;
  final DangerAlertService dangerService;

  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> {
  Timer? _timer;
  Duration _elapsed = Duration.zero;
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    unawaited(PushService.instance.setCallScreenActive(true));
    widget.dangerService.setCallMode(true);
    widget.callService.addListener(_onCallChanged);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (widget.callService.phase == CallPhase.connected && mounted) {
        setState(() => _elapsed += const Duration(seconds: 1));
      }
    });
  }

  void _onCallChanged() {
    if (!_closed &&
        widget.callService.phase == CallPhase.ended &&
        mounted) {
      _closed = true;
      Navigator.of(context).pop();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    widget.callService.removeListener(_onCallChanged);
    widget.dangerService.setCallMode(false);
    unawaited(PushService.instance.setCallScreenActive(false));
    super.dispose();
  }

  void _handleEnd() {
    if (_closed) return;
    _closed = true;
    Navigator.of(context).pop();
    unawaited(widget.callService.endCall());
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleEnd();
      },
      child: ListenableBuilder(
      listenable: widget.callService,
      builder: (context, _) {
        final svc = widget.callService;
        final isConnected = svc.phase == CallPhase.connected;
        final showVideo = isConnected && svc.hasRemoteVideo;
        final statusText = switch (svc.phase) {
          CallPhase.calling => 'Calling…',
          CallPhase.ringing => 'Ringing…',
          CallPhase.connecting => 'Connecting…',
          CallPhase.connected => DateFormatter.duration(_elapsed),
          CallPhase.failed => 'Connection failed',
          _ => 'Connecting…',
        };

        return Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            fit: StackFit.expand,
            children: [
              if (showVideo)
                RTCVideoView(
                  svc.remoteRenderer,
                  objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                )
              else
                Container(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(0, -0.25),
                      radius: 0.9,
                      colors: [c.stage, c.bg],
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AppAvatar(
                        name: svc.peerName ?? 'User',
                        size: 112,
                        paletteIndex: (svc.peerId ?? '').hashCode.abs(),
                        avatarUrl: svc.peerAvatarUrl,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        svc.peerName ?? 'User',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: c.text,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        statusText,
                        style: TextStyle(fontSize: 15, color: c.sec),
                      ),
                      if (svc.error != null) ...[
                        const SizedBox(height: 12),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 32),
                          child: Text(
                            svc.error!,
                            maxLines: 5,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 13, color: c.sec),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

              // Top bar: peer name + local PiP preview
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      GlassContainer(
                        borderRadius: 18,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              svc.peerName ?? 'Video Call',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: c.text,
                              ),
                            ),
                            Text(
                              '$statusText · Safety alerts active',
                              style: TextStyle(fontSize: 12, color: c.sec),
                            ),
                          ],
                        ),
                      ),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          width: 98,
                          height: 136,
                          color: c.card,
                          child: svc.isCameraEnabled
                              ? RTCVideoView(
                                  svc.localRenderer,
                                  mirror: true,
                                  objectFit: RTCVideoViewObjectFit
                                      .RTCVideoViewObjectFitCover,
                                )
                              : Center(
                                  child: Icon(
                                    Icons.videocam_off_outlined,
                                    color: c.sec,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Bottom call controls
              Positioned(
                left: 18,
                right: 18,
                bottom: 34,
                child: CallControls(
                  isMuted: svc.isMuted,
                  isCameraOn: svc.isCameraEnabled,
                  onToggleMute: svc.toggleMute,
                  onToggleCamera: svc.toggleCamera,
                  onSwitchCamera: svc.switchCamera,
                  onEndCall: _handleEnd,
                ),
              ),
            ],
          ),
        );
      },
    ),
    );
  }
}
