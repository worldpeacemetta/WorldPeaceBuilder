import 'package:flutter/material.dart';

import 'at_table_pictogram.dart';

class AtTableMealMark extends StatelessWidget {
  const AtTableMealMark({
    super.key,
    required this.meal,
    this.size = 20,
    this.surfaceSize,
  });

  final String meal;
  final double size;
  final double? surfaceSize;

  @override
  Widget build(BuildContext context) => AtTablePictogram(
    art: _art[meal] ?? _art['other']!,
    iconSize: size,
    surfaceSize: surfaceSize,
    viewBox: '0 9 40 40',
    strokeWidth: 2.65,
  );
}

const _art = <String, AtTablePictogramArt>{
  'breakfast': (
    tone: AtTablePictogramTone.ochre,
    paths: '''
<path d="M7 25h21v6a8 8 0 0 1-8 8h-5a8 8 0 0 1-8-8Zm21 2h3a4 4 0 0 1 0 8h-4M4 43h32M14 20q-4-3 0-7m8 7q-4-3 0-7"/>
''',
  ),
  'lunch': (
    tone: AtTablePictogramTone.sage,
    paths: '''
<path d="M7 28h26l-2 5a11 11 0 0 1-10 7h-2a11 11 0 0 1-10-7Zm9 16h8M19 27q-2-8-8-10 1 7 8 10Zm3-2q3-9 10-10-1 7-10 10ZM21 25v-8"/>
''',
  ),
  'dinner': (
    tone: AtTablePictogramTone.brick,
    paths: '''
<path d="M7 36h26m-23-3a10 10 0 0 1 20 0M18 22v-3h4v3M5 41h30M32 20v6m-3-3h6"/>
''',
  ),
  'snack': (
    tone: AtTablePictogramTone.plum,
    paths: '''
<path d="M30 22q-5 0-7 3-4-4-9-3-7 1-7 8 0 9 7 12 3 1 6-1 4 2 7 0 5-3 6-10-5 0-5-4 0-3 2-5ZM20 24q1-8-4-11m5 7q2-6 8-6-2 5-8 6Z"/>
''',
  ),
  'other': (
    tone: AtTablePictogramTone.taupe,
    paths: '''
<circle cx="20" cy="29" r="13"/><path d="M12 24a9 9 0 0 1 16 0M12 34a9 9 0 0 0 16 0" opacity=".66"/><g fill="currentColor" stroke="none"><circle cx="15" cy="29" r="1.55"/><circle cx="20" cy="29" r="1.55"/><circle cx="25" cy="29" r="1.55"/></g>
''',
  ),
};
