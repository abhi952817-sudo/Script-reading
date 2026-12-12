import 'dart:async';

import 'package:flutter/services.dart';

import '../models/script_token.dart';
import '../utils/speech_locale_resolver.dart';
import '../utils/text_normalizer.dart';
import 'matched_line_alignment_service.dart';

typedef LiveAlignmentUpdateCallback = void Function(LiveAlignmentUpdate update);
typedef LiveCaptureStatusCallback = void Function(String message);

/// Word offsets must increase strictly. Android returns zero when requested
/// word timing is unsupported; repeated timestamps are ambiguous and unsafe.
class LiveRecognitionTimestampValidator {
  int? _lastTimestampMs;

  int validate(int timestampMs) {
    if (timestampMs < 0) {
      throw RangeError.value(timestampMs, 'timestampMs');
    }
    final previous = _lastTimestampMs;
    if (previous != null && timestampMs <= previous) {
      throw StateError(
        'Recognition word timestamps must strictly increase. '
        'Received $timestampMs ms after $previous ms.',
      );
    }
    _lastTimestampMs = timestampMs;
    return timestampMs;
  }

  void reset() => _lastTimestampMs = null;
}

/// Converts native Strict Live startup errors to actionable messages while
/// leaving screen structure and controls unchanged.
String describeStrictLiveStartupError(Object error) {
  if (error is! PlatformException) return error.toString();

  switch (error.code) {
    case 'DEVICE_LOW_MEMORY':
      return 'Strict Live was not started because Android reports critically low free memory. Close other apps and retry. If this repeats, this phone may not have enough available memory to run camera, microphone, audio encoding and on-device recognition together. Normal Video or Simple Reading can be used instead.';
    case 'ON_DEVICE_RECOGNITION_UNAVAILABLE':
      return 'Strict Live needs an installed Android on-device speech recognizer. No network fallback was used. Enable or install an on-device speech service, or use Normal Video / Simple Reading.';
    case 'LIVE_WORD_TIMING_UNAVAILABLE':
      return 'Strict Live requires Android 14 or newer with live word-timing support. Normal Video and Simple Reading remain available.';
    case 'LIVE_CAPTURE_ALREADY_ACTIVE':
      return 'A Strict Live audio session is already active. Stop the current recording before starting another.';
    default:
      final message = error.message?.trim() ?? '';
      return message.isEmpty ? error.toString() : message;
  }
}

class LiveMatchedAudioCaptureResult {
  const LiveMatchedAudioCaptureResult({
    required this.audioPath,
    required this.durationMs,
    required this.audioStartElapsedRealtimeNanos,
    required this.recognitionSessionStartElapsedRealtimeNanos,
    required this.recognitionComplete,
    required this.recognitionError,
    required this.captureError,
    required this.capturedFrames,
  });

  final String audioPath;
  final int durationMs;
  final int audioStartElapsedRealtimeNanos;
  final int recognitionSessionStartElapsedRealtimeNanos;
  final bool recognitionComplete;
  final String? recognitionError;
  final String? captureError;
  final int capturedFrames;
}

/// Bridges native single-microphone AudioRecord capture to the incremental
/// strict line matcher. Only finalized RecognitionPart word timings count.
class LiveMatchedRecordingService {
  static const MethodChannel _defaultMethodChannel =
      MethodChannel('com.voicereader/live_matched_audio');
  static const EventChannel _defaultEventChannel =
      EventChannel('com.voicereader/live_matched_audio_events');

  LiveMatchedRecordingService({
    MethodChannel? methodChannel,
    Stream<dynamic> Function()? eventStreamFactory,
  })  : _methodChannel = methodChannel ?? _defaultMethodChannel,
        _eventStreamFactory = eventStreamFactory ??
            (() => _defaultEventChannel.receiveBroadcastStream());

  final MethodChannel _methodChannel;
  final Stream<dynamic> Function() _eventStreamFactory;

  final MatchedLineAlignmentService _alignmentService =
      const MatchedLineAlignmentService();

  StreamSubscription<dynamic>? _eventSubscription;
  LiveMatchedLineAlignmentSession? _alignment;
  LiveAlignmentUpdateCallback? _onUpdate;
  LiveCaptureStatusCallback? _onStatus;
  LiveCaptureStatusCallback? _onError;

  bool _active = false;
  bool _failed = false;
  String? _failureMessage;
  int _audioOffsetMs = 0;
  int _recognitionOffsetMs = 0;
  bool _timestampOffsetReady = false;
  final List<Map<dynamic, dynamic>> _earlyWordParts = [];
  final LiveRecognitionTimestampValidator _timestampValidator =
      LiveRecognitionTimestampValidator();

  bool get isActive => _active;
  bool get hasFailed => _failed;
  String? get failureMessage => _failureMessage;
  int get audioOffsetUs => _audioOffsetMs * 1000;
  int get acceptedLineCount => _alignment?.acceptedLineCount ?? 0;
  int get rejectedAttemptCount => _alignment?.rejectedAttemptCount ?? 0;
  int get pendingWordCount => _alignment?.pendingWordCount ?? 0;

  Future<void> _cancelEventSubscription() async {
    final subscription = _eventSubscription;
    _eventSubscription = null;
    if (subscription == null) return;
    try {
      await subscription.cancel();
    } catch (_) {
      // Native capture shutdown remains the source of truth.
    }
  }

  /// A native PlatformException is returned only after Android has handled
  /// stopCapture. In particular, the OOM/finalization failure path clears its
  /// native active-session slot before reporting the error. Mirror that state
  /// locally so this service can be started again on the same screen.
  Future<void> _releaseLocalSessionAfterNativeStopFailure(Object error) async {
    _active = false;
    _timestampOffsetReady = false;
    _earlyWordParts.clear();
    _failed = true;

    final nativeMessage =
        error is PlatformException ? error.message?.trim() : null;
    _failureMessage ??= nativeMessage == null || nativeMessage.isEmpty
        ? error.toString()
        : nativeMessage;
    await _cancelEventSubscription();
  }

  Future<int> getMonotonicTimeNanos() async {
    final value = await _methodChannel.invokeMethod<num>('getElapsedRealtimeNanos');
    if (value == null || value < 0) {
      throw StateError('Android did not return a monotonic camera timestamp.');
    }
    return value.toInt();
  }

  Future<void> start({
    required List<ScriptToken> scriptTokens,
    required String localeId,
    required String audioPath,
    required int estimatedVideoStartElapsedRealtimeNanos,
    LiveAlignmentUpdateCallback? onUpdate,
    LiveCaptureStatusCallback? onStatus,
    LiveCaptureStatusCallback? onError,
  }) async {
    if (_active) throw StateError('Live matched audio capture is already active.');
    if (scriptTokens.isEmpty) throw ArgumentError('A non-empty script is required.');
    if (!SpeechLocaleResolver.isResolvedLocaleId(localeId)) {
      throw ArgumentError(
        'A resolved script language is required before strict speech capture can start.',
      );
    }
    if (audioPath.trim().isEmpty) throw ArgumentError('A private audio output path is required.');
    if (estimatedVideoStartElapsedRealtimeNanos <= 0) {
      throw ArgumentError('A valid camera start timestamp is required.');
    }

    _failed = false;
    _failureMessage = null;
    _audioOffsetMs = 0;
    _recognitionOffsetMs = 0;
    _timestampOffsetReady = false;
    _earlyWordParts.clear();
    _timestampValidator.reset();
    _onUpdate = onUpdate;
    _onStatus = onStatus;
    _onError = onError;
    _alignment = _alignmentService.startLiveSession(scriptTokens: scriptTokens);

    await _cancelEventSubscription();
    _eventSubscription = _eventStreamFactory().listen(
      _handleNativeEvent,
      onError: (Object error) => _fail('Live recognition event stream failed: $error'),
      onDone: () {
        if (_active && !_failed) {
          _fail('The live recognition event stream closed unexpectedly.');
        }
      },
    );

    var nativeStarted = false;
    try {
      final result = await _methodChannel.invokeMapMethod<String, dynamic>(
        'startCapture',
        <String, Object>{
          'audioPath': audioPath,
          'localeId': localeId,
        },
      );
      if (result == null) {
        throw StateError('Android did not confirm live audio capture startup.');
      }
      nativeStarted = true;
      _active = true;
      final audioStart = (result['audioStartElapsedRealtimeNanos'] as num?)?.toInt();
      final recognitionStart =
          (result['recognitionSessionStartElapsedRealtimeNanos'] as num?)?.toInt();
      if (audioStart == null || audioStart <= 0 ||
          recognitionStart == null || recognitionStart <= 0) {
        throw StateError('Android did not return both audio and recognition session timestamps.');
      }
      if (audioStart < estimatedVideoStartElapsedRealtimeNanos ||
          recognitionStart < estimatedVideoStartElapsedRealtimeNanos) {
        throw StateError('A live capture timestamp preceded the camera start estimate.');
      }
      // Audio muxing uses the AudioRecord capture start; recognition word
      // timestamps are relative to SpeechRecognizer.startListening().
      _audioOffsetMs =
          ((audioStart - estimatedVideoStartElapsedRealtimeNanos) / 1000000).round();
      _recognitionOffsetMs =
          ((recognitionStart - estimatedVideoStartElapsedRealtimeNanos) / 1000000).round();
      _timestampOffsetReady = true;
      // The recognizer can produce a finalized segment before the native
      // start MethodChannel response is delivered back to Dart. Replay those
      // words only after the correct session clock offset is known.
      final earlyParts = List<Map<dynamic, dynamic>>.of(_earlyWordParts);
      _earlyWordParts.clear();
      for (final part in earlyParts) {
        _acceptFinalWordPart(part);
        if (_failed) break;
      }
      final lowRamWarning = result['lowRamDevice'] == true
          ? ' Android classifies this phone as a low-RAM device; close background apps for better stability.'
          : '';
      _onStatus?.call('Live on-device speech matching started.$lowRamWarning');
    } catch (error) {
      if (nativeStarted) {
        try {
          await _methodChannel.invokeMapMethod<String, dynamic>('stopCapture');
        } catch (_) {
          // Preserve any source file on disk; the caller reports the startup error.
        }
      }
      _active = false;
      _timestampOffsetReady = false;
      _earlyWordParts.clear();
      await _eventSubscription?.cancel();
      _eventSubscription = null;
      _alignment = null;
      if (error is PlatformException) {
        throw StateError(describeStrictLiveStartupError(error));
      }
      rethrow;
    }
  }

  void _handleNativeEvent(dynamic event) {
    if (event is! Map) return;
    final type = event['type']?.toString() ?? '';
    switch (type) {
      case 'recognitionReady':
        _onStatus?.call('On-device speech recognizer is ready.');
        return;
      case 'captureStarted':
        _onStatus?.call('Microphone audio is being captured locally.');
        return;
      case 'wordPart':
        if (!_timestampOffsetReady) {
          if (_earlyWordParts.length >= 256) {
            _fail('Too many recognition words arrived before the session clock was calibrated. Strict matching stopped safely.');
          } else {
            _earlyWordParts.add(Map<dynamic, dynamic>.from(event));
          }
        } else {
          _acceptFinalWordPart(event);
        }
        return;
      case 'segmentFinalized':
        _onStatus?.call('Speech segment finalized.');
        return;
      case 'recognitionEnded':
      case 'recognitionResults':
        _onStatus?.call('On-device speech recognition finished.');
        return;
      case 'recognitionError':
      case 'captureError':
        _fail(event['message']?.toString() ?? 'Live audio recognition failed.');
        return;
    }
  }

  void _acceptFinalWordPart(Map event) {
    if (_failed) return;
    final text = event['text']?.toString() ?? '';
    final rawTimestamp = event['timestampMs'];
    if (rawTimestamp is! num) {
      _fail('The speech provider omitted a word timestamp. Strict matching stopped.');
      return;
    }

    final words = TextNormalizer.tokenizeWords(text)
        .map(TextNormalizer.clean)
        .where((word) => word.isNotEmpty)
        .toList(growable: false);
    if (words.isEmpty) return;
    if (words.length != 1) {
      _fail(
        'The speech provider grouped multiple words into one timing part. '
        'Strict matching stopped rather than guessing word positions.',
      );
      return;
    }

    late final int timestampMs;
    try {
      timestampMs = _timestampValidator.validate(rawTimestamp.round()) +
          _recognitionOffsetMs;
    } catch (error) {
      _fail(
        'The speech service did not provide strictly increasing word timestamps. '
        'Strict matching stopped rather than exporting inaccurate clips: $error',
      );
      return;
    }
    try {
      final update = _alignment?.addWord(
        TimedRecognitionWord(text: words.single, timestampMs: timestampMs),
      );
      if (update != null) {
        _onUpdate?.call(update);
        if (update.acceptedLine != null) {
          _onStatus?.call(
            'Live match: ${update.acceptedLineCount} complete script lines accepted.',
          );
        } else if (update.rejectedAttempt) {
          _onStatus?.call(
            'A line did not match exactly. It was excluded; retry from the line start.',
          );
        }
      }
    } catch (error) {
      _fail('Live line matching stopped safely: $error');
    }
  }

  void _fail(String message) {
    if (_failed) return;
    _failed = true;
    _failureMessage = message;
    _onError?.call(message);
  }

  Future<LiveMatchedAudioCaptureResult> stop() async {
    if (!_active) throw StateError('Live matched audio capture is not active.');

    Map<String, dynamic>? result;
    try {
      result = await _methodChannel.invokeMapMethod<String, dynamic>(
        'stopCapture',
      );
    } on PlatformException catch (error) {
      await _releaseLocalSessionAfterNativeStopFailure(error);
      rethrow;
    } on MissingPluginException catch (error) {
      await _releaseLocalSessionAfterNativeStopFailure(error);
      rethrow;
    }

    if (result == null) {
      final error =
          StateError('Android did not return the finalized audio capture.');
      await _releaseLocalSessionAfterNativeStopFailure(error);
      throw error;
    }
    _active = false;

    final nativeRecognitionError = result['recognitionError']?.toString();
    if (result['recognitionComplete'] != true) {
      _fail(
        nativeRecognitionError ??
            'The on-device recognizer did not finish its segmented session.',
      );
    }
    final captureError = result['captureError']?.toString();
    if (captureError != null && captureError.isNotEmpty) {
      _fail(captureError);
    }

    await _cancelEventSubscription();

    final audioPath = result['audioPath']?.toString();
    final durationMs = (result['durationMs'] as num?)?.toInt();
    final startNanos =
        (result['audioStartElapsedRealtimeNanos'] as num?)?.toInt();
    final recognitionStartNanos =
        (result['recognitionSessionStartElapsedRealtimeNanos'] as num?)?.toInt();
    final frames = (result['capturedFrames'] as num?)?.toInt();

    if (audioPath == null ||
        audioPath.isEmpty ||
        durationMs == null ||
        durationMs <= 0 ||
        startNanos == null ||
        startNanos <= 0 ||
        recognitionStartNanos == null ||
        recognitionStartNanos <= 0 ||
        frames == null ||
        frames <= 0) {
      throw StateError('The native audio file or its timing metadata is incomplete.');
    }

    return LiveMatchedAudioCaptureResult(
      audioPath: audioPath,
      durationMs: durationMs,
      audioStartElapsedRealtimeNanos: startNanos,
      recognitionSessionStartElapsedRealtimeNanos: recognitionStartNanos,
      recognitionComplete: result['recognitionComplete'] == true && !_failed,
      recognitionError: nativeRecognitionError ?? _failureMessage,
      captureError: captureError,
      capturedFrames: frames,
    );
  }

  MatchedLineAlignmentResult finishAlignment({required int mediaDurationMs}) {
    // A speech-service failure does not invalidate lines that were already
    // accepted from finalized, timestamped segments. finish() excludes the
    // pending/failing tail through the end of the source recording.
    final session = _alignment;
    if (session == null) throw StateError('No live alignment session is available.');
    final result = session.finish(mediaDurationMs: mediaDurationMs);
    _alignment = null;
    return result;
  }

  Future<void> dispose() async {
    if (_active) {
      try {
        await stop();
      } catch (_) {}
    }
    await _cancelEventSubscription();
    _earlyWordParts.clear();
    _timestampOffsetReady = false;
    _alignment = null;
    _onUpdate = null;
    _onStatus = null;
    _onError = null;
  }
}