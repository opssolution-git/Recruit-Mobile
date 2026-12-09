import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'api.dart';
import 'notifications.dart';

/// Live notifications while the app is open: one Server-Sent Events connection to
/// /notifications/stream. New items update the badge at once and are announced on [items].
/// Stopped when the app goes to the background; push notifications cover that time.
class LiveNotifications {
  LiveNotifications._();
  static final instance = LiveNotifications._();

  final _items = StreamController<List<AppNotification>>.broadcast();

  /// New notifications as they arrive, oldest first.
  Stream<List<AppNotification>> get items => _items.stream;

  Api? _api;
  http.Client? _client;
  Timer? _retry;
  int _failures = 0;
  bool _running = false;

  void start(Api api) {
    _api = api;
    if (_running || !api.hasSession) return;
    _running = true;
    _connect();
  }

  void stop() {
    _running = false;
    _retry?.cancel();
    _retry = null;
    _client?.close();
    _client = null;
  }

  Future<void> _connect() async {
    final api = _api;
    if (!_running || api == null || !api.hasSession) return;
    final client = http.Client();
    _client = client;
    try {
      final res = await api.openStream(client, '/notifications/stream');
      if (res.statusCode != 200) throw Exception('status ${res.statusCode}');
      var event = '', data = StringBuffer();
      await for (final line in res.stream.transform(utf8.decoder).transform(const LineSplitter())) {
        if (line.isEmpty) {
          _dispatch(event, data.toString());
          event = '';
          data = StringBuffer();
        } else if (line.startsWith('event:')) {
          event = line.substring(6).trim();
        } else if (line.startsWith('data:')) {
          data.write(line.substring(5).trim());
        }
      }
    } catch (_) {
      _failures++;
    } finally {
      client.close();
      if (identical(_client, client)) _client = null;
    }
    if (!_running) return;
    // The server ends each stream after 30 minutes; reconnect at once then, slower after errors.
    final wait = Duration(seconds: _failures == 0 ? 1 : (5 * _failures).clamp(5, 60));
    _retry = Timer(wait, _connect);
  }

  void _dispatch(String event, String data) {
    if (data.isEmpty) return;
    _failures = 0;
    try {
      final json = jsonDecode(data) as Map<String, dynamic>;
      final unread = (json['unread'] as num?)?.toInt();
      if (unread != null) unreadNotifications.value = unread;
      if (event == 'notification') {
        final list = [for (final e in json['items'] as List? ?? const []) AppNotification.fromJson(Map<String, dynamic>.from(e))];
        if (list.isNotEmpty) _items.add(list);
      }
    } catch (_) {}
  }
}
