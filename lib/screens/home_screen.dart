import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/nav.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/lists.dart';

class _RowSpec {
  const _RowSpec(this.kind, this.category);
  final MediaKind kind;
  final Category category;
  String get key => '${kind.name}:${category.id}';
}

class _HomeData {
  const _HomeData(this.hero, this.rows);
  final List<MediaItem> hero;
  final List<_RowSpec> rows;
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<_HomeData> _data;
  int _gen = 0;

  @override
  void initState() {
    super.initState();
    _data = _load();
  }

  Future<List<MediaItem>> _safeItems(MediaKind k, String id) async {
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
    if (movieCats.isEmpty && seriesCats.isEmpty && firstError != null) {
      throw firstError;
    }

    final results = await Future.wait([
      if (movieCats.isNotEmpty) _safeItems(MediaKind.movie, movieCats.first.id),
      if (seriesCats.isNotEmpty) _safeItems(MediaKind.series, seriesCats.first.id),
    ]);
    final pool = <MediaItem>[
      for (final r in results) ...(r.where((i) => i.image.startsWith('http')).toList()
        ..sort((a, b) => b.rating.compareTo(a.rating)))
          .take(4),
    ]..shuffle(math.Random());

    final rows = <_RowSpec>[];
    final m = movieCats.take(5).toList();
    final s = seriesCats.take(4).toList();
    for (var i = 0; i < math.max(m.length, s.length); i++) {
      if (i < m.length) rows.add(_RowSpec(MediaKind.movie, m[i]));
      if (i < s.length) rows.add(_RowSpec(MediaKind.series, s[i]));
    }
    return _HomeData(pool.take(6).toList(), rows);
  }

  Future<void> _refresh() async {
    context.read<AppState>().api?.clearCache();
    setState(() {
      _gen++;
      _data = _load();
    });
    try {
      await _data;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final cont = context.select<AppState, List<HistoryEntry>>((s) => s.continueWatching);
    return FutureBuilder<_HomeData>(
      future: _data,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const _HomeSkeleton();
        if (snap.hasError) {
          return SafeArea(child: ErrorView(message: errorText(context, snap.error), onRetry: _refresh));
        }
        final d = snap.data!;
        if (d.rows.isEmpty && d.hero.isEmpty) {
          return SafeArea(child: EmptyView(icon: Icons.inbox_outlined, message: context.tr('empty_cat')));
        }
        return RefreshIndicator(
          color: C.pink,
          backgroundColor: C.panel,
          onRefresh: _refresh,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(child: _Hero(key: ValueKey('hero$_gen'), items: d.hero)),
              if (cont.isNotEmpty) SliverToBoxAdapter(child: _ContinueRow(entries: cont)),
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, i) {
                    final spec = d.rows[i];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 20),
                      child: LazyRow(
                        key: ValueKey('$_gen-${spec.key}'),
                        title: spec.category.name,
                        load: () => context.read<AppState>().api!.getItems(spec.kind, categoryId: spec.category.id),
                      ),
                    );
                  },
                  childCount: d.rows.length,
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 12)),
            ],
          ),
        );
      },
    );
  }
}

class _HomeSkeleton extends StatelessWidget {
  const _HomeSkeleton();

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.only(top: top + 16),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Skeleton(height: 380, radius: 24),
          ),
          SizedBox(height: 24),
          SizedBox(height: kRowHeight, child: _SkeletonRowBody()),
        ],
      ),
    );
  }
}

class _SkeletonRowBody extends StatelessWidget {
  const _SkeletonRowBody();

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      physics: const NeverScrollableScrollPhysics(),
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: 6,
      separatorBuilder: (_, __) => const SizedBox(width: 12),
      itemBuilder: (_, __) => const SizedBox(
        width: kPosterW,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(aspectRatio: 2 / 3, child: Skeleton(radius: 14)),
            SizedBox(height: 8),
            Skeleton(height: 10, width: 70, radius: 5),
          ],
        ),
      ),
    );
  }
}

class _ContinueRow extends StatelessWidget {
  const _ContinueRow({required this.entries});
  final List<HistoryEntry> entries;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(context.tr('continue_watching')),
          SizedBox(
            height: kRowHeight,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: entries.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (context, i) => SizedBox(
                width: kPosterW,
                child: Poster(
                  item: entries[i].item,
                  progress: entries[i].progress,
                  onTap: () => openItem(context, entries[i].item),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Featured carousel: blurred artwork fills the stage, the sharp poster sits on it.
class _Hero extends StatefulWidget {
  const _Hero({super.key, required this.items});
  final List<MediaItem> items;

  @override
  State<_Hero> createState() => _HeroState();
}

class _HeroState extends State<_Hero> {
  final PageController _pc = PageController();
  Timer? _timer;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    if (widget.items.length > 1) {
      _timer = Timer.periodic(const Duration(seconds: 6), (_) {
        if (!mounted || !_pc.hasClients) return;
        final next = (_page + 1) % widget.items.length;
        _pc.animateToPage(next, duration: const Duration(milliseconds: 650), curve: Curves.easeInOutCubic);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return LayoutBuilder(
      builder: (context, c) {
        final posterW = (c.maxWidth * 0.5).clamp(150.0, 230.0).toDouble();
        final posterH = posterW * 1.5;
        final height = top + 64 + posterH + 200;
        return SizedBox(
          height: height,
          child: Stack(
            children: [
              if (widget.items.isNotEmpty)
                PageView.builder(
                  controller: _pc,
                  itemCount: widget.items.length,
                  onPageChanged: (i) => setState(() => _page = i),
                  itemBuilder: (context, i) => _HeroPage(item: widget.items[i], top: top + 64, posterW: posterW, posterH: posterH),
                ),
              PositionedDirectional(
                top: top + 10,
                start: 20,
                end: 8,
                child: Row(
                  children: [
                    const LogoMark(size: 30),
                    const SizedBox(width: 10),
                    const Text('StreamX', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                    const Spacer(),
                    IconButton(
                      onPressed: () => openSearch(context),
                      icon: const Icon(Icons.search_rounded, size: 28),
                      tooltip: context.tr('search'),
                    ),
                  ],
                ),
              ),
              if (widget.items.length > 1)
                PositionedDirectional(
                  bottom: 10,
                  start: 0,
                  end: 0,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < widget.items.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: i == _page ? 22 : 7,
                          height: 7,
                          decoration: BoxDecoration(
                            gradient: i == _page ? C.gradient : null,
                            color: i == _page ? null : C.line,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _HeroPage extends StatelessWidget {
  const _HeroPage({required this.item, required this.top, required this.posterW, required this.posterH});
  final MediaItem item;
  final double top;
  final double posterW;
  final double posterH;

  @override
  Widget build(BuildContext context) {
    final meta = [
      context.tr(item.kind == MediaKind.series ? 'series_s' : 'movie_s'),
      if (item.year.isNotEmpty) item.year,
      if (item.rating > 0) '★ ${item.rating.toStringAsFixed(1)}',
    ].join('  •  ');
    return Stack(
      fit: StackFit.expand,
      children: [
        ClipRect(
          child: Transform.scale(
            scale: 1.3,
            child: ImageFiltered(
              imageFilter: ui.ImageFilter.blur(sigmaX: 30, sigmaY: 30),
              child: NetImage(url: item.image, cacheWidth: 200),
            ),
          ),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x990B0D1A), Color(0xCC0B0D1A), C.ink],
              stops: [0, 0.6, 1],
            ),
          ),
        ),
        Column(
          children: [
            SizedBox(height: top),
            Container(
              width: posterW,
              height: posterH,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                boxShadow: const [BoxShadow(color: Color(0x88000000), blurRadius: 28, offset: Offset(0, 14))],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Pressable(
                  onTap: () => openItem(context, item),
                  scale: 0.97,
                  child: NetImage(url: item.image, cacheWidth: 520),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Text(
                item.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, height: 1.2),
              ),
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Text(meta, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.muted, fontSize: 13)),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                GradientButton(
                  label: context.tr('play'),
                  icon: Icons.play_arrow_rounded,
                  onTap: () => openItem(context, item, autoPlay: true),
                ),
                const SizedBox(width: 12),
                _HeroFav(item: item),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

class _HeroFav extends StatelessWidget {
  const _HeroFav({required this.item});
  final MediaItem item;

  @override
  Widget build(BuildContext context) {
    final fav = context.select<AppState, bool>((s) => s.isFavorite(item));
    return Pressable(
      onTap: () => context.read<AppState>().toggleFavorite(item),
      child: Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(color: C.panel2, borderRadius: BorderRadius.circular(16), border: Border.all(color: C.line)),
        child: Icon(fav ? Icons.check_rounded : Icons.add_rounded, color: fav ? C.pink : C.text),
      ),
    );
  }
}
