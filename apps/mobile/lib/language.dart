import 'dart:convert';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'components.dart';

const languages = ['English', 'हिन्दी', 'اردو'];
final language = ValueNotifier<int>(0);
Map<String, dynamic> dictionary = {};
Future<void> loadLanguages() async {
  dictionary = jsonDecode(await rootBundle.loadString('assets/phrases.json'));
}

String tr(String text) {
  if (language.value == 0) return text;
  if (dictionary.containsKey(text)) return dictionary[text][language.value - 1];
  var value = text;
  for (final e in dictionary.entries) {
    if (e.key.length < 5) continue;
    value = value.replaceAll(e.key, e.value[language.value - 1]);
  }
  // Keep full Gregorian timestamps in reading order inside Urdu paragraphs.
  if (language.value == 2) {
    return value.replaceAllMapped(
      RegExp(
        r'\d{2} [A-Z][a-z]{2} \d{2}:\d{2}(?:–\d{2} [A-Z][a-z]{2} \d{2}:\d{2})?(?: IST)?',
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
      child: DefaultTextStyle.merge(
        style: const TextStyle(
          fontFamilyFallback: ['NotoSansArabic', 'NotoSansDevanagari'],
        ),
        child: Builder(builder: builder),
      ),
    ),
  );
}
