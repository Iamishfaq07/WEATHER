import 'package:flutter_test/flutter_test.dart';
import 'package:mausam_jk/weather.dart';
import 'package:mausam_jk/window_strip.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'window, dial and prior-hour totals use the correct endpoints',
    () async {
      final data = (await Forecast.load()).first;
      final overview = weatherBrief(data, 0, false)!;
      expect(overview.start, 8);
      expect(overview.end, 10);
      expect(overview.detail, '3.2 mm total · 40% peak chance');
      expect(data.travel[8].precipitation, 0);
      expect(weatherBrief(data, 8, false)!.detail, '1.6 mm · 40% chance');
      expect(weatherBrief(data, 8, true)!.detail, startsWith('0.06 in'));
      expect(weatherBrief(data, 13, false)!.headline, contains('(+1 day)'));
      expect(weatherBrief(data, 23, false)!.end, 24);
      expect(weatherBrief(data, 24, false), isNull);
    },
  );
}
