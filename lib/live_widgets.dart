import 'dart:async';
import 'package:flutter/material.dart';
import 'agora_live_service.dart';

class LiveStatusBadge extends StatefulWidget {
  final LiveStatus status;
  const LiveStatusBadge({super.key, required this.status});

  @override
  State<LiveStatusBadge> createState() => _LiveStatusBadgeState();
}

class _LiveStatusBadgeState extends State<LiveStatusBadge>
    with SingleTickerProviderStateMixin {
  late AnimationController _blink;

  @override
  void initState() {
    super.initState();
    _blink = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _blink.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final config = _badgeConfig(widget.status);

    return AnimatedBuilder(
      animation: _blink,
      builder: (_, __) {
        final opacity = widget.status == LiveStatus.live ||
                widget.status == LiveStatus.rtmpConnected
            ? 0.4 + 0.6 * _blink.value
            : 1.0;

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: config.color.withOpacity(0.2),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: config.color.withOpacity(opacity)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: config.color.withOpacity(opacity),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                config.label,
                style: TextStyle(
                  color: config.color,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  _BadgeConfig _badgeConfig(LiveStatus status) {
    switch (status) {
      case LiveStatus.live:
        return _BadgeConfig(Colors.red, 'LIVE');
      case LiveStatus.rtmpConnected:
        return _BadgeConfig(Colors.green, 'LIVE • STREAMING');
      case LiveStatus.rtmpFailed:
        return _BadgeConfig(Colors.orange, 'LIVE • RTMP FAILED');
      case LiveStatus.connecting:
        return _BadgeConfig(Colors.yellow, 'CONNECTING...');
      case LiveStatus.ended:
        return _BadgeConfig(Colors.grey, 'ENDED');
      case LiveStatus.error:
        return _BadgeConfig(Colors.red, 'ERROR');
      default:
        return _BadgeConfig(Colors.grey, 'OFFLINE');
    }
  }
}

class _BadgeConfig {
  final Color color;
  final String label;
  _BadgeConfig(this.color, this.label);
}

class RtmpStatusPanel extends StatelessWidget {
  final List<RtmpDestination> destinations;
  final Map<String, bool> rtmpStatuses;

  const RtmpStatusPanel({
    super.key,
    required this.destinations,
    required this.rtmpStatuses,
  });

  @override
  Widget build(BuildContext context) {
    if (destinations.isEmpty) return const SizedBox.shrink();

    return Container(
      constraints: const BoxConstraints(maxWidth: 180),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.7),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.settings_input_antenna,
                  color: Colors.white54, size: 12),
              SizedBox(width: 4),
              Text(
                'STREAMING TO',
                style: TextStyle(
                    color: Colors.white54,
                    fontSize: 10,
                    fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...destinations.map((d) {
            final isConnected = rtmpStatuses[d.fullUrl] ?? false;
            final isPending = !rtmpStatuses.containsKey(d.fullUrl);

            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  _statusIcon(isConnected, isPending),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      d.platformName,
                      style: TextStyle(
                        color: isConnected
                            ? Colors.greenAccent
                            : isPending
                                ? Colors.white54
                                : Colors.redAccent,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _statusIcon(bool connected, bool pending) {
    if (pending) {
      return const SizedBox(
        width: 10,
        height: 10,
        child: CircularProgressIndicator(
            strokeWidth: 1.5, color: Colors.white54),
      );
    }
    return Icon(
      connected ? Icons.check_circle : Icons.error,
      color: connected ? Colors.greenAccent : Colors.redAccent,
      size: 12,
    );
  }
}

class ViewerCountChip extends StatelessWidget {
  final int count;
  const ViewerCountChip({super.key, required this.count});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black45,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.remove_red_eye_outlined,
              color: Colors.white70, size: 14),
          const SizedBox(width: 4),
          Text(
            count.toString(),
            style: const TextStyle(color: Colors.white, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

class LiveDurationTimer extends StatefulWidget {
  final DateTime startTime;
  const LiveDurationTimer({super.key, required this.startTime});

  @override
  State<LiveDurationTimer> createState() => _LiveDurationTimerState();
}

class _LiveDurationTimerState extends State<LiveDurationTimer> {
  late Timer _timer;
  Duration _elapsed = Duration.zero;

  @override
  void initState() {
    super.initState();
    _elapsed = DateTime.now().difference(widget.startTime);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() {
        _elapsed = DateTime.now().difference(widget.startTime);
      });
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  String _format(Duration d) {
    final h = d.inHours.toString().padLeft(2, '0');
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return d.inHours > 0 ? '$h:$m:$s' : '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black45,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white24),
      ),
      child: Text(
        _format(_elapsed),
        style: const TextStyle(
          color: Colors.white,
          fontSize: 13,
          fontFamily: 'monospace',
        ),
      ),
    );
  }
}
