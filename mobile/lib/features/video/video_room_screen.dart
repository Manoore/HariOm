import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hmssdk_flutter/hmssdk_flutter.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/theme/app_theme.dart';

/// What the room screen needs. Built by the consultation / class flows from
/// the backend's 100ms token responses (`backend/video_consultation.py`).
class VideoRoomArgs {
  const VideoRoomArgs({
    required this.authToken,
    required this.userName,
    required this.title,
    this.tickEvery,
    this.onTick,
    this.onLeave,
  });

  final String authToken;
  final String userName;
  final String title;

  /// Optional periodic callback (per-minute billing for consultations).
  /// Return a message to end the call with that message, or null to continue.
  final Duration? tickEvery;
  final Future<String?> Function()? onTick;

  /// Called once when the local user leaves or the call is ended.
  final Future<void> Function(String reason)? onLeave;
}

class VideoRoomScreen extends StatefulWidget {
  const VideoRoomScreen({super.key, required this.args});
  final VideoRoomArgs args;

  @override
  State<VideoRoomScreen> createState() => _VideoRoomScreenState();
}

class _VideoRoomScreenState extends State<VideoRoomScreen>
    implements HMSUpdateListener {
  HMSSDK? _sdk;
  final Map<String, HMSVideoTrack> _videoByPeer = {};
  final Map<String, String> _namesByPeer = {};
  String? _localPeerId;
  bool _joined = false;
  bool _micOn = true;
  bool _camOn = true;
  bool _leaving = false;

  /// Set once cleanup has finished, so the route may close.
  bool _left = false;
  String? _status = 'Connecting…';
  Timer? _ticker;
  final _stopwatch = Stopwatch();

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final perms = await [Permission.camera, Permission.microphone].request();
    if (perms.values.any((p) => !p.isGranted)) {
      setState(() => _status = 'Camera and microphone permission required.');
      return;
    }
    final sdk = HMSSDK();
    _sdk = sdk;
    await sdk.build();
    sdk.addUpdateListener(listener: this);
    await sdk.join(
      config: HMSConfig(
        authToken: widget.args.authToken,
        userName: widget.args.userName,
      ),
    );
  }

  void _startTicker() {
    final every = widget.args.tickEvery;
    final onTick = widget.args.onTick;
    if (every == null || onTick == null) return;
    _ticker = Timer.periodic(every, (_) async {
      final endMessage = await onTick();
      if (endMessage != null && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(endMessage)));
        await _leave('insufficient_balance');
      }
    });
  }

  Future<void> _leave([String reason = 'user_ended']) async {
    if (_leaving) return;
    _leaving = true;
    _ticker?.cancel();
    try {
      await _sdk?.leave();
    } catch (_) {}
    try {
      await widget.args.onLeave?.call(reason);
    } catch (_) {}
    if (!mounted) return;
    // PopScope blocks Back until the call is cleaned up; now allow it and
    // close the screen. `pop` (not `maybePop`) so the scope can't veto it.
    setState(() => _left = true);
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _sdk?.removeUpdateListener(listener: this);
    _sdk?.destroy();
    super.dispose();
  }

  // ---------------------------------------------------------------- UI

  @override
  Widget build(BuildContext context) {
    final tiles = _videoByPeer.entries.toList()
      ..sort((a, b) => a.key == _localPeerId ? 1 : -1);
    return PopScope(
      canPop: _left,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        backgroundColor: AppColors.cosmicBg,
        appBar: AppBar(
          backgroundColor: AppColors.cosmicBg,
          foregroundColor: Colors.white,
          title: Text(
            widget.args.title,
            style: const TextStyle(color: Colors.white),
          ),
          actions: [
            if (_joined)
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Center(child: _Elapsed(stopwatch: _stopwatch)),
              ),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: !_joined || tiles.isEmpty
                  ? Center(
                      child: Text(
                        _status ?? 'Waiting for others to join…',
                        style: const TextStyle(color: Colors.white70),
                        textAlign: TextAlign.center,
                      ),
                    )
                  : GridView.count(
                      crossAxisCount: tiles.length > 2 ? 2 : 1,
                      childAspectRatio: tiles.length > 2 ? 0.75 : 1.2,
                      padding: const EdgeInsets.all(8),
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      children: [
                        for (final t in tiles)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                ColoredBox(
                                  color: AppColors.cosmicSurface,
                                  child: t.value.isMute
                                      ? const Icon(
                                          Icons.videocam_off,
                                          color: Colors.white38,
                                          size: 40,
                                        )
                                      : HMSVideoView(
                                          key: ValueKey(t.value.trackId),
                                          track: t.value,
                                          setMirror: t.key == _localPeerId,
                                        ),
                                ),
                                Positioned(
                                  left: 8,
                                  bottom: 8,
                                  child: Text(
                                    t.key == _localPeerId
                                        ? 'You'
                                        : _namesByPeer[t.key] ?? '',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _RoundButton(
                      icon: _micOn ? Icons.mic : Icons.mic_off,
                      onPressed: () async {
                        await _sdk?.toggleMicMuteState();
                        setState(() => _micOn = !_micOn);
                      },
                    ),
                    _RoundButton(
                      icon: _camOn ? Icons.videocam : Icons.videocam_off,
                      onPressed: () async {
                        await _sdk?.toggleCameraMuteState();
                        setState(() => _camOn = !_camOn);
                      },
                    ),
                    _RoundButton(
                      icon: Icons.cameraswitch,
                      onPressed: () => _sdk?.switchCamera(),
                    ),
                    _RoundButton(
                      icon: Icons.call_end,
                      color: AppColors.danger,
                      onPressed: () => _leave(),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------- HMSUpdateListener

  @override
  void onJoin({required HMSRoom room}) {
    _stopwatch.start();
    for (final p in room.peers ?? const <HMSPeer>[]) {
      _namesByPeer[p.peerId] = p.name;
      if (p.isLocal) _localPeerId = p.peerId;
    }
    setState(() {
      _joined = true;
      _status = null;
    });
    _startTicker();
  }

  @override
  void onPeerUpdate({required HMSPeer peer, required HMSPeerUpdate update}) {
    _namesByPeer[peer.peerId] = peer.name;
    if (peer.isLocal) _localPeerId = peer.peerId;
    if (update == HMSPeerUpdate.peerLeft) {
      setState(() => _videoByPeer.remove(peer.peerId));
    }
  }

  @override
  void onTrackUpdate({
    required HMSTrack track,
    required HMSTrackUpdate trackUpdate,
    required HMSPeer peer,
  }) {
    if (track.kind != HMSTrackKind.kHMSTrackKindVideo ||
        track is! HMSVideoTrack) {
      return;
    }
    if (peer.isLocal) _localPeerId = peer.peerId;
    setState(() {
      if (trackUpdate == HMSTrackUpdate.trackRemoved) {
        _videoByPeer.remove(peer.peerId);
      } else {
        _videoByPeer[peer.peerId] = track;
      }
    });
  }

  @override
  void onHMSError({required HMSException error}) {
    if (!mounted) return;
    setState(() => _status = error.message ?? 'Video error');
  }

  @override
  void onRoomUpdate({required HMSRoom room, required HMSRoomUpdate update}) {}

  @override
  void onMessage({required HMSMessage message}) {}

  @override
  void onUpdateSpeakers({required List<HMSSpeaker> updateSpeakers}) {}

  @override
  void onReconnecting() {
    if (mounted) setState(() => _status = 'Reconnecting…');
  }

  @override
  void onReconnected() {
    if (mounted) setState(() => _status = null);
  }

  @override
  void onRoleChangeRequest({required HMSRoleChangeRequest roleChangeRequest}) {}

  @override
  void onChangeTrackStateRequest({
    required HMSTrackChangeRequest hmsTrackChangeRequest,
  }) {}

  @override
  void onRemovedFromRoom({
    required HMSPeerRemovedFromPeer hmsPeerRemovedFromPeer,
  }) {
    _leave('removed');
  }

  @override
  void onAudioDeviceChanged({
    HMSAudioDevice? currentAudioDevice,
    List<HMSAudioDevice>? availableAudioDevice,
  }) {}

  @override
  void onSessionStoreAvailable({HMSSessionStore? hmsSessionStore}) {}

  @override
  void onPeerListUpdate({
    required List<HMSPeer> addedPeers,
    required List<HMSPeer> removedPeers,
  }) {}
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.onPressed,
    this.color = AppColors.cosmicSurface,
  });
  final IconData icon;
  final VoidCallback onPressed;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return RawMaterialButton(
      onPressed: onPressed,
      fillColor: color,
      shape: const CircleBorder(),
      padding: const EdgeInsets.all(16),
      child: Icon(icon, color: Colors.white),
    );
  }
}

class _Elapsed extends StatefulWidget {
  const _Elapsed({required this.stopwatch});
  final Stopwatch stopwatch;

  @override
  State<_Elapsed> createState() => _ElapsedState();
}

class _ElapsedState extends State<_Elapsed> {
  late final Timer _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _t.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.stopwatch.elapsed;
    final mm = e.inMinutes.toString().padLeft(2, '0');
    final ss = (e.inSeconds % 60).toString().padLeft(2, '0');
    return Text('$mm:$ss', style: const TextStyle(color: Colors.white));
  }
}
