import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'models.dart';

enum ApiErrorType { network, timeout, auth, server, format }

class ApiException implements Exception {
  const ApiException(this.type, [this.detail = '']);
  final ApiErrorType type;
  final String detail;

  @override
  String toString() => 'ApiException(${type.name}${detail.isEmpty ? '' : ': $detail'})';
}

/// Top-level so it can run inside an isolate for very large catalogs.
List<MediaItem> parseItems(MediaKind kind, String body) {
  final data = jsonDecode(body);
  if (data is Map && data['user_info'] != null) {
    throw const ApiException(ApiErrorType.auth);
  }
  if (data is! List) return const []; // panels answer {} / false when empty
  final out = <MediaItem>[];
  for (final e in data) {
    if (e is! Map) continue;
    final it = MediaItem.fromApi(kind, e);
    if (it.id.isNotEmpty) out.add(it);
  }
  return out;
}

/// Must be top-level: a closure created inside an XtreamApi method would capture
/// `this` (which owns an unsendable HttpClient) and fail to cross isolates.
Future<List<MediaItem>> _parseInIsolate(MediaKind kind, String body) =>
    Isolate.run(() => parseItems(kind, body));

class _CacheEntry {
  _CacheEntry(this.value) : at = DateTime.now();
  final Object? value;
  final DateTime at;
}

class XtreamApi {
  XtreamApi(this.account);

  final Account account;
  final HttpClient _client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 15)
    ..idleTimeout = const Duration(seconds: 30)
    ..userAgent = 'StreamX/1.0';

  final Map<String, _CacheEntry> _cache = {};
  final Map<String, Future<Object?>> _inflight = {};

  bool preferHls = true;
  UserInfo? userInfo;

  String get base => account.server;

  // ---------- stream URLs ----------

  String _enc(String s) => Uri.encodeComponent(s);

  String liveUrl(String id, {bool? hls}) {
    final h = hls ?? preferHls;
    return '$base/live/${_enc(account.username)}/${_enc(account.password)}/$id.${h ? 'm3u8' : 'ts'}';
  }

  String movieUrl(String id, String ext) =>
      '$base/movie/${_enc(account.username)}/${_enc(account.password)}/$id.${ext.isEmpty ? 'mp4' : ext}';

  String episodeUrl(String id, String ext) =>
      '$base/series/${_enc(account.username)}/${_enc(account.password)}/$id.${ext.isEmpty ? 'mp4' : ext}';

  // ---------- transport ----------

  Uri _uri(Map<String, String> q) {
    final u = Uri.parse('$base/player_api.php');
    return u.replace(queryParameters: {
      ...u.queryParameters,
      'username': account.username,
      'password': account.password,
      ...q,
    });
  }

  Future<String> _fetch(Map<String, String> q, {Duration timeout = const Duration(seconds: 45)}) async {
    try {
      final req = await _client.getUrl(_uri(q)).timeout(const Duration(seconds: 20));
      req.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final res = await req.close().timeout(timeout);
      if (res.statusCode == 401 || res.statusCode == 403) {
        await res.drain<void>();
        throw ApiException(ApiErrorType.auth, 'HTTP ${res.statusCode}');
      }
      if (res.statusCode >= 400) {
        await res.drain<void>();
        throw ApiException(ApiErrorType.server, 'HTTP ${res.statusCode}');
      }
      final bytes = await res
          .fold<BytesBuilder>(BytesBuilder(copy: false), (b, d) {
            b.add(d);
            return b;
          })
          .timeout(timeout);
      var text = utf8.decode(bytes.takeBytes(), allowMalformed: true);
      if (text.startsWith('\uFEFF')) text = text.substring(1);
      text = text.trim();
      if (text.isEmpty) throw const ApiException(ApiErrorType.format, 'empty response');
      if (text.startsWith('<')) throw const ApiException(ApiErrorType.server, 'html response');
      return text;
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException(ApiErrorType.timeout);
    } on SocketException catch (e) {
      throw ApiException(ApiErrorType.network, e.message);
    } on HandshakeException catch (e) {
      throw ApiException(ApiErrorType.network, e.message);
    } on HttpException catch (e) {
      throw ApiException(ApiErrorType.network, e.message);
    }
  }

  dynamic _decode(String body) {
    try {
      return jsonDecode(body);
    } on FormatException {
      throw const ApiException(ApiErrorType.format, 'invalid json');
    }
  }

  Future<T> _cached<T>(String key, Future<T> Function() load,
      {Duration ttl = const Duration(minutes: 15)}) {
    final hit = _cache[key];
    if (hit != null && DateTime.now().difference(hit.at) < ttl) {
      return Future<T>.value(hit.value as T);
    }
    final running = _inflight[key];
    if (running != null) return running.then((v) => v as T);
    final f = load().then((v) {
      _cache[key] = _CacheEntry(v);
      return v;
    }).whenComplete(() {
      _inflight.remove(key);
    });
    _inflight[key] = f;
    return f;
  }

  void clearCache() {
    _cache.clear();
  }

  void dispose() {
    _client.close(force: true);
  }

  // ---------- API ----------

  Future<UserInfo> authenticate() async {
    final data = _decode(await _fetch(const {}));
    if (data is! Map) throw const ApiException(ApiErrorType.format, 'unexpected reply');
    final ui = data['user_info'];
    if (ui is! Map || asInt(ui['auth']) != 1) {
      throw ApiException(ApiErrorType.auth, ui is Map ? asStr(ui['message']) : '');
    }
    final info = UserInfo.fromApi(data);
    if (!info.isActive) throw ApiException(ApiErrorType.auth, info.status.isEmpty ? 'expired' : info.status);
    userInfo = info;
    preferHls = info.hlsAllowed;
    return info;
  }

  static String _catAction(MediaKind k) => switch (k) {
        MediaKind.live => 'get_live_categories',
        MediaKind.movie => 'get_vod_categories',
        MediaKind.series => 'get_series_categories',
      };

  static String _itemsAction(MediaKind k) => switch (k) {
        MediaKind.live => 'get_live_streams',
        MediaKind.movie => 'get_vod_streams',
        MediaKind.series => 'get_series',
      };

  Future<List<Category>> getCategories(MediaKind kind) => _cached('cat:${kind.name}', () async {
        final data = _decode(await _fetch({'action': _catAction(kind)}));
        if (data is! List) return <Category>[];
        return [
          for (final e in data)
            if (e is Map && asStr(e['category_id']).isNotEmpty) Category.fromApi(e),
        ];
      });

  Future<List<MediaItem>> getItems(MediaKind kind, {String? categoryId}) {
    final cid = (categoryId == null || categoryId.isEmpty) ? null : categoryId;
    return _cached('items:${kind.name}:${cid ?? '*'}', () async {
      final body = await _fetch(
        {'action': _itemsAction(kind), if (cid != null) 'category_id': cid},
        timeout: const Duration(seconds: 120),
      );
      try {
        return body.length > 150000
            ? await _parseInIsolate(kind, body)
            : parseItems(kind, body);
      } on ApiException {
        rethrow;
      } on Object {
        throw const ApiException(ApiErrorType.format, 'invalid catalog');
      }
    });
  }

  Future<VodInfo> getVodInfo(String id) => _cached('vod:$id', () async {
        final data = _decode(await _fetch({'action': 'get_vod_info', 'vod_id': id}));
        if (data is! Map) throw const ApiException(ApiErrorType.format, 'vod info');
        return VodInfo.fromApi(data);
      }, ttl: const Duration(minutes: 30));

  Future<SeriesInfo> getSeriesInfo(String id) => _cached('series:$id', () async {
        final data = _decode(await _fetch({'action': 'get_series_info', 'series_id': id}));
        if (data is! Map) throw const ApiException(ApiErrorType.format, 'series info');
        return SeriesInfo.fromApi(data);
      }, ttl: const Duration(minutes: 30));

  Future<List<EpgEntry>> getShortEpg(String streamId, {int limit = 6}) async {
    final data = _decode(await _fetch({
      'action': 'get_short_epg',
      'stream_id': streamId,
      'limit': '$limit',
    }));
    final list = data is Map ? data['epg_listings'] : null;
    if (list is! List) return const [];
    return [
      for (final e in list)
        if (e is Map) EpgEntry.fromApi(e),
    ];
  }
}
