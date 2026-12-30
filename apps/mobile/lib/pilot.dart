import 'dart:convert';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

import 'weather.dart';

const pilotUrl = String.fromEnvironment('WEATHER_API');

/// Why the server gave no answer. The phone answers instead.
class AskRefused implements Exception {
  const AskRefused(this.status);
  final int status;
}

/// One answer written by Claude from the server's stored forecast.
class AiAnswer {
  const AiAnswer(this.text, this.label, this.asOf, this.expires);
  final String text, label;
  final DateTime asOf, expires;
}

class Pilot {
  Pilot(this.prefs, this.baseUrl, {this.fetch, this.post});
  final SharedPreferences prefs;
  final String baseUrl;
  final Future<String> Function(Uri)? fetch;
  final Future<String> Function(Uri, String)? post;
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

  Future<String> _request(Uri url, {String? body}) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
    try {
      final request = body == null
          ? await client.getUrl(url)
          : await client.postUrl(url);
      request.followRedirects = false;
      if (body != null) {
        request.headers.contentType = ContentType.json;
        request.write(body);
      }
      final response = await request.close();
      if (response.statusCode != 200) {
        throw body == null
            ? const HttpException('No forecast')
            : AskRefused(response.statusCode);
      }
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

  Uri _address(String path, String id) {
    final uri = Uri.parse(baseUrl).resolve(path);
    if (!region.contains(id) ||
        (uri.scheme != 'https' &&
            !(uri.scheme == 'http' &&
                ['localhost', '127.0.0.1'].contains(uri.host)))) {
      throw const FormatException('HTTPS required outside local testing');
    }
    return uri;
  }

  /// True or false once the person has chosen, null before that.
  bool? get claudeAllowed => prefs.getBool('ask-claude');
  Future<void> allowClaude(bool on) => prefs.setBool('ask-claude', on);

  /// Sends the typed question and the town, and nothing else.
  Future<AiAnswer> ask(
    String id,
    String question, {
    required bool imperial,
  }) async {
    if (claudeAllowed != true) throw const AskRefused(0);
    final uri = _address('/ask', id);
    final body = jsonEncode({
      'place': id,
      'question': question,
      'language': RegExp(r'[\u0900-\u097F]').hasMatch(question)
          ? 'hi'
          : RegExp(r'[\u0600-\u06FF]').hasMatch(question)
          ? 'ur'
          : 'en',
      'units': imperial ? 'imperial' : 'metric',
    });
    final reply = jsonDecode(
      await (post ?? (Uri u, String b) => _request(u, body: b))(
        uri,
        body,
      ).timeout(const Duration(seconds: 25)),
    );
    final answer = AiAnswer(
      (reply['answer'] as String).trim(),
      reply['label'] as String,
      ist(reply['as_of']),
      ist(reply['valid_until']),
    );
    if (reply['place_id'] != id ||
        reply['kind'] != 'ai_summary' ||
        answer.text.isEmpty ||
        !answer.expires.isAfter(
          DateTime.now().toUtc().add(const Duration(minutes: 330)),
        )) {
      throw const FormatException('Mismatched answer');
    }
    return answer;
  }

  Future<Forecast> refresh(String id) async {
    final uri = _address('/pilot/weather/$id', id);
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
