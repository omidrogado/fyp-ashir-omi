import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import '../../core/constants/app_constants.dart';
import '../../core/services/local_db_service.dart';
import '../../core/services/notification_service.dart';
import '../../core/services/push_service.dart';
import '../../core/services/sound_service.dart';
import '../../core/services/supabase_service.dart';
import 'models/call_record.dart';

enum CallPhase { idle, calling, ringing, connecting, connected, failed, ended }

class IncomingCallInvite {
  const IncomingCallInvite({
    required this.callId,
    required this.callerId,
    required this.callerName,
    this.callerAvatarUrl,
  });

  final String callId;
  final String callerId;
  final String callerName;
  final String? callerAvatarUrl;
}

/// Manages 1-to-1 WebRTC video calls with Supabase signaling (SRDS LFR-015).
class CallService extends ChangeNotifier {
  CallService(this._db);

  final LocalDbService _db;

  RTCPeerConnection? _pc;
  MediaStream? _localStream;
  MediaStream? _remoteFallbackStream;
  final RTCVideoRenderer localRenderer = RTCVideoRenderer();
  final RTCVideoRenderer remoteRenderer = RTCVideoRenderer();

  CallPhase _phase = CallPhase.idle;
  bool _muted = false;
  bool _cameraEnabled = true;
  bool _renderersReady = false;
  bool _remoteDescriptionSet = false;
  bool _hasRemoteVideo = false;
  final List<RTCIceCandidate> _pendingRemoteCandidates = [];

  DateTime? _connectedAt;
  String? _activeCallId;
  String? _ringingCallId;
  String? _peerId;
  String? _peerName;
  String? _peerAvatarUrl;
  CallDirection _direction = CallDirection.outgoing;
  String? _error;
  Timer? _iceTimeoutTimer;

  StreamSubscription<List<Map<String, dynamic>>>? _incomingSub;
  StreamSubscription<List<Map<String, dynamic>>>? _signalSub;
  StreamSubscription<List<Map<String, dynamic>>>? _callStatusSub;

  final _incomingController = StreamController<IncomingCallInvite>.broadcast();
  final _ringCancelledController = StreamController<String>.broadcast();
  Stream<IncomingCallInvite> get incomingCalls => _incomingController.stream;
  Stream<String> get ringingCancelled => _ringCancelledController.stream;

  CallPhase get phase => _phase;
  bool get isMuted => _muted;
  bool get isCameraEnabled => _cameraEnabled;
  bool get hasRemoteVideo => _hasRemoteVideo;
  String? get peerId => _peerId;
  String? get peerName => _peerName;
  String? get peerAvatarUrl => _peerAvatarUrl;
  String? get error => _error;

  Future<String?> resolvePeerAvatarUrl(String peerId) async {
    if (peerId.isEmpty) return null;
    try {
      final cached = await _db.getPeerAvatarUrl(peerId);
      if (cached != null && cached.isNotEmpty) return cached;
    } catch (_) {}
    if (!SupabaseService.isReady) return null;
    try {
      final row = await SupabaseService.client
          .from('profiles')
          .select('avatar_url')
          .eq('id', peerId)
          .maybeSingle();
      final url = row?['avatar_url'] as String?;
      return (url == null || url.isEmpty) ? null : url;
    } catch (_) {
      return null;
    }
  }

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
    final seenCallIds = <String>{};

    _incomingSub = SupabaseService.client
        .from('calls')
        .stream(primaryKey: ['id'])
        .eq('callee_id', myUserId)
        .listen((rows) async {
          for (final row in rows) {
            final callId = row['id'] as String;
            final status = row['status'] as String?;

            if ((status == 'calling' || status == 'ringing') &&
                _phase == CallPhase.idle &&
                seenCallIds.add(callId)) {
              // Ignore stale call rows older than 2 minutes from earlier sessions.
              final created = DateTime.tryParse(row['created_at'] as String? ?? '');
              if (created != null &&
                  DateTime.now().toUtc().difference(created).inSeconds.abs() > 120) {
                continue;
              }

              if (status == 'calling') {
                SupabaseService.client
                    .from('calls')
                    .update({'status': 'ringing'})
                    .eq('id', callId)
                    .eq('status', 'calling')
                    .then((_) {}, onError: (_) {});
              }

              _ringingCallId = callId;
              final callerId = row['caller_id'] as String;
              final callerName =
                  (row['caller_name'] as String?) ?? 'Lafzio User';
              final avatarUrl = await resolvePeerAvatarUrl(callerId);
              if (_phase != CallPhase.idle) continue;
              SoundService.startRingtone();
              NotificationService.instance.showIncomingCall(
                callerName: callerName,
                callId: callId,
                avatarUrl: avatarUrl,
              );
              _incomingController.add(
                IncomingCallInvite(
                  callId: callId,
                  callerId: callerId,
                  callerName: callerName,
                  callerAvatarUrl: avatarUrl,
                ),
              );
            } else if ((status == 'ended' || status == 'declined') &&
                (_ringingCallId == callId || _phase == CallPhase.idle)) {
              if (_ringingCallId == callId) {
                _ringingCallId = null;
                SoundService.stopRingtone();
              }
              NotificationService.instance.cancelIncomingCall(callId: callId);
              _ringCancelledController.add(callId);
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
    try {
      await initRenderers();
      _resetFlags();
      _peerId = peerId;
      _peerName = peerName;
      _peerAvatarUrl = await resolvePeerAvatarUrl(peerId);
      _direction = CallDirection.outgoing;
      _phase = CallPhase.calling;
      notifyListeners();

      final callId = '${DateTime.now().microsecondsSinceEpoch}_$myUserId';
      _activeCallId = callId;

      await _openLocalMedia();
      await _createPeerConnection(myUserId: myUserId, callId: callId);

      if (!SupabaseService.isReady) {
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
        'status': 'calling',
      });

      unawaited(
        PushService.instance.sendPush(
          recipientId: peerId,
          type: 'call',
          data: {
            'call_id': callId,
            'caller_id': myUserId,
            'caller_name': myName,
          },
        ),
      );

      // Bail out cleanly if user pressed End while awaiting Supabase insert.
      if (_activeCallId != callId) return;

      _subscribeCallSignals(callId: callId, myUserId: myUserId, isCaller: true);
      _subscribeCallStatus(callId);

      final offer = await _pc!.createOffer({
        'offerToReceiveAudio': true,
        'offerToReceiveVideo': true,
      });
      if (_activeCallId != callId || _pc == null) return;
      await _pc!.setLocalDescription(offer);
      await _sendSignal(
        callId: callId,
        senderId: myUserId,
        type: 'offer',
        payload: {'sdp': offer.sdp, 'type': offer.type},
      );
    } catch (e) {
      _error = 'Could not start call: $e';
      _phase = CallPhase.failed;
      notifyListeners();
    }
  }

  Future<void> acceptIncomingCall({
    required IncomingCallInvite invite,
    required String myUserId,
  }) async {
    try {
      _ringingCallId = null;
      _activeCallId = invite.callId;
      _peerId = invite.callerId;
      _peerName = invite.callerName;
      _peerAvatarUrl = invite.callerAvatarUrl;
      _direction = CallDirection.incoming;
      _phase = CallPhase.connecting;
      notifyListeners();
      if (_peerAvatarUrl == null && invite.callerId.isNotEmpty) {
        unawaited(
          resolvePeerAvatarUrl(invite.callerId).then((url) {
            if (url != null && _peerId == invite.callerId) {
              _peerAvatarUrl = url;
              notifyListeners();
            }
          }),
        );
      }
      await SoundService.stopRingtone();
      await NotificationService.instance.cancelIncomingCall(
        callId: invite.callId,
      );
      await initRenderers();
      _resetFlags();
      _activeCallId = invite.callId;
      _peerId = invite.callerId;
      _peerName = invite.callerName;
      _peerAvatarUrl = invite.callerAvatarUrl;
      _direction = CallDirection.incoming;
      _phase = CallPhase.connecting;
      notifyListeners();
      if (_peerAvatarUrl == null && invite.callerId.isNotEmpty) {
        unawaited(
          resolvePeerAvatarUrl(invite.callerId).then((url) {
            if (url != null && _peerId == invite.callerId) {
              _peerAvatarUrl = url;
              notifyListeners();
            }
          }),
        );
      }

      await _openLocalMedia();
      await _createPeerConnection(myUserId: myUserId, callId: invite.callId);

      if (_activeCallId != invite.callId) return;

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
        _startIceTimeoutCheck();
      }
    } catch (e) {
      _error = 'Could not answer call: $e';
      _phase = CallPhase.failed;
      notifyListeners();
    }
  }

  Future<void> declineIncomingCall(String callId) async {
    _ringingCallId = null;
    await SoundService.stopRingtone();
    await NotificationService.instance.cancelIncomingCall(callId: callId);
    if (SupabaseService.isReady) {
      try {
        await SupabaseService.client
            .from('calls')
            .update({'status': 'declined'})
            .eq('id', callId);
      } catch (_) {}
    }
    try {
      await _db.insertCall(
        CallRecord(
          id: callId,
          peerId: _peerId ?? '',
          peerName: _peerName ?? 'Unknown',
          direction: CallDirection.missed,
          startedAt: DateTime.now(),
        ),
      );
    } catch (_) {}
  }

  Future<void> endCall() async {
    final callId = _activeCallId;
    final peerId = _peerId;
    final peerName = _peerName;
    final direction = _direction;
    final connectedAt = _connectedAt;
    final duration = connectedAt != null
        ? DateTime.now().difference(connectedAt)
        : Duration.zero;

    // Clear active call ID first so any in-flight setup aborts immediately.
    _activeCallId = null;
    await _teardown();

    if (callId != null && SupabaseService.isReady) {
      if (direction == CallDirection.outgoing &&
          connectedAt == null &&
          peerId != null &&
          peerId.isNotEmpty) {
        unawaited(
          PushService.instance.sendPush(
            recipientId: peerId,
            type: 'call_ended',
            data: {'call_id': callId},
          ),
        );
      }
      try {
        await SupabaseService.client
            .from('calls')
            .update({'status': 'ended'})
            .eq('id', callId);
      } catch (_) {}
    }

    if (callId != null && peerName != null) {
      try {
        await _db.insertCall(
          CallRecord(
            id: callId,
            peerId: peerId ?? '',
            peerName: peerName,
            direction: direction,
            startedAt: connectedAt ?? DateTime.now(),
            duration: duration,
            paletteIndex: (peerId ?? '').hashCode.abs(),
          ),
        );
      } catch (_) {}
    }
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
      'video': {
        'facingMode': 'user',
        'width': {'ideal': 640},
        'height': {'ideal': 480},
        'frameRate': {'ideal': 24},
      },
    });
    localRenderer.srcObject = _localStream;
    notifyListeners();
  }

  Future<void> _createPeerConnection({
    required String myUserId,
    required String callId,
  }) async {
    final iceServers = <Map<String, dynamic>>[
      {'urls': 'stun:stun.l.google.com:19302'},
      {'urls': 'stun:stun1.l.google.com:19302'},
      if (AppConstants.turnUrl.isNotEmpty)
        for (final url in AppConstants.turnUrl
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty))
          {
            'urls': url,
            'username': AppConstants.turnUsername,
            'credential': AppConstants.turnPassword,
          },
    ];

    _pc = await createPeerConnection({
      'iceServers': iceServers,
      'sdpSemantics': 'unified-plan',
    });

    for (final track in _localStream?.getTracks() ?? <MediaStreamTrack>[]) {
      await _pc!.addTrack(track, _localStream!);
    }

    _pc!.onTrack = (RTCTrackEvent event) async {
      if (event.streams.isNotEmpty) {
        remoteRenderer.srcObject = event.streams.first;
      } else {
        _remoteFallbackStream ??= await createLocalMediaStream('remote_stream');
        await _remoteFallbackStream!.addTrack(event.track);
        remoteRenderer.srcObject = _remoteFallbackStream;
      }
      if (event.track.kind == 'video') {
        _hasRemoteVideo = true;
      }
      notifyListeners();
    };

    _pc!.onIceConnectionState = (RTCIceConnectionState state) {
      if (state == RTCIceConnectionState.RTCIceConnectionStateConnected ||
          state == RTCIceConnectionState.RTCIceConnectionStateCompleted) {
        _iceTimeoutTimer?.cancel();
        _error = null;
        if (_phase != CallPhase.connected) {
          _phase = CallPhase.connected;
          _connectedAt ??= DateTime.now();
          Helper.setSpeakerphoneOn(true);
        }
        notifyListeners();
      } else if (state == RTCIceConnectionState.RTCIceConnectionStateFailed) {
        _iceTimeoutTimer?.cancel();
        _phase = CallPhase.failed;
        _error = AppConstants.turnUrl.isEmpty
            ? 'Network blocked peer-to-peer video. Both phones need same Wi-Fi without AP isolation, or a TURN server.'
            : 'Video connection failed. Check network and try again.';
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
        .order('id', ascending: true)
        .listen((rows) async {
          for (final row in rows) {
            try {
              final id = row['id'].toString();
              if (processed.contains(id)) continue;
              if (row['sender_id'] == myUserId) continue;
              processed.add(id);

              final pc = _pc;
              if (pc == null) return;

              final type = row['type'] as String?;
              final payload = row['payload'] as Map<String, dynamic>? ?? {};

              if (type == 'offer' && !isCaller) {
                await pc.setRemoteDescription(
                  RTCSessionDescription(
                    payload['sdp'] as String?,
                    payload['type'] as String?,
                  ),
                );
                _remoteDescriptionSet = true;
                await _flushPendingCandidates();

                final answer = await pc.createAnswer({
                  'offerToReceiveAudio': true,
                  'offerToReceiveVideo': true,
                });
                await pc.setLocalDescription(answer);
                await _sendSignal(
                  callId: callId,
                  senderId: myUserId,
                  type: 'answer',
                  payload: {'sdp': answer.sdp, 'type': answer.type},
                );
              } else if (type == 'answer' && isCaller) {
                await pc.setRemoteDescription(
                  RTCSessionDescription(
                    payload['sdp'] as String?,
                    payload['type'] as String?,
                  ),
                );
                _remoteDescriptionSet = true;
                await _flushPendingCandidates();
                if (_phase != CallPhase.connected) {
                  _phase = CallPhase.connecting;
                  _startIceTimeoutCheck();
                  notifyListeners();
                }
              } else if (type == 'ice') {
                final candidate = RTCIceCandidate(
                  payload['candidate'] as String?,
                  payload['sdpMid'] as String?,
                  (payload['sdpMLineIndex'] as num?)?.toInt(),
                );
                if (_remoteDescriptionSet) {
                  await pc.addCandidate(candidate);
                } else {
                  _pendingRemoteCandidates.add(candidate);
                }
              }
            } catch (e) {
              debugPrint('Call signal error: $e');
            }
          }
        });
  }

  Future<void> _flushPendingCandidates() async {
    if (_pc == null || _pendingRemoteCandidates.isEmpty) return;
    final list = List<RTCIceCandidate>.from(_pendingRemoteCandidates);
    _pendingRemoteCandidates.clear();
    for (final c in list) {
      try {
        await _pc?.addCandidate(c);
      } catch (_) {}
    }
  }

  void _startIceTimeoutCheck() {
    _iceTimeoutTimer?.cancel();
    _iceTimeoutTimer = Timer(const Duration(seconds: 15), () {
      if (_phase == CallPhase.connecting) {
        _error = AppConstants.turnUrl.isEmpty
            ? 'Still connecting… If phones are on different Wi-Fi/4G, add a free TURN server in .env.'
            : 'Connection taking longer than expected…';
        notifyListeners();
      }
    });
  }

  void _subscribeCallStatus(String callId) {
    _callStatusSub?.cancel();
    _callStatusSub = SupabaseService.client
        .from('calls')
        .stream(primaryKey: ['id'])
        .eq('id', callId)
        .listen((rows) async {
          if (rows.isEmpty) return;
          final status = rows.first['status'] as String?;
          if (status == 'ringing' && _phase == CallPhase.calling) {
            _phase = CallPhase.ringing;
            notifyListeners();
          } else if (status == 'accepted' &&
              (_phase == CallPhase.calling || _phase == CallPhase.ringing)) {
            _phase = CallPhase.connecting;
            _startIceTimeoutCheck();
            notifyListeners();
          } else if (status == 'declined' || status == 'ended') {
            _activeCallId = null;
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
    try {
      await SupabaseService.client.from('call_signals').insert({
        'call_id': callId,
        'sender_id': senderId,
        'type': type,
        'payload': payload,
      });
    } catch (e) {
      debugPrint('Send signal error: $e');
    }
  }

  Future<void> _teardown() async {
    _iceTimeoutTimer?.cancel();
    _ringingCallId = null;
    try {
      await SoundService.stopRingtone();
    } catch (_) {}
    try {
      await NotificationService.instance.cancelIncomingCall();
    } catch (_) {}
    try {
      await _signalSub?.cancel();
      await _callStatusSub?.cancel();
    } catch (_) {}
    _signalSub = null;
    _callStatusSub = null;

    // Detach renderers before disposing native streams to avoid Android deadlock.
    localRenderer.srcObject = null;
    remoteRenderer.srcObject = null;

    try {
      await _localStream?.dispose();
    } catch (_) {}
    _localStream = null;
    try {
      await _remoteFallbackStream?.dispose();
    } catch (_) {}
    _remoteFallbackStream = null;

    try {
      await _pc?.close();
    } catch (_) {}
    _pc = null;

    _activeCallId = null;
    _connectedAt = null;
    _remoteDescriptionSet = false;
    _hasRemoteVideo = false;
    _pendingRemoteCandidates.clear();
    _phase = CallPhase.ended;
    notifyListeners();
    _phase = CallPhase.idle;
  }

  void _resetFlags() {
    _iceTimeoutTimer?.cancel();
    _muted = false;
    _cameraEnabled = true;
    _remoteDescriptionSet = false;
    _hasRemoteVideo = false;
    _pendingRemoteCandidates.clear();
    _error = null;
    _connectedAt = null;
  }

  @override
  void dispose() {
    _iceTimeoutTimer?.cancel();
    _incomingSub?.cancel();
    _signalSub?.cancel();
    _callStatusSub?.cancel();
    _incomingController.close();
    _ringCancelledController.close();
    localRenderer.dispose();
    remoteRenderer.dispose();
    super.dispose();
  }
}
