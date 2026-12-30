import 'package:cupertino_ui/cupertino_ui.dart';

import 'components.dart';

// Everyday wording for forecast titles that read like a model log.
const _plain = {
  'No measurable wet window in this run': 'No measurable rain or snow expected',
  'Elevated particles expected': 'Poor air expected',
};
String tr(String text) => _plain[text] ?? text;

class LocalCards extends StatelessWidget {
  const LocalCards(this.builder, {super.key});
  final WidgetBuilder builder;
  @override
  Widget build(BuildContext context) => Semantics(
    localeForSubtree: const Locale('en'),
    child: Builder(builder: builder),
  );
}

const guides = {
  'atlas': 'Each label is one model point. Blank spaces are unknown. Select a town and move through the hours.',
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
            message: Text(guides[layer]!),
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
