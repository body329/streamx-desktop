import 'dart:convert';


enum MediaKind { live, movie, series }

MediaKind kindFromName(String? n) {
  for (final k in MediaKind.values) {
    if (k.name == n) return k;
  }
  return MediaKind.movie;
}

// ---------- tolerant value readers (Xtream panels are inconsistent) ----------

String asStr(dynamic v, [String def = '']) {
  if (v == null) return def;
  if (v is List) {
    for (final e in v) {
      final s = asStr(e);
      if (s.isNotEmpty) return s;
    }
    return def;
  }
  final s = v.toString().trim();
  return (s.isEmpty || s == 'null') ? def : s;
}

int asInt(dynamic v, [int def = 0]) {
  if (v == null) return def;
  if (v is bool) return v ? 1 : 0;
  if (v is int) return v;
  if (v is num) return v.isFinite ? v.toInt() : def;
  final s = v.toString().trim();
  return int.tryParse(s) ?? double.tryParse(s)?.toInt() ?? def;
}

double asDouble(dynamic v, [double def = 0]) {
  if (v == null) return def;
  if (v is num) return v.isFinite ? v.toDouble() : def;
  final d = double.tryParse(v.toString().trim());
  return (d != null && d.isFinite) ? d : def;
}

String yearOf(String s) => RegExp(r'(19|20)\d{2}').firstMatch(s)?.group(0) ?? '';

// ---------- account ----------

class Account {
  const Account({
    required this.name,
    required this.server,
    required this.username,
    required this.password,
  });

  final String name;
  final String server;
  final String username;
  final String password;

  String get id => base64Url.encode(utf8.encode('$server|$username')).replaceAll('=', '');
  String get host => Uri.tryParse(server)?.host ?? server;

  /// Accepts "host:port", "http://host:port/", ".../player_api.php", ".../c/" ...
  /// and returns "scheme://host[:port][/path]" or '' when invalid.
  static String normalizeServer(String raw) {
    var s = raw.trim();
    if (s.isEmpty) return '';
    if (!RegExp(r'^[a-zA-Z][a-zA-Z0-9+.\-]*://').hasMatch(s)) s = 'http://$s';
    final u = Uri.tryParse(s);
    if (u == null || u.host.isEmpty) return '';
    if (u.scheme != 'http' && u.scheme != 'https') return '';
    var path = u.path;
    const suffixes = ['/player_api.php', '/get.php', '/panel_api.php', '/xmltv.php', '/c'];
    var changed = true;
    while (changed) {
      changed = false;
      path = path.replaceAll(RegExp(r'/+$'), '');
      for (final suf in suffixes) {
        if (path.toLowerCase().endsWith(suf)) {
          path = path.substring(0, path.length - suf.length);
          changed = true;
        }
      }
    }
    final port = u.hasPort ? ':${u.port}' : '';
    return '${u.scheme}://${u.host}$port$path';
  }

  Map<String, dynamic> toJson() => {'n': name, 's': server, 'u': username, 'p': password};

  static Account? fromJson(dynamic j) {
    if (j is! Map) return null;
    final s = asStr(j['s']);
    final u = asStr(j['u']);
    if (s.isEmpty || u.isEmpty) return null;
    return Account(name: asStr(j['n'], u), server: s, username: u, password: asStr(j['p']));
  }
}

class UserInfo {
  const UserInfo({
    required this.status,
    required this.expires,
    required this.maxConnections,
    required this.activeConnections,
    required this.formats,
  });

  final String status;
  final DateTime? expires;
  final int maxConnections;
  final int activeConnections;
  final List<String> formats;

  bool get isActive {
    final s = status.toLowerCase();
    if (s.isNotEmpty && s != 'active') return false;
    final e = expires;
    return e == null || e.isAfter(DateTime.now());
  }

  bool get hlsAllowed => formats.isEmpty || formats.contains('m3u8');

  factory UserInfo.fromApi(Map m) {
    final ui = m['user_info'];
    if (ui is! Map) throw const FormatException('user_info missing');
    final exp = asInt(ui['exp_date']);
    final fm = ui['allowed_output_formats'];
    return UserInfo(
      status: asStr(ui['status']),
      expires: exp > 0 ? DateTime.fromMillisecondsSinceEpoch(exp * 1000) : null,
      maxConnections: asInt(ui['max_connections']),
      activeConnections: asInt(ui['active_cons']),
      formats: fm is List ? [for (final e in fm) asStr(e).toLowerCase()] : const [],
    );
  }
}

// ---------- catalog ----------

class Category {
  const Category({required this.id, required this.name});
  final String id;
  final String name;

  factory Category.fromApi(Map m) {
    final id = asStr(m['category_id']);
    return Category(id: id, name: asStr(m['category_name'], id));
  }
}

class MediaItem {
  const MediaItem({
    required this.kind,
    required this.id,
    required this.name,
    this.image = '',
    this.rating = 0,
    this.categoryId = '',
    this.ext = '',
    this.year = '',
  });

  final MediaKind kind;
  final String id;
  final String name;
  final String image;
  final double rating; // 0..10
  final String categoryId;
  final String ext;
  final String year;

  String get key => '${kind.name}:$id';

  static double _rating(Map m) {
    var r = asDouble(m['rating']);
    if (r <= 0) r = asDouble(m['rating_5based']) * 2;
    if (r > 10) r = 10;
    return r < 0 ? 0 : r;
  }

  factory MediaItem.fromApi(MediaKind kind, Map m) {
    switch (kind) {
      case MediaKind.live:
        final id = asStr(m['stream_id']);
        return MediaItem(
          kind: kind,
          id: id,
          name: asStr(m['name'], id),
          image: asStr(m['stream_icon']),
          categoryId: asStr(m['category_id']),
        );
      case MediaKind.movie:
        final id = asStr(m['stream_id']);
        return MediaItem(
          kind: kind,
          id: id,
          name: asStr(m['name'], id),
          image: asStr(m['stream_icon']),
          rating: _rating(m),
          categoryId: asStr(m['category_id']),
          ext: asStr(m['container_extension']),
          year: yearOf(asStr(m['year'], asStr(m['releasedate']))),
        );
      case MediaKind.series:
        final id = asStr(m['series_id']);
        return MediaItem(
          kind: kind,
          id: id,
          name: asStr(m['name'], id),
          image: asStr(m['cover']),
          rating: _rating(m),
          categoryId: asStr(m['category_id']),
          year: yearOf(asStr(m['release_date'], asStr(m['releaseDate']))),
        );
    }
  }

  Map<String, dynamic> toJson() => {
        'k': kind.name,
        'id': id,
        'n': name,
        'i': image,
        'r': rating,
        'c': categoryId,
        'e': ext,
        'y': year,
      };

  static MediaItem? fromJson(dynamic j) {
    if (j is! Map) return null;
    final id = asStr(j['id']);
    if (id.isEmpty) return null;
    return MediaItem(
      kind: kindFromName(asStr(j['k'])),
      id: id,
      name: asStr(j['n'], id),
      image: asStr(j['i']),
      rating: asDouble(j['r']),
      categoryId: asStr(j['c']),
      ext: asStr(j['e']),
      year: asStr(j['y']),
    );
  }
}

// ---------- details ----------

class VodInfo {
  const VodInfo({
    this.plot = '',
    this.genre = '',
    this.cast = '',
    this.director = '',
    this.year = '',
    this.duration = '',
    this.backdrop = '',
    this.poster = '',
    this.rating = 0,
    this.ext = '',
  });

  final String plot, genre, cast, director, year, duration, backdrop, poster;
  final double rating;
  final String ext;

  factory VodInfo.fromApi(Map m) {
    final raw = m['info'];
    final i = raw is Map ? raw : const {};
    final md = m['movie_data'];
    final d = md is Map ? md : const {};
    return VodInfo(
      plot: asStr(i['plot'], asStr(i['description'])),
      genre: asStr(i['genre']),
      cast: asStr(i['cast'], asStr(i['actors'])),
      director: asStr(i['director']),
      year: yearOf(asStr(i['releasedate'], asStr(i['release_date']))),
      duration: asStr(i['duration']),
      backdrop: asStr(i['backdrop_path']),
      poster: asStr(i['movie_image'], asStr(i['cover_big'])),
      rating: asDouble(i['rating']),
      ext: asStr(d['container_extension']),
    );
  }
}

class Episode {
  const Episode({
    required this.id,
    required this.season,
    required this.number,
    required this.title,
    this.ext = '',
    this.plot = '',
    this.image = '',
    this.duration = '',
  });

  final String id;
  final int season;
  final int number;
  final String title;
  final String ext;
  final String plot;
  final String image;
  final String duration;

  factory Episode.fromApi(int season, Map m) {
    final raw = m['info'];
    final i = raw is Map ? raw : const {};
    final num = asInt(m['episode_num']);
    return Episode(
      id: asStr(m['id']),
      season: season,
      number: num,
      title: asStr(m['title'], 'E$num'),
      ext: asStr(m['container_extension']),
      plot: asStr(i['plot']),
      image: asStr(i['movie_image']),
      duration: asStr(i['duration']),
    );
  }
}

class SeriesInfo {
  const SeriesInfo({
    this.plot = '',
    this.genre = '',
    this.cast = '',
    this.director = '',
    this.backdrop = '',
    this.rating = 0,
    this.seasons = const {},
  });

  final String plot, genre, cast, director, backdrop;
  final double rating;
  final Map<int, List<Episode>> seasons; // sorted by season number

  List<int> get seasonNumbers => seasons.keys.toList()..sort();

  /// Every episode in play order (season, then episode number).
  List<Episode> get allEpisodes => [for (final s in seasonNumbers) ...seasons[s]!];

  factory SeriesInfo.fromApi(Map m) {
    final raw = m['info'];
    final i = raw is Map ? raw : const {};
    final by = <int, List<Episode>>{};

    void add(int season, dynamic list) {
      if (list is! List) return;
      for (final e in list) {
        if (e is! Map) continue;
        final ep = Episode.fromApi(season, e);
        if (ep.id.isEmpty) continue;
        by.putIfAbsent(season, () => []).add(ep);
      }
    }

    final eps = m['episodes'];
    if (eps is Map) {
      eps.forEach((k, v) => add(asInt(k, 1), v));
    } else if (eps is List) {
      for (var n = 0; n < eps.length; n++) {
        add(n + 1, eps[n]);
      }
    }

    final sorted = <int, List<Episode>>{};
    final keys = by.keys.toList()..sort();
    for (final k in keys) {
      sorted[k] = by[k]!..sort((a, b) => a.number.compareTo(b.number));
    }

    return SeriesInfo(
      plot: asStr(i['plot']),
      genre: asStr(i['genre']),
      cast: asStr(i['cast']),
      director: asStr(i['director']),
      backdrop: asStr(i['backdrop_path']),
      rating: asDouble(i['rating']),
      seasons: sorted,
    );
  }
}

class EpgEntry {
  const EpgEntry({required this.title, required this.start, required this.end});
  final String title;
  final DateTime start;
  final DateTime end;

  bool get isNow {
    final n = DateTime.now();
    return !n.isBefore(start) && n.isBefore(end);
  }

  static String decode(String s) {
    if (s.isEmpty) return '';
    try {
      var t = s.replaceAll(RegExp(r'\s'), '');
      while (t.length % 4 != 0) {
        t += '=';
      }
      final out = utf8.decode(base64.decode(t), allowMalformed: true).trim();
      return out.contains('\uFFFD') ? s : out;
    } catch (_) {
      return s;
    }
  }

  factory EpgEntry.fromApi(Map m) {
    return EpgEntry(
      title: decode(asStr(m['title'])),
      start: DateTime.fromMillisecondsSinceEpoch(asInt(m['start_timestamp']) * 1000),
      end: DateTime.fromMillisecondsSinceEpoch(asInt(m['stop_timestamp']) * 1000),
    );
  }
}

// ---------- watch history ----------

class HistoryEntry {
  HistoryEntry({
    required this.item,
    this.episodeId = '',
    this.episodeTitle = '',
    this.positionMs = 0,
    this.durationMs = 0,
    int? updatedMs,
  }) : updatedMs = updatedMs ?? DateTime.now().millisecondsSinceEpoch;

  final MediaItem item;
  final String episodeId;
  final String episodeTitle;
  final int positionMs;
  final int durationMs;
  final int updatedMs;

  double get progress =>
      durationMs <= 0 ? 0.0 : (positionMs / durationMs).clamp(0.0, 1.0).toDouble();

  Map<String, dynamic> toJson() => {
        'item': item.toJson(),
        'ep': episodeId,
        'et': episodeTitle,
        'p': positionMs,
        'd': durationMs,
        'u': updatedMs,
      };

  static HistoryEntry? fromJson(dynamic j) {
    if (j is! Map) return null;
    final item = MediaItem.fromJson(j['item']);
    if (item == null) return null;
    return HistoryEntry(
      item: item,
      episodeId: asStr(j['ep']),
      episodeTitle: asStr(j['et']),
      positionMs: asInt(j['p']),
      durationMs: asInt(j['d']),
      updatedMs: asInt(j['u']),
    );
  }
}
