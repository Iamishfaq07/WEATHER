import 'dart:async';
import 'dart:convert';

import 'package:cupertino_ui/cupertino_ui.dart';

import 'components.dart';
import 'pilot.dart';
import 'weather.dart';

class RadarView extends StatefulWidget {
  const RadarView(this.source, {super.key});
  final Pilot source;
  @override
  State<RadarView> createState() => _RadarState();
}

class _RadarState extends State<RadarView> {
  late final Future<Json> manifest = load();
  int? selected;
  Timer? playback;
  late final Timer clockTick = Timer.periodic(
    const Duration(minutes: 1),
    (_) => setState(() {}),
  );
  Future<Json> load() async {
    final Json m = jsonDecode(await widget.source.radar());
    if (m['kind'] != 'radar_observation' || (m['frames'] as List).isEmpty) {
      throw const FormatException('No past frames');
    }
    return m;
  }

  @override
  void initState() {
    super.initState();
    clockTick;
  }

  @override
  void dispose() {
    playback?.cancel();
    clockTick.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Panel(
    child: FutureBuilder<Json>(
      future: manifest,
      builder: (context, state) {
        if (!state.hasData) {
          return Text(
            state.hasError
                ? 'Past radar unavailable. Coverage unverified.'
                : 'Loading stored radar…',
          );
        }
        final m = state.data!;
        final frames = m['frames'] as List;
        final n = frames.length;
        final i = selected ?? n - 1;
        final int epoch = frames[i]['time'];
        final instant = DateTime.fromMillisecondsSinceEpoch(
          epoch * 1000,
          isUtc: true,
        );
        if (instant.isAfter(DateTime.now())) {
          return const Text('Frame time unavailable.');
        }
        final time = instant.add(const Duration(minutes: 330));
        final expired = !DateTime.parse(m['valid_until'])
            .isAfter(DateTime.now());
        final stamp = '${date(time)} · ${clock(time)}';
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Past radar · coverage unverified',
              style: display.copyWith(fontSize: 21),
            ),
            const SizedBox(height: 8),
            AspectRatio(
              aspectRatio: 1,
              child: LayoutBuilder(
                builder: (context, c) {
                  final w = c.maxWidth;
                  Widget city(double x, double y, String name) => Positioned(
                    left: w * x,
                    top: w * y,
                    child: ColoredBox(
                      color: navy,
                      child: Text(
                        '• $name',
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                  );
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      const ColoredBox(color: Color(0xff233350)),
                      Image.network(
                        Uri.parse(widget.source.baseUrl)
                            .resolve('/pilot/radar/$epoch.png')
                            .toString(),
                        fit: BoxFit.contain,
                        semanticLabel: 'Past radar reflectivity. A blank frame may lack coverage.',
                        errorBuilder: (_, _, _) =>
                            const Center(child: Text('Frame unavailable')),
                      ),
                      city(.5946, .096, 'Srinagar'),
                      city(.6158, .674, 'Jammu'),
                      Positioned(
                        bottom: 0,
                        left: 0,
                        right: 0,
                        child: ColoredBox(
                          color: navy,
                          child: Text(
                            '$stamp\nWeather data by RainViewer',
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            if (n > 1)
              Row(
                children: [
                  Tap(
                    onTap: () => setState(() {
                      if (playback != null) {
                        playback!.cancel();
                        playback = null;
                      } else {
                        playback = Timer.periodic(
                          const Duration(seconds: 1),
                          (_) => setState(
                            () => selected = ((selected ?? n - 1) + 1) % n,
                          ),
                        );
                      }
                    }),
                    child: Text(playback == null ? 'Play' : 'Pause'),
                  ),
                  Expanded(
                    child: Semantics(
                      label: 'Past radar frame',
                      value: stamp,
                      child: CupertinoSlider(
                        value: i.toDouble(),
                        max: n - 1.0,
                        divisions: n - 1,
                        onChanged: (v) => setState(() {
                          playback?.cancel();
                          playback = null;
                          selected = v.round();
                        }),
                      ),
                    ),
                  ),
                  const Text('│ NOW'),
                ],
              ),
            const Text('Reflectivity · rain / snow'),
            Wrap(
              spacing: 12,
              children: [
                for (final (db, a, b) in [
                  (20, 0xff00a3e0, 0xff7fbfff),
                  (40, 0xffffaa00, 0xff2f6fff),
                  (50, 0xffc10000, 0xff0f4fff),
                ])
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        CupertinoIcons.square_fill,
                        color: Color(a),
                        size: 15,
                      ),
                      Icon(CupertinoIcons.snow, color: Color(b), size: 15),
                      Text(' $db dBZ', style: const TextStyle(fontSize: 13)),
                    ],
                  ),
              ],
            ),
            Text(
              "${expired ? 'Expired · ' : ''}Fetched ${date(ist(m['retrieved_at']))} ${clock(ist(m['retrieved_at']))} · valid to ${clock(ist(m['valid_until']))}. Blank areas may lack coverage.",
              style: const TextStyle(fontSize: 13, color: secondary),
            ),
          ],
        );
      },
    ),
  );
}
