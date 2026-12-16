import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/nav.dart';
import '../core/strings.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import 'd_theme.dart';
import 'd_widgets.dart';

class _RowSpec {
  const _RowSpec(this.kind, this.category);
  final MediaKind kind;
  final Category category;
}

class _HomeData {
  const _HomeData(this.hero, this.rows);
  final List<MediaItem> hero;
  final List<_RowSpec> rows;
}

class DeskHome extends StatefulWidget {
  const DeskHome({super.key});

  @override
  State<DeskHome> createState() => _DeskHomeState();
}

class _DeskHomeState extends State<DeskHome> {
  late Future<_HomeData> _data = _load();

  Future<List<MediaItem>> _safe(MediaKind k, String id) async {
    try {
      return await context.read<AppState>().api!.getItems(k, categoryId: id);
    } catch (_) {
      return const [];
    }
  }

  Future<_HomeData> _load() async {
    final api = context.read<AppState>().api!;
    Object? firstError;
    var movieCats = const <Category>[];
    var seriesCats = const <Category>[];
    try {
      movieCats = await api.getCategories(MediaKind.movie);
    } catch (e) {
      firstError = e;
    }
    try {
      seriesCats = await api.getCategories(MediaKind.series);
    } catch (e) {
      firstError ??= e;
    }
    if (movieCats.isEmpty && seriesCats.isEmpty && firstError != null) throw firstError;

    final results = await Future.wait([
      if (movieCats.isNotEmpty) _safe(MediaKind.movie, movieCats.first.id),
      if (seriesCats.isNotEmpty) _safe(MediaKind.series, seriesCats.first.id),
    ]);
    final pool = <MediaItem>[
      for (final r in results)
        ...(r.where((i) => i.image.startsWith('http')).toList()..sort((a, b) => b.rating.compareTo(a.rating))).take(4),
    ]..shuffle(math.Random());

    final rows = <_RowSpec>[];
    final m = movieCats.take(6).toList();
    final s = seriesCats.take(5).toList();
    for (var i = 0; i < math.max(m.length, s.length); i++) {
      if (i < m.length) rows.add(_RowSpec(MediaKind.movie, m[i]));
      if (i < s.length) rows.add(_RowSpec(MediaKind.series, s[i]));
    }
    return _HomeData(pool.take(6).toList(), rows);
  }

  @override
  Widget build(BuildContext context) {
    final cont = context.select<AppState, List<HistoryEntry>>((s) => s.continueWatching);
    return FutureBuilder<_HomeData>(
      future: _data,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const _HomeSkeleton();
        if (snap.hasError) {
          return DErrorView(message: errorText(context, snap.error), onRetry: () => setState(() => _data = _load()));
        }
        final d = snap.data!;
        if (d.hero.isEmpty && d.rows.isEmpty) {
          return DEmpty(icon: Icons.inbox_outlined, message: context.tr('empty_cat'));
        }
        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(D.s32, D.s24, D.s32, 0),
              sliver: SliverToBoxAdapter(child: d.hero.isEmpty ? const SizedBox.shrink() : _Hero(items: d.hero)),
            ),
            if (cont.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(D.s32, D.s32, D.s32, 0),
                sliver: SliverToBoxAdapter(child: _ContinueRow(entries: cont)),
              ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(D.s32, D.s32, D.s32, D.s48),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, i) {
                    final spec = d.rows[i];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: D.s32),
                      child: DRow(
                        key: ValueKey('${spec.kind.name}-${spec.category.id}'),
                        title: spec.category.name,
                        load: () => context.read<AppState>().api!.getItems(spec.kind, categoryId: spec.category.id),
                        onOpen: (item) => openItem(context, item),
                      ),
                    );
                  },
                  childCount: d.rows.length,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _HomeSkeleton extends StatelessWidget {
  const _HomeSkeleton();

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(D.s32, D.s24, D.s32, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const DSkeleton(height: 400, radius: 20),
          const SizedBox(height: D.s32),
          const DSkeleton(height: 18, width: 220, radius: 6),
          const SizedBox(height: D.s12),
          SizedBox(
            height: kDRowH,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < 6; i++)
                  const Padding(
                    padding: EdgeInsets.only(right: D.s16),
                    child: SizedBox(width: kDPosterW, child: AspectRatio(aspectRatio: 2 / 3, child: DSkeleton(radius: 12))),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ContinueRow extends StatelessWidget {
  const _ContinueRow({required this.entries});
  final List<HistoryEntry> entries;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DSectionTitle(context.tr('continue_watching')),
        const SizedBox(height: D.s12),
        SizedBox(
          height: kDRowH,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: entries.length,
            separatorBuilder: (_, __) => const SizedBox(width: D.s16),
            itemBuilder: (context, i) => SizedBox(
              width: kDPosterW,
              child: DPoster(item: entries[i].item, progress: entries[i].progress, onTap: () => openItem(context, entries[i].item)),
            ),
          ),
        ),
      ],
    );
  }
}

class _Lite {
  const _Lite({this.backdrop = '', this.plot = '', this.duration = '', this.genre = ''});
  final String backdrop;
  final String plot;
  final String duration;
  final String genre;
}

/// Featured banner. Backdrop art when the server has it, otherwise the poster
/// blurred into a backlight with the sharp poster beside the text.
class _Hero extends StatefulWidget {
  const _Hero({required this.items});
  final List<MediaItem> items;

  @override
  State<_Hero> createState() => _HeroState();
}

class _HeroState extends State<_Hero> {
  int _i = 0;
  bool _hover = false;
  Timer? _timer;
  final Map<String, Future<_Lite>> _info = {};

  @override
  void initState() {
    super.initState();
    if (widget.items.length > 1) {
      _timer = Timer.periodic(const Duration(seconds: 9), (_) {
        if (mounted && !_hover) setState(() => _i = (_i + 1) % widget.items.length);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<_Lite> _infoFor(MediaItem item) {
    return _info.putIfAbsent(item.key, () async {
      final api = context.read<AppState>().api!;
      try {
        if (item.kind == MediaKind.series) {
          final s = await api.getSeriesInfo(item.id);
          return _Lite(backdrop: s.backdrop, plot: s.plot, genre: s.genre);
        }
        final v = await api.getVodInfo(item.id);
        return _Lite(backdrop: v.backdrop, plot: v.plot, duration: v.duration, genre: v.genre);
      } catch (_) {
        return const _Lite();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.items[_i];
    return MouseRegion(
      onEnter: (_) => _hover = true,
      onExit: (_) => _hover = false,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: SizedBox(
          height: 400,
          child: FutureBuilder<_Lite>(
            future: _infoFor(item),
            builder: (context, snap) {
              final info = snap.data ?? const _Lite();
              return Stack(
                fit: StackFit.expand,
                children: [
                  AnimatedSwitcher(
                    duration: dur(context, 600),
                    child: _Backdrop(key: ValueKey('${item.key}-${info.backdrop}'), item: item, backdrop: info.backdrop),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: AlignmentDirectional.centerStart,
                        end: AlignmentDirectional.centerEnd,
                        colors: [Color(0xF212141A), Color(0xB312141A), Color(0x0012141A)],
                        stops: [0, 0.45, 1],
                      ),
                    ),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x0012141A), Color(0x9912141A)],
                        stops: [0.55, 1],
                      ),
                    ),
                  ),
                  PositionedDirectional(
                    start: 40,
                    bottom: 40,
                    width: 560,
                    child: AnimatedSwitcher(
                      duration: dur(context, 300),
                      child: Column(
                        key: ValueKey(item.key),
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          DMeta(
                            parts: [
                              context.tr(item.kind == MediaKind.series ? 'series_s' : 'movie_s'),
                              if (item.year.isNotEmpty) item.year,
                              if (info.duration.isNotEmpty) info.duration,
                            ],
                            rating: item.rating,
                          ),
                          const SizedBox(height: D.s12),
                          Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: D.display()),
                          if (info.plot.isNotEmpty) ...[
                            const SizedBox(height: D.s12),
                            Text(info.plot, maxLines: 3, overflow: TextOverflow.ellipsis, style: D.body(color: const Color(0xFFD6D9E3))),
                          ],
                          const SizedBox(height: D.s24),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              DButton(
                                label: context.tr('play'),
                                icon: Icons.play_arrow_rounded,
                                kind: DButtonKind.primary,
                                onTap: () => openItem(context, item, autoPlay: true),
                              ),
                              const SizedBox(width: D.s12),
                              _ListToggle(item: item),
                              const SizedBox(width: D.s12),
                              DButton(label: context.tr('details'), onTap: () => openItem(context, item)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  PositionedDirectional(
                    end: 24,
                    bottom: 24,
                    child: Row(
                      children: [
                        for (var n = 0; n < widget.items.length; n++)
                          Padding(
                            padding: const EdgeInsets.only(left: 6),
                            child: DPressable(
                              onTap: () => setState(() => _i = n),
                              builder: (context, hover, focus) => focusRing(
                                focus: focus,
                                radius: 3,
                                child: AnimatedContainer(
                                  duration: dur(context, 200),
                                  width: n == _i ? 28 : 14,
                                  height: 4,
                                  decoration: BoxDecoration(
                                    color: n == _i ? D.accent : (hover ? D.muted : const Color(0x80FFFFFF)),
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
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

class _Backdrop extends StatelessWidget {
  const _Backdrop({super.key, required this.item, required this.backdrop});
  final MediaItem item;
  final String backdrop;

  @override
  Widget build(BuildContext context) {
    if (backdrop.startsWith('http')) {
      return DImage(url: backdrop, cacheWidth: 1600);
    }
    // No backdrop: poster blurred into a backlight, sharp poster on the far side.
    return Stack(
      fit: StackFit.expand,
      children: [
        ClipRect(
          child: Transform.scale(
            scale: 1.4,
            child: ImageFiltered(
              imageFilter: ui.ImageFilter.blur(sigmaX: 40, sigmaY: 40),
              child: DImage(url: item.image, cacheWidth: 240),
            ),
          ),
        ),
        PositionedDirectional(
          end: 64,
          top: 28,
          bottom: 28,
          child: AspectRatio(
            aspectRatio: 2 / 3,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 32, offset: Offset(0, 16))],
              ),
              child: ClipRRect(borderRadius: BorderRadius.circular(14), child: DImage(url: item.image, cacheWidth: 600)),
            ),
          ),
        ),
      ],
    );
  }
}
