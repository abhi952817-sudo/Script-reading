import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';
import '../../services/recording_library_service.dart';
import '../widgets/consented_banner_ad.dart';
import '../../services/recording_share_service.dart';

class SavedRecordingsScreen extends StatefulWidget {
  const SavedRecordingsScreen({
    super.key,
    this.library,
    this.showBannerAd = true,
    this.showFileMetadata = true,
    this.photoImageBuilder,
  });

  final RecordingLibraryStore? library;
  final bool showBannerAd;

  /// Disables disk-backed stat lookups in UI tests; service tests cover real files.
  final bool showFileMetadata;

  /// Overrides the photo source in widget tests without reading a real file.
  final Widget Function(BuildContext context, File file)? photoImageBuilder;

  @override
  State<SavedRecordingsScreen> createState() => _SavedRecordingsScreenState();
}

class _SavedRecordingsScreenState extends State<SavedRecordingsScreen> {
  late final RecordingLibraryStore _library;
  List<File> _recordings = const [];
  List<File> _photos = const [];
  List<File> _audioRecordings = const [];
  List<File> _voiceRecordings = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _library = widget.library ?? RecordingLibraryService();
    _loadRecordings();
  }

  Future<void> _loadRecordings() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final recordings = await _library.listRecordings();
      final photos = await _library.listPhotos();
      final voiceRecordings = await _library.listVoiceRecordings();
      final audioRecordings = await _library.listAudioRecordings();
      if (!mounted) return;
      setState(() {
        _recordings = recordings;
        _photos = photos;
        _voiceRecordings = voiceRecordings;
        _audioRecordings = audioRecordings;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load saved recordings. Check device storage and try again.';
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
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_isPhotoFile(file) ? 'Delete photo?' : 'Delete recording?'),
        content: Text('This will permanently delete ${file.uri.pathSegments.last}.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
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
          const SnackBar(content: Text('Could not delete this recording. Check available storage and try again.')),
        );
      }
    }
  }

  bool _isPhotoFile(File file) {
    final path = file.path.toLowerCase();
    return path.endsWith('.jpg') || path.endsWith('.jpeg') || path.endsWith('.png');
  }

  Future<void> _shareRecording(File file) async {
    final isPhoto = _isPhotoFile(file);
    try {
      await RecordingShareService().share(
        file,
        subject: isPhoto ? 'AK TELEPROMP RECORDER photo' : 'AK TELEPROMP RECORDER recording',
        title: isPhoto ? 'Share photo' : 'Share recording',
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not share this recording. Try again or check the sharing app.')),
        );
      }
    }
  }

  Future<void> _playAudio(File file, {required String title}) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AudioPlaybackScreen(file: file, title: title),
      ),
    );
    if (mounted) await _loadRecordings();
  }

  Widget _recordingTile(
    File file, {
    required bool isAudio,
    required bool isVoice,
  }) {
    ListTile buildTile(FileStat? stat) {
      final modified = stat?.modified;
      final details = stat == null
          ? 'Loading details...'
          : '${_formatSize(stat.size)} • '
              '${modified?.toLocal().toString().substring(0, 16) ?? ''}';
      return ListTile(
        leading: CircleAvatar(
          child: Icon(isAudio ? Icons.audio_file_outlined : Icons.play_arrow),
        ),
        title: Text(
          file.uri.pathSegments.last,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: widget.showFileMetadata ? Text(details) : null,
        onTap: isAudio
            ? () => _playAudio(
                  file,
                  title: isVoice ? 'Voice Recording' : 'Clean Audio',
                )
            : () => _playRecording(file),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.share_outlined),
              tooltip: isAudio ? 'Share audio' : 'Share recording',
              onPressed: () => _shareRecording(file),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Delete recording',
              onPressed: () => _deleteRecording(file),
            ),
          ],
        ),
      );
    }

    if (!widget.showFileMetadata) return buildTile(null);
    return FutureBuilder<FileStat>(
      future: file.stat(),
      builder: (context, snapshot) => buildTile(snapshot.data),
    );
  }

  Future<void> _viewPhoto(File file) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SavedPhotoPreviewScreen(
          file: file,
          imageBuilder: widget.photoImageBuilder,
        ),
      ),
    );
    if (mounted) await _loadRecordings();
  }

  Widget _photoTile(File file) {
    ListTile buildTile(FileStat? stat) {
      final details = stat == null
          ? 'Loading details…'
          : '${_formatSize(stat.size)} · '
              '${stat.modified.toLocal().toString().substring(0, 16)}';
      return ListTile(
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            width: 52,
            height: 52,
            child: widget.photoImageBuilder?.call(context, file) ??
                Image.file(
                  file,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) =>
                      const Icon(Icons.broken_image_outlined),
                ),
          ),
        ),
        title: Text(
          file.uri.pathSegments.last,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: widget.showFileMetadata ? Text(details) : null,
        onTap: () => _viewPhoto(file),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Share photo',
              onPressed: () => _shareRecording(file),
              icon: const Icon(Icons.share_outlined),
            ),
            IconButton(
              tooltip: 'Delete photo',
              onPressed: () => _deleteRecording(file),
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ),
      );
    }

    if (!widget.showFileMetadata) return buildTile(null);
    return FutureBuilder<FileStat>(
      future: file.stat(),
      builder: (context, snapshot) => buildTile(snapshot.data),
    );
  }

  Future<void> _playRecording(File file) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RecordingPlaybackScreen(file: file),
      ),
    );
    if (mounted) await _loadRecordings();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Final Library'),
        actions: [
          IconButton(
            onPressed: _loadRecordings,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh recordings',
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
                        const Icon(Icons.folder_off_outlined, size: 36),
                        const SizedBox(height: 12),
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: _loadRecordings,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Try again'),
                        ),
                      ],
                    ),
                  ),
                )
              : _recordings.isEmpty &&
                      _photos.isEmpty &&
                      _voiceRecordings.isEmpty &&
                      _audioRecordings.isEmpty
                  ? const Center(child: Text('No saved recordings yet.'))
                  : RefreshIndicator(
                      onRefresh: _loadRecordings,
                      child: ListView.separated(
                        padding: const EdgeInsets.all(12),
                        itemCount: _recordings.length +
                            (_photos.isEmpty ? 0 : _photos.length + 1) +
                            (_voiceRecordings.isEmpty ? 0 : _voiceRecordings.length + 1) +
                            (_audioRecordings.isEmpty ? 0 : _audioRecordings.length + 1),
                        separatorBuilder: (context, index) => const Divider(),
                        itemBuilder: (context, index) {
                          if (index < _recordings.length) {
                            return _recordingTile(
                              _recordings[index],
                              isAudio: false,
                              isVoice: false,
                            );
                          }

                          var cursor = _recordings.length;
                          if (_photos.isNotEmpty) {
                            if (index == cursor) {
                              return const ListTile(
                                leading: Icon(Icons.photo_library_outlined),
                                title: Text('Photos'),
                                subtitle: Text('Still images captured from the camera'),
                              );
                            }
                            cursor++;
                            if (index < cursor + _photos.length) {
                              return _photoTile(_photos[index - cursor]);
                            }
                            cursor += _photos.length;
                          }
                          if (_voiceRecordings.isNotEmpty) {
                            if (index == cursor) {
                              return const ListTile(
                                leading: Icon(Icons.mic_none),
                                title: Text('Voice Recordings'),
                                subtitle: Text('Your own voice takes from Simple Reading'),
                              );
                            }
                            cursor++;
                            if (index < cursor + _voiceRecordings.length) {
                              return _recordingTile(
                                _voiceRecordings[index - cursor],
                                isAudio: true,
                                isVoice: true,
                              );
                            }
                            cursor += _voiceRecordings.length;
                          }

                          if (_audioRecordings.isNotEmpty) {
                            if (index == cursor) {
                              return const ListTile(
                                leading: Icon(Icons.audio_file_outlined),
                                title: Text('Clean Audio'),
                                subtitle: Text('Audio-only exports from accepted script lines'),
                              );
                            }
                            cursor++;
                            return _recordingTile(
                              _audioRecordings[index - cursor],
                              isAudio: true,
                              isVoice: false,
                            );
                          }
                          return const SizedBox.shrink();
                        },
                      ),
                    ),
      bottomNavigationBar: widget.showBannerAd
          ? const ConsentedBannerAd()
          : null,
    );
  }
}

class AudioPlaybackScreen extends StatefulWidget {
  const AudioPlaybackScreen({
    super.key,
    required this.file,
    this.title = 'Clean Audio',
  });

  final File file;
  final String title;

  @override
  State<AudioPlaybackScreen> createState() => _AudioPlaybackScreenState();
}

class _AudioPlaybackScreenState extends State<AudioPlaybackScreen> with WidgetsBindingObserver {
  late final VideoPlayerController _controller;
  String? _error;
  double? _seekPreviewMs;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = VideoPlayerController.file(widget.file);
    _controller.addListener(_onChanged);
    _controller.initialize().then((_) {
      if (mounted) setState(() {});
    }).catchError((Object error) {
      if (mounted) setState(() => _error = 'Audio could not be opened. The file may be unavailable or unsupported.');
    });
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && _controller.value.isPlaying) _controller.pause();
  }

  Future<void> _shareAudio() async {
    try {
      await RecordingShareService().share(widget.file,
          subject: 'AK TELEPROMP RECORDER ${widget.title.toLowerCase()}', title: 'Share audio');
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not share audio: $error')));
    }
  }

  String _formatTime(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return hours > 0 ? '$hours:$minutes:$seconds' : '$minutes:$seconds';
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.removeListener(_onChanged);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final initialized = _controller.value.isInitialized;
    final duration = initialized ? _controller.value.duration : Duration.zero;
    final position = initialized ? _controller.value.position : Duration.zero;
    final maxMs = duration.inMilliseconds.toDouble();
    final currentMs = position.inMilliseconds
        .clamp(0, duration.inMilliseconds)
        .toDouble();

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            tooltip: 'Share clean audio',
            onPressed: _shareAudio,
            icon: const Icon(Icons.share_outlined),
          ),
        ],
      ),
      body: Center(
        child: _error != null
            ? Padding(
                padding: const EdgeInsets.all(24),
                child: Text(_error!, textAlign: TextAlign.center),
              )
            : !initialized
                ? const CircularProgressIndicator()
                : Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.graphic_eq, size: 76),
                        const SizedBox(height: 16),
                        Text(
                          widget.file.uri.pathSegments.last,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 24),
                        Slider(
                          min: 0,
                          max: maxMs > 0 ? maxMs : 1,
                          value: (_seekPreviewMs ?? currentMs).clamp(0, maxMs > 0 ? maxMs : 1).toDouble(),
                          onChanged: (value) => setState(() => _seekPreviewMs = value),
                          onChangeEnd: (value) {
                            setState(() => _seekPreviewMs = null);
                            _controller.seekTo(Duration(milliseconds: value.round()));
                          },
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(_formatTime(position)),
                            Text(_formatTime(duration)),
                          ],
                        ),
                        const SizedBox(height: 12),
                        IconButton.filled(
                          iconSize: 38,
                          onPressed: () {
                            if (_controller.value.isPlaying) {
                              _controller.pause();
                            } else {
                              if (_controller.value.isCompleted || _controller.value.position >= duration) {
                                _controller.seekTo(Duration.zero);
                              }
                              _controller.play();
                            }
                          },
                          icon: Icon(
                            _controller.value.isPlaying
                                ? Icons.pause
                                : Icons.play_arrow,
                          ),
                        ),
                      ],
                    ),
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

class _RecordingPlaybackScreenState extends State<RecordingPlaybackScreen> with WidgetsBindingObserver {
  late final VideoPlayerController _controller;
  String? _error;
  double? _seekPreviewMs;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = VideoPlayerController.file(widget.file);
    _controller.addListener(_onVideoChanged);
    _controller.initialize().then((_) {
      if (mounted) setState(() {});
    }).catchError((Object error) {
      if (mounted) setState(() => _error = 'Video could not be opened. The file may be unavailable or unsupported.');
    });
  }

  void _onVideoChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && _controller.value.isPlaying) _controller.pause();
  }

  Future<void> _shareVideo() async {
    try {
      await RecordingShareService().share(widget.file,
          subject: 'AK TELEPROMP RECORDER recording', title: 'Share recording');
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not share recording: $error')));
    }
  }

  String _time(Duration duration) {
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.removeListener(_onVideoChanged);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final initialized = _controller.value.isInitialized;
    final duration = initialized ? _controller.value.duration : Duration.zero;
    final position = initialized ? _controller.value.position : Duration.zero;
    final maxMs = duration.inMilliseconds.toDouble();
    final currentMs = position.inMilliseconds.clamp(0, duration.inMilliseconds).toDouble();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Play Recording'),
        actions: [
          IconButton(
            onPressed: _shareVideo,
            icon: const Icon(Icons.share_outlined),
            tooltip: 'Share recording',
          ),
        ],
      ),
      body: Center(
        child: _error != null
            ? Padding(
                padding: const EdgeInsets.all(24),
                child: Text(_error!, textAlign: TextAlign.center),
              )
            : !initialized
                ? const CircularProgressIndicator()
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
                      Row(
                        children: [
                          IconButton(
                            onPressed: () {
                              if (_controller.value.isPlaying) {
                                _controller.pause();
                              } else {
                                if (_controller.value.isCompleted || _controller.value.position >= duration) _controller.seekTo(Duration.zero);
                                _controller.play();
                              }
                            },
                            icon: Icon(
                              _controller.value.isPlaying
                                  ? Icons.pause_circle
                                  : Icons.play_circle,
                            ),
                            iconSize: 48,
                          ),
                          Expanded(
                            child: Slider(
                              min: 0,
                              max: maxMs > 0 ? maxMs : 1,
                              value: (_seekPreviewMs ?? currentMs).clamp(0, maxMs > 0 ? maxMs : 1).toDouble(),
                              onChanged: (value) => setState(() => _seekPreviewMs = value),
                              onChangeEnd: (value) {
                                setState(() => _seekPreviewMs = null);
                                _controller.seekTo(Duration(milliseconds: value.round()));
                              },
                            ),
                          ),
                        ],
                      ),
                      Text('${_time(position)} / ${_time(duration)}'),
                    ],
                  ),
      ),
    );
  }
}

class SavedPhotoPreviewScreen extends StatelessWidget {
  const SavedPhotoPreviewScreen({
    super.key,
    required this.file,
    this.imageBuilder,
  });

  final File file;
  final Widget Function(BuildContext context, File file)? imageBuilder;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        automaticallyImplyLeading: false,
        leading: IconButton(
          tooltip: 'Close photo preview',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back),
        ),
        title: Text(
          file.uri.pathSegments.last,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: 'Share photo',
            onPressed: () async {
              try {
                await RecordingShareService().share(
                  file,
                  subject: 'AK TELEPROMP RECORDER photo',
                  title: 'Share photo',
                );
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Could not share this photo.')),
                  );
                }
              }
            },
            icon: const Icon(Icons.share_outlined),
          ),
        ],
      ),
      body: Center(
        child: InteractiveViewer(
          minScale: 0.8,
          maxScale: 5,
          child: imageBuilder?.call(context, file) ??
              Image.file(
                file,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Text(
                  'This photo could not be opened.',
                  style: TextStyle(color: Colors.white),
                ),
              ),
        ),
      ),
    );
  }
}
