import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/nav.dart';
import '../core/strings.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/lists.dart';

/// Live / Movies / Series: category pills on top, items below.
class BrowseScreen extends StatefulWidget {
  const BrowseScreen({super.key, required this.kind});
  final MediaKind kind;

  @override
  State<BrowseScreen> createState() => _BrowseScreenState();
}

class _BrowseScreenState extends State<BrowseScreen> {
  late Future<List<Category>> _cats = _loadCats();
  int _sel = 0;

  Future<List<Category>> _loadCats() => context.read<AppState>().api!.getCategories(widget.kind);

  void _reload() => setState(() {
        _sel = 0;
        _cats = _loadCats();
      });

  String get _title => context.tr(switch (widget.kind) {
        MediaKind.live => 'live',
        MediaKind.movie => 'movies',
        MediaKind.series => 'series',
      });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 20, end: 8, top: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(_title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
                ),
                IconButton(
                  onPressed: () => openSearch(context, kind: widget.kind),
                  icon: const Icon(Icons.search_rounded, size: 28),
                  tooltip: context.tr('search'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: FutureBuilder<List<Category>>(
              future: _cats,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return widget.kind == MediaKind.live ? const SkeletonList() : const SkeletonGrid();
                }
                if (snap.hasError) return ErrorView(message: errorText(context, snap.error), onRetry: _reload);
                final cats = snap.data ?? const <Category>[];
                if (cats.isEmpty) return EmptyView(icon: Icons.inbox_outlined, message: context.tr('empty_cat'));
                final sel = _sel.clamp(0, cats.length - 1).toInt();
                return Column(
                  children: [
                    ChipBar(labels: [for (final c in cats) c.name], selected: sel, onSelect: (i) => setState(() => _sel = i)),
                    const SizedBox(height: 6),
                    Expanded(
                      child: _CategoryBody(
                        key: ValueKey('${widget.kind.name}-${cats[sel].id}'),
                        kind: widget.kind,
                        categoryId: cats[sel].id,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryBody extends StatefulWidget {
  const _CategoryBody({super.key, required this.kind, required this.categoryId});
  final MediaKind kind;
  final String categoryId;

  @override
  State<_CategoryBody> createState() => _CategoryBodyState();
}

class _CategoryBodyState extends State<_CategoryBody> {
  late Future<List<MediaItem>> _f = _load();

  Future<List<MediaItem>> _load() =>
      context.read<AppState>().api!.getItems(widget.kind, categoryId: widget.categoryId);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<MediaItem>>(
      future: _f,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return widget.kind == MediaKind.live ? const SkeletonList() : const SkeletonGrid();
        }
        if (snap.hasError) {
          return ErrorView(message: errorText(context, snap.error), onRetry: () => setState(() => _f = _load()));
        }
        final items = snap.data ?? const <MediaItem>[];
        if (items.isEmpty) return EmptyView(icon: Icons.inbox_outlined, message: context.tr('empty_cat'));
        return FadeIn(child: ItemsView(items: items, kind: widget.kind));
      },
    );
  }
}
