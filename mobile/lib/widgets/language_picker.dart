import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/settings_provider.dart';

class LanguagePicker extends ConsumerWidget {
  const LanguagePicker({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = Localizations.localeOf(context).languageCode;
    return Center(
      child: SegmentedButton<String>(
        segments: const [
          ButtonSegment(value: 'fr', label: Text('Français')),
          ButtonSegment(value: 'en', label: Text('English')),
        ],
        selected: {language == 'fr' ? 'fr' : 'en'},
        onSelectionChanged: (choice) =>
            ref.read(settingsProvider.notifier).setLanguage(choice.single),
      ),
    );
  }
}
