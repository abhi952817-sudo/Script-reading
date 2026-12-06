import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/services/speech_controller_service.dart';
import 'package:voice_reader_camera/services/speech_recognition_capability_service.dart';

class _RaceFakeRecognizer implements SpeechRecognizerAdapter {
  bool listening = false;
  int listenCalls = 0;
  int stopCalls = 0;
  final List<SpeechRecognizerResultCallback> resultHandlers = [];
  SpeechRecognizerErrorCallback? _errorHandler;
  void Function(String)? _statusHandler;
  Completer<void>? listenEntered;
  Completer<void>? listenGate;

  @override
  bool get isListening => listening;

  @override
  Future<bool> initialize({
    required SpeechRecognizerErrorCallback onError,
    required void Function(String status) onStatus,
  }) async {
    _errorHandler = onError;
    _statusHandler = onStatus;
    return true;
  }

  @override
  Future<List<String>> locales() async => const ['en_IN'];

  @override
  Future<String?> systemLocale() async => 'en_IN';

  @override
  Future<void> listen({
    required String localeId,
    required bool onDevice,
    required SpeechRecognizerResultCallback onResult,
  }) async {
    listenCalls++;
    listening = true;
    resultHandlers.add(onResult);
    final entered = listenEntered;
    if (entered != null && !entered.isCompleted) entered.complete();
    final gate = listenGate;
    if (gate != null) await gate.future;
    _statusHandler?.call('listening');
  }

  @override
  Future<void> stop() async {
    stopCalls++;
    listening = false;
    _statusHandler?.call('notListening');
  }

  void emitResult(int index, String text, bool isFinal) {
    resultHandlers[index](text, isFinal);
  }

  void emitError(String message, bool permanent) {
    _errorHandler?.call(message, permanent);
  }
}

class _RaceFakeCapabilityReader implements SpeechRecognitionCapabilityReader {
  _RaceFakeCapabilityReader({
    required this.isAndroid,
    this.pendingResponse,
    this.inspectEntered,
  });

  @override
  final bool isAndroid;
  final Completer<SpeechRecognitionCapabilities?>? pendingResponse;
  final Completer<void>? inspectEntered;

  @override
  Future<SpeechRecognitionCapabilities?> inspect({
    required String localeId,
    bool checkOfflineLanguage = true,
  }) async {
    final entered = inspectEntered;
    if (entered != null && !entered.isCompleted) entered.complete();
    final pending = pendingResponse;
    if (pending != null) return pending.future;
    return null;
  }
}

SpeechControllerService _service(
  SpeechRecognitionSessionCoordinator coordinator,
  SpeechRecognitionCapabilityReader capabilities,
) {
  return SpeechControllerService(
    coordinator: coordinator,
    capabilityReader: capabilities,
  );
}

void main() {
  group('Speech session lifecycle race protection', () {
    test('Stop during pending listen revokes callbacks and waits for native stop',
        () async {
      final adapter = _RaceFakeRecognizer()
        ..listenEntered = Completer<void>()
        ..listenGate = Completer<void>();
      final coordinator = SpeechRecognitionSessionCoordinator(adapter);
      final speech = _service(
        coordinator,
        _RaceFakeCapabilityReader(isAndroid: false),
      );
      final results = <String>[];

      final start = speech.startListening(
        localeId: 'en_IN',
        allowNetworkRecognition: false,
        onResult: (text, isFinal) => results.add(text),
      );
      await adapter.listenEntered!.future;
      expect(adapter.listening, isTrue);
      expect(coordinator.hasActiveOwner, isTrue);

      final stop = speech.stopListening();
      // The owner token is revoked synchronously; native stop is serialized
      // behind the still-pending listen operation.
      expect(coordinator.hasActiveOwner, isFalse);
      expect(await start, isFalse);
      expect(adapter.stopCalls, 0);

      adapter.listenGate!.complete();
      await stop;

      expect(adapter.listening, isFalse);
      expect(adapter.stopCalls, 1);
      expect(coordinator.hasActiveOwner, isFalse);
      adapter.emitResult(0, 'stale transcript', true);
      expect(results, isEmpty);
    });

    test('new screen supersedes old screen pending Android capability inspection',
        () async {
      final adapter = _RaceFakeRecognizer();
      final coordinator = SpeechRecognitionSessionCoordinator(adapter);
      final pending = Completer<SpeechRecognitionCapabilities?>();
      final inspectionEntered = Completer<void>();
      final oldScreen = _service(
        coordinator,
        _RaceFakeCapabilityReader(
          isAndroid: true,
          pendingResponse: pending,
          inspectEntered: inspectionEntered,
        ),
      );
      final nextScreenResults = <String>[];
      final nextScreen = _service(
        coordinator,
        _RaceFakeCapabilityReader(isAndroid: false),
      );

      final oldStart = oldScreen.startListening(
        localeId: 'en_IN',
        allowNetworkRecognition: false,
        onResult: (text, isFinal) {},
      );
      await inspectionEntered.future;

      final nextStart = nextScreen.startListening(
        localeId: 'en_IN',
        allowNetworkRecognition: false,
        onResult: (text, isFinal) => nextScreenResults.add(text),
      );

      expect(await oldStart, isFalse);
      expect(await nextStart, isTrue);
      expect(adapter.listenCalls, 1);
      expect(adapter.listening, isTrue);
      expect(coordinator.hasActiveOwner, isTrue);

      // Finish the abandoned platform probe after the second owner is active.
      pending.complete(null);
      await Future<void>.delayed(Duration.zero);

      // A late stop from the old screen cannot stop the new screen's mic.
      await oldScreen.stopListening();
      expect(adapter.listening, isTrue);
      expect(adapter.stopCalls, 0);

      adapter.emitResult(0, 'current screen transcript', true);
      expect(nextScreenResults, ['current screen transcript']);

      await nextScreen.stopListening();
      expect(adapter.listening, isFalse);
      expect(adapter.stopCalls, 1);
      expect(coordinator.hasActiveOwner, isFalse);
    });
  });
}
