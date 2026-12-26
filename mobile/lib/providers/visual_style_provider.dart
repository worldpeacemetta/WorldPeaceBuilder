import 'package:flutter_riverpod/flutter_riverpod.dart';

enum VisualStyle { atTable, classic }

final visualStyleProvider = Provider<VisualStyle>((ref) => VisualStyle.atTable);
