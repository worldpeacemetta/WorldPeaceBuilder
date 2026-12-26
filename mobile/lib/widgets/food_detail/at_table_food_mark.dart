import 'package:flutter/material.dart';

import '../at_table_pictogram.dart';

class AtTableFoodMark extends StatelessWidget {
  const AtTableFoodMark({super.key, required this.category, this.size = 46});

  final String? category;
  final double size;

  @override
  Widget build(BuildContext context) => AtTablePictogram(
    art: _art[category] ?? _art['other']!,
    iconSize: size * .47,
    surfaceSize: size,
    viewBox: '0 0 40 40',
    strokeWidth: 2.25,
  );
}

const _art = <String, AtTablePictogramArt>{
  'fruit': (
    tone: AtTablePictogramTone.plum,
    paths: '''
<path d="M17 11c0-2 2-4 5-4s5 2 5 5c0 3 2 5 4 7 3 3 4 6 3 9-2 8-20 8-24 0-2-4 0-7 3-10 2-2 4-4 4-7Zm5-5c0-2 2-3 5-3m-6 7c-2-4-6-4-8-3 1 4 4 5 7 4"/>
''',
  ),
  'vegetable': (
    tone: AtTablePictogramTone.sage,
    paths: '''
<path d="M23 13c4-3 9 2 6 6L10 34c-2 1-3 0-2-2l11-16c1-1 2-2 4-3Zm2 0c-1-4 0-6 2-8m1 9c2-4 4-6 7-6m-5 8c2-2 4-2 7-2M19 18l4 4m-9 3 3 3"/>
''',
  ),
  'meat': (
    tone: AtTablePictogramTone.brick,
    paths: '''
<path d="M8 16c3-4 10-1 14-4s8-7 13-2c5 5 2 14-3 19-4 4-10 4-16 4S4 27 5 22c0-2 1-4 3-6Z"/><path d="M10 19c3-3 9 0 15-4 3-2 5-4 7-2 2 3 0 9-3 12-4 4-10 4-14 4-5-1-8-7-5-10Z" opacity=".7"/>
''',
  ),
  'eggProducts': (
    tone: AtTablePictogramTone.ochre,
    paths: '''
<path d="M20 5c6 0 12 11 12 18a12 12 0 0 1-24 0c0-7 6-18 12-18Z"/><circle cx="20" cy="24" r="5"/>
''',
  ),
  'fish': (
    tone: AtTablePictogramTone.sea,
    paths: '''
<path d="M12 20q10-14 23 0-13 14-23 0Zm0 0-7-7v14l7-7Zm14-8q-4 8 0 16"/><circle cx="30" cy="19" r="1.3" fill="currentColor" stroke="none"/>
''',
  ),
  'plantProtein': (
    tone: AtTablePictogramTone.sage,
    paths: '''
<path d="M7 25C10 10 24 6 34 8c-1 8-7 19-17 23-5 2-10 0-10-6Zm1 1q8 2 22-13m4-5 3-3"/><circle cx="14" cy="22" r="1.6"/><circle cx="20" cy="17" r="1.6"/><circle cx="26" cy="13" r="1.4"/>
''',
  ),
  'supplement': (
    tone: AtTablePictogramTone.taupe,
    paths: '''
<path d="M8 18h16v6a7 7 0 0 1-7 7h-2a7 7 0 0 1-7-7Zm16 1 9-6q4-1 4 3l-13 8M9 18q3-5 7-5t7 5M5 31h22"/><circle cx="17" cy="9" r="1.1" fill="currentColor" stroke="none"/>
''',
  ),
  'breadBakery': (
    tone: AtTablePictogramTone.ochre,
    paths: '''
<path d="M5 23c0-6 7-11 15-11s15 5 15 11v4q0 3-4 3H9q-4 0-4-3Zm2 1h26M13 16l3 5m2-8 3 6m2-6 3 6"/>
''',
  ),
  'cereals': (
    tone: AtTablePictogramTone.ochre,
    paths: '''
<path d="M6 22h28l-3 5a12 12 0 0 1-11 6h-1a12 12 0 0 1-11-6Zm8 13h11m1-14 6-12m-5 2 5-4q3-1 4 2l-3 4M10 19l2-3m4 3 2-4m4 4 1-2"/>
''',
  ),
  'grains': (
    tone: AtTablePictogramTone.ochre,
    paths: '''
<path d="M17 34 23 9m-3 17q-9-1-9-8 6 1 9 8Zm1-3q8 0 10-7-6 0-10 7Zm0-4q-7-1-7-8 5 1 7 8Zm2-1q8 0 8-7-5 1-8 7Zm0-6q-4-4 1-9 4 5-1 9Z"/>
''',
  ),
  'nutsSeeds': (
    tone: AtTablePictogramTone.taupe,
    paths: '''
<path d="M7 26Q8 14 22 8c4 11 1 22-8 24-4 1-7-2-7-6Zm5 1 7-13m9 12c0-4 3-6 6-7 1 4 0 9-3 10-2 1-3-1-3-3Z"/><path d="m25 33 2-2m4 3 2-2" opacity=".7"/>
''',
  ),
  'milk': (
    tone: AtTablePictogramTone.sea,
    paths: '''
<path d="M11 14h13v20H11Zm13 0 6 4v16h-6M11 14l5-7h9l5 11m-14-11v-3h9v3m-8 13c-3 4-3 7 0 7s3-3 0-7Z"/>
''',
  ),
  'yogurt': (
    tone: AtTablePictogramTone.plum,
    paths: '''
<path d="M9 16h22l-3 17H12Zm-2-4h26v4H7m4-4 3-5h12l3 5m-12 12q3-3 6 0-3 4-6 0Z"/>
''',
  ),
  'cheese': (
    tone: AtTablePictogramTone.ochre,
    paths: '''
<path d="M6 24 29 10l5 11v10H6v-7Zm0 0 28-3"/><circle cx="15" cy="27.5" r="1.1"/><circle cx="26" cy="25.5" r="1.2"/><circle cx="25" cy="17" r="1.2"/>
''',
  ),
  'creamsButters': (
    tone: AtTablePictogramTone.ochre,
    paths: '''
<path d="m8 18 8-7 17 4v11l-9 6-16-4Zm0 0 16 4 9-7m-9 7v10M5 31l19 5 11-7M14 16l6-3"/>
''',
  ),
  'cookingOil': (
    tone: AtTablePictogramTone.sage,
    paths: '''
<path d="M15 5h10v4h-3v6l7 6v13H11V21l7-6V9h-3Zm-3 15h16m-8 3c-3 3-4 7 0 7s3-4 0-7Z"/>
''',
  ),
  'dressing': (
    tone: AtTablePictogramTone.brick,
    paths: '''
<path d="M6 16q4 3 14 3h7q3 0 4 3c3-4 7-2 6 1-1 2-3 3-7 4-2 4-6 6-12 6-7 0-10-6-12-17Zm5 5q6 4 15 2m-11 13h11"/>
''',
  ),
  'homeRecipe': (
    tone: AtTablePictogramTone.brick,
    paths: '''
<path d="M8 8h20v24H11a3 3 0 0 1-3-3Zm5 0v18m-5 3q0-3 3-3h17m4-12v14m-2-12h4m-16-1h5m-5 5h5"/>
''',
  ),
  'outsideMeal': (
    tone: AtTablePictogramTone.brick,
    paths: '''
<path d="M8 19h24l-3 14H11Zm-2-4 9 1 4-7 5 7 10-1-2 4H8Zm11 8v5m6-5v5"/>
''',
  ),
  'sweet': (
    tone: AtTablePictogramTone.plum,
    paths: '''
<path d="M13 16q6-5 13 0v8q-6 5-13 0Zm0 0-8-4 2 8-2 8 8-4m13-8 9-4-2 8 2 8-9-4m-8-6 3 4"/>
''',
  ),
  'beverage': (
    tone: AtTablePictogramTone.sea,
    paths: '''
<path d="M11 15h18l-3 19H14Zm9 0 3-8 7-2m-18 17q4-2 8 0t8 0m-10 5h1"/>
''',
  ),
  'other': (
    tone: AtTablePictogramTone.taupe,
    paths: '''
<path d="M7 24h26l-4 6a9 9 0 0 1-7 3h-4a9 9 0 0 1-7-3Z"/><g fill="currentColor" stroke="none"><circle cx="14" cy="18" r="1.7"/><circle cx="20" cy="17" r="1.7"/><circle cx="26" cy="18" r="1.7"/></g>
''',
  ),
};
