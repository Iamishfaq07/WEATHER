import 'dart:convert';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

import 'weather.dart';

const pilotUrl = String.fromEnvironment('WEATHER_API');

class Pilot {
  Pilot(this.prefs, this.baseUrl, {this.fetch});
  final SharedPreferences prefs;
  final String baseUrl;
  final Future<String> Function(Uri)? fetch;
  String key(String id) => 'pilot-v1:$baseUrl:$id';

  Forecast? cached(String id) {
    try {
      final body = prefs.getString(key(id));
      if (body == null) return null;
      return parse(id, body);
    } catch (_) {
      return null;
    }
  }

  Forecast parse(String id, String body, {Forecast? previous}) {
    final model = Forecast(jsonDecode(body), previous: previous);
    if (model.demo ||
        model.id != id ||
        model.asOf.isAfter(
          DateTime.now().toUtc().add(const Duration(minutes: 330)),
        ) ||
        model.retrieved!.isAfter(
          DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 35)),
        )) {
      throw const FormatException('Mismatched forecast');
    }
    return model;
  }

  Future<String> _request(Uri url) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
    try {
      final request = await client.getUrl(url);
      request.followRedirects = false;
      final response = await request.close();
      if (response.statusCode != 200) throw const HttpException('No forecast');
      final bytes = <int>[];
      await for (final chunk in response) {
        if (bytes.length + chunk.length > 262144) {
          throw const FormatException('Oversize snapshot');
        }
        bytes.addAll(chunk);
      }
      return utf8.decode(bytes);
    } finally {
      client.close(force: true);
    }
  }

  Future<String> radar() =>
      _request(Uri.parse(baseUrl).resolve("/pilot/radar"))
          .timeout(const Duration(seconds: 10));

  Future<Forecast> refresh(String id) async {
    final uri = Uri.parse(baseUrl).resolve('/pilot/weather/$id');
    if (!region.contains(id) ||
        (uri.scheme != 'https' &&
            !(uri.scheme == 'http' &&
                ['localhost', '127.0.0.1'].contains(uri.host)))) {
      throw const FormatException('HTTPS required outside local testing');
    }
    final text = await (fetch ?? _request)(uri)
        .timeout(const Duration(seconds: 10));
    final previous = cached(id);
    final next = parse(id, text, previous: previous);
    if (previous != null && next.retrieved!.isBefore(previous.retrieved!)) {
      throw const FormatException('Earlier revision');
    }
    await prefs.setString(key(id), text);
    return next;
  }
}
