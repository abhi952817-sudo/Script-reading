import 'package:material_ui/material_ui.dart';

import 'ui/route_observer.dart';
import 'ui/screens/app_startup_gate.dart';
import 'ui/screens/splash_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const VoiceReaderCameraApp());
}

class VoiceReaderCameraApp extends StatelessWidget {
  const VoiceReaderCameraApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'AK TELEPROMP RECORDER',
        debugShowCheckedModeBanner: false,
        theme: ThemeData.dark(useMaterial3: true),
        navigatorObservers: [appRouteObserver],
        home: const AppStartupGate(child: SplashScreen()),
      );
}
