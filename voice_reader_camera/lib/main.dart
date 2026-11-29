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
    return MaterialApp(
      title: 'Voice Reader & Camera',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true),
      home: const TeleprompterCameraScreen(),
    );
  }
}
