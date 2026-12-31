import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';

import 'companion.dart';
import 'components.dart';
import 'field_guide.dart';
import 'outlook.dart';
import 'language.dart';
import 'pilot.dart';
import 'rosette.dart';
import 'weather.dart';

const glow = Color(0xff99f5ec);
const frosted = Color(0x1affffff);
const common = [
  Topic.overview,
  Topic.precipitation,
  Topic.packing,
  Topic.air,
  Topic.dryWindow,
];

/// Urdu runs right to left even though the app's own text does not.
TextDirection reading(String text) => RegExp(r'[\u0600-\u06FF]').hasMatch(text)
    ? TextDirection.rtl
    : TextDirection.ltr;

class AskButton extends StatelessWidget {
  const AskButton(this.outlook, {super.key, this.pilot});
  final Outlook outlook;
  final Pilot? pilot;
  @override
  Widget build(BuildContext context) => Tap(
    label: 'Ask Mausam, ${outlook.headline}',
    onTap: () => showCupertinoModalPopup<void>(
      context: context,
      builder: (_) => AskSheet(outlook, pilot: pilot),
    ),
    child: const Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Rosette(size: 26),
        SizedBox(height: 4),
        Text(
          'Ask',
          style: TextStyle(
            color: paper,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}

class AskSheet extends StatefulWidget {
  const AskSheet(this.outlook, {super.key, this.pilot});
  final Outlook outlook;
  final Pilot? pilot;
  @override
  State<AskSheet> createState() => _AskState();
}

class _AskState extends State<AskSheet> {
  final query = TextEditingController();
  final scroll = ScrollController();
  Topic topic = Topic.overview;
  bool busy = false, withModel = false, all = false;
  String? prompt, note;
  AiAnswer? written;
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

  /// Asked once, before any typed question leaves the phone.
  Future<bool> consent() async {
    final pilot = widget.pilot;
    if (pilot == null) return false;
    final saved = pilot.claudeAllowed;
    if (saved != null) return saved;
    final choice = await showCupertinoDialog<bool>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('Let Claude answer?'),
        content: const Text(
          'Your typed question and the selected town go to the Mausam JK server and then to Claude, an AI service by Anthropic. Leave out private details.\n\nWithout Claude, questions stay on this iPhone and answers are simpler. You can change this later in Ask.',
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep on iPhone'),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Use Claude'),
          ),
        ],
      ),
    );
    if (choice != null) await pilot.allowClaude(choice);
    return choice ?? false;
  }

  Future<void> submit() async {
    final input = query.text.trim();
    if (input.isEmpty || busy || widget.outlook.data.expired) return;
    unawaited(speak());
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
    });
    if (planQuestion(
          widget.outlook.data,
          input,
          widget.outlook.temp(0) == '32°',
        ) !=
        null) {
      setState(() {
        busy = false;
        withModel = false;
        written = null;
        note = null;
        prompt = input;
        topic = Topic.unsupported;
        query.clear();
      });
      if (scroll.hasClients) scroll.jumpTo(0);
      return;
    }
    final claude = await consent();
    if (!mounted) return;
    String? problem;
    if (claude) {
      try {
        final answer = await widget.pilot!.ask(
          widget.outlook.data.id,
          input,
          imperial: widget.outlook.temp(0) == '32°',
        );
        if (!widget.outlook.data.demo &&
            (answer.asOf != widget.outlook.data.asOf ||
                answer.expires != widget.outlook.data.expires)) {
          throw const FormatException('Answer uses a different forecast');
        }
        if (!mounted) return;
        if (scroll.hasClients) scroll.jumpTo(0);
        setState(() {
          busy = false;
          written = answer;
          note = null;
          prompt = input;
          query.clear();
        });
        return;
      } on AskRefused catch (e) {
        problem = e.status == 429
            ? 'Too many questions for now. This answer was made on your iPhone.'
            : 'Claude could not answer. This answer was made on your iPhone.';
      } catch (_) {
        problem =
            'Claude could not be reached. This answer was made on your iPhone.';
      }
      if (!mounted) return;
    }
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
      written = null;
      note = problem;
      prompt = input;
      query.clear();
      topic = routeQuestion(input, widget.outlook.data, model: intent);
    });
  }

  @override
  Widget build(BuildContext context) {
    final outlook = widget.outlook;
    final data = outlook.data;
    final ai = data.expired ? null : written;
    final requested = topic == Topic.unsupported
        ? null
        : outlook.requestedHour(prompt);
    final plan = planQuestion(data, prompt ?? '', outlook.temp(0) == '32°');
    final answer = plan ?? ai?.text ?? outlook.describe(topic, at: requested);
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
                    const Rosette(size: 24),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Ask Mausam',
                        style: TextStyle(
                          fontFamily: 'Fraunces',
                          color: paper,
                          fontSize: 22,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -.5,
                        ),
                      ),
                    ),
                    if (!data.expired)
                      Tap(
                        onTap: () => speak(
                          '${ai != null ? "Written by AI. " : ""}${data.demo ? "Fictional demo." : "Open-Meteo estimate."} ${data.city}. ${date(data.asOf)}, ${clock(data.asOf)}. $answer',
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
                    Panel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (prompt != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Text(
                                prompt!,
                                textDirection: reading(prompt!),
                                style: const TextStyle(color: secondary),
                              ),
                            ),
                          Text(
                            data.expired
                                ? tr('Expired estimate')
                                : plan != null
                                ? 'Out & back'
                                : ai != null
                                ? 'Claude’s answer'
                                : requested == null
                                ? tr(topic.title)
                                : tr('Hourly forecast'),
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
                              textDirection: reading(answer),
                              style: const TextStyle(
                                fontSize: 16,
                                height: 1.38,
                              ),
                            ),
                          ),
                          if (ai != null || note != null) ...[
                            const SizedBox(height: 12),
                            Text(
                              ai == null
                                  ? note!
                                  : '${ai.label} ${hour(ai.asOf)} forecast, ${data.city}.',
                              style: const TextStyle(
                                fontSize: 13,
                                color: secondary,
                                height: 1.4,
                              ),
                            ),
                          ],
                          if (ai == null &&
                              !data.expired &&
                              topic != Topic.unsupported) ...[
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
                        spacing: 8,
                        children: [
                          for (final item
                              in all
                                  ? Topic.values.where(
                                      (t) => t != Topic.unsupported,
                                    )
                                  : {
                                      ...common,
                                      if (topic != Topic.unsupported) topic,
                                    })
                            Choice(
                              item.title,
                              on: ai == null && item == topic,
                              onTap: () {
                                if (busy) return;
                                unawaited(speak());
                                FocusScope.of(context).unfocus();
                                scroll.jumpTo(0);
                                setState(() {
                                  topic = item;
                                  prompt = null;
                                  written = null;
                                  note = null;
                                  withModel = false;
                                });
                              },
                            ),
                          if (!all)
                            Choice(
                              'More…',
                              on: false,
                              onTap: () => setState(() => all = true),
                            ),
                        ],
                      ),
                    const SizedBox(height: 10),
                    Text(
                      widget.pilot?.claudeAllowed == true
                          ? 'Typed questions go to Claude, an AI service by Anthropic. Topics are answered on your iPhone.'
                          : withModel
                          ? 'Apple Intelligence suggested a topic. Values come from this forecast.'
                          : 'Questions stay on your iPhone. Answers use the selected forecast.',
                      style: const TextStyle(
                        fontSize: 12,
                        color: secondary,
                        height: 1.4,
                      ),
                    ),
                    if (widget.pilot case final pilot?
                        when pilot.claudeAllowed != null)
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Tap(
                          onTap: () async {
                            if (busy) return;
                            await pilot.allowClaude(!pilot.claudeAllowed!);
                            if (mounted) setState(() => note = null);
                          },
                          child: Text(
                            pilot.claudeAllowed!
                                ? 'Keep questions on this iPhone'
                                : 'Let Claude answer typed questions',
                            style: const TextStyle(color: aqua, fontSize: 13),
                          ),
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
                    placeholder: tr('When will it rain?'),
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
