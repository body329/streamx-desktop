import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/nav.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'player_screen.dart';

class _Info {
  const _Info({this.vod, this.series});
  final VodInfo? vod;
  final SeriesInfo? series;
}

class DetailsScreen extends StatefulWidget {
  const DetailsScreen({super.key, required this.item, this.autoPlay = false});
  final MediaItem item;
  final bool autoPlay;

  @override
  State<DetailsScreen> createState() => _DetailsScreenState();
}

class _DetailsScreenState extends State<DetailsScreen> {
  late Future<_Info> _future;
  _Info? _info;
  bool _expanded = false;
  int? _season;
  bool _autoDone = false;

  MediaItem get item => widget.item;
  bool get isSeries => item.kind == MediaKind.series;

  @override
  void initState() {
    super.initState();
    _start();
  }

  void _start() {
    _future = _load();
    if (widget.autoPlay) {
      _future.then((_) => _autoPlay(), onError: (_) => _autoPlay());
    }
  }

  void _autoPlay() {
    if (!mounted || _autoDone) return;
    _autoDone = true;
    if (!isSeries || (_info?.series?.allEpisodes.isNotEmpty ?? false)) _playPrimary();
  }

  Future<_Info> _load() async {
    final api = context.read<AppState>().api!;
    final _Info r;
    if (isSeries) {
      r = _Info(series: await api.getSeriesInfo(item.id));
    } else {
      r = _Info(vod: await api.getVodInfo(item.id));
    }
    if (mounted) setState(() => _info = r);
    return r;
  }

  // ---------- playback ----------

  void _open(List<PlayEntry> queue, int index) {
    if (queue.isEmpty) return;
    Navigator.of(context).push(fadeRoute(PlayerScreen(queue: queue, index: index), ms: 240));
  }

  PlayEntry _movieEntry(Duration start) {
    final api = context.read<AppState>().api!;
    final ext = (_info?.vod?.ext.isNotEmpty ?? false) ? _info!.vod!.ext : item.ext;
    return PlayEntry(item: item, title: item.name, url: api.movieUrl(item.id, ext), start: start);
  }

  List<PlayEntry> _episodeQueue(List<Episode> eps) {
    final api = context.read<AppState>().api!;
    return [
      for (final e in eps)
        PlayEntry(
          item: item,
          title: item.name,
          subtitle: '${context.trn('season', e.season)} · ${context.trn('episode', e.number)}',
          url: api.episodeUrl(e.id, e.ext),
          episodeId: e.id,
          episodeTitle: e.title,
        ),
    ];
  }

  void _playPrimary() {
    final h = context.read<AppState>().historyFor(item);
    if (!isSeries) {
      final start = (h != null && h.progress < 0.95) ? Duration(milliseconds: h.positionMs) : Duration.zero;
      _open([_movieEntry(start)], 0);
      return;
    }
    final eps = _info?.series?.allEpisodes ?? const <Episode>[];
    if (eps.isEmpty) return;
    var idx = 0;
    var start = Duration.zero;
    if (h != null && h.episodeId.isNotEmpty) {
      final found = eps.indexWhere((e) => e.id == h.episodeId);
      if (found >= 0) {
        idx = found;
        start = Duration(milliseconds: h.positionMs);
      }
    }
    final q = _episodeQueue(eps);
    final withStart = [
      for (var i = 0; i < q.length; i++)
        i == idx
            ? PlayEntry(
                item: q[i].item,
                title: q[i].title,
                subtitle: q[i].subtitle,
                url: q[i].url,
                episodeId: q[i].episodeId,
                episodeTitle: q[i].episodeTitle,
                start: start,
              )
            : q[i],
    ];
    _open(withStart, idx);
  }

  void _playEpisode(List<Episode> all, Episode e) {
    final i = all.indexWhere((x) => x.id == e.id);
    _open(_episodeQueue(all), i < 0 ? 0 : i);
  }

  // ---------- UI ----------

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final h = state.historyFor(item);
    final canResume = h != null && h.progress < 0.95 && h.positionMs > 5000;
    final backdrop = (isSeries ? _info?.series?.backdrop : _info?.vod?.backdrop) ?? '';
    final plot = (isSeries ? _info?.series?.plot : _info?.vod?.plot) ?? '';
    final genre = (isSeries ? _info?.series?.genre : _info?.vod?.genre) ?? '';
    final cast = (isSeries ? _info?.series?.cast : _info?.vod?.cast) ?? '';
    final director = (isSeries ? _info?.series?.director : _info?.vod?.director) ?? '';
    final duration = _info?.vod?.duration ?? '';
    final rating = item.rating > 0 ? item.rating : ((isSeries ? _info?.series?.rating : _info?.vod?.rating) ?? 0);
    final top = MediaQuery.paddingOf(context).top;

    return Scaffold(
      body: FutureBuilder<_Info>(
        future: _future,
        builder: (context, snap) {
          final loading = snap.connectionState != ConnectionState.done;
          final failed = snap.hasError;
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: SizedBox(
                  height: top + 340,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ClipRect(
                        child: backdrop.startsWith('http')
                            ? NetImage(url: backdrop, cacheWidth: 900)
                            : Transform.scale(
                                scale: 1.3,
                                child: ImageFiltered(
                                  imageFilter: ui.ImageFilter.blur(sigmaX: 26, sigmaY: 26),
                                  child: NetImage(url: item.image, cacheWidth: 200),
                                ),
                              ),
                      ),
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0x990B0D1A), Color(0x330B0D1A), Color(0xDD0B0D1A), C.ink],
                            stops: [0, 0.3, 0.8, 1],
                          ),
                        ),
                      ),
                      PositionedDirectional(
                        top: top + 6,
                        start: 8,
                        child: _RoundIcon(icon: Icons.arrow_back, onTap: () => Navigator.of(context).maybePop()),
                      ),
                      PositionedDirectional(
                        bottom: 4,
                        start: 16,
                        end: 16,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Container(
                              width: 108,
                              height: 162,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(16),
                                boxShadow: const [BoxShadow(color: Color(0x88000000), blurRadius: 20, offset: Offset(0, 10))],
                              ),
                              child: ClipRRect(borderRadius: BorderRadius.circular(16), child: NetImage(url: item.image, cacheWidth: 360)),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    item.name,
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, height: 1.2),
                                  ),
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    children: [
                                      _Tag(context.tr(isSeries ? 'series_s' : 'movie_s')),
                                      if (item.year.isNotEmpty) _Tag(item.year),
                                      if (duration.isNotEmpty) _Tag(duration),
                                      if (rating > 0) _Tag('★ ${rating.toStringAsFixed(1)}', color: C.star),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: GradientButton(
                          label: canResume ? context.tr('resume') : context.tr('play'),
                          icon: Icons.play_arrow_rounded,
                          expand: true,
                          onTap: (isSeries && (loading || failed)) ? null : _playPrimary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      _ListButton(item: item),
                    ],
                  ),
                ),
              ),
              if (canResume)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(value: h.progress, minHeight: 4, backgroundColor: C.panel2, color: C.pink),
                    ),
                  ),
                ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                  child: loading
                      ? const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Skeleton(height: 12, radius: 6),
                            SizedBox(height: 8),
                            Skeleton(height: 12, radius: 6),
                            SizedBox(height: 8),
                            Skeleton(height: 12, width: 180, radius: 6),
                          ],
                        )
                      : _PlotBlock(
                          plot: plot,
                          genre: genre,
                          cast: cast,
                          director: director,
                          expanded: _expanded,
                          onToggle: () => setState(() => _expanded = !_expanded),
                        ),
                ),
              ),
              if (isSeries) ..._seriesSlivers(loading, failed, snap.error, h),
              const SliverToBoxAdapter(child: SizedBox(height: 32)),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _seriesSlivers(bool loading, bool failed, Object? error, HistoryEntry? h) {
    if (failed) {
      return [
        SliverToBoxAdapter(
          child: SizedBox(
            height: 260,
            child: ErrorView(
              message: errorText(context, error),
              onRetry: () => setState(_start),
            ),
          ),
        ),
      ];
    }
    final s = _info?.series;
    if (loading || s == null) {
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
            child: Column(children: [for (var i = 0; i < 3; i++) const Padding(padding: EdgeInsets.only(bottom: 10), child: Skeleton(height: 76, radius: 14))]),
          ),
        ),
      ];
    }
    final seasons = s.seasonNumbers;
    if (seasons.isEmpty) {
      return [SliverToBoxAdapter(child: SizedBox(height: 160, child: EmptyView(icon: Icons.inbox_outlined, message: context.tr('empty_cat'))))];
    }
    // Default to the season of the episode being watched.
    var cur = _season ?? seasons.first;
    if (!seasons.contains(cur)) cur = seasons.first;
    if (_season == null && h != null && h.episodeId.isNotEmpty) {
      for (final n in seasons) {
        if (s.seasons[n]!.any((e) => e.id == h.episodeId)) cur = n;
      }
    }
    final eps = s.seasons[cur]!;
    final all = s.allEpisodes;
    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.only(top: 22, bottom: 12),
          child: ChipBar(
            labels: [for (final n in seasons) context.trn('season', n)],
            selected: seasons.indexOf(cur),
            onSelect: (i) => setState(() => _season = seasons[i]),
          ),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, i) => _EpisodeTile(
              episode: eps[i],
              current: h?.episodeId == eps[i].id,
              progress: h?.episodeId == eps[i].id ? h!.progress : null,
              onTap: () => _playEpisode(all, eps[i]),
            ),
            childCount: eps.length,
          ),
        ),
      ),
    ];
  }
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(color: Colors.black.withAlpha(110), shape: BoxShape.circle),
        child: Icon(icon, size: 22),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.text, {this.color = C.text});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: Colors.white.withAlpha(24), borderRadius: BorderRadius.circular(10)),
      child: Text(text, maxLines: 1, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color)),
    );
  }
}

class _ListButton extends StatelessWidget {
  const _ListButton({required this.item});
  final MediaItem item;

  @override
  Widget build(BuildContext context) {
    final fav = context.select<AppState, bool>((s) => s.isFavorite(item));
    return Pressable(
      onTap: () => context.read<AppState>().toggleFavorite(item),
      child: Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(color: C.panel2, borderRadius: BorderRadius.circular(16), border: Border.all(color: fav ? C.pink : C.line)),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
          child: Icon(fav ? Icons.favorite_rounded : Icons.favorite_border_rounded, key: ValueKey(fav), color: fav ? C.pink : C.text),
        ),
      ),
    );
  }
}

class _PlotBlock extends StatelessWidget {
  const _PlotBlock({
    required this.plot,
    required this.genre,
    required this.cast,
    required this.director,
    required this.expanded,
    required this.onToggle,
  });
  final String plot, genre, cast, director;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final long = plot.length > 170;
    Widget line(String label, String value) => value.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: '$label: ', style: const TextStyle(color: C.muted, fontWeight: FontWeight.w700)),
                TextSpan(text: value),
              ]),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, height: 1.4),
            ),
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AnimatedSize(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
          alignment: Alignment.topCenter,
          child: Text(
            plot.isEmpty ? context.tr('plot_none') : plot,
            maxLines: expanded ? null : 4,
            overflow: expanded ? TextOverflow.visible : TextOverflow.ellipsis,
            style: TextStyle(height: 1.55, color: plot.isEmpty ? C.muted : C.text.withAlpha(225)),
          ),
        ),
        if (long)
          GestureDetector(
            onTap: onToggle,
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(expanded ? context.tr('less') : context.tr('more'), style: const TextStyle(color: C.pink, fontWeight: FontWeight.w800)),
            ),
          ),
        line(context.tr('genre'), genre),
        line(context.tr('cast'), cast),
        line(context.tr('director'), director),
      ],
    );
  }
}

class _EpisodeTile extends StatelessWidget {
  const _EpisodeTile({required this.episode, required this.current, required this.progress, required this.onTap});
  final Episode episode;
  final bool current;
  final double? progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Pressable(
        onTap: onTap,
        scale: 0.98,
        child: Container(
          height: 84,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: C.panel,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: current ? C.violet : Colors.transparent, width: 1.4),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 112,
                  height: 68,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      NetImage(url: episode.image, cacheWidth: 300),
                      const Center(child: Icon(Icons.play_circle_outline_rounded, color: Colors.white70, size: 28)),
                      if (progress != null)
                        PositionedDirectional(
                          start: 0,
                          end: 0,
                          bottom: 0,
                          child: LinearProgressIndicator(value: progress, minHeight: 3, backgroundColor: Colors.black54, color: C.pink),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${episode.number}. ${episode.title}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, height: 1.25),
                    ),
                    if (episode.duration.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(episode.duration, maxLines: 1, style: const TextStyle(color: C.muted, fontSize: 12)),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
