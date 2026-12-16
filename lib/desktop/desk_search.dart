import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/nav.dart';
import '../core/strings.dart';
import '../data/models.dart';
import '../data/text_utils.dart';
import '../state/app_state.dart';
import 'd_theme.dart';
import 'd_widgets.dart';

/// Results for the query typed in the top bar. Searches one kind at a time.
class DeskSearchPage extends StatefulWidget {
  const DeskSearchPage({super.key, required this.query});
  final String query;

  @override
  State<DeskSearchPage> createState() => _DeskSearchPageState();
}

class _DeskSearchPageState extends State<DeskSearchPage> {
  static const _kinds = [MediaKind.movie, MediaKind.series, MediaKind.live];
  int _k = 0;
  Future<List<MediaItem>>? _f;
  List<MediaItem> _all = const [];
  List<String> _norm = const [];
  int _token = 0;

  MediaKind get kind => _kinds[_k];

  @override
  void initState() {
    super.initState();
    _loadKind();
  }

  void _loadKind() {
    final token = ++_token;
    final api = context.read<AppState>().api!;
    _f = api.getItems(kind).then((items) {
      if (token == _token) {
        _all = items;
        _norm = [for (final i in items) normalizeText(i.name)];
      }
      return items;
    });
  }

  List<MediaItem> _results() {
    final tokens = tokenize(widget.query);
    final out = <MediaItem>[];
    if (tokens.isEmpty) return out;
    for (var i = 0; i < _all.length && out.length < 400; i++) {
      if (matchesTokens(_norm[i], tokens)) out.add(_all[i]);
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(D.s32, D.s24, D.s32, D.s8),
          child: Row(
            children: [
              DTabs(
                labels: [context.tr('movies'), context.tr('series'), context.tr('live')],
                selected: _k,
                onSelect: (i) => setState(() {
                  _k = i;
                  _loadKind();
                }),
              ),
            ],
          ),
        ),
        Expanded(
          child: FutureBuilder<List<MediaItem>>(
            future: _f,
            builder: (context, snap) {
              final live = kind == MediaKind.live;
              if (snap.connectionState != ConnectionState.done) return DSkeletonGrid(live: live);
              if (snap.hasError) {
                return DErrorView(message: errorText(context, snap.error), onRetry: () => setState(_loadKind));
              }
              final list = _results();
              if (list.isEmpty) return DEmpty(icon: Icons.search_off_rounded, message: context.tr('no_results'));
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(D.s32, D.s8, D.s32, 0),
                    child: Text(context.trn('results_n', list.length), style: D.caption()),
                  ),
                  Expanded(
                    child: GridView.builder(
                      padding: const EdgeInsets.fromLTRB(D.s32, D.s16, D.s32, D.s48),
                      gridDelegate: live ? dChannelGrid() : dPosterGrid(),
                      itemCount: list.length,
                      itemBuilder: (context, i) => live
                          ? DChannelTile(item: list[i], onTap: () => openItem(context, list[i], queue: list))
                          : DPoster(item: list[i], onTap: () => openItem(context, list[i])),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}
