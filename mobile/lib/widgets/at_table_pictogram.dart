import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

enum AtTablePictogramTone {
  sage(0xFF455F39, 0xFFE6ECD9, 0xFFC9D6AD, 0xFF39432C),
  ochre(0xFF8A5020, 0xFFF6E5CB, 0xFFF5C087, 0xFF493123),
  brick(0xFF933E30, 0xFFF3DBD1, 0xFFF4AD96, 0xFF51302A),
  plum(0xFF7A4057, 0xFFF0DDE5, 0xFFEDB3CB, 0xFF492F3B),
  taupe(0xFF605548, 0xFFEBE3D8, 0xFFE0CBB7, 0xFF45392F),
  sea(0xFF355E60, 0xFFDFEBE5, 0xFFBEE0DC, 0xFF293E3D);

  const AtTablePictogramTone(
    this.lightInk,
    this.lightSurface,
    this.darkInk,
    this.darkSurface,
  );

  final int lightInk, lightSurface, darkInk, darkSurface;
}

typedef AtTablePictogramArt = ({AtTablePictogramTone tone, String paths});

class AtTablePictogram extends StatelessWidget {
  const AtTablePictogram({
    super.key,
    required this.art,
    required this.iconSize,
    required this.viewBox,
    required this.strokeWidth,
    this.surfaceSize,
  });

  final AtTablePictogramArt art;
  final double iconSize, strokeWidth;
  final String viewBox;
  final double? surfaceSize;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = Color(dark ? art.tone.darkInk : art.tone.lightInk);
    final glyph = SvgPicture.string(
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="$viewBox" '
      'fill="none" stroke="currentColor" stroke-width="$strokeWidth" '
      'stroke-linecap="round" stroke-linejoin="round">${art.paths}</svg>',
      width: iconSize,
      height: iconSize,
      theme: SvgTheme(currentColor: ink),
      excludeFromSemantics: true,
    );
    final size = surfaceSize;
    if (size == null) return glyph;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Color(dark ? art.tone.darkSurface : art.tone.lightSurface),
        borderRadius: BorderRadius.circular(size * .29),
      ),
      child: glyph,
    );
  }
}
