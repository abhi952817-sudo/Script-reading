import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/ui/widgets/app_icon.dart';

void main() {
  testWidgets('AppIcon uses the explicit color and size', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AppIcon(
            AppIcons.camera,
            size: 28,
            color: Colors.amber,
          ),
        ),
      ),
    );

    final icon = tester.widget<Icon>(find.byType(Icon));
    expect(icon.icon, AppIcons.camera);
    expect(icon.size, 28);
    expect(icon.color, Colors.amber);
  });

  testWidgets('AppIconButton exposes a labeled 48px target and invokes action',
      (tester) async {
    var pressed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AppIconButton(
            icon: AppIcons.settings,
            label: 'Open settings',
            onPressed: () => pressed = true,
          ),
        ),
      ),
    );

    expect(find.byTooltip('Open settings'), findsOneWidget);
    final button = tester.widget<IconButton>(find.byType(IconButton));
    expect(button.constraints?.minWidth, 48);
    expect(button.constraints?.minHeight, 48);

    await tester.tap(find.byTooltip('Open settings'));
    expect(pressed, isTrue);
  });
}
