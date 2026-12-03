import 'dart:async';
import 'dart:io';

import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mime/mime.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';

class PostVideoScreen extends StatefulWidget {
  const PostVideoScreen({
    super.key,
    required this.bytes,
    required this.mimeType,
  });

  final Uint8List bytes;
  final String mimeType;

  @override
  State<PostVideoScreen> createState() => _PostVideoScreenState();
}

class _PostVideoScreenState extends State<PostVideoScreen> {
  late final Future<VideoPlayerController?> _initialization;
  VideoPlayerController? _controller;
  Directory? _directory;

  @override
  void initState() {
    super.initState();
    _initialization = _loadVideo();
  }

  Future<VideoPlayerController?> _loadVideo() async {
    final VideoPlayerController controller;
    if (kIsWeb) {
      controller = VideoPlayerController.networkUrl(
        Uri.dataFromBytes(widget.bytes, mimeType: widget.mimeType),
      );
    } else {
      final cache = await getTemporaryDirectory();
      if (!mounted) return null;
      final directory = await cache.createTemp('post-video-');
      try {
        final extension = extensionFromMime(widget.mimeType) ?? 'mp4';
        final file = File('${directory.path}/anexo.$extension');
        await file.writeAsBytes(widget.bytes);
        if (!mounted) {
          await _deleteVideo(directory);
          return null;
        }
        controller = VideoPlayerController.file(file);
        _directory = directory;
      } catch (_) {
        await _deleteVideo(directory);
        rethrow;
      }
    }
    _controller = controller;
    await controller.initialize();
    return controller;
  }

  Future<void> _deleteVideo(Directory directory) async {
    try {
      await directory.delete(recursive: true);
    } on FileSystemException {
      // O sistema pode já ter removido a pasta temporária.
    }
  }

  Future<void> _releaseVideo() async {
    try {
      await _controller?.dispose();
    } finally {
      final directory = _directory;
      if (directory != null) await _deleteVideo(directory);
    }
  }

  @override
  void dispose() {
    unawaited(_releaseVideo());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Vídeo')),
      body: Center(
        child: FutureBuilder(
          future: _initialization,
          builder: (_, snapshot) {
            if (snapshot.hasError) return const Text('Vídeo indisponível.');
            final controller = snapshot.data;
            if (controller == null) return const CircularProgressIndicator();
            return ValueListenableBuilder(
              valueListenable: controller,
              builder: (_, value, _) {
                if (value.hasError) return const Text('Vídeo indisponível.');
                return Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Center(
                        child: AspectRatio(
                          aspectRatio: value.aspectRatio,
                          child: VideoPlayer(controller),
                        ),
                      ),
                    ),
                    VideoProgressIndicator(controller, allowScrubbing: true),
                    IconButton(
                      tooltip: value.isPlaying
                          ? 'Pausar vídeo'
                          : 'Reproduzir vídeo',
                      onPressed: value.isPlaying
                          ? controller.pause
                          : controller.play,
                      icon: Icon(
                        value.isPlaying
                            ? FluentIcons.pause_24_filled
                            : FluentIcons.play_24_filled,
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}
