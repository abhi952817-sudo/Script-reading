import 'package:material_ui/material_ui.dart';

/// Keeps ads mounted only while their route is the visible top route.
final RouteObserver<PageRoute<dynamic>> appRouteObserver =
    RouteObserver<PageRoute<dynamic>>();
