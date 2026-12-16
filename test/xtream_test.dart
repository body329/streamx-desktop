import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:streamx/data/models.dart';
import 'package:streamx/data/text_utils.dart';
import 'package:streamx/data/xtream_api.dart';

String b64(String s) => base64.encode(utf8.encode(s));

void main() {
  group('Account.normalizeServer', () {
    test('adds scheme and strips suffixes', () {
      expect(Account.normalizeServer('host.tv:8080'), 'http://host.tv:8080');
      expect(Account.normalizeServer('http://host.tv:8080/'), 'http://host.tv:8080');
      expect(Account.normalizeServer('http://host.tv/player_api.php'), 'http://host.tv');
      expect(Account.normalizeServer('https://host.tv:8443/c/'), 'https://host.tv:8443');
      expect(Account.normalizeServer('  '), '');
      expect(Account.normalizeServer('ftp://x.com'), '');
    });
  });

  group('text utils', () {
    test('Arabic normalization', () {
      expect(normalizeText('أَحْمَد'), normalizeText('احمد'));
      expect(normalizeText('مدرسة'), normalizeText('مدرسه'));
      expect(normalizeText('کتاب'), normalizeText('كتاب'));
      expect(normalizeText('علی'), normalizeText('علي'));
      expect(matchesTokens(normalizeText('The Dark Knight'), tokenize('dark KNIGHT')), isTrue);
      expect(matchesTokens(normalizeText('Batman'), tokenize('dark')), isFalse);
    });
    test('duration', () {
      expect(formatDuration(const Duration(seconds: 65)), '01:05');
      expect(formatDuration(const Duration(hours: 1, minutes: 2, seconds: 3)), '1:02:03');
      expect(formatDuration(const Duration(seconds: -5)), '00:00');
    });
  });

  group('parsing', () {
    test('tolerant readers', () {
      expect(asInt('12'), 12);
      expect(asInt(null, 7), 7);
      expect(asInt(true), 1);
      expect(asDouble('7.5'), 7.5);
      expect(asStr(['', 'http://a/b.jpg']), 'http://a/b.jpg');
      expect(asStr('null'), '');
    });

    test('movie / series / live items', () {
      final m = MediaItem.fromApi(MediaKind.movie,
          {'stream_id': 12, 'name': 'Film', 'stream_icon': 'http://i', 'rating': '8.2', 'container_extension': 'mkv', 'year': '2019'});
      expect(m.id, '12');
      expect(m.ext, 'mkv');
      expect(m.rating, 8.2);
      expect(m.year, '2019');
      final s = MediaItem.fromApi(MediaKind.series, {'series_id': 5, 'name': 'Show', 'cover': 'c', 'rating_5based': 3.5, 'release_date': '2020-05-01'});
      expect(s.rating, 7.0);
      expect(s.year, '2020');
      final l = MediaItem.fromApi(MediaKind.live, {'stream_id': '9', 'name': 'TV 1', 'stream_icon': null});
      expect(l.image, '');
      expect(MediaItem.fromJson(m.toJson())!.key, 'movie:12');
    });

    test('series info with map and list episode shapes', () {
      final a = SeriesInfo.fromApi({
        'info': {'plot': 'p', 'backdrop_path': ['http://b']},
        'episodes': {
          '2': [
            {'id': '22', 'episode_num': 1, 'title': 'S2E1', 'container_extension': 'mp4', 'info': {'duration': '00:40:00'}}
          ],
          '1': [
            {'id': '12', 'episode_num': 2, 'title': 'S1E2'},
            {'id': '11', 'episode_num': 1, 'title': 'S1E1'}
          ],
        }
      });
      expect(a.seasonNumbers, [1, 2]);
      expect(a.allEpisodes.map((e) => e.id).toList(), ['11', '12', '22']);
      expect(a.backdrop, 'http://b');
      final b = SeriesInfo.fromApi({'episodes': <dynamic>[]});
      expect(b.allEpisodes, isEmpty);
    });

    test('epg decoding', () {
      final e = EpgEntry.fromApi({'title': b64('أخبار'), 'start_timestamp': '100', 'stop_timestamp': '200'});
      expect(e.title, 'أخبار');
      expect(EpgEntry.decode('News'), 'News');
    });

    test('history round trip', () {
      final h = HistoryEntry(
          item: const MediaItem(kind: MediaKind.series, id: '1', name: 'S'),
          episodeId: '9', positionMs: 500, durationMs: 1000);
      final r = HistoryEntry.fromJson(jsonDecode(jsonEncode(h.toJson())))!;
      expect(r.progress, 0.5);
      expect(r.episodeId, '9');
    });
  });

  group('XtreamApi against a mock server', () {
    late HttpServer server;
    late XtreamApi api;
    var mode = 'ok';

    setUp(() async {
      mode = 'ok';
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((req) async {
        final q = req.uri.queryParameters;
        final res = req.response;
        void json(Object o) {
          res.headers.contentType = ContentType.json;
          res.write(jsonEncode(o));
        }

        if (mode == 'big') {
          json(List.generate(6000, (i) => {'stream_id': i, 'name': 'Movie number $i with a longish title', 'stream_icon': 'http://x/$i.jpg'}));
        } else if (mode == 'html') {
          res.write('<html>oops</html>');
        } else if (mode == '500') {
          res.statusCode = 500;
        } else if (q['username'] != 'user' || q['password'] != 'p@ss word+1') {
          json({'user_info': {'auth': 0}});
        } else {
          switch (q['action']) {
            case null:
              json({
                'user_info': {'auth': 1, 'status': 'Active', 'exp_date': '4102444800', 'max_connections': '2', 'allowed_output_formats': ['ts']},
                'server_info': {}
              });
            case 'get_vod_categories':
              json([{'category_id': '1', 'category_name': 'Action'}, {'category_id': '', 'category_name': 'bad'}]);
            case 'get_vod_streams':
              json(List.generate(q['category_id'] == '1' ? 3 : 0, (i) => {'stream_id': i + 1, 'name': 'M$i', 'container_extension': 'mp4'}));
            case 'get_series':
              json({});
            case 'get_vod_info':
              json({'info': {'plot': 'Plot', 'backdrop_path': ['http://bd']}, 'movie_data': {'container_extension': 'mkv'}});
            case 'get_short_epg':
              json({'epg_listings': [{'title': b64('Now'), 'start_timestamp': '1', 'stop_timestamp': '2'}]});
            default:
              json([]);
          }
        }
        await res.close();
      });
      api = XtreamApi(Account(
          name: 'x', server: 'http://127.0.0.1:${server.port}', username: 'user', password: 'p@ss word+1'));
    });

    tearDown(() async {
      api.dispose();
      await server.close(force: true);
    });

    test('authenticate picks formats and handles special characters', () async {
      final info = await api.authenticate();
      expect(info.isActive, isTrue);
      expect(info.maxConnections, 2);
      expect(api.preferHls, isFalse);
      expect(api.liveUrl('5'), endsWith('/live/user/p%40ss%20word%2B1/5.ts'));
      expect(api.movieUrl('7', ''), endsWith('/7.mp4'));
    });

    test('wrong password -> auth error', () async {
      final bad = XtreamApi(Account(name: 'x', server: api.base, username: 'user', password: 'nope'));
      await expectLater(
          bad.authenticate(), throwsA(isA<ApiException>().having((e) => e.type, 'type', ApiErrorType.auth)));
      bad.dispose();
    });

    test('catalog, details, epg, empty object', () async {
      final cats = await api.getCategories(MediaKind.movie);
      expect(cats.length, 1);
      final items = await api.getItems(MediaKind.movie, categoryId: '1');
      expect(items.map((e) => e.id).toList(), ['1', '2', '3']);
      expect((await api.getItems(MediaKind.movie, categoryId: '2')), isEmpty);
      expect(await api.getItems(MediaKind.series), isEmpty);
      final vod = await api.getVodInfo('1');
      expect(vod.ext, 'mkv');
      expect(vod.backdrop, 'http://bd');
      final epg = await api.getShortEpg('1');
      expect(epg.single.title, 'Now');
    });

    test('html and 500 replies map to server errors', () async {
      mode = 'html';
      await expectLater(api.authenticate(),
          throwsA(isA<ApiException>().having((e) => e.type, 'type', ApiErrorType.server)));
      mode = '500';
      await expectLater(api.getCategories(MediaKind.live),
          throwsA(isA<ApiException>().having((e) => e.type, 'type', ApiErrorType.server)));
    });

    test('unreachable server -> network error', () async {
      final dead = XtreamApi(const Account(name: 'x', server: 'http://127.0.0.1:1', username: 'u', password: 'p'));
      await expectLater(dead.authenticate(),
          throwsA(isA<ApiException>().having((e) => e.type, 'type', ApiErrorType.network)));
      dead.dispose();
    });

    test('big catalog is parsed off the main isolate', () async {
      mode = 'big';
      final items = await api.getItems(MediaKind.movie);
      expect(items.length, 6000);
      expect(items.last.name, 'Movie number 5999 with a longish title');
    });
  });
}
