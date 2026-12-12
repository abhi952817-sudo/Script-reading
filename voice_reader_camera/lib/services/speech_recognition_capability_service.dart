import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Android's offline-language result from RecognitionSupport.
enum OfflineSpeechLocaleStatus {
  installed,
  downloadable,
  pending,
  unsupported,
  unavailable,
  notVerifiable,
  languageCheckUnavailable,
  notChecked,
  checkFailed,
  unknown,
}

/// A point-in-time snapshot of capabilities reported by the installed
/// Android RecognitionService. This deliberately contains no RAM heuristic:
/// the OS/provider owns the speech model and its resource management.
class SpeechRecognitionCapabilities {
  const SpeechRecognitionCapabilities({
    required this.apiLevel,
    required this.defaultRecognizerAvailable,
    required this.onDeviceRecognizerAvailable,
    required this.offlineLocaleStatus,
    this.matchedOfflineLocale,
    this.segmentedApiAvailable = false,
    this.wordTimingApiAvailable = false,
    this.segmentedProviderSupport = 'runtime_only',
    this.wordTimingProviderSupport = 'runtime_only',
    this.lowRamDevice = false,
    this.isLowMemory = false,
    this.memoryInfoAvailable = false,
    this.availableMemoryBytes = 0,
    this.memoryThresholdBytes = 0,
  });

  final int apiLevel;
  final bool defaultRecognizerAvailable;
  final bool onDeviceRecognizerAvailable;
  final OfflineSpeechLocaleStatus offlineLocaleStatus;
  final String? matchedOfflineLocale;

  /// API existence only. Android does not expose a general preflight flag
  /// proving that a specific recognizer provider implements these features.
  final bool segmentedApiAvailable;
  final bool wordTimingApiAvailable;
  final String segmentedProviderSupport;
  final String wordTimingProviderSupport;
  final bool lowRamDevice;
  final bool isLowMemory;
  final bool memoryInfoAvailable;
  final int availableMemoryBytes;
  final int memoryThresholdBytes;

  /// Current Android memory pressure is a temporary stop condition.
  String? get resourceBlockReason {
    if (!memoryInfoAvailable || !isLowMemory) return null;
    return 'Android reports critically low available memory right now. Close other apps and try again. Recognition was not started; this does not mean your phone is permanently unsupported.';
  }

  /// Low-RAM classification alone is advisory, not a feature blocker.
  String? get resourceWarning {
    if (!lowRamDevice || isLowMemory) return null;
    return 'Android classifies this phone as a low-RAM device. Speech recognition may be slower; close background apps for better stability.';
  }

  factory SpeechRecognitionCapabilities.fromPlatformMap(
    Map<String, dynamic> values,
  ) {
    final rawStatus = values['offlineLanguageStatus']?.toString() ?? 'unknown';
    final status = switch (rawStatus) {
      'installed' => OfflineSpeechLocaleStatus.installed,
      'downloadable' => OfflineSpeechLocaleStatus.downloadable,
      'pending' => OfflineSpeechLocaleStatus.pending,
      'unsupported' => OfflineSpeechLocaleStatus.unsupported,
      'unavailable' => OfflineSpeechLocaleStatus.unavailable,
      'not_verifiable' => OfflineSpeechLocaleStatus.notVerifiable,
      'language_check_unavailable' =>
        OfflineSpeechLocaleStatus.languageCheckUnavailable,
      'not_checked' => OfflineSpeechLocaleStatus.notChecked,
      'check_failed' => OfflineSpeechLocaleStatus.checkFailed,
      _ => OfflineSpeechLocaleStatus.unknown,
    };

    return SpeechRecognitionCapabilities(
      apiLevel: (values['apiLevel'] as num?)?.toInt() ?? 0,
      defaultRecognizerAvailable:
          values['defaultRecognizerAvailable'] == true,
      onDeviceRecognizerAvailable:
          values['onDeviceRecognizerAvailable'] == true,
      offlineLocaleStatus: status,
      matchedOfflineLocale:
          values['matchedOfflineLocale']?.toString().trim().isNotEmpty == true
              ? values['matchedOfflineLocale'].toString().trim()
              : null,
      segmentedApiAvailable: values['segmentedApiAvailable'] == true,
      wordTimingApiAvailable: values['wordTimingApiAvailable'] == true,
      segmentedProviderSupport:
          values['segmentedProviderSupport']?.toString() ?? 'runtime_only',
      wordTimingProviderSupport:
          values['wordTimingProviderSupport']?.toString() ?? 'runtime_only',
      lowRamDevice: values['lowRamDevice'] == true,
      isLowMemory: values['isLowMemory'] == true,
      memoryInfoAvailable: values['memoryInfoAvailable'] == true,
      availableMemoryBytes:
          (values['availableMemoryBytes'] as num?)?.toInt() ?? 0,
      memoryThresholdBytes:
          (values['memoryThresholdBytes'] as num?)?.toInt() ?? 0,
    );
  }

  /// Null means the app can safely attempt an offline-only session.
  /// On API 31-32 the on-device service can be verified, but Android does not
  /// provide the newer per-language preflight API; unsupported locales still
  /// fail closed at recognition time without switching to a network service.
  String? offlineBlockReason(String localeId) {
    final memoryBlock = resourceBlockReason;
    if (memoryBlock != null) return memoryBlock;
    if (apiLevel < 31) {
      return 'This Android version cannot verify a dedicated on-device speech recognizer. Network recognition remains disabled. Use Simple Reading or explicitly allow network recognition.';
    }
    if (!onDeviceRecognizerAvailable) {
      return 'This device does not provide an on-device speech-recognition service. Network recognition remains disabled.';
    }
    if (apiLevel < 33) return null;

    switch (offlineLocaleStatus) {
      case OfflineSpeechLocaleStatus.installed:
        final matched = matchedOfflineLocale?.trim() ?? '';
        if (matched.isEmpty) {
          return 'Android reported an installed offline model but did not confirm its locale. Recognition was not started to avoid using the wrong language.';
        }
        final requestedLanguage =
            localeId.replaceAll('-', '_').split('_').first.toLowerCase();
        final matchedLanguage =
            matched.replaceAll('-', '_').split('_').first.toLowerCase();
        if (requestedLanguage != matchedLanguage) {
          return 'The installed speech model does not match the script language ($localeId). The app will not switch to another language.';
        }
        return null;
      case OfflineSpeechLocaleStatus.downloadable:
        return 'The offline language model for $localeId is supported but is not installed. The app will not download it automatically; install it through the device speech settings.';
      case OfflineSpeechLocaleStatus.pending:
        return 'The offline language model for $localeId is still pending installation.';
      case OfflineSpeechLocaleStatus.unsupported:
        return 'The installed on-device speech service does not support the selected language ($localeId). The app will not switch languages or use the network.';
      case OfflineSpeechLocaleStatus.unavailable:
        return 'On-device speech recognition is unavailable on this device.';
      case OfflineSpeechLocaleStatus.notVerifiable:
      case OfflineSpeechLocaleStatus.languageCheckUnavailable:
      case OfflineSpeechLocaleStatus.notChecked:
      case OfflineSpeechLocaleStatus.checkFailed:
      case OfflineSpeechLocaleStatus.unknown:
        return 'Offline support for $localeId could not be verified. Network recognition remains disabled.';
    }
  }
}

/// Platform boundary kept injectable so capability-policy tests do not need
/// an Android runtime.
abstract interface class SpeechRecognitionCapabilityReader {
  bool get isAndroid;

  Future<SpeechRecognitionCapabilities?> inspect({
    required String localeId,
    bool checkOfflineLanguage = true,
  });
}

class SpeechRecognitionCapabilityService
    implements SpeechRecognitionCapabilityReader {
  SpeechRecognitionCapabilityService({
    MethodChannel? channel,
    TargetPlatform? platform,
    bool? isWeb,
  })  : _channel = channel ?? const MethodChannel(_channelName),
        _platform = platform ?? defaultTargetPlatform,
        _isWeb = isWeb ?? kIsWeb;

  static const String _channelName =
      'com.voicereader/speech_capabilities';

  final MethodChannel _channel;
  final TargetPlatform _platform;
  final bool _isWeb;

  @override
  bool get isAndroid => !_isWeb && _platform == TargetPlatform.android;

  @override
  Future<SpeechRecognitionCapabilities?> inspect({
    required String localeId,
    bool checkOfflineLanguage = true,
  }) async {
    if (!isAndroid) return null;
    try {
      final values = await _channel.invokeMapMethod<String, dynamic>(
        'inspect',
        <String, Object?>{
          'localeId': localeId,
          'checkOfflineLanguage': checkOfflineLanguage,
        },
      );
      if (values == null) return null;
      return SpeechRecognitionCapabilities.fromPlatformMap(values);
    } on MissingPluginException {
      // Missing native capability bridge must never be interpreted as proof
      // that offline recognition is available.
      return null;
    } on PlatformException {
      return null;
    }
  }
}
