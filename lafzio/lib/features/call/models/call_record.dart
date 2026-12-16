enum CallDirection { incoming, outgoing, missed, declined }

class CallRecord {
  const CallRecord({
    required this.id,
    required this.peerId,
    required this.peerName,
    required this.direction,
    required this.startedAt,
    this.duration = Duration.zero,
    this.paletteIndex = 0,
    this.peerAvatarUrl,
  });

  final String id;
  final String peerId;
  final String peerName;
  final CallDirection direction;
  final DateTime startedAt;
  final Duration duration;
  final int paletteIndex;
  final String? peerAvatarUrl;

  Map<String, dynamic> toMap() => {
        'id': id,
        'peer_id': peerId,
        'peer_name': peerName,
        'direction': direction.name,
        'started_at': startedAt.millisecondsSinceEpoch,
        'duration_secs': duration.inSeconds,
        'palette_index': paletteIndex,
        'peer_avatar_url': peerAvatarUrl,
      };

  factory CallRecord.fromMap(Map<String, dynamic> m) => CallRecord(
        id: m['id'] as String,
        peerId: m['peer_id'] as String,
        peerName: m['peer_name'] as String,
        direction: CallDirection.values.firstWhere(
          (d) => d.name == m['direction'],
          orElse: () => CallDirection.outgoing,
        ),
        startedAt: DateTime.fromMillisecondsSinceEpoch(
          (m['started_at'] as num).toInt(),
        ),
        duration: Duration(seconds: (m['duration_secs'] as num?)?.toInt() ?? 0),
        paletteIndex: (m['palette_index'] as num?)?.toInt() ?? 0,
        peerAvatarUrl: m['peer_avatar_url'] as String?,
      );
}
