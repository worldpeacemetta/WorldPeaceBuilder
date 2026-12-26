import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../models/badge.dart';
import '../theme.dart';
import 'at_table.dart';

typedef _Palette = ({
  String top,
  String bottom,
  String rim,
  String ink,
  String highlight,
});

const _sage = (
  top: '#E7ECD9',
  bottom: '#99B18A',
  rim: '#536C47',
  ink: '#29462E',
  highlight: '#F3F5E7',
);
const _ochre = (
  top: '#F9E3B3',
  bottom: '#DFAD59',
  rim: '#9D5A28',
  ink: '#763D19',
  highlight: '#FFF1CD',
);
const _brick = (
  top: '#F4CABA',
  bottom: '#D98870',
  rim: '#A14532',
  ink: '#782A20',
  highlight: '#FFE5D9',
);
const _plum = (
  top: '#EAD4DD',
  bottom: '#CB9CB0',
  rim: '#80506B',
  ink: '#562A47',
  highlight: '#F8E8EE',
);

class AtTableBadge extends StatelessWidget {
  const AtTableBadge({
    super.key,
    required this.def,
    required this.size,
    this.locked = false,
  });

  final BadgeDef def;
  final double size;
  final bool locked;

  static Color accentFor(BadgeDef def, BuildContext context) {
    final colors = AppColorScheme.of(context);
    return switch (def.category) {
      'Logging Milestones' => colors.proteinColor,
      'Protein Streaks' || 'Protein Milestones' => colors.carbsColor,
      'Perfect Days' || 'Food Database' => colors.fatColor,
      'Special' when def.stringId == 'veggie_streak_7' => colors.proteinColor,
      _ => colors.kcalColor,
    };
  }

  _Palette _palette(bool dark) {
    if (locked) {
      return dark
          ? (
              top: '#382C26',
              bottom: '#302521',
              rim: '#8D7563',
              ink: '#C3A994',
              highlight: '#594438',
            )
          : (
              top: '#F2E9DA',
              bottom: '#EBE0CE',
              rim: '#CAB9A2',
              ink: '#756655',
              highlight: '#FFF8EE',
            );
    }
    return switch (def.category) {
      'Logging Milestones' => _sage,
      'Protein Streaks' || 'Protein Milestones' => _plum,
      'Perfect Days' || 'Food Database' => _ochre,
      'Special' when def.stringId == 'veggie_streak_7' => _sage,
      _ => _brick,
    };
  }

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    final palette = _palette(Theme.of(context).brightness == Brightness.dark);
    final face = _faceFor(def);
    final illustration = _outlineFor(def.shape) + face.art;
    final svg =
        '''
<svg xmlns="http://www.w3.org/2000/svg" width="120" height="120" viewBox="0 0 120 120">
  <defs><linearGradient id="enamel" x1="0%" y1="0%" x2="95%" y2="100%"><stop offset="0%" stop-color="${palette.top}"/><stop offset="100%" stop-color="${palette.bottom}"/></linearGradient></defs>
  ${illustration.replaceAll('RIM_COLOR', palette.rim).replaceAll('INK_COLOR', palette.ink).replaceAll('HIGHLIGHT_COLOR', palette.highlight)}
</svg>''';
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (!locked)
              Positioned(
                left: size * .14,
                right: size * .14,
                bottom: size * .09,
                height: size * .22,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(size),
                    boxShadow: [
                      BoxShadow(
                        blurRadius: size * .11,
                        color: accentFor(def, context).withValues(alpha: .25),
                      ),
                    ],
                  ),
                ),
              ),
            SvgPicture.string(
              svg,
              width: size,
              height: size,
              excludeFromSemantics: true,
            ),
            if (face.number case final number?)
              Positioned(
                top: size * face.numberTop,
                left: size * .18,
                right: size * .18,
                height: size * .22,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    number,
                    style: AtTable.display(context, size * face.numberSize)
                        .copyWith(
                          color: Color(
                            int.parse(palette.ink.substring(1), radix: 16) |
                                0xFF000000,
                          ),
                        ),
                  ),
                ),
              ),
            if (locked)
              Positioned(
                right: size * .015,
                bottom: size * .04,
                child: Container(
                  width: size * .24,
                  height: size * .24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: cs.card,
                    border: Border.all(color: cs.border, width: .8),
                  ),
                  child: Icon(
                    Icons.lock_outline_rounded,
                    size: size * .14,
                    color: cs.textMuted,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

typedef _Face = ({
  String art,
  String? number,
  double numberTop,
  double numberSize,
});

_Face _faceFor(BadgeDef def) {
  final tier = RegExp(r'\d+$').stringMatch(def.icon);
  _Face face(
    String art, {
    String? number,
    double top = .64,
    double size = .22,
  }) => (art: art, number: number, numberTop: top, numberSize: size);

  if (_badgeArtwork[def.icon] case final artwork?) {
    final number = switch (def.icon) {
      'hatTrick' => '3',
      'perfectWeek' || 'greenweek' => '7',
      'perfectMonth' => '30',
      _ => tier,
    };
    return face(
      '<g fill="none" stroke="INK_COLOR" stroke-width="2.7" '
      'stroke-linecap="round" stroke-linejoin="round">$artwork</g>',
      number: number,
      size: .175,
    );
  }

  return switch (def.icon) {
    'footprint' => face(_footprints),
    'perfectStar' => face(_perfectStar),
    'proteinFirst' => face('<g transform="translate(0 11)">$_protein</g>'),
    final icon when icon.startsWith('calendar') => face(
      _calendar,
      number: tier,
    ),
    final icon when icon.startsWith('muscle') || icon.startsWith('protein') =>
      face(_protein, number: tier),
    final icon when icon.startsWith('num') => face(
      _journal,
      number: tier,
      top: .61,
      size: .24,
    ),
    final icon when icon.startsWith('book') => face(_book, number: tier),
    _ => face(_journal),
  };
}

const _badgeArtwork = <String, String>{
  'rainbow': '''
<path d="M33 59a27 27 0 0 1 54 0m-48 0a21 21 0 0 1 42 0" opacity=".8"/>
<path d="M43 63a17 17 0 0 0 34 0H43Z" fill="HIGHLIGHT_COLOR" fill-opacity=".4"/>
<path d="M48 68q12 19 24 0H48Zm12 0v11m-5-11-3 6m13-6 3 6M30 72h5m-2.5-2.5v5m52-2.5h5m-2.5-2.5v5" stroke-width="1.7"/>
<path d="M57 53q-5-6-10-3 2 6 10 5m5 0q1-7 8-7-1 6-7 8" stroke-width="1.9"/>
''',
  'greenweek': '''
<path d="M39 59h42l-4 17H43l-4-17Zm-2-5h46v5H37zM45 67h30" fill="HIGHLIGHT_COLOR" fill-opacity=".35"/>
<path d="M46 54q-6-4-6-13 9 0 13 7m3 6q-4-10 4-18 8 7 6 18m4 0q0-9 10-13 1 7-5 13m-15-9v9" stroke-width="2.2"/>
<path d="M32 46v6m-3-3h6m53-3v6m-3-3h6" stroke-width="1.5"/>
''',
  'chef': '''
<path d="M42 58h36v14a9 9 0 0 1-9 9H51a9 9 0 0 1-9-9V58ZM38 58h44m-37-4q2-6 11-7h8q9 1 11 7m-19-7v-4h8v4M42 65h-6q-3 0-3 3t3 3h6m36-6h6q3 0 3 3t-3 3h-6" fill="HIGHLIGHT_COLOR" fill-opacity=".27"/>
<path d="M52 73q8 2 16 0M50 38q-4-3 0-7m10 6q-4-3 0-8m10 9q-4-3 0-7M41 88h38" stroke-width="1.8"/>
''',
  'num10': '''
<rect x="37" y="34" width="46" height="42" rx="6"/><path d="M45 34v42m22-41v18l5-3 5 3V35M52 56h9m-9 7h19"/>
''',
  'num30': '''
<path d="M60 42q-10-10-26-7v30q16-2 26 9 10-11 26-9V35q-16-3-26 7Zm0 0v32M30 43v28q16-3 30 7 11-9 30-7V43M41 46q7 0 12 4m-12 5q7 0 12 4m20-6 3 3 6-7"/>
''',
  'num100': '''
<rect x="34" y="56" width="51" height="15" rx="3"/><path d="M81 56V45H39q-4 0-4 5t4 6m6-11V33h38v12M50 33v12m-9 15v7m9-7h27m-23 5h23M31 76h58"/><path d="M91 38v10m-5-5h10M27 48v6m-3-3h6" stroke-width="1.5"/>
''',
  'protein10': '''
<path d="M35 54h50q-4 19-25 19T35 54Zm16 20h18"/><ellipse cx="46" cy="48" rx="4" ry="3"/><ellipse cx="60" cy="43" rx="4" ry="3"/><ellipse cx="73" cy="48" rx="4" ry="3"/><path d="M57 37q-8-1-8-8 7 0 8 8Zm4 0q1-8 9-9-1 7-9 9Z" stroke-width="1.8"/>
''',
  'protein20': '''
<path d="m31 53 24-11 22 11-24 13Zm0 0v14l22 10 24-13V53M53 66v11m7-38 15-7 14 8-11 6m11-6v14l-7 4"/><path d="M40 54h1m11-5h1m8 5h1m-12 5h1m18-22h1m9 3h1" stroke-width="2.1"/>
''',
  'protein50': '''
<path d="M49 66l-7 8c-5 5-11-3-8-6-5-1-5-8-1-10 3-2 5 0 7 1l7-7m0 0c-1-5 0-9 5-14 8-8 23-8 30 1s2 22-8 28c-7 4-15 4-20 1-3-2-5-4-7-8Z"/><path d="M57 48q5-7 14-7m-12 16q5-5 12-5m13 13 3 5m1-8 6 3" stroke-width="1.75"/>
''',
  'protein100': '''
<path d="M30 66h60m-54-4a24 24 0 0 1 48 0Zm6 4-3 7h42l-3-7M56 39a4 4 0 1 1 8 0m-20 17q2-6 8-9M34 33v10m-5-5h10m47-7v10m-5-5h10"/>
''',
  'hatTrick': '''
<path d="m60 29 3.9 9 9.8.9-7.4 6.4 2.2 9.6-8.5-5-8.5 5 2.2-9.6-7.4-6.4 9.8-.9Z" fill="INK_COLOR" stroke-width="1.6"/><path d="m40 47 2.8 6.2 6.7.7-5 4.5 1.4 6.6-5.9-3.5-5.9 3.5 1.4-6.6-5-4.5 6.7-.7Zm40 0 2.8 6.2 6.7.7-5 4.5 1.4 6.6-5.9-3.5-5.9 3.5 1.4-6.6-5-4.5 6.7-.7Z" stroke-width="1.8"/><path d="M47 72q13 6 26 0" stroke-width="1.5"/>
''',
  'perfectWeek': '''
<path d="M60 31q7-6 12 3 10-1 12 10 8 6 1 14 1 10-10 12-6 8-15 4-9 4-15-4-11-2-10-12-7-8 1-14 2-11 12-10 5-9 12-3Z"/><circle cx="60" cy="52" r="15" stroke-width="1.3"/><path d="M60 42v20m-10-10h20m-17-7 14 14m0-14L53 59" stroke-width="2.1"/>
''',
  'perfectMonth': '''
<path d="M75 60a22 22 0 1 1-25-28 21 21 0 0 0 25 28Z"/><path d="M71 30v15m-7.5-7.5h15m6 11v9m-4.5-4.5h9M57 72q18 5 31-9" stroke-width="1.8"/><circle cx="82" cy="68" r="1.4" fill="INK_COLOR" stroke="none"/><circle cx="59" cy="29" r="1.2" fill="INK_COLOR" stroke="none"/>
''',
  'calendar7': '''
<rect x="36" y="33" width="48" height="42" rx="8"/><path d="M37 46h46M48 30v9m24-9v9m-20 20 6 6 11-12"/>
''',
  'calendar14': '''
<rect x="32" y="33" width="44" height="38" rx="7"/><path d="M41 71v3q0 6 6 6h35q6 0 6-6V48q0-6-6-6h-6M33 45h42M44 30v9m20-9v9M42 54h24m-24 8h24"/><path d="M53 51v14" opacity=".65"/>
''',
  'calendar30': '''
<path d="M39 31H80Q86 31 86 37V62Q86 70 76 77H43Q34 77 34 68V38Q34 31 39 31Z M35 45h50m-35-16v9m20-9v9m15 24H77q-7 0-7 7v7"/><path d="M46 54h5m8 0h5m8 0h5m-31 8h5m8 0h5m-18 8h5" opacity=".78"/>
''',
  'calendar90': '''
<rect x="43" y="34" width="34" height="38" rx="6"/><path d="M44 45h32m-22-14v8m12-8v8m-14 16h16m-16 7h16M37 44q-12 17 2 31m-7-22-5-3m5 11-7-1m11 10-7 2m54-28q12 17-2 31m7-22 5-3m-5 11 7-1m-11 10 7 2"/>
''',
  'muscle7': '''
<path d="M60 33c11 0 20 18 20 28 0 8-8 15-20 15s-20-7-20-15c0-10 9-28 20-28Z"/><circle cx="60" cy="61" r="8"/><path d="M33 48h7m-3.5-3.5v7m45-14h7m-3.5-3.5v7" stroke-width="1.7"/>
''',
  'muscle14': '''
<path d="M36 56q20-25 46 0-25 24-46 0Zm0 0-9-9v18l9-9Zm35-11q-5 11 0 22m-20-23q4-9 13-9l2 7m-16 27 3 8q6 0 11-5"/><circle cx="76" cy="55" r="1" fill="INK_COLOR"/>
''',
  'muscle30': '''
<path d="M31 55h58q-4 16-18 19H49q-14-3-18-19Zm-3 0h64m-50 20h36m-21-26c-8-2-9-10-2-14 2 6 6 10 2 14Zm8 0c-1-8 5-13 12-13-1 7-6 12-12 13Z"/><path d="M39 47l-3-6m48 6 3-6" stroke-width="1.7"/>
''',
  'muscle90': '''
<circle cx="60" cy="54" r="21"/><circle cx="60" cy="54" r="14"/><path d="m52 54 5 5 10-11m-34 2q-7 15 9 23m-11-17-5-4m6 11-6 1m11 6-4 5m54-25q7 15-9 23m11-17 5-4m-6 11 6 1m-11 6 4 5"/>
''',
  'book10': '''
<path d="M36 39h48v30H36zM41 34h38v5m-33 10h13m-13 7h19m-19 6h14"/><path d="M74 49v10m-5-5h10" stroke-width="2"/>
''',
  'book25': '''
<path d="M37 39h42q5 0 5 5v25H37zM40 39v-7h36v7M34 47h3m-6 4v24h47v-6"/><path d="M45 49h17m-17 7h30m-30 6h24" opacity=".8"/>
''',
  'book50': '''
<path d="M37 37h43q5 0 5 5v29H43q-6 0-6-6V37Zm7 0v34m-7-32-3 3v26q0 7 7 7h44m-27-37v15l5-3 5 3V38m-16 22h23m-23 5h17"/>
''',
  'book100': '''
<path d="M32 73h56m-51 0V52q0-4 4-6v-8h14v8q4 2 4 6v21m6 0V50q0-4 4-6v-7h12v7q4 2 4 6v23M40 38h16m11-1h15"/><path d="M38 57h20m8 1h18m-43 7h14m14 0h12" opacity=".8"/>
''',
  'book200': '''
<path d="M60 40q-12-8-27-5v31q14-3 27 6 13-9 27-6V35q-15-3-27 5Zm0 0v32m-22-25q10 0 16 4m-16 4q10 0 16 4m12-8q6-4 16-4m-16 12q6-4 16-4"/><path d="M30 43v28q16-2 30 6 14-8 30-6V43m-30-14v-7m-4 3.5h8" stroke-width="1.6"/>
''',
};

String _outlineFor(BadgeShape shape) => switch (shape) {
  BadgeShape.circle => _circle,
  BadgeShape.star => _polygon,
  BadgeShape.shield => _shield,
  BadgeShape.rounded => _rounded,
  BadgeShape.hexagon => _hexagon,
  BadgeShape.octagon => _octagon,
};

const _rounded = '''
<rect x="9" y="9" width="102" height="102" rx="26" fill="url(#enamel)" stroke="RIM_COLOR" stroke-width="2.4"/>
<rect x="16" y="16" width="88" height="88" rx="21" fill="none" stroke="HIGHLIGHT_COLOR" stroke-width="1.25"/>
<rect x="19.5" y="19.5" width="81" height="81" rx="18" fill="none" stroke="RIM_COLOR" stroke-width=".7" opacity=".72"/>
''';

const _hexagon = '''
<path d="M53 8Q60 4 67 8L103 27Q110 31 110 39V81Q110 89 103 93L67 112Q60 116 53 112L17 93Q10 89 10 81V39Q10 31 17 27Z" fill="url(#enamel)" stroke="RIM_COLOR" stroke-width="2.4"/>
<path d="M55 15Q60 12 65 15L99 33Q103 35 103 40V80Q103 85 99 87L65 105Q60 108 55 105L21 87Q17 85 17 80V40Q17 35 21 33Z" fill="none" stroke="HIGHLIGHT_COLOR" stroke-width="1.25"/>
<path d="M56 19Q60 17 64 19L97 36Q100 38 100 41V79Q100 82 97 84L64 101Q60 103 56 101L23 84Q20 82 20 79V41Q20 38 23 36Z" fill="none" stroke="RIM_COLOR" stroke-width=".7" opacity=".72"/>
''';

const _octagon = '''
<path d="M38 9H82Q87 9 91 13L107 29Q111 33 111 38V82Q111 87 107 91L91 107Q87 111 82 111H38Q33 111 29 107L13 91Q9 87 9 82V38Q9 33 13 29L29 13Q33 9 38 9Z" fill="url(#enamel)" stroke="RIM_COLOR" stroke-width="2.4"/>
<path d="M39 16H81L104 39V81L81 104H39L16 81V39Z" fill="none" stroke="HIGHLIGHT_COLOR" stroke-width="1.25" stroke-linejoin="round"/>
<path d="M40 20H80L100 40V80L80 100H40L20 80V40Z" fill="none" stroke="RIM_COLOR" stroke-width=".7" opacity=".72" stroke-linejoin="round"/>
''';

const _calendar = '''
<g fill="none" stroke="INK_COLOR" stroke-width="3" stroke-linecap="round" stroke-linejoin="round">
 <rect x="36" y="35" width="48" height="37" rx="8"/><path d="M36 47h48m-36-16v9m24-9v9m-22 18h1m8 0h1m8 0h1m-19 6h1m8 0h1m8 0h1"/>
</g>
''';
const _journal = '''
<g fill="none" stroke="INK_COLOR" stroke-width="2.8" stroke-linecap="round" stroke-linejoin="round">
 <path d="M43 32h32q7 0 7 7v25H43q-6 0-6-5V38q0-6 6-6Zm3 0v32m9-22h17m-17 8h13m-13 8h9"/>
</g>
''';
const _protein = '''
<path d="M39 63c5-3 7-11 8-17l2-7c1-3 4-5 7-5h7q5 1 4 6l-3 4h-7l-4 10c6-4 10-4 14 0 2-4 7-6 11-4 7 3 8 11 4 16-6 8-24 8-34 5-6-2-9-5-9-8Z" fill="none" stroke="INK_COLOR" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M77 36v8m-4-4h8" stroke="INK_COLOR" stroke-width="1.6" stroke-linecap="round" opacity=".68"/>
''';
const _book = '''
<g fill="none" stroke="INK_COLOR" stroke-width="2.7" stroke-linecap="round" stroke-linejoin="round">
 <path d="M60 40q-12-8-26-5v31q14-3 26 5 12-8 26-5V35q-14-3-26 5Zm0 0v31m-19-24q7 0 13 4m-13 5q7 0 13 4m12-9q6-4 13-4m-13 13q6-4 13-4"/>
</g>
''';

const _circle = '''
<circle cx="60" cy="60" r="52" fill="url(#enamel)" stroke="RIM_COLOR" stroke-width="2.4"/><circle cx="60" cy="60" r="45" fill="none" stroke="HIGHLIGHT_COLOR" stroke-width="1.25"/><circle cx="60" cy="60" r="41" fill="none" stroke="RIM_COLOR" stroke-width=".7" stroke-opacity=".72"/>
''';

const _polygon = '''
<path d="M53 9Q60 5 67 9L98 25Q105 29 107 37L114 68Q116 76 111 82L90 106Q85 112 77 112H43Q35 112 30 106L9 82Q4 76 6 68L13 37Q15 29 22 25Z" fill="url(#enamel)" stroke="RIM_COLOR" stroke-width="2.4"/>
<path d="M55 17Q60 14 65 17L94 32Q100 36 101 42L107 68Q108 73 105 78L85 101Q82 105 76 105H44Q38 105 35 101L15 78Q12 73 13 68L19 42Q20 36 26 32Z" fill="none" stroke="HIGHLIGHT_COLOR" stroke-width="1.25"/>
<path d="M56 21Q60 19 64 21L92 35Q97 38 98 43L104 68Q105 73 102 76L82 98Q79 102 75 102H45Q41 102 38 98L18 76Q15 73 16 68L22 43Q23 38 28 35Z" fill="none" stroke="RIM_COLOR" stroke-width=".7" stroke-opacity=".72"/>
''';

const _shield = '''
<path d="M16 19Q20 14 29 14H91Q100 14 104 19Q110 23 110 33V59Q110 88 67 111Q60 115 53 111Q10 88 10 59V33Q10 23 16 19Z" fill="url(#enamel)" stroke="RIM_COLOR" stroke-width="2.4"/>
<path d="M21 25Q24 21 31 21H89Q96 21 99 25Q103 28 103 34V59Q103 84 64 105Q60 107 56 105Q17 84 17 59V34Q17 28 21 25Z" fill="none" stroke="HIGHLIGHT_COLOR" stroke-width="1.25"/>
<path d="M24 28Q27 24 33 24H87Q93 24 96 28Q100 31 100 36V59Q100 82 63 102Q60 104 57 102Q20 82 20 59V36Q20 31 24 28Z" fill="none" stroke="RIM_COLOR" stroke-width=".7" stroke-opacity=".72"/>
''';

const _footprints = '''
<!-- Two hand-drawn footprints, with light heel and solid toe marks. -->
<g fill="INK_COLOR">
<path d="M43 63c5-3 12 0 14 6 2 6-1 11-2 17-.8 4-4 8-8 7-5-1-8-4-7-8 0-5-2-8-2-12-.2-4 1-8 5-10Z"/>
<circle cx="40" cy="60" r="4"/><circle cx="47" cy="57" r="3.3"/><circle cx="54" cy="58" r="2.5"/><circle cx="59" cy="62" r="2"/>
<path d="M68 43c4-5 12-4 15 1 4 5 2 10 2 16-.1 6-3 11-8 11s-8-4-8-8c0-5-5-9-5-14 0-2 1-4 4-6Z"/>
<circle cx="66" cy="39" r="2.4"/><circle cx="71" cy="35" r="2.7"/><circle cx="78" cy="34" r="3.3"/><circle cx="85" cy="37" r="3.8"/>
</g>
<path d="M36 40h8m-4-4v8m41 35h8m-4-4v8" fill="none" stroke="INK_COLOR" opacity=".62" stroke-width="1.4" stroke-linecap="round"/>
''';

const _perfectStar = '''
<circle cx="60" cy="60" r="28" fill="none" stroke="INK_COLOR" stroke-width="1.45" stroke-dasharray="2 4" stroke-linecap="round" opacity=".8"/>
<circle cx="60" cy="60" r="22.5" fill="none" stroke="INK_COLOR" stroke-width="1.2" opacity=".68"/>
<path d="m60 43 5.3 11.6 12.7 1.5-9.4 8.6 2.5 12.5L60 71l-11.1 6.2 2.5-12.5-9.4-8.6 12.7-1.5Z" fill="INK_COLOR" stroke="INK_COLOR" stroke-width="1.5" stroke-linejoin="round"/>
<path d="M60 26v-4m0 76v-4M25 60h-4m78 0h-4" fill="none" stroke="INK_COLOR" stroke-width="2" stroke-linecap="round"/>
''';
