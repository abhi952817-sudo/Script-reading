import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';
import 'package:share_plus/share_plus.dart';

import '../../services/recording_library_service.dart';
import '../widgets/app_icon.dart';

class SavedRecordingsScreen extends StatefulWidget {
  const SavedRecordingsScreen({super.key});

  @override
  State<SavedRecordingsScreen> createState() => _SavedRecordingsScreenState();
}

class _SavedRecordingsScreenState extends State<SavedRecordingsScreen> {
  final RecordingLibraryService _library = RecordingLibraryService();
  List<File> _recordings = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadRecordings();
  }

  Future<void> _loadRecordings() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final recordings = await _library.listRecordings();
      if (!mounted) return;
      setState(() {
        _recordings = recordings;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load recordings: $error';
        _loading = false;
      });
    }
  }

  String _formatSize(int bytes) {
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(0)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Future<void> _deleteRecording(File file) async {
    final scheme = Theme.of(context).colorScheme;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            AppIcon(AppIcons.delete, color: scheme.error),
            const SizedBox(width: 10),
            const Expanded(child: Text('Delete recording?')),
          ],
        ),
        content: Text('This will permanently delete ${file.uri.pathSegments.last}.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: scheme.error),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await _library.deleteRecording(file);
      await _loadRecordings();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not delete recording: $error')),
        );
      }
    }
  }

  Future<void> _shareRecording(File file) async {
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          subject: 'Voice Reader recording',
          title: 'Share recording',
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not share recording: $error')),
        );
      }
    }
  }

  Future<void> _playRecording(File file) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RecordingPlaybackScreen(file: file),
      ),
    );
    if (mounted) await _loadRecordings();
  }

  Widget _emptyState(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIcon(AppIcons.videoOff, size: 40, color: scheme.onSurfaceVariant),
            const SizedBox(height: 12),
            const Text('No saved recordings yet.'),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: AppIconButton(
          icon: AppIcons.arrowLeft,
          label: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Row(
          children: [
            AppIcon(AppIcons.video, color: scheme.primary),
            const SizedBox(width: 10),
            const Text('Saved Recordings'),
          ],
        ),
        actions: [
          AppIconButton(
            icon: AppIcons.refresh,
            label: 'Refresh recordings',
            onPressed: _loadRecordings,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppIcon(AppIcons.error, size: 32, color: scheme.error),
                        const SizedBox(height: 12),
                        Text(_error!, textAlign: TextAlign.center),
                      ],
                    ),
                  ),
                )
              : _recordings.isEmpty
                  ? _emptyState(context)
                  : RefreshIndicator(
                      onRefresh: _loadRecordings,
                      child: ListView.separated(
                        padding: const EdgeInsets.all(12),
                        itemCount: _recordings.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final file = _recordings[index];
                          final fileName = file.uri.pathSegments.last;
                          return FutureBuilder<FileStat>(
                            future: file.stat(),
                            builder: (context, snapshot) {
                              final stat = snapshot.data;
                              final modified = stat?.modified;
                              final details = stat == null
                                  ? 'Loading details...'
                                  : '${_formatSize(stat.size)} • '
                                      '${modified?.toLocal().toString().substring(0, 16) ?? ''}';
                              return ListTile(
                                minLeadingWidth: 44,
                                leading: CircleAvatar(
                                  backgroundColor: scheme.primaryContainer,
                                  child: AppIcon(AppIcons.play, color: scheme.onPrimaryContainer),
                                ),
                                title: Text(
                                  fileName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(details),
                                onTap: () => _playRecording(file),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    AppIconButton(
                                      icon: AppIcons.share,
                                      label: 'Share $fileName',
                                      onPressed: () => _shareRecording(file),
                                    ),
                                    AppIconButton(
                                      icon: AppIcons.delete,
                                      label: 'Delete $fileName',
                                      color: scheme.error,
                                      onPressed: () => _deleteRecording(file),
                                    ),
                                  ],
                                ),
                              );
                            },
                          );
                        },
                      ),
                    ),
    );
  }
}

class RecordingPlaybackScreen extends StatefulWidget {
  final File file;

  const RecordingPlaybackScreen({super.key, required this.file});

  @override
  State<RecordingPlaybackScreen> createState() => _RecordingPlaybackScreenState();
}

class _RecordingPlaybackScreenState extends State<RecordingPlaybackScreen> {
  late final VideoPlayerController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.file(widget.file);
    _controller.initialize().then((_) {
      if (mounted) setState(() {});
    }).catchError((Object error) {
      if (mounted) setState(() => _error = 'Video could not be opened: $error');
    });
  }

  String _time(Duration duration) {
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _playbackControls() {
    return ValueListenableBuilder<VideoPlayerValue>(
      valueListenable: _controller,
      builder: (context, value, _) {
        final duration = value.duration;
        final position = value.position;
        final maxMs = duration.inMilliseconds.toDouble();
        final currentMs = position.inMilliseconds
            .clamp(0, duration.inMilliseconds)
            .toDouble();

        return Column(
          children: [
            Row(
              children: [
                AppIconButton(
                  icon: value.isPlaying ? AppIcons.pause : AppIcons.play,
                  label: value.isPlaying ? 'Pause recording' : 'Play recording',
                  onPressed: () {
                    if (value.isPlaying) {
                      _controller.pause();
                    } else {
                      _controller.play();
                    }
                  },
                ),
                Expanded(
                  child: Slider(
                    min: 0,
                    max: maxMs > 0 ? maxMs : 1,
                    value: currentMs.clamp(0, maxMs > 0 ? maxMs : 1).toDouble(),
                    label: 'Playback position ${_time(position)}',
                    semanticFormatterCallback: (value) =>
                        'Playback position ${_time(Duration(milliseconds: value.round()))}',
                    onChanged: (value) => _controller.seekTo(
                      Duration(milliseconds: value.round()),
                    ),
                  ),
                ),
              ],
            ),
            Text('${_time(position)} / ${_time(duration)}'),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final initialized = _controller.value.isInitialized;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: AppIconButton(
          icon: AppIcons.arrowLeft,
          label: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Row(
          children: [
            AppIcon(AppIcons.play, color: scheme.primary),
            const SizedBox(width: 10),
            const Text('Play Recording'),
          ],
        ),
      ),
      body: Center(
        child: _error != null
            ? Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppIcon(AppIcons.error, size: 34, color: scheme.error),
                    const SizedBox(height: 12),
                    Text(_error!, textAlign: TextAlign.center),
                  ],
                ),
              )
            : !initialized
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(),
                      const SizedBox(height: 12),
                      AppIcon(AppIcons.video, color: scheme.onSurfaceVariant),
                      const SizedBox(height: 8),
                      const Text('Loading recording...'),
                    ],
                  )
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AspectRatio(
                        aspectRatio: _controller.value.aspectRatio > 0
                            ? _controller.value.aspectRatio
                            : 16 / 9,
                        child: VideoPlayer(_controller),
                      ),
                      const SizedBox(height: 16),
                      _playbackControls(),
                    ],
                  ),
      ),
    );
  }
}
