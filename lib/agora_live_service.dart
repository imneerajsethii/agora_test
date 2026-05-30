import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter/material.dart';

enum LiveStatus {
  idle,
  connecting,
  live,
  rtmpConnected,
  rtmpFailed,
  ended,
  error,
}

class RtmpDestination {
  final String platformName;
  final String rtmpUrl;
  final String streamKey;

  RtmpDestination({
    required this.platformName,
    required this.rtmpUrl,
    required this.streamKey,
  });

  String get fullUrl {
    final base = rtmpUrl.endsWith('/') ? rtmpUrl : '$rtmpUrl/';
    return '$base$streamKey';
  }

  static RtmpDestination youtube(String streamKey) => RtmpDestination(
    platformName: 'YouTube Live',
    rtmpUrl: 'rtmp://a.rtmp.youtube.com/live2',
    streamKey: streamKey,
  );

  static RtmpDestination facebook(String streamKey) => RtmpDestination(
    platformName: 'Facebook Live',
    rtmpUrl: 'rtmps://live-api-s.facebook.com:443/rtmp',
    streamKey: streamKey,
  );

  static RtmpDestination custom({
    required String platformName,
    required String rtmpUrl,
    required String streamKey,
  }) =>
      RtmpDestination(
        platformName: platformName,
        rtmpUrl: rtmpUrl,
        streamKey: streamKey,
      );
}

class AgoraLiveService {
  static const String _appId = 'f91c1694cfb342c8b215dec4f12a342f';

  RtcEngine? _engine;
  bool _isInitialized = false;

  Function(LiveStatus status, String? message)? onStatusChanged;
  Function(int uid)? onUserJoined;
  Function(int uid)? onUserOffline;
  Function(String destination, bool success)? onRtmpStatus;
  Function(RtcStats stats)? onStatsUpdated;

  final Map<String, bool> _rtmpStatus = {};

  Future<void> initialize() async {
    if (_isInitialized) return;

    _engine = createAgoraRtcEngine();
    await _engine!.initialize(const RtcEngineContext(
      appId: _appId,
      channelProfile: ChannelProfileType.channelProfileLiveBroadcasting,
    ));

    _registerEventHandlers();
    _isInitialized = true;
  }

  void _registerEventHandlers() {
    _engine!.registerEventHandler(
      RtcEngineEventHandler(
        onConnectionStateChanged: (connection, state, reason) {
          switch (state) {
            case ConnectionStateType.connectionStateConnecting:
              onStatusChanged?.call(LiveStatus.connecting, 'Connecting to Agora...');
              break;
            case ConnectionStateType.connectionStateConnected:
              onStatusChanged?.call(LiveStatus.live, 'Live Started!');
              break;
            case ConnectionStateType.connectionStateDisconnected:
              onStatusChanged?.call(LiveStatus.ended, 'Disconnected');
              break;
            case ConnectionStateType.connectionStateFailed:
              onStatusChanged?.call(LiveStatus.error, 'Agora connection failed');
              break;
            default:
              break;
          }
        },
        onUserJoined: (connection, remoteUid, elapsed) {
          onUserJoined?.call(remoteUid);
        },
        onUserOffline: (connection, remoteUid, reason) {
          onUserOffline?.call(remoteUid);
        },
        onRtmpStreamingStateChanged: (url, state, reason) {
          _handleRtmpStateChange(url, state, reason);
        },
        onRtcStats: (connection, stats) {
          onStatsUpdated?.call(stats);
        },
        onError: (err, msg) {
          onStatusChanged?.call(LiveStatus.error, 'Agora Error: $msg');
        },
      ),
    );
  }

  void _handleRtmpStateChange(
      String url,
      RtmpStreamPublishState state,
      RtmpStreamPublishReason reason,
      ) {
    switch (state) {
      case RtmpStreamPublishState.rtmpStreamPublishStateRunning:
        _rtmpStatus[url] = true;
        onRtmpStatus?.call(url, true);
        onStatusChanged?.call(LiveStatus.rtmpConnected, 'RTMP Streaming Active');
        break;
      case RtmpStreamPublishState.rtmpStreamPublishStateFailure:
        _rtmpStatus[url] = false;
        onRtmpStatus?.call(url, false);
        onStatusChanged?.call(LiveStatus.rtmpFailed, _getRtmpErrorMessage(reason));
        break;
      case RtmpStreamPublishState.rtmpStreamPublishStateDisconnecting:
      case RtmpStreamPublishState.rtmpStreamPublishStateIdle:
        _rtmpStatus.remove(url);
        onRtmpStatus?.call(url, false);
        break;
      default:
        break;
    }
  }

  String _getRtmpErrorMessage(RtmpStreamPublishReason reason) {
    switch (reason) {
      case RtmpStreamPublishReason.rtmpStreamPublishReasonInvalidArgument:
        return 'Invalid RTMP URL or Stream Key';
      case RtmpStreamPublishReason.rtmpStreamPublishReasonEncryptedStreamNotAllowed:
        return 'Encrypted stream not allowed for RTMP';
      case RtmpStreamPublishReason.rtmpStreamPublishReasonConnectionTimeout:
        return 'RTMP Connection Timeout - Check URL';
      case RtmpStreamPublishReason.rtmpStreamPublishReasonInternalServerError:
        return 'RTMP Server Error';
      case RtmpStreamPublishReason.rtmpStreamPublishReasonRtmpServerError:
        return 'Platform RTMP Server Error';
      case RtmpStreamPublishReason.rtmpStreamPublishReasonStreamNotFound:
        return 'Stream Key Not Found - Check Stream Key';
      case RtmpStreamPublishReason.rtmpStreamPublishReasonFormatNotSupported:
        return 'Stream format not supported';
      default:
        return 'RTMP Push Failed (Code: $reason)';
    }
  }

  Future<void> startLiveAsHost({
    required String channelName,
    required String token,
    required int uid,
    List<RtmpDestination>? rtmpDestinations,
  }) async {
    if (!_isInitialized) await initialize();

    await _engine!.setClientRole(role: ClientRoleType.clientRoleBroadcaster);
    await _engine!.enableVideo();
    await _engine!.enableAudio();

    await _engine!.setVideoEncoderConfiguration(
      const VideoEncoderConfiguration(
        dimensions: VideoDimensions(width: 1280, height: 720),
        frameRate: 30,
        bitrate: 2000,
      ),
    );

    await _engine!.startPreview();

    await _engine!.joinChannel(
      token: token,
      channelId: channelName,
      uid: uid,
      options: const ChannelMediaOptions(
        clientRoleType: ClientRoleType.clientRoleBroadcaster,
        channelProfile: ChannelProfileType.channelProfileLiveBroadcasting,
        publishCameraTrack: true,
        publishMicrophoneTrack: true,
      ),
    );

    if (rtmpDestinations != null && rtmpDestinations.isNotEmpty) {
      await _startRtmpStreaming(rtmpDestinations);
    }
  }

  Future<void> joinLiveAsAudience({
    required String channelName,
    required String token,
    required int uid,
  }) async {
    if (!_isInitialized) await initialize();

    await _engine!.setClientRole(role: ClientRoleType.clientRoleAudience);
    await _engine!.enableVideo();

    await _engine!.joinChannel(
      token: token,
      channelId: channelName,
      uid: uid,
      options: const ChannelMediaOptions(
        clientRoleType: ClientRoleType.clientRoleAudience,
        channelProfile: ChannelProfileType.channelProfileLiveBroadcasting,
        publishCameraTrack: false,
        publishMicrophoneTrack: false,
      ),
    );
  }

  Future<void> _startRtmpStreaming(List<RtmpDestination> destinations) async {
    for (final dest in destinations) {
      try {
        final transcoding = LiveTranscoding(
          width: 1280,
          height: 720,
          videoBitrate: 2000,
          videoFramerate: 30,
          audioSampleRate: AudioSampleRateType.audioSampleRate44100,
          audioBitrate: 128,
          audioChannels: 2,
        );

        await _engine!.startRtmpStreamWithTranscoding(
          url: dest.fullUrl,
          transcoding: transcoding,
        );
      } catch (e) {
        onRtmpStatus?.call(dest.fullUrl, false);
        onStatusChanged?.call(
          LiveStatus.rtmpFailed,
          'Failed to start RTMP for ${dest.platformName}: $e',
        );
      }
    }
  }

  Future<void> addRtmpDestination(RtmpDestination destination) async {
    final transcoding = LiveTranscoding(
      width: 1280,
      height: 720,
      videoBitrate: 2000,
      videoFramerate: 30,
      audioSampleRate: AudioSampleRateType.audioSampleRate44100,
      audioBitrate: 128,
      audioChannels: 2,
    );

    await _engine!.startRtmpStreamWithTranscoding(
      url: destination.fullUrl,
      transcoding: transcoding,
    );
  }

  Future<void> removeRtmpDestination(String fullUrl) async {
    await _engine!.stopRtmpStream(fullUrl);
  }

  Future<void> endLive({List<String>? rtmpUrls}) async {
    if (rtmpUrls != null) {
      for (final url in rtmpUrls) {
        try {
          await _engine!.stopRtmpStream(url);
        } catch (_) {}
      }
    }

    await _engine!.stopPreview();
    await _engine!.leaveChannel();
    onStatusChanged?.call(LiveStatus.ended, 'Live Ended');
  }

  Widget localVideoView() {
    return AgoraVideoView(
      controller: VideoViewController(
        rtcEngine: _engine!,
        canvas: const VideoCanvas(uid: 0),
      ),
    );
  }

  Widget remoteVideoView(int uid, String channelId) {
    return AgoraVideoView(
      controller: VideoViewController.remote(
        rtcEngine: _engine!,
        canvas: VideoCanvas(uid: uid),
        connection: RtcConnection(channelId: channelId),
      ),
    );
  }

  Future<void> switchCamera() async {
    await _engine!.switchCamera();
  }

  Future<void> toggleMute(bool mute) async {
    await _engine!.muteLocalAudioStream(mute);
  }

  Future<void> toggleVideo(bool disable) async {
    await _engine!.muteLocalVideoStream(disable);
  }

  Future<void> dispose() async {
    await _engine?.leaveChannel();
    await _engine?.release();
    _engine = null;
    _isInitialized = false;
  }

  Map<String, bool> get rtmpStatus => Map.unmodifiable(_rtmpStatus);
  RtcEngine? get engine => _engine;
}