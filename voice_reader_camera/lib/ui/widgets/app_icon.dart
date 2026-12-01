import 'package:material_ui/material_ui.dart';
import 'package:tabler_icons_plus/tabler_icons_plus.dart';

/// Shared Tabler glyph with theme-aware color and consistent action sizing.
class AppIcon extends StatelessWidget {
  final IconData icon;
  final double size;
  final Color? color;

  const AppIcon(
    this.icon, {
    super.key,
    this.size = 22,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Icon(
      icon,
      size: size,
      color: color ?? IconTheme.of(context).color ?? Theme.of(context).colorScheme.onSurface,
    );
  }
}

/// Icon-only actions always expose a tooltip/screen-reader label and a
/// minimum 48x48 logical-pixel hit target.
class AppIconButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final Color? color;

  const AppIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final foreground = color ?? Theme.of(context).colorScheme.onSurface;
    return IconButton(
      onPressed: onPressed,
      tooltip: label,
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      padding: const EdgeInsets.all(12),
      iconSize: 22,
      color: foreground,
      icon: AppIcon(icon, color: foreground),
    );
  }
}

/// Centralized icon names prevent inconsistent glyph choices across screens.
class AppIcons {
  static const microphone = TablerIcons.microphone;
  static const microphoneOff = TablerIcons.microphoneOff;
  static const record = TablerIcons.playerRecord;
  static const stop = TablerIcons.playerStop;
  static const pause = TablerIcons.playerPause;
  static const video = TablerIcons.video;
  static const videoOff = TablerIcons.videoOff;
  static const settings = TablerIcons.adjustments;
  static const refresh = TablerIcons.refresh;
  static const play = TablerIcons.playerPlay;
  static const share = TablerIcons.share;
  static const delete = TablerIcons.trash;
  static const camera = TablerIcons.camera;
  static const cameraOff = TablerIcons.cameraOff;
  static const edit = TablerIcons.edit;
  static const importFile = TablerIcons.fileImport;
  static const uploadFile = TablerIcons.fileUpload;
  static const txtFile = TablerIcons.fileTypeTxt;
  static const book = TablerIcons.book;
  static const info = TablerIcons.infoCircle;
  static const error = TablerIcons.alertCircle;
  static const textSize = TablerIcons.textSize;
  static const eye = TablerIcons.eye;
  static const lineHeight = TablerIcons.lineHeight;
  static const language = TablerIcons.language;
  static const cameraRotate = TablerIcons.cameraRotate;
  static const filter = TablerIcons.filter;
  static const sun = TablerIcons.sun;
  static const flare = TablerIcons.flare;
  static const snowflake = TablerIcons.snowflake;
  static const contrast = TablerIcons.contrast;
  static const success = TablerIcons.circleCheck;
  static const save = TablerIcons.deviceFloppy;
  static const loading = TablerIcons.loader2;
  static const fileText = TablerIcons.fileText;
}
