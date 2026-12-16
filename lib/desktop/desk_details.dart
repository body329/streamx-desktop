import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/nav.dart';
import '../core/strings.dart';
import '../data/models.dart';
import '../data/text_utils.dart';
import '../screens/player_screen.dart' show PlayEntry;
import '../state/app_state.dart';
import 'd_theme.dart';
import 'd_widgets.dart';

class _Info {
  const _Info({this.vod, this.series});
  final VodInfo? vod;
  final SeriesInfo? series;
}

class DeskDetails extends StatefulWidget {
  const DeskDetails({super.key, required this.item, this.autoPlay = false});
  final MediaItem item;
  final bool autoPlay;

  @override
  State<DeskDetails> createState() => _DeskDetailsState();
}

class _DeskDetailsState extends State<DeskDetails> {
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

  PlayEntry _movieEntry(Duration start) {
    final api = context.read<AppState>().api!;
    final ext = (_info?.vod?.ext.isNotEmpty ?? false) ? _info!.vod!.ext : item.ext;
    return PlayEntry(item: item, title: item.name, url: api.movieUrl(item.id, ext), start: start);
  }

  List<PlayEntry> _episodeQueue(List<Episode> eps, {int startIndex = -1, Duration start = Duration.zero}) {
    final api = context.read<AppState>().api!;
    return [
      for (var i = 0; i < eps.length; i++)
        PlayEntry(
          item: item,
          title: item.name,
          subtitle: '${context.trn('season', eps[i].season)} · ${context.trn('episode', eps[i].number)}',
          url: api.episodeUrl(eps[i].id, eps[i].ext),
          episodeId: eps[i].id,
          episodeTitle: eps[i].title,
          start: i == startIndex ? start : Duration.zero,
        ),
    ];
  }

  void _playPrimary() {
    final h = context.read<AppState>().historyFor(item);
    if (!isSeries) {
      final start = (h != null && h.progress < 0.95) ? Duration(milliseconds: h.positionMs) : Duration.zero;
      openPlayer(context, [_movieEntry(start)], 0);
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
    openPlayer(context, _episodeQueue(eps, startIndex: idx, start: start), idx);
  }

  void _playEpisode(List<Episode> all, Episode e) {
    final i = all.indexWhere((x) => x.id == e.id);
    openPlayer(context, _episodeQueue(all), i < 0 ? 0 : i);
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
    final double rating = item.rating > 0 ? item.rating : ((isSeries ? _info?.series?.rating : _info?.vod?.rating) ?? 0.0);

    return Scaffold(
      backgroundColor: D.canvas,
      body: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.of(context).maybePop(),
          const SingleActivator(LogicalKeyboardKey.backspace): () => Navigator.of(context).maybePop(),
        },
        child: Focus(
          autofocus: true,
          child: FutureBuilder<_Info>(
            future: _future,
            builder: (context, snap) {
              final loading = snap.connectionState != ConnectionState.done;
              final failed = snap.hasError;
              return Stack(
                children: [
                  // Backlight: the artwork bleeds into the canvas behind the content.
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    height: 560,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        backdrop.startsWith('http')
                            ? DImage(url: backdrop, cacheWidth: 1600)
                            : ClipRect(
                                child: Transform.scale(
                                  scale: 1.4,
                                  child: ImageFiltered(
                                    imageFilter: ui.ImageFilter.blur(sigmaX: 44, sigmaY: 44),
                                    child: DImage(url: item.image, cacheWidth: 240),
                                  ),
                                ),
                              ),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0x9912141A), Color(0xE612141A), D.canvas],
                              stops: [0, 0.6, 1],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  CustomScrollView(
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(D.s32, D.s16, D.s32, 0),
                        sliver: SliverToBoxAdapter(
                          child: Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: DButton(
                              label: context.tr('back_hint'),
                              icon: Icons.arrow_back_rounded,
                              kind: DButtonKind.ghost,
                              onTap: () => Navigator.of(context).maybePop(),
                            ),
                          ),
                        ),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(D.s48, D.s24, D.s48, 0),
                        sliver: SliverToBoxAdapter(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 260,
                                child: AspectRatio(
                                  aspectRatio: 2 / 3,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(16),
                                      boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 36, offset: Offset(0, 18))],
                                    ),
                                    child: ClipRRect(borderRadius: BorderRadius.circular(16), child: DImage(url: item.image, cacheWidth: 700)),
                                  ),
                                ),
                              ),
                              const SizedBox(width: D.s48),
                              Expanded(
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(maxWidth: 780),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      DMeta(
                                        parts: [
                                          context.tr(isSeries ? 'series_s' : 'movie_s'),
                                          if (item.year.isNotEmpty) item.year,
                                          if (duration.isNotEmpty) duration,
                                        ],
                                        rating: rating,
                                      ),
                                      const SizedBox(height: D.s12),
                                      Text(item.name, maxLines: 3, overflow: TextOverflow.ellipsis, style: D.display()),
                                      const SizedBox(height: D.s24),
                                      Wrap(
                                        spacing: D.s12,
                                        runSpacing: D.s12,
                                        children: [
                                          DButton(
                                            label: canResume ? context.tr('resume') : context.tr('play'),
                                            icon: Icons.play_arrow_rounded,
                                            kind: DButtonKind.primary,
                                            autofocus: true,
                                            onTap: (isSeries && (loading || failed)) ? null : _playPrimary,
                                          ),
                                          _ListToggle(item: item),
                                        ],
                                      ),
                                      if (canResume)
                                        Padding(
                                          padding: const EdgeInsets.only(top: D.s12),
                                          child: SizedBox(
                                            width: 260,
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                ClipRRect(
                                                  borderRadius: BorderRadius.circular(2),
                                                  child: LinearProgressIndicator(value: h.progress, minHeight: 4, backgroundColor: D.elev2, color: D.accent),
                                                ),
                                                const SizedBox(height: 6),
                                                Text(
                                                  formatDuration(Duration(milliseconds: h.positionMs)),
                                                  style: D.caption().copyWith(fontFeatures: D.tabular),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      const SizedBox(height: D.s24),
                                      if (loading)
                                        const Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            DSkeleton(height: 14, radius: 6),
                                            SizedBox(height: 10),
                                            DSkeleton(height: 14, radius: 6),
                                            SizedBox(height: 10),
                                            DSkeleton(height: 14, width: 260, radius: 6),
                                          ],
                                        )
                                      else ...[
                                        _Plot(
                                          plot: plot,
                                          expanded: _expanded,
                                          onToggle: () => setState(() => _expanded = !_expanded),
                                        ),
                                        const SizedBox(height: D.s16),
                                        DFact(label: context.tr('genre'), value: genre),
                                        DFact(label: context.tr('cast'), value: cast),
                                        DFact(label: context.tr('director'), value: director),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      ..._seriesSlivers(loading, failed, snap.error, h),
                      const SliverToBoxAdapter(child: SizedBox(height: D.s48)),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  List<Widget> _seriesSlivers(bool loading, bool failed, Object? error, HistoryEntry? h) {
    if (!isSeries) return const [];
    if (failed) {
      return [
        SliverToBoxAdapter(
          child: SizedBox(
            height: 260,
            child: DErrorView(message: errorText(context, error), onRetry: () => setState(_start)),
          ),
        ),
      ];
    }
    final s = _info?.series;
    if (loading || s == null) {
      return [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(D.s48, D.s48, D.s48, 0),
          sliver: SliverToBoxAdapter(
            child: Column(children: [for (var i = 0; i < 3; i++) const Padding(padding: EdgeInsets.only(bottom: D.s12), child: DSkeleton(height: 96, radius: 12))]),
          ),
        ),
      ];
    }
    final seasons = s.seasonNumbers;
    if (seasons.isEmpty) {
      return [SliverToBoxAdapter(child: SizedBox(height: 200, child: DEmpty(icon: Icons.inbox_outlined, message: context.tr('empty_cat'))))];
    }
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
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(D.s48, D.s48, D.s48, D.s16),
        sliver: SliverToBoxAdapter(
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DTabs(
                labels: [for (final n in seasons) context.trn('season', n)],
                selected: seasons.indexOf(cur),
                onSelect: (i) => setState(() => _season = seasons[i]),
              ),
            ),
          ),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: D.s48),
        sliver: SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, i) => Align(
              alignment: AlignmentDirectional.centerStart,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 980),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: D.s8),
                  child: _EpisodeRow(
                    episode: eps[i],
                    current: h?.episodeId == eps[i].id,
                    progress: h?.episodeId == eps[i].id ? h!.progress : null,
                    onTap: () => _playEpisode(all, eps[i]),
                  ),
                ),
              ),
            ),
            childCount: eps.length,
          ),
        ),
      ),
    ];
  }
}

class _ListToggle extends StatelessWidget {
  const _ListToggle({required this.item});
  final MediaItem item;

  @override
  Widget build(BuildContext context) {
    final fav = context.select<AppState, bool>((s) => s.isFavorite(item));
    return DButton(
      label: fav ? context.tr('in_list') : context.tr('add_list'),
      icon: fav ? Icons.check_rounded : Icons.add_rounded,
      onTap: () => context.read<AppState>().toggleFavorite(item),
    );
  }
}

class _Plot extends StatelessWidget {
  const _Plot({required this.plot, required this.expanded, required this.onToggle});
  final String plot;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final long = plot.length > 320;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AnimatedSize(
          duration: dur(context, 200),
          curve: Curves.easeOut,
          alignment: Alignment.topCenter,
          child: Text(
            plot.isEmpty ? context.tr('plot_none') : plot,
            maxLines: expanded ? null : 5,
            overflow: expanded ? TextOverflow.visible : TextOverflow.ellipsis,
            style: D.body(color: plot.isEmpty ? D.muted : const Color(0xFFD6D9E3)),
          ),
        ),
        if (long)
          DPressable(
            onTap: onToggle,
            builder: (context, hover, focus) => focusRing(
              focus: focus,
              radius: 6,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(expanded ? context.tr('less') : context.tr('more'), style: D.label(color: hover ? D.text : D.accent)),
              ),
            ),
          ),
      ],
    );
  }
}

class _EpisodeRow extends StatelessWidget {
  const _EpisodeRow({required this.episode, required this.current, required this.progress, required this.onTap});
  final Episode episode;
  final bool current;
  final double? progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DPressable(
      onTap: onTap,
      builder: (context, hover, focus) => focusRing(
        focus: focus,
        radius: 12,
        child: AnimatedContainer(
          duration: dur(context, 150),
          padding: const EdgeInsets.all(D.s12),
          decoration: BoxDecoration(
            color: hover ? D.elev2 : D.elev,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: current ? D.accent : Colors.transparent, width: 1.5),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 176,
                  height: 99,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      DImage(url: episode.image, cacheWidth: 400),
                      AnimatedOpacity(
                        opacity: hover ? 1 : 0,
                        duration: dur(context, 150),
                        child: const ColoredBox(color: Color(0x66000000), child: Center(child: Icon(Icons.play_arrow_rounded, color: D.accent, size: 40))),
                      ),
                      if (progress != null)
                        PositionedDirectional(
                          start: 0,
                          end: 0,
                          bottom: 0,
                          child: LinearProgressIndicator(value: progress, minHeight: 3, backgroundColor: Colors.black54, color: D.accent),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: D.s16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${episode.number}. ${episode.title}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: D.label().copyWith(fontSize: 15),
                          ),
                        ),
                        if (episode.duration.isNotEmpty) Text(episode.duration, style: D.caption().copyWith(fontFeatures: D.tabular)),
                      ],
                    ),
                    if (episode.plot.isNotEmpty) ...[
                      const SizedBox(height: D.s4),
                      Text(episode.plot, maxLines: 3, overflow: TextOverflow.ellipsis, style: D.label(color: D.muted, w: FontWeight.w500).copyWith(height: 1.5)),
                    ],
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
