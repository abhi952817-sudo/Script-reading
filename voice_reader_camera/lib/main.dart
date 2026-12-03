import 'package:material_ui/material_ui.dart';
import 'ui/screens/teleprompter_camera_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const VoiceReaderCameraApp());
}

class VoiceReaderCameraApp extends StatelessWidget {
  const VoiceReaderCameraApp({super.key});

  @override
  Widget build(BuildContext context) {
    final baseTheme = ThemeData.dark(useMaterial3: true);
    final colorScheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF8B7CF6),
      brightness: Brightness.dark,
    );
    return MaterialApp(
      title: 'Voice Reader & Camera',
      debugShowCheckedModeBanner: false,
      theme: baseTheme.copyWith(
        colorScheme: colorScheme,
        iconTheme: IconThemeData(
          size: 22,
          color: colorScheme.onSurface,
        ),
        primaryIconTheme: IconThemeData(
          size: 22,
          color: colorScheme.onPrimary,
        ),
      ),
      home: const TeleprompterCameraScreen(),
    );
  }
}
