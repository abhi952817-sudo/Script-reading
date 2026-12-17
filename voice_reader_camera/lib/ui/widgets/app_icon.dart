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
  Widget build(BuildContext context) => Icon(
        icon,
        size: size,
        color: color ??
            IconTheme.of(context).color ??
            Theme.of(context).colorScheme.onSurface,
      );
}

/// Icon-only actions expose a tooltip and a 48x48 minimum hit target.
class AppIconButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final Color? color;
  final double iconSize;

  const AppIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.color,
    this.iconSize = 22,
  });

  @override
  Widget build(BuildContext context) {
    final foreground = color ?? Theme.of(context).colorScheme.onSurface;
    return IconButton(
      onPressed: onPressed,
      tooltip: label,
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      padding: const EdgeInsets.all(12),
      iconSize: iconSize,
      color: foreground,
      icon: AppIcon(icon, size: iconSize, color: foreground),
    );
  }
}

/// Centralized icon names keep glyph choices consistent across screens.
class AppIcons {
  static const arrowLeft = TablerIcons.arrowLeft;
  static const arrowUp = TablerIcons.arrowUp;
  static const arrowDown = TablerIcons.arrowDown;
  static const arrowRight = TablerIcons.arrowRight;
  static const chevronDown = TablerIcons.chevronDown;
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
  static const cameraRotate = TablerIcons.cameraRotate;
  static const edit = TablerIcons.edit;
  static const importFile = TablerIcons.fileImport;
  static const book = TablerIcons.book;
  static const info = TablerIcons.infoCircle;
  static const error = TablerIcons.alertCircle;
  static const textSize = TablerIcons.textSize;
  static const eye = TablerIcons.eye;
  static const lineHeight = TablerIcons.lineHeight;
  static const language = TablerIcons.language;
  static const filter = TablerIcons.filter;
  static const dotsVertical = TablerIcons.dotsVertical;
  static const sun = TablerIcons.sun;
  static const flare = TablerIcons.flare;
  static const snowflake = TablerIcons.snowflake;
  static const contrast = TablerIcons.contrast;
  static const success = TablerIcons.circleCheck;
  static const fileText = TablerIcons.fileText;
}
