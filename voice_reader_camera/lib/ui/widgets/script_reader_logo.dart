import 'package:material_ui/material_ui.dart';

const String scriptReaderLogoAsset = 'assets/images/script_reader_logo.webp';
const String scriptReaderLogoHeroTag = 'script-reader-brand-logo';

class ScriptReaderLogo extends StatelessWidget {
  const ScriptReaderLogo({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: Image.asset(
          scriptReaderLogoAsset,
          width: size,
          height: size,
          alignment: Alignment.center,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
          isAntiAlias: true,
          gaplessPlayback: true,
          semanticLabel: 'Script Reader logo',
        ),
      );
}
