import 'package:flutter/material.dart';
import 'agora_live_service.dart';

class RtmpConfigSheet extends StatefulWidget {
  final List<RtmpDestination> initialDestinations;
  final Function(List<RtmpDestination>) onSave;
  final VoidCallback? onSkip;

  const RtmpConfigSheet({
    super.key,
    required this.initialDestinations,
    required this.onSave,
    this.onSkip,
  });

  @override
  State<RtmpConfigSheet> createState() => _RtmpConfigSheetState();
}

class _RtmpConfigSheetState extends State<RtmpConfigSheet> {
  final List<_RtmpEntry> _entries = [];

  @override
  void initState() {
    super.initState();
    for (final d in widget.initialDestinations) {
      _entries.add(_RtmpEntry(
        platformName: d.platformName,
        rtmpUrl: d.rtmpUrl,
        streamKey: d.streamKey,
      ));
    }
  }

  void _addPreset(String platform) {
    setState(() {
      switch (platform) {
        case 'YouTube':
          _entries.add(_RtmpEntry(
            platformName: 'YouTube Live',
            rtmpUrl: 'rtmp://a.rtmp.youtube.com/live2',
            streamKey: '',
          ));
          break;
        case 'Facebook':
          _entries.add(_RtmpEntry(
            platformName: 'Facebook Live',
            rtmpUrl: 'rtmps://live-api-s.facebook.com:443/rtmp',
            streamKey: '',
          ));
          break;
        case 'Twitch':
          _entries.add(_RtmpEntry(
            platformName: 'Twitch',
            rtmpUrl: 'rtmp://live.twitch.tv/live',
            streamKey: '',
          ));
          break;
        case 'Custom':
          _entries.add(_RtmpEntry(
            platformName: '',
            rtmpUrl: '',
            streamKey: '',
          ));
          break;
      }
    });
  }

  void _save() {
    for (final entry in _entries) {
      if (entry.rtmpUrl.isEmpty || entry.streamKey.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Please fill all RTMP fields or remove empty entries'),
          backgroundColor: Colors.red,
        ));
        return;
      }
    }

    final destinations = _entries
        .map((e) => RtmpDestination(
              platformName:
                  e.platformName.isEmpty ? 'Custom' : e.platformName,
              rtmpUrl: e.rtmpUrl,
              streamKey: e.streamKey,
            ))
        .toList();

    widget.onSave(destinations);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF1A1A2E),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.85,
        maxChildSize: 0.95,
        builder: (_, controller) => Column(
          children: [
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 12, bottom: 8),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Row(
                children: [
                  const Icon(Icons.settings_input_antenna,
                      color: Color(0xFF6C63FF)),
                  const SizedBox(width: 10),
                  const Text(
                    'Streaming Destinations',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold),
                  ),
                  const Spacer(),
                  if (widget.onSkip != null)
                    TextButton(
                      onPressed: widget.onSkip,
                      child: const Text('Skip',
                          style: TextStyle(color: Colors.grey)),
                    ),
                ],
              ),
            ),
            const Divider(color: Colors.white12),
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Quick Add:',
                      style:
                          TextStyle(color: Colors.white54, fontSize: 12)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      _PresetChip(
                        label: 'YouTube',
                        icon: Icons.play_circle_fill,
                        color: Colors.red,
                        onTap: () => _addPreset('YouTube'),
                      ),
                      _PresetChip(
                        label: 'Facebook',
                        icon: Icons.facebook,
                        color: const Color(0xFF1877F2),
                        onTap: () => _addPreset('Facebook'),
                      ),
                      _PresetChip(
                        label: 'Twitch',
                        icon: Icons.videogame_asset,
                        color: const Color(0xFF9146FF),
                        onTap: () => _addPreset('Twitch'),
                      ),
                      _PresetChip(
                        label: '+ Custom',
                        icon: Icons.add,
                        color: Colors.grey,
                        onTap: () => _addPreset('Custom'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                controller: controller,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: _entries.length,
                itemBuilder: (_, i) => _RtmpEntryCard(
                  entry: _entries[i],
                  onRemove: () => setState(() => _entries.removeAt(i)),
                  onChanged: () => setState(() {}),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                bottom: MediaQuery.of(context).viewInsets.bottom + 16,
                top: 8,
              ),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF6C63FF),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: _save,
                  child: Text(
                    _entries.isEmpty
                        ? 'Go Live without RTMP'
                        : 'Save & Apply (${_entries.length} destinations)',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RtmpEntry {
  String platformName;
  String rtmpUrl;
  String streamKey;

  _RtmpEntry({
    required this.platformName,
    required this.rtmpUrl,
    required this.streamKey,
  });
}

class _RtmpEntryCard extends StatefulWidget {
  final _RtmpEntry entry;
  final VoidCallback onRemove;
  final VoidCallback onChanged;

  const _RtmpEntryCard({
    required this.entry,
    required this.onRemove,
    required this.onChanged,
  });

  @override
  State<_RtmpEntryCard> createState() => _RtmpEntryCardState();
}

class _RtmpEntryCardState extends State<_RtmpEntryCard> {
  late TextEditingController _nameCtrl;
  late TextEditingController _urlCtrl;
  late TextEditingController _keyCtrl;
  bool _showKey = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.entry.platformName);
    _urlCtrl = TextEditingController(text: widget.entry.rtmpUrl);
    _keyCtrl = TextEditingController(text: widget.entry.streamKey);

    _nameCtrl.addListener(() {
      widget.entry.platformName = _nameCtrl.text;
      widget.onChanged();
    });
    _urlCtrl.addListener(() {
      widget.entry.rtmpUrl = _urlCtrl.text;
      widget.onChanged();
    });
    _keyCtrl.addListener(() {
      widget.entry.streamKey = _keyCtrl.text;
      widget.onChanged();
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _urlCtrl.dispose();
    _keyCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _nameCtrl,
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.bold),
                  decoration: const InputDecoration(
                    hintText: 'Platform Name',
                    hintStyle: TextStyle(color: Colors.white30),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
              IconButton(
                onPressed: widget.onRemove,
                icon: const Icon(Icons.delete_outline,
                    color: Colors.red, size: 20),
                constraints: const BoxConstraints(),
                padding: EdgeInsets.zero,
              ),
            ],
          ),
          const Divider(color: Colors.white12, height: 16),
          _buildTextField(
            controller: _urlCtrl,
            label: 'RTMP Server URL',
            hint: 'rtmp://a.rtmp.youtube.com/live2',
            icon: Icons.link,
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _keyCtrl,
            obscureText: !_showKey,
            style: const TextStyle(color: Colors.white, fontSize: 14),
            decoration: InputDecoration(
              labelText: 'Stream Key',
              labelStyle:
                  const TextStyle(color: Colors.white54, fontSize: 12),
              hintText: 'xxxx-xxxx-xxxx-xxxx',
              hintStyle: const TextStyle(color: Colors.white24),
              prefixIcon:
                  const Icon(Icons.key, color: Colors.white54, size: 18),
              suffixIcon: IconButton(
                icon: Icon(
                  _showKey ? Icons.visibility_off : Icons.visibility,
                  color: Colors.white54,
                  size: 18,
                ),
                onPressed: () => setState(() => _showKey = !_showKey),
              ),
              filled: true,
              fillColor: Colors.white.withOpacity(0.05),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide.none,
              ),
              isDense: true,
            ),
          ),
          if (widget.entry.rtmpUrl.isNotEmpty &&
              widget.entry.streamKey.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.green.withOpacity(0.1),
                borderRadius: BorderRadius.circular(6),
                border:
                    Border.all(color: Colors.green.withOpacity(0.2)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.check_circle,
                      color: Colors.green, size: 14),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${widget.entry.rtmpUrl}/${widget.entry.streamKey}',
                      style: const TextStyle(
                          color: Colors.green, fontSize: 11),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
  }) {
    return TextField(
      controller: controller,
      style: const TextStyle(color: Colors.white, fontSize: 14),
      decoration: InputDecoration(
        labelText: label,
        labelStyle:
            const TextStyle(color: Colors.white54, fontSize: 12),
        hintText: hint,
        hintStyle: const TextStyle(color: Colors.white24),
        prefixIcon: Icon(icon, color: Colors.white54, size: 18),
        filled: true,
        fillColor: Colors.white.withOpacity(0.05),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide.none,
        ),
        isDense: true,
      ),
    );
  }
}

class _PresetChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _PresetChip({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: color.withOpacity(0.15),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 14),
            const SizedBox(width: 4),
            Text(label, style: TextStyle(color: color, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}
