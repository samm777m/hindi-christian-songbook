import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:youtube_player/youtube_player.dart';

import '../data/song_database.dart';

/// Displays a YouTube video assigned to a song, without changing its lyrics.
class SongVideoSection extends StatefulWidget {
  const SongVideoSection({
    super.key,
    required this.songNumber,
  });

  final int songNumber;

  @override
  State<SongVideoSection> createState() => _SongVideoSectionState();
}

class _SongVideoSectionState extends State<SongVideoSection> {
  String? _videoId;
  YoutubePlayerController? _controller;
  bool _loading = true;
  bool _hidden = false;
  bool _playerPageFailed = false;

  @override
  void initState() {
    super.initState();
    _loadVideo();
  }

  Future<void> _loadVideo() async {
    try {
      final videoId = await SongDatabase.instance
          .videoIdForSongNumber(widget.songNumber);
      if (!mounted) return;

      if (videoId != null && videoId.isNotEmpty) {
        _videoId = videoId;
        _controller = YoutubePlayerController.fromVideoId(
          videoId: videoId,
          autoPlay: false,
          params: const YoutubePlayerParams(
            showFullscreenButton: true,
          ),
          onLoadError: (error) {
            if (mounted) {
              setState(() => _playerPageFailed = true);
            }
          },
        );
      }
      setState(() => _loading = false);
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openOnYouTube() async {
    final id = _videoId;
    if (id == null) return;
    final uri = Uri.https('www.youtube.com', '/watch', {'v': id});
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  void dispose() {
    _controller?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading || _videoId == null) {
      return const SizedBox.shrink();
    }

    final controller = _controller;
    if (controller == null) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.center,
          child: TextButton.icon(
            onPressed: () => setState(() => _hidden = !_hidden),
            icon: Icon(_hidden ? Icons.play_circle_outline : Icons.stop_circle_outlined),
            label: Text(_hidden ? 'Show song video' : 'Hide song video'),
          ),
        ),
        if (!_hidden) ...[
          if (_playerPageFailed)
            _fallbackCard()
          else
            StreamBuilder<YoutubePlayerValue>(
              stream: controller.stream,
              initialData: controller.value,
              builder: (context, snapshot) {
                final value = snapshot.data ?? controller.value;
                if (value.error != YoutubeError.none) {
                  return _fallbackCard();
                }
                return ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: YoutubePlayer(
                    controller: controller,
                    aspectRatio: 16 / 9,
                  ),
                );
              },
            ),
        ],
      ],
    );
  }

  Widget _fallbackCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.ondemand_video_outlined, size: 34),
            const SizedBox(height: 8),
            const Text(
              'This video cannot be played inside the app.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: _openOnYouTube,
              icon: const Icon(Icons.open_in_new),
              label: const Text('Watch on YouTube'),
            ),
          ],
        ),
      ),
    );
  }
}
