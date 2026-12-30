import 'dart:convert';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'components.dart';

const languages = ['English', 'हिन्दी', 'اردو'];
final language = ValueNotifier<int>(0);
Map<String, dynamic> dictionary = {};
RegExp? _pattern;
Future<void> loadLanguages() async {
  dictionary = jsonDecode(await rootBundle.loadString('assets/phrases.json'));
  final keys = dictionary.keys.toList()
    ..sort((a, b) => b.length.compareTo(a.length));
  _pattern = RegExp(
    r'(?<![a-zA-Z])(?:' +
        keys.map(RegExp.escape).join('|') +
        r')(?![a-zA-Z₀-₉])',
  );
}

String tr(String text) {
  if (language.value == 0) return text;
  if (dictionary.isEmpty) return text;
  final value = text.replaceAllMapped(
    _pattern!,
    (m) => dictionary[m[0]]![language.value - 1] as String,
  );
  // Keep full Gregorian timestamps in reading order inside Urdu paragraphs.
  if (language.value == 2) {
    return value.replaceAllMapped(
      RegExp(
        r'\d{2} [^\s]+ \d{2}:\d{2}(?:–\d{2} [^\s]+ \d{2}:\d{2})?(?: IST)?',
      ),
      (m) => '\u2066${m[0]}\u2069',
    );
  }
  return value;
}

class LanguagePicker extends StatelessWidget {
  const LanguagePicker({super.key});
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Wrap(
        spacing: 16,
        children: [
          for (final (i, label) in languages.indexed)
            Semantics(
              selected: i == language.value,
              child: Tap(
                onTap: () async {
                  language.value = i;
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setInt('language', i);
                },
                child: Text(
                  label,
                  style: TextStyle(
                    fontFamilyFallback: const [
                      'NotoSansArabic',
                      'NotoSansDevanagari',
                    ],
                    color: i == language.value ? saffron : secondary,
                    decoration: i == language.value
                        ? TextDecoration.underline
                        : null,
                  ),
                ),
              ),
            ),
        ],
      ),
      if (language.value != 0)
        Text(
          '${tr("Review")}\nTranslation preview · needs native review',
          style: const TextStyle(color: saffron, fontSize: 14),
        ),
    ],
  );
}

class LocalCards extends StatelessWidget {
  const LocalCards(this.builder, {super.key});
  final WidgetBuilder builder;
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: language,
    builder: (ctx, v, _) => Directionality(
      textDirection: v == 2 ? TextDirection.rtl : TextDirection.ltr,
      child: Semantics(
        localeForSubtree: Locale(['en', 'hi', 'ur'][v]),
        child: DefaultTextStyle.merge(
          style: TextStyle(
            height: v == 2 ? 1.85 : null,
            fontFamilyFallback: [
              'NotoSansArabic',
              'NotoSansDevanagari',
              'DejaVuSans',
            ],
          ),
          child: Builder(builder: builder),
        ),
      ),
    ),
  );
}

const guides = {
  'atlas':
      'Each dot is one model point. Select a town and move through the hours.',
  'radar': 'Radar shows past echoes. A blank area can mean missing coverage.',
  'freezing': 'Compare the zero-degree height with your elevation. Moisture matters too.',
  'air': 'Particle mass and AQI are different scales. Compare like with like.',
};

class LayerGuide extends StatelessWidget {
  const LayerGuide(this.layer, {super.key});
  final String layer;
  @override
  Widget build(BuildContext context) => LocalCards(
    (ctx) => Tap(
      child: Text(tr('How to read'), style: const TextStyle(color: aqua)),
      onTap: () => showCupertinoModalPopup<void>(
        context: ctx,
        builder: (sheet) => LocalCards(
          (_) => CupertinoActionSheet(
            title: Text(tr('How to read')),
            message: Text(
              [
                tr(guides[layer]!),
                if (language.value != 0) tr('Review'),
              ].join(' · '),
            ),
            cancelButton: CupertinoActionSheetAction(
              onPressed: () => Navigator.pop(sheet),
              child: const Icon(
                CupertinoIcons.xmark_circle,
                semanticLabel: 'Close',
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
