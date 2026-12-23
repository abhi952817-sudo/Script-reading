import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:voice_reader_camera/ui/widgets/camera_zoom_dial.dart';

void main() {
  testWidgets('semicircular dial maps touch across the 1x–10x arc', (tester) async {
    var selected = 1.0;
    double? committed;
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: CameraZoomDial(
              value: selected,
              minimumZoom: 1,
              supportedMaximumZoom: 10,
              onChanged: (value) => selected = value,
              onChangeEnd: (value) => committed = value,
            ),
          ),
        ),
      ),
    );

    final rect = tester.getRect(find.byType(CameraZoomDial));
    await tester.dragFrom(
      Offset(rect.left + 5, rect.bottom - 18),
      Offset(rect.width - 10, 0),
    );
    await tester.pump();
    expect(selected, greaterThan(9.5));
    expect(committed, greaterThan(9.5));

    selected = 1;
    committed = null;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: CameraZoomDial(
              value: selected,
              minimumZoom: 1,
              supportedMaximumZoom: 4,
              onChanged: (value) => selected = value,
              onChangeEnd: (value) => committed = value,
            ),
          ),
        ),
      ),
    );
    final limitedRect = tester.getRect(find.byType(CameraZoomDial));
    await tester.dragFrom(
      Offset(limitedRect.left + 5, limitedRect.bottom - 18),
      Offset(limitedRect.width - 10, 0),
    );
    await tester.pump();
    expect(selected, lessThanOrEqualTo(4));
    expect(committed, lessThanOrEqualTo(4));
  });

  testWidgets('uses the full dial width for the device supported zoom range',
      (tester) async {
    var selected = 1.0;
    var committed = 1.0;
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: CameraZoomDial(
              value: selected,
              minimumZoom: 1,
              supportedMaximumZoom: 4,
              onChanged: (value) => selected = value,
              onChangeEnd: (value) => committed = value,
            ),
          ),
        ),
      ),
    );

    final rect = tester.getRect(find.byType(CameraZoomDial));
    await tester.tapAt(Offset(rect.left + rect.width / 2, rect.center.dy));
    await tester.pump();

    expect(selected, closeTo(2.5, 0.01));
    expect(committed, closeTo(2.5, 0.01));
  });

  testWidgets('outside tap dismisses zoom overlay without dismissing on dial tap',
      (tester) async {
    var dismissCount = 0;
    var selected = 1.0;
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CameraZoomOverlay(
            bottomPadding: 0,
            onDismiss: () => dismissCount++,
            dial: CameraZoomDial(
              value: selected,
              minimumZoom: 1,
              supportedMaximumZoom: 10,
              onChanged: (value) => selected = value,
              onChangeEnd: (value) => selected = value,
            ),
          ),
        ),
      ),
    );

    await tester.tapAt(tester.getCenter(find.byType(CameraZoomDial)));
    await tester.pump();
    expect(dismissCount, 0);

    await tester.tapAt(const Offset(12, 12));
    await tester.pump();
    expect(dismissCount, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('system Back closes zoom overlay and keeps camera route open',
      (tester) async {
    var dismissCount = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CameraZoomOverlay(
            bottomPadding: 0,
            onDismiss: () => dismissCount++,
            dial: const SizedBox(
              width: 200,
              height: 120,
              child: Center(child: Text('Zoom dial')),
            ),
          ),
        ),
      ),
    );

    await tester.binding.handlePopRoute();
    await tester.pump();

    expect(dismissCount, 1);
    expect(find.text('Zoom dial'), findsOneWidget);
    expect(find.byType(Scaffold), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

}
