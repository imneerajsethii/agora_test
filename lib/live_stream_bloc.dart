import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import 'agora_live_service.dart';

abstract class LiveStreamEvent extends Equatable {
  @override
  List<Object?> get props => [];
}

class StartLiveEvent extends LiveStreamEvent {
  final String channelName;
  final String token;
  final int uid;
  final List<RtmpDestination> rtmpDestinations;

  StartLiveEvent({
    required this.channelName,
    required this.token,
    required this.uid,
    required this.rtmpDestinations,
  });
}

class JoinLiveEvent extends LiveStreamEvent {
  final String channelName;
  final String token;
  final int uid;

  JoinLiveEvent({
    required this.channelName,
    required this.token,
    required this.uid,
  });
}

class EndLiveEvent extends LiveStreamEvent {}

class ToggleMuteEvent extends LiveStreamEvent {}

class ToggleVideoEvent extends LiveStreamEvent {}

class SwitchCameraEvent extends LiveStreamEvent {}

class AddRtmpDestinationEvent extends LiveStreamEvent {
  final RtmpDestination destination;
  AddRtmpDestinationEvent(this.destination);
}

class RemoveRtmpDestinationEvent extends LiveStreamEvent {
  final String url;
  RemoveRtmpDestinationEvent(this.url);
}

class _InternalStatusChanged extends LiveStreamEvent {
  final LiveStatus status;
  final String? message;
  _InternalStatusChanged(this.status, this.message);
}

class _InternalUserJoined extends LiveStreamEvent {
  final int uid;
  _InternalUserJoined(this.uid);
}

class _InternalUserLeft extends LiveStreamEvent {
  final int uid;
  _InternalUserLeft(this.uid);
}

class _InternalRtmpStatus extends LiveStreamEvent {
  final String url;
  final bool success;
  _InternalRtmpStatus(this.url, this.success);
}

class LiveStreamState extends Equatable {
  final LiveStatus status;
  final String? statusMessage;
  final bool isHost;
  final bool isMuted;
  final bool isVideoDisabled;
  final List<int> remoteUsers;
  final List<RtmpDestination> rtmpDestinations;
  final Map<String, bool> rtmpStatuses;
  final String? channelName;
  final DateTime? liveStartTime;
  final String? errorMessage;

  const LiveStreamState({
    this.status = LiveStatus.idle,
    this.statusMessage,
    this.isHost = false,
    this.isMuted = false,
    this.isVideoDisabled = false,
    this.remoteUsers = const [],
    this.rtmpDestinations = const [],
    this.rtmpStatuses = const {},
    this.channelName,
    this.liveStartTime,
    this.errorMessage,
  });

  LiveStreamState copyWith({
    LiveStatus? status,
    String? statusMessage,
    bool? isHost,
    bool? isMuted,
    bool? isVideoDisabled,
    List<int>? remoteUsers,
    List<RtmpDestination>? rtmpDestinations,
    Map<String, bool>? rtmpStatuses,
    String? channelName,
    DateTime? liveStartTime,
    String? errorMessage,
  }) {
    return LiveStreamState(
      status: status ?? this.status,
      statusMessage: statusMessage ?? this.statusMessage,
      isHost: isHost ?? this.isHost,
      isMuted: isMuted ?? this.isMuted,
      isVideoDisabled: isVideoDisabled ?? this.isVideoDisabled,
      remoteUsers: remoteUsers ?? this.remoteUsers,
      rtmpDestinations: rtmpDestinations ?? this.rtmpDestinations,
      rtmpStatuses: rtmpStatuses ?? this.rtmpStatuses,
      channelName: channelName ?? this.channelName,
      liveStartTime: liveStartTime ?? this.liveStartTime,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }

  bool get isLive =>
      status == LiveStatus.live || status == LiveStatus.rtmpConnected;
  int get viewerCount => remoteUsers.length;
  int get rtmpConnectedCount =>
      rtmpStatuses.values.where((v) => v).length;

  @override
  List<Object?> get props => [
        status,
        statusMessage,
        isHost,
        isMuted,
        isVideoDisabled,
        remoteUsers,
        rtmpDestinations,
        rtmpStatuses,
        channelName,
        liveStartTime,
        errorMessage,
      ];
}

class LiveStreamBloc extends Bloc<LiveStreamEvent, LiveStreamState> {
  final AgoraLiveService _service;

  LiveStreamBloc(this._service) : super(const LiveStreamState()) {
    _service.onStatusChanged = (status, msg) {
      add(_InternalStatusChanged(status, msg));
    };
    _service.onUserJoined = (uid) => add(_InternalUserJoined(uid));
    _service.onUserOffline = (uid) => add(_InternalUserLeft(uid));
    _service.onRtmpStatus = (url, success) {
      add(_InternalRtmpStatus(url, success));
    };

    on<StartLiveEvent>(_onStartLive);
    on<JoinLiveEvent>(_onJoinLive);
    on<EndLiveEvent>(_onEndLive);
    on<ToggleMuteEvent>(_onToggleMute);
    on<ToggleVideoEvent>(_onToggleVideo);
    on<SwitchCameraEvent>(_onSwitchCamera);
    on<AddRtmpDestinationEvent>(_onAddRtmp);
    on<RemoveRtmpDestinationEvent>(_onRemoveRtmp);
    on<_InternalStatusChanged>(_onInternalStatus);
    on<_InternalUserJoined>(_onUserJoined);
    on<_InternalUserLeft>(_onUserLeft);
    on<_InternalRtmpStatus>(_onRtmpStatus);
  }

  Future<void> _onStartLive(
      StartLiveEvent event, Emitter<LiveStreamState> emit) async {
    emit(state.copyWith(
      status: LiveStatus.connecting,
      statusMessage: 'Starting Live...',
      isHost: true,
      channelName: event.channelName,
      rtmpDestinations: event.rtmpDestinations,
    ));
    try {
      await _service.startLiveAsHost(
        channelName: event.channelName,
        token: event.token,
        uid: event.uid,
        rtmpDestinations: event.rtmpDestinations,
      );
    } catch (e) {
      emit(state.copyWith(
        status: LiveStatus.error,
        errorMessage: 'Failed to start live: $e',
      ));
    }
  }

  Future<void> _onJoinLive(
      JoinLiveEvent event, Emitter<LiveStreamState> emit) async {
    emit(state.copyWith(
      status: LiveStatus.connecting,
      statusMessage: 'Joining Live...',
      isHost: false,
      channelName: event.channelName,
    ));
    try {
      await _service.joinLiveAsAudience(
        channelName: event.channelName,
        token: event.token,
        uid: event.uid,
      );
    } catch (e) {
      emit(state.copyWith(
        status: LiveStatus.error,
        errorMessage: 'Failed to join live: $e',
      ));
    }
  }

  Future<void> _onEndLive(
      EndLiveEvent event, Emitter<LiveStreamState> emit) async {
    final urls = state.rtmpDestinations.map((d) => d.fullUrl).toList();
    await _service.endLive(rtmpUrls: urls);
    emit(const LiveStreamState(status: LiveStatus.ended));
  }

  Future<void> _onToggleMute(
      ToggleMuteEvent event, Emitter<LiveStreamState> emit) async {
    final newMute = !state.isMuted;
    await _service.toggleMute(newMute);
    emit(state.copyWith(isMuted: newMute));
  }

  Future<void> _onToggleVideo(
      ToggleVideoEvent event, Emitter<LiveStreamState> emit) async {
    final newDisabled = !state.isVideoDisabled;
    await _service.toggleVideo(newDisabled);
    emit(state.copyWith(isVideoDisabled: newDisabled));
  }

  Future<void> _onSwitchCamera(
      SwitchCameraEvent event, Emitter<LiveStreamState> emit) async {
    await _service.switchCamera();
  }

  Future<void> _onAddRtmp(
      AddRtmpDestinationEvent event, Emitter<LiveStreamState> emit) async {
    await _service.addRtmpDestination(event.destination);
    final updated = [...state.rtmpDestinations, event.destination];
    emit(state.copyWith(rtmpDestinations: updated));
  }

  Future<void> _onRemoveRtmp(
      RemoveRtmpDestinationEvent event, Emitter<LiveStreamState> emit) async {
    await _service.removeRtmpDestination(event.url);
    final updated =
        state.rtmpDestinations.where((d) => d.fullUrl != event.url).toList();
    emit(state.copyWith(rtmpDestinations: updated));
  }

  void _onInternalStatus(
      _InternalStatusChanged event, Emitter<LiveStreamState> emit) {
    DateTime? startTime = state.liveStartTime;
    if (event.status == LiveStatus.live && startTime == null) {
      startTime = DateTime.now();
    }
    emit(state.copyWith(
      status: event.status,
      statusMessage: event.message,
      liveStartTime: startTime,
      errorMessage: event.status == LiveStatus.error ? event.message : null,
    ));
  }

  void _onUserJoined(
      _InternalUserJoined event, Emitter<LiveStreamState> emit) {
    if (!state.remoteUsers.contains(event.uid)) {
      emit(state.copyWith(remoteUsers: [...state.remoteUsers, event.uid]));
    }
  }

  void _onUserLeft(
      _InternalUserLeft event, Emitter<LiveStreamState> emit) {
    emit(state.copyWith(
      remoteUsers:
          state.remoteUsers.where((id) => id != event.uid).toList(),
    ));
  }

  void _onRtmpStatus(
      _InternalRtmpStatus event, Emitter<LiveStreamState> emit) {
    final updated = Map<String, bool>.from(state.rtmpStatuses);
    updated[event.url] = event.success;
    emit(state.copyWith(rtmpStatuses: updated));
  }

  @override
  Future<void> close() {
    _service.dispose();
    return super.close();
  }
}
