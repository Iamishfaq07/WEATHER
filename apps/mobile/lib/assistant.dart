import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';

import 'companion.dart';
import 'components.dart';
import 'outlook.dart';
import 'weather.dart';

const glow = Color(0xff99f5ec);
const frosted = Color(0x1affffff);

class AskButton extends StatelessWidget {
  const AskButton(this.outlook, {super.key});
  final Outlook outlook;
  @override
  Widget build(BuildContext context) => Tap(
    label: 'Ask Mausam, ${outlook.headline}',
    onTap: () => showCupertinoModalPopup<void>(
      context: context,
      builder: (_) => AskSheet(outlook),
    ),
    child: Container(
      width: 66,
      height: 66,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(color: Color(0x4434cffa), blurRadius: 20, spreadRadius: 1),
        ],
        gradient: SweepGradient(
          colors: [
            Color(0xff9fe9ff),
            Color(0xffb9a9ff),
            Color(0xff8fbeff),
            Color(0xff87ffe9),
            Color(0xff9fe9ff),
          ],
        ),
      ),
      padding: const EdgeInsets.all(1.4),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xff4294b9), Color(0xff1c426f), Color(0xff554d91)],
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(CupertinoIcons.sparkles, color: white, size: 25),
            Text(
              'Ask',
              textScaler: MediaQuery.textScalerOf(context)
                  .clamp(maxScaleFactor: 1.4),
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
            ),
          ],
        ),
      ),
    ),
  );
}

class AskSheet extends StatefulWidget {
  const AskSheet(this.outlook, {super.key});
  final Outlook outlook;
  @override
  State<AskSheet> createState() => _AskState();
}

class _AskState extends State<AskSheet> {
  final query = TextEditingController();
  final scroll = ScrollController();
  Topic topic = Topic.overview;
  bool busy = false, withModel = false;
  String? prompt;
  Timer? expiry;
  Future<void> speak([String? answer]) async {
    try {
      await companion.invokeMethod<void>('speak', answer);
    } on Exception {
      // VoiceOver and the text answer remain available without the platform channel.
    }
  }

  @override
  void initState() {
    super.initState();
    final data = widget.outlook.data;
    if (!data.demo) {
      expiry = Timer(
        data.expires.difference(
          DateTime.now().toUtc().add(const Duration(minutes: 330)),
        ),
        () {
          unawaited(speak());
          if (mounted) setState(() {});
        },
      );
    }
  }

  @override
  void dispose() {
    unawaited(speak());
    expiry?.cancel();
    query.dispose();
    scroll.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    final input = query.text.trim();
    if (input.isEmpty || busy || widget.outlook.data.expired) return;
    unawaited(speak());
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
    });
    String? intent;
    try {
      intent = await companion
          .invokeMethod<String>('topic', input)
          .timeout(const Duration(seconds: 6));
    } on Exception {
      intent = null;
    }
    if (!mounted) return;
    if (scroll.hasClients) scroll.jumpTo(0);
    setState(() {
      busy = false;
      withModel = intent != null;
      prompt = input;
      query.clear();
      topic = routeQuestion(input, widget.outlook.data, model: intent);
    });
  }

  @override
  Widget build(BuildContext context) {
    final outlook = widget.outlook;
    final data = outlook.data;
    final requested = topic == Topic.unsupported
        ? null
        : outlook.requestedHour(prompt);
    final answer = outlook.describe(topic, at: requested);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .84,
          maxWidth: 620,
        ),
        decoration: sheetSurface,
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0x60ffffff),
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 14, 4),
                child: Row(
                  children: [
                    const Icon(CupertinoIcons.sparkles, color: glow),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Ask Mausam',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -.5,
                        ),
                      ),
                    ),
                    if (!data.expired)
                      Tap(
                        onTap: () => speak(
                          '${data.demo ? "Demo." : "Open-Meteo estimate."} ${data.city}. ${date(data.asOf)}, ${clock(data.asOf)}. $answer',
                        ),
                        label: 'Listen or stop reading',
                        child: const Icon(
                          CupertinoIcons.speaker_2_fill,
                          color: glow,
                          size: 22,
                        ),
                      ),
                    Tap(
                      onTap: () => Navigator.pop(context),
                      label: 'Close assistant',
                      child: const Icon(
                        CupertinoIcons.xmark_circle_fill,
                        color: secondary,
                        size: 26,
                      ),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: ListView(
                  controller: scroll,
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(18, 3, 18, 4),
                  children: [
                    Text(
                      '${data.city}  ·  ${data.demo ? "Demo" : "Open-Meteo"}  ·  ${date(data.asOf)}\n${clock(data.asOf)}  ·  ${data.demo ? "Sample forecast" : "Valid until ${clock(data.expires)}"}',
                      style: const TextStyle(
                        fontSize: 13,
                        color: secondary,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Panel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (prompt != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Text(
                                prompt!,
                                style: const TextStyle(color: secondary),
                              ),
                            ),
                          Text(
                            data.expired
                                ? 'Expired estimate'
                                : requested == null
                                ? topic.title
                                : 'Hourly forecast',
                            style: const TextStyle(
                              fontSize: 18,
                              color: glow,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Semantics(
                            liveRegion: true,
                            child: Text(
                              answer,
                              style: const TextStyle(
                                fontSize: 16,
                                height: 1.38,
                              ),
                            ),
                          ),
                          if (!data.expired && topic != Topic.unsupported) ...[
                            const SizedBox(height: 14),
                            hairline,
                            const SizedBox(height: 12),
                            _Hours(outlook, topic, requested),
                          ],
                        ],
                      ),
                    ),
                    if (!data.expired)
                      Wrap(
                        spacing: 7,
                        runSpacing: 5,
                        children: [
                          for (final item in Topic.values.where(
                            (t) => t != Topic.unsupported,
                          ))
                            Semantics(
                              selected: item == topic,
                              child: Tap(
                                onTap: () {
                                  if (busy) return;
                                  unawaited(speak());
                                  FocusScope.of(context).unfocus();
                                  scroll.jumpTo(0);
                                  setState(() {
                                    topic = item;
                                    prompt = null;
                                    withModel = false;
                                  });
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 9,
                                  ),
                                  decoration: BoxDecoration(
                                    color: topic == item ? glow : frosted,
                                    borderRadius: BorderRadius.circular(24),
                                  ),
                                  child: Text(
                                    item.title,
                                    style: TextStyle(
                                      color: topic == item ? navy : white,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    const SizedBox(height: 10),
                    Text(
                      withModel
                          ? 'Apple Intelligence matched your question to a topic. Values come from this forecast.'
                          : prompt == null
                          ? 'Questions stay on your iPhone. Apple Intelligence can identify the topic on supported devices.'
                          : 'Local topic matching · Answers use the selected forecast.',
                      style: const TextStyle(
                        fontSize: 12,
                        color: secondary,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              if (!data.expired)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                  child: CupertinoTextField(
                    controller: query,
                    maxLength: 180,
                    enabled: !busy,
                    placeholder: 'When will it rain?',
                    placeholderStyle: const TextStyle(color: secondary),
                    style: const TextStyle(color: white),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: frosted,
                      borderRadius: BorderRadius.circular(25),
                      border: Border.all(color: const Color(0x50ffffff)),
                    ),
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => submit(),
                    suffix: busy
                        ? const Padding(
                            padding: EdgeInsets.all(12),
                            child: CupertinoActivityIndicator(),
                          )
                        : Tap(
                            label: 'Ask question',
                            onTap: submit,
                            child: const Icon(
                              CupertinoIcons.arrow_up_circle_fill,
                              size: 33,
                              color: glow,
                            ),
                          ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Hours extends StatelessWidget {
  const _Hours(this.outlook, this.topic, this.requested);
  final Hour? requested;
  final Outlook outlook;
  final Topic topic;
  @override
  Widget build(BuildContext context) {
    final hours = outlook.hours;
    final mark =
        requested ??
        switch (topic) {
          Topic.temperature => outlook.high,
          Topic.dryWindow => outlook.outside.firstOrNull,
          Topic.precipitation || Topic.overview => outlook.firstWet,
          _ => null,
        };
    final count =
        (MediaQuery.sizeOf(context).width /
                MediaQuery.textScalerOf(context).scale(65))
            .floor()
            .clamp(2, 5);
    final start = (hours.indexOf(mark ?? hours.first) - count ~/ 2).clamp(
      0,
      hours.length - count,
    );
    return Row(
      children: [
        for (final h in hours.skip(start).take(count))
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 7),
              decoration: BoxDecoration(
                color: h == mark ? frosted : null,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  Text(
                    hour(h.time),
                    style: TextStyle(
                      fontSize: 12,
                      color: h == mark ? glow : secondary,
                    ),
                  ),
                  const SizedBox(height: 7),
                  SymbolView(h.sky, night: h.night, size: 24),
                  const SizedBox(height: 5),
                  Text(
                    outlook.temp(h.temperature),
                    style: const TextStyle(fontSize: 16),
                  ),
                  if (h.probability != null)
                    Text(
                      '${h.probability}%',
                      style: const TextStyle(fontSize: 11, color: aqua),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
