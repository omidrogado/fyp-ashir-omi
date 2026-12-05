import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/constants/app_constants.dart';
import '../../core/services/local_db_service.dart';
import '../../core/services/supabase_service.dart';
import 'models/call_record.dart';

enum CallPhase { idle, calling, ringing, connecting, connected, ended }

class IncomingCallInvite {
  const IncomingCallInvite({
    required this.callId,
    required this.callerId,
    required this.callerName,
  });

  final String callId;
  final String callerId;
  final String callerName;
}

/// Manages 1-to-1 WebRTC video calls with Supabase signaling (SRDS LFR-015).
class CallService extends ChangeNotifier {
  CallService(this._db);

  final LocalDbService _db;

  RTCPeerConnection? _pc;
  MediaStream? _localStream;
  final RTCVideoRenderer localRenderer = RTCVideoRenderer();
  final RTCVideoRenderer remoteRenderer = RTCVideoRenderer();

  CallPhase _phase = CallPhase.idle;
  bool _muted = false;
  bool _cameraEnabled = true;
  bool _renderersReady = false;
  DateTime? _connectedAt;
  String? _activeCallId;
  String? _peerId;
  String? _peerName;
  CallDirection _direction = CallDirection.outgoing;
  String? _error;

  StreamSubscription<List<Map<String, dynamic>>>? _incomingSub;
  StreamSubscription<List<Map<String, dynamic>>>? _signalSub;
  StreamSubscription<List<Map<String, dynamic>>>? _callStatusSub;

  final _incomingController = StreamController<IncomingCallInvite>.broadcast();
  Stream<IncomingCallInvite> get incomingCalls => _incomingController.stream;

  CallPhase get phase => _phase;
  bool get isMuted => _muted;
  bool get isCameraEnabled => _cameraEnabled;
  String? get peerName => _peerName;
  String? get error => _error;

  Future<void> initRenderers() async {
    if (_renderersReady) return;
    await localRenderer.initialize();
    await remoteRenderer.initialize();
    _renderersReady = true;
  }

  /// Listens for incoming call invites addressed to [myUserId].
  void listenForIncomingCalls(String myUserId) {
    _incomingSub?.cancel();
    if (!SupabaseService.isReady) return;

    _incomingSub = SupabaseService.client
        .from('calls')
        .stream(primaryKey: ['id'])
        .eq('callee_id', myUserId)
        .listen((rows) {
          for (final row in rows) {
            if (row['status'] == 'ringing' && _phase == CallPhase.idle) {
              _incomingController.add(
                IncomingCallInvite(
                  callId: row['id'] as String,
                  callerId: row['caller_id'] as String,
                  callerName: (row['caller_name'] as String?) ?? 'Lafzio User',
                ),
              );
            }
          }
        });
  }

  Future<void> startOutgoingCall({
    required String myUserId,
    required String myName,
    required String peerId,
    required String peerName,
  }) async {
    await initRenderers();
    _resetFlags();
    _peerId = peerId;
    _peerName = peerName;
    _direction = CallDirection.outgoing;
    _phase = CallPhase.calling;
    notifyListeners();

    final callId = '${DateTime.now().microsecondsSinceEpoch}_$myUserId';
    _activeCallId = callId;

    await _openLocalMedia();
    await _createPeerConnection(myUserId: myUserId, callId: callId);

    if (!SupabaseService.isReady) {
      // Allows UI & hardware camera preview even before Supabase is configured.
      _error = 'Supabase not configured yet — previewing local camera only.';
      notifyListeners();
      return;
    }

    await SupabaseService.client.from('calls').insert({
      'id': callId,
      'caller_id': myUserId,
      'caller_name': myName,
      'callee_id': peerId,
      'callee_name': peerName,
      'status': 'ringing',
    });

    _subscribeCallSignals(callId: callId, myUserId: myUserId, isCaller: true);
    _subscribeCallStatus(callId);

    final offer = await _pc!.createOffer();
    await _pc!.setLocalDescription(offer);
    await _sendSignal(
      callId: callId,
      senderId: myUserId,
      type: 'offer',
      payload: {'sdp': offer.sdp, 'type': offer.type},
    );
  }

  Future<void> acceptIncomingCall({
    required IncomingCallInvite invite,
    required String myUserId,
  }) async {
    await initRenderers();
    _resetFlags();
    _activeCallId = invite.callId;
    _peerId = invite.callerId;
    _peerName = invite.callerName;
    _direction = CallDirection.incoming;
    _phase = CallPhase.connecting;
    notifyListeners();

    await _openLocalMedia();
    await _createPeerConnection(myUserId: myUserId, callId: invite.callId);

    if (SupabaseService.isReady) {
      await SupabaseService.client
          .from('calls')
          .update({'status': 'accepted'})
          .eq('id', invite.callId);
      _subscribeCallSignals(
        callId: invite.callId,
        myUserId: myUserId,
        isCaller: false,
      );
      _subscribeCallStatus(invite.callId);
    }
  }

  Future<void> declineIncomingCall(String callId) async {
    if (SupabaseService.isReady) {
      await SupabaseService.client
          .from('calls')
          .update({'status': 'declined'})
          .eq('id', callId);
    }
    await _db.insertCall(
      CallRecord(
        id: callId,
        peerId: _peerId ?? '',
        peerName: _peerName ?? 'Unknown',
        direction: CallDirection.missed,
        startedAt: DateTime.now(),
      ),
    );
  }

  Future<void> endCall() async {
    final callId = _activeCallId;
    final duration = _connectedAt != null
        ? DateTime.now().difference(_connectedAt!)
        : Duration.zero;

    if (callId != null && SupabaseService.isReady) {
      try {
        await SupabaseService.client
            .from('calls')
            .update({'status': 'ended'})
            .eq('id', callId);
      } on PostgrestException {
        // Ignore network errors on hangup
      }
    }

    if (callId != null && _peerName != null) {
      await _db.insertCall(
        CallRecord(
          id: callId,
          peerId: _peerId ?? '',
          peerName: _peerName!,
          direction: _direction,
          startedAt: _connectedAt ?? DateTime.now(),
          duration: duration,
          paletteIndex: (_peerId ?? '').hashCode.abs(),
        ),
      );
    }

    await _teardown();
  }

  void toggleMute() {
    _muted = !_muted;
    for (final track in _localStream?.getAudioTracks() ?? <MediaStreamTrack>[]) {
      track.enabled = !_muted;
    }
    notifyListeners();
  }

  void toggleCamera() {
    _cameraEnabled = !_cameraEnabled;
    for (final track in _localStream?.getVideoTracks() ?? <MediaStreamTrack>[]) {
      track.enabled = _cameraEnabled;
    }
    notifyListeners();
  }

  Future<void> switchCamera() async {
    final tracks = _localStream?.getVideoTracks() ?? <MediaStreamTrack>[];
    if (tracks.isNotEmpty) {
      await Helper.switchCamera(tracks.first);
    }
  }

  Future<void> _openLocalMedia() async {
    _localStream = await navigator.mediaDevices.getUserMedia({
      'audio': true,
      'video': {'facingMode': 'user'},
    });
    localRenderer.srcObject = _localStream;
  }

  Future<void> _createPeerConnection({
    required String myUserId,
    required String callId,
  }) async {
    final iceServers = <Map<String, dynamic>>[
      {'urls': 'stun:stun.l.google.com:19302'},
      if (AppConstants.turnUrl.isNotEmpty)
        {
          'urls': AppConstants.turnUrl,
          'username': AppConstants.turnUsername,
          'credential': AppConstants.turnPassword,
        },
    ];

    _pc = await createPeerConnection({'iceServers': iceServers});

    for (final track in _localStream?.getTracks() ?? <MediaStreamTrack>[]) {
      await _pc!.addTrack(track, _localStream!);
    }

    _pc!.onTrack = (RTCTrackEvent event) {
      if (event.streams.isNotEmpty) {
        remoteRenderer.srcObject = event.streams.first;
        if (_phase != CallPhase.connected) {
          _phase = CallPhase.connected;
          _connectedAt = DateTime.now();
        }
        notifyListeners();
      }
    };

    _pc!.onIceCandidate = (RTCIceCandidate candidate) {
      if (candidate.candidate == null || !SupabaseService.isReady) return;
      _sendSignal(
        callId: callId,
        senderId: myUserId,
        type: 'ice',
        payload: {
          'candidate': candidate.candidate,
          'sdpMid': candidate.sdpMid,
          'sdpMLineIndex': candidate.sdpMLineIndex,
        },
      );
    };
  }

  void _subscribeCallSignals({
    required String callId,
    required String myUserId,
    required bool isCaller,
  }) {
    _signalSub?.cancel();
    final processed = <String>{};

    _signalSub = SupabaseService.client
        .from('call_signals')
        .stream(primaryKey: ['id'])
        .eq('call_id', callId)
        .listen((rows) async {
          for (final row in rows) {
            final id = row['id'].toString();
            if (processed.contains(id)) continue;
            if (row['sender_id'] == myUserId) continue;
            processed.add(id);

            final type = row['type'] as String?;
            final payload = row['payload'] as Map<String, dynamic>? ?? {};

            if (type == 'offer' && !isCaller) {
              await _pc?.setRemoteDescription(
                RTCSessionDescription(
                  payload['sdp'] as String?,
                  payload['type'] as String?,
                ),
              );
              final answer = await _pc!.createAnswer();
              await _pc!.setLocalDescription(answer);
              await _sendSignal(
                callId: callId,
                senderId: myUserId,
                type: 'answer',
                payload: {'sdp': answer.sdp, 'type': answer.type},
              );
            } else if (type == 'answer' && isCaller) {
              await _pc?.setRemoteDescription(
                RTCSessionDescription(
                  payload['sdp'] as String?,
                  payload['type'] as String?,
                ),
              );
              _phase = CallPhase.connecting;
              notifyListeners();
            } else if (type == 'ice') {
              await _pc?.addCandidate(
                RTCIceCandidate(
                  payload['candidate'] as String?,
                  payload['sdpMid'] as String?,
                  (payload['sdpMLineIndex'] as num?)?.toInt(),
                ),
              );
            }
          }
        });
  }

  void _subscribeCallStatus(String callId) {
    _callStatusSub?.cancel();
    _callStatusSub = SupabaseService.client
        .from('calls')
        .stream(primaryKey: ['id'])
        .eq('id', callId)
        .listen((rows) {
          if (rows.isEmpty) return;
          final status = rows.first['status'] as String?;
          if (status == 'declined' || status == 'ended') {
            _teardown();
          }
        });
  }

  Future<void> _sendSignal({
    required String callId,
    required String senderId,
    required String type,
    required Map<String, dynamic> payload,
  }) async {
    await SupabaseService.client.from('call_signals').insert({
      'call_id': callId,
      'sender_id': senderId,
      'type': type,
      'payload': payload,
    });
  }

  Future<void> _teardown() async {
    await _signalSub?.cancel();
    await _callStatusSub?.cancel();
    _signalSub = null;
    _callStatusSub = null;

    await _localStream?.dispose();
    _localStream = null;
    localRenderer.srcObject = null;
    remoteRenderer.srcObject = null;

    await _pc?.close();
    _pc = null;

    _activeCallId = null;
    _connectedAt = null;
    _phase = CallPhase.ended;
    notifyListeners();
    _phase = CallPhase.idle;
  }

  void _resetFlags() {
    _muted = false;
    _cameraEnabled = true;
    _error = null;
    _connectedAt = null;
  }

  @override
  void dispose() {
    _incomingSub?.cancel();
    _signalSub?.cancel();
    _callStatusSub?.cancel();
    _incomingController.close();
    localRenderer.dispose();
    remoteRenderer.dispose();
    super.dispose();
  }
}
