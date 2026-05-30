import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'live_stream_bloc.dart';
import 'agora_live_service.dart';
import 'live_widgets.dart';
import 'rtmp_config_sheet.dart';

class HostLiveScreen extends StatefulWidget {
  final String channelName;
  final String token;
  final int uid;

  const HostLiveScreen({
    super.key,
    required this.channelName,
    required this.token,
    required this.uid,
  });

  @override
  State<HostLiveScreen> createState() => _HostLiveScreenState();
}

class _HostLiveScreenState extends State<HostLiveScreen>
    with WidgetsBindingObserver {
  final AgoraLiveService _agoraService = AgoraLiveService();
  late LiveStreamBloc _bloc;
  List<RtmpDestination> _rtmpDestinations = [];
  bool _liveStarted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _bloc = LiveStreamBloc(_agoraService);
    WakelockPlus.enable();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _bloc.close();
    WakelockPlus.disable();
    super.dispose();
  }

  Future<bool> _requestPermissions() async {
    final cam = await Permission.camera.request();
    final mic = await Permission.microphone.request();
    return cam.isGranted && mic.isGranted;
  }

  Future<void> _startLive() async {
    final granted = await _requestPermissions();
    if (!granted) {
      _showSnackBar('Camera and Microphone permission required!', isError: true);
      return;
    }

    if (_rtmpDestinations.isEmpty) {
      final proceed = await _showRtmpConfigSheet();
      if (proceed == null) return;
    }

    setState(() => _liveStarted = true);

    _bloc.add(StartLiveEvent(
      channelName: widget.channelName,
      token: widget.token,
      uid: widget.uid,
      rtmpDestinations: _rtmpDestinations,
    ));
  }

  Future<List<RtmpDestination>?> _showRtmpConfigSheet() {
    return showModalBottomSheet<List<RtmpDestination>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => RtmpConfigSheet(
        initialDestinations: _rtmpDestinations,
        onSave: (destinations) {
          setState(() => _rtmpDestinations = destinations);
          Navigator.pop(context, destinations);
        },
        onSkip: () => Navigator.pop(context, <RtmpDestination>[]),
      ),
    );
  }

  Future<void> _endLive() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('End Live?',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        content: const Text(
          'Are you sure you want to end the live stream?\nAll RTMP streams will also stop.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('End Live'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      _bloc.add(EndLiveEvent());
      await Future.delayed(const Duration(seconds: 1));
      if (mounted) Navigator.pop(context);
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: isError ? Colors.red : Colors.green,
      behavior: SnackBarBehavior.floating,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _bloc,
      child: BlocConsumer<LiveStreamBloc, LiveStreamState>(
        listener: (context, state) {
          if (state.status == LiveStatus.error && state.errorMessage != null) {
            _showSnackBar(state.errorMessage!, isError: true);
          }
          if (state.status == LiveStatus.rtmpFailed) {
            _showSnackBar(state.statusMessage ?? 'RTMP stream failed',
                isError: true);
          }
        },
        builder: (context, state) {
          return Scaffold(
            backgroundColor: Colors.black,
            body: Stack(
              children: [
                _buildVideoArea(state),
                _buildTopBar(state),
                _buildBottomControls(state),
                if (state.isLive && _rtmpDestinations.isNotEmpty)
                  Positioned(
                    right: 12,
                    top: 100,
                    child: RtmpStatusPanel(
                      destinations: state.rtmpDestinations,
                      rtmpStatuses: state.rtmpStatuses,
                    ),
                  ),
                if (!_liveStarted) _buildPreLiveOverlay(state),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildVideoArea(LiveStreamState state) {
    if (!_liveStarted || state.status == LiveStatus.idle) {
      return Container(
        color: const Color(0xFF0D0D0D),
        child: const Center(
          child: Icon(Icons.videocam_off, color: Colors.white30, size: 80),
        ),
      );
    }

    return SizedBox.expand(
      child: state.isVideoDisabled
          ? Container(
              color: Colors.black,
              child: const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.videocam_off, color: Colors.white54, size: 60),
                    SizedBox(height: 12),
                    Text('Camera Off',
                        style:
                            TextStyle(color: Colors.white54, fontSize: 16)),
                  ],
                ),
              ),
            )
          : _agoraService.localVideoView(),
    );
  }

  Widget _buildTopBar(LiveStreamState state) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            IconButton(
              onPressed: state.isLive ? null : () => Navigator.pop(context),
              icon: const Icon(Icons.arrow_back_ios, color: Colors.white),
            ),
            const SizedBox(width: 8),
            LiveStatusBadge(status: state.status),
            const Spacer(),
            if (state.isLive) ViewerCountChip(count: state.viewerCount),
            const SizedBox(width: 8),
            if (state.liveStartTime != null)
              LiveDurationTimer(startTime: state.liveStartTime!),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomControls(LiveStreamState state) {
    if (!_liveStarted) return const SizedBox.shrink();

    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [
                Colors.black.withOpacity(0.8),
                Colors.transparent,
              ],
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _ControlButton(
                icon: state.isMuted ? Icons.mic_off : Icons.mic,
                label: state.isMuted ? 'Unmute' : 'Mute',
                color: state.isMuted ? Colors.red : Colors.white,
                onTap: () => _bloc.add(ToggleMuteEvent()),
              ),
              _ControlButton(
                icon: state.isVideoDisabled
                    ? Icons.videocam_off
                    : Icons.videocam,
                label: state.isVideoDisabled ? 'Camera On' : 'Camera Off',
                color: state.isVideoDisabled ? Colors.red : Colors.white,
                onTap: () => _bloc.add(ToggleVideoEvent()),
              ),
              _ControlButton(
                icon: Icons.flip_camera_ios,
                label: 'Flip',
                color: Colors.white,
                onTap: () => _bloc.add(SwitchCameraEvent()),
              ),
              _ControlButton(
                icon: Icons.settings_input_antenna,
                label: 'RTMP',
                color: state.rtmpConnectedCount > 0
                    ? Colors.green
                    : Colors.white,
                onTap: () => _showRtmpConfigSheet(),
              ),
              GestureDetector(
                onTap: _endLive,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 20, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.red,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.red.withOpacity(0.4),
                        blurRadius: 12,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.stop, color: Colors.white, size: 18),
                      SizedBox(width: 6),
                      Text('End Live',
                          style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 14)),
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

  Widget _buildPreLiveOverlay(LiveStreamState state) {
    return Container(
      color: Colors.black.withOpacity(0.85),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  colors: [Color(0xFF6C63FF), Color(0xFF3B82F6)],
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF6C63FF).withOpacity(0.4),
                    blurRadius: 20,
                    spreadRadius: 4,
                  ),
                ],
              ),
              child: const Icon(Icons.live_tv, color: Colors.white, size: 40),
            ),
            const SizedBox(height: 24),
            const Text(
              'Ready to Go Live?',
              style: TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Channel: ${widget.channelName}',
              style: const TextStyle(color: Colors.white54, fontSize: 14),
            ),
            const SizedBox(height: 32),
            if (_rtmpDestinations.isNotEmpty) ...[
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 40),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Broadcasting to:',
                        style:
                            TextStyle(color: Colors.white60, fontSize: 12)),
                    const SizedBox(height: 8),
                    ..._rtmpDestinations.map((d) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            children: [
                              const Icon(Icons.circle,
                                  color: Colors.green, size: 8),
                              const SizedBox(width: 8),
                              Text(d.platformName,
                                  style: const TextStyle(
                                      color: Colors.white, fontSize: 14)),
                            ],
                          ),
                        )),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
            TextButton.icon(
              onPressed: _showRtmpConfigSheet,
              icon: const Icon(Icons.settings_input_antenna,
                  color: Colors.white54, size: 18),
              label: Text(
                _rtmpDestinations.isEmpty
                    ? 'Add Streaming Destinations'
                    : 'Edit Destinations',
                style: const TextStyle(color: Colors.white54),
              ),
            ),
            const SizedBox(height: 24),
            GestureDetector(
              onTap:
                  state.status == LiveStatus.connecting ? null : _startLive,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(
                    horizontal: 48, vertical: 16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFF416C), Color(0xFFFF4B2B)],
                  ),
                  borderRadius: BorderRadius.circular(32),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFFF416C).withOpacity(0.5),
                      blurRadius: 20,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: state.status == LiveStatus.connecting
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2),
                      )
                    : const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.live_tv, color: Colors.white),
                          SizedBox(width: 10),
                          Text(
                            'Go Live',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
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
}

class _ControlButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _ControlButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.15),
              shape: BoxShape.circle,
              border: Border.all(color: color.withOpacity(0.3)),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(height: 4),
          Text(label, style: TextStyle(color: color, fontSize: 10)),
        ],
      ),
    );
  }
}
