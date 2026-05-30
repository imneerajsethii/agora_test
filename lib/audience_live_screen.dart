import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'live_stream_bloc.dart';
import 'agora_live_service.dart';
import 'live_widgets.dart';

class AudienceLiveScreen extends StatefulWidget {
  final String channelName;
  final String token;
  final int uid;
  final String hostName;

  const AudienceLiveScreen({
    super.key,
    required this.channelName,
    required this.token,
    required this.uid,
    this.hostName = 'Host',
  });

  @override
  State<AudienceLiveScreen> createState() => _AudienceLiveScreenState();
}

class _AudienceLiveScreenState extends State<AudienceLiveScreen> {
  final AgoraLiveService _agoraService = AgoraLiveService();
  late LiveStreamBloc _bloc;

  @override
  void initState() {
    super.initState();
    _bloc = LiveStreamBloc(_agoraService);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _bloc.add(JoinLiveEvent(
        channelName: widget.channelName,
        token: widget.token,
        uid: widget.uid,
      ));
    });
  }

  @override
  void dispose() {
    _bloc.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _bloc,
      child: BlocConsumer<LiveStreamBloc, LiveStreamState>(
        listener: (context, state) {
          if (state.status == LiveStatus.ended) {
            _showEndedDialog();
          }
        },
        builder: (context, state) {
          return Scaffold(
            backgroundColor: Colors.black,
            body: Stack(
              children: [
                _buildRemoteVideo(state),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        IconButton(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.arrow_back_ios,
                              color: Colors.white),
                        ),
                        const SizedBox(width: 8),
                        LiveStatusBadge(status: state.status),
                        const SizedBox(width: 8),
                        Text(
                          widget.hostName,
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600),
                        ),
                        const Spacer(),
                        ViewerCountChip(count: state.viewerCount),
                      ],
                    ),
                  ),
                ),
                if (state.status == LiveStatus.connecting)
                  Container(
                    color: Colors.black87,
                    child: const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(color: Colors.white),
                          SizedBox(height: 16),
                          Text('Joining Live...',
                              style: TextStyle(color: Colors.white)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildRemoteVideo(LiveStreamState state) {
    if (state.remoteUsers.isEmpty) {
      return Container(
        color: Colors.black,
        child: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: Colors.white54),
              SizedBox(height: 16),
              Text('Waiting for host...',
                  style: TextStyle(color: Colors.white54)),
            ],
          ),
        ),
      );
    }

    return SizedBox.expand(
      child: _agoraService.remoteVideoView(
          state.remoteUsers.first, widget.channelName),
    );
  }

  void _showEndedDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2E),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Live Ended',
            style: TextStyle(
                color: Colors.white, fontWeight: FontWeight.bold)),
        content: const Text(
          'The host has ended the live stream.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF6C63FF)),
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context);
            },
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }
}
