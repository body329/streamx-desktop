import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/nav.dart';
import '../core/strings.dart';
import '../data/models.dart';
import '../data/text_utils.dart';
import '../state/app_state.dart';
import 'd_theme.dart';
import 'd_widgets.dart';

const _kinds = [MediaKind.live, MediaKind.movie, MediaKind.series];

/// Live / Movies / Series: category list on the left, titles on the right.
class DeskBrowse extends StatefulWidget {
  const DeskBrowse({super.key, required this.kindIndex});
  final int kindIndex;

  @override
  State<DeskBrowse> createState() => _DeskBrowseState();
}

class _DeskBrowseState extends State<DeskBrowse> {
  MediaKind get kind => _kinds[widget.kindIndex];

  late Future<List<Category>> _cats = _loadCats();
  final TextEditingController _catFilter = TextEditingController();
  final TextEditingController _titleFilter = TextEditingController();
  final Debouncer _deb = Debouncer(200);
  String _catQuery = '';
  String _titleQuery = '';
  String? _selId;

  Future<List<Category>> _loadCats() => context.read<AppState>().api!.getCategories(kind);

  @override
  void dispose() {
    _deb.dispose();
    _catFilter.dispose();
    _titleFilter.dispose();
    super.dispose();
  }

  String get _title => context.tr(['live', 'movies', 'series'][widget.kindIndex]);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Category>>(
      future: _cats,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return Row(
            children: [
              Container(
                width: 268,
                decoration: const BoxDecoration(border: Border(right: BorderSide(color: D.line))),
                padding: const EdgeInsets.all(D.s16),
                child: Column(children: [for (var i = 0; i < 9; i++) const Padding(padding: EdgeInsets.only(bottom: D.s8), child: DSkeleton(height: 38, radius: 8))]),
              ),
              Expanded(child: DSkeletonGrid(live: kind == MediaKind.live)),
            ],
          );
        }
        if (snap.hasError) {
          return DErrorView(message: errorText(context, snap.error), onRetry: () => setState(() => _cats = _loadCats()));
        }
        final cats = snap.data ?? const <Category>[];
        if (cats.isEmpty) return DEmpty(icon: Icons.inbox_outlined, message: context.tr('empty_cat'));
        final selId = cats.any((c) => c.id == _selId) ? _selId! : cats.first.id;
        final selected = cats.firstWhere((c) => c.id == selId);
        final q = tokenize(_catQuery);
        final shown = [for (final c in cats) if (q.isEmpty || matchesTokens(normalizeText(c.name), q)) c];

        return Row(
          children: [
            Container(
              width: 268,
              decoration: const BoxDecoration(border: Border(right: BorderSide(color: D.line))),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(D.s24, D.s24, D.s16, D.s12),
                    child: Text(_title, style: D.head()),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(D.s16, 0, D.s16, D.s12),
                    child: DSearchField(
                      controller: _catFilter,
                      hint: context.tr('filter_categories'),
                      icon: Icons.filter_list_rounded,
                      onChanged: (v) => _deb.run(() {
                        if (mounted) setState(() => _catQuery = v);
                      }),
                    ),
                  ),
                  Expanded(
                    child: ListView.builder(
                      padding: const EdgeInsets.fromLTRB(D.s12, 0, D.s12, D.s24),
                      itemCount: shown.length,
                      itemBuilder: (context, i) => Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: _CatItem(
                          name: shown[i].name,
                          selected: shown[i].id == selId,
                          onTap: () => setState(() {
                            _selId = shown[i].id;
                            _titleFilter.clear();
                            _titleQuery = '';
                          }),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(D.s32, D.s24, D.s32, D.s8),
                    child: Row(
                      children: [
                        Expanded(child: Text(selected.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: D.head())),
                        const SizedBox(width: D.s16),
                        SizedBox(
                          width: 280,
                          child: DSearchField(
                            controller: _titleFilter,
                            hint: context.tr('filter_titles'),
                            icon: Icons.filter_list_rounded,
                            onChanged: (v) => _deb.run(() {
                              if (mounted) setState(() => _titleQuery = v);
                            }),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: _Body(key: ValueKey('${kind.name}-$selId'), kind: kind, categoryId: selId, filter: _titleQuery),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _CatItem extends StatelessWidget {
  const _CatItem({required this.name, required this.selected, required this.onTap});
  final String name;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DPressable(
      onTap: onTap,
      builder: (context, hover, focus) => focusRing(
        focus: focus,
        radius: 8,
        child: AnimatedContainer(
          duration: dur(context, 150),
          height: 38,
          alignment: AlignmentDirectional.centerStart,
          padding: const EdgeInsets.symmetric(horizontal: D.s12),
          decoration: BoxDecoration(
            color: selected ? D.elev2 : (hover ? D.elev : Colors.transparent),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: D.label(color: selected ? D.accent : (hover ? D.text : D.muted)).copyWith(fontSize: 14),
          ),
        ),
      ),
    );
  }
}

class _Body extends StatefulWidget {
  const _Body({super.key, required this.kind, required this.categoryId, required this.filter});
  final MediaKind kind;
  final String categoryId;
  final String filter;

  @override
  State<_Body> createState() => _BodyState();
}

class _BodyState extends State<_Body> {
  late Future<List<MediaItem>> _f = _load();
  List<MediaItem> _items = const [];
  List<String> _norm = const [];

  Future<List<MediaItem>> _load() async {
    final items = await context.read<AppState>().api!.getItems(widget.kind, categoryId: widget.categoryId);
    _items = items;
    _norm = [for (final i in items) normalizeText(i.name)];
    return items;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<MediaItem>>(
      future: _f,
      builder: (context, snap) {
        final live = widget.kind == MediaKind.live;
        if (snap.connectionState != ConnectionState.done) return DSkeletonGrid(live: live);
        if (snap.hasError) {
          return DErrorView(message: errorText(context, snap.error), onRetry: () => setState(() => _f = _load()));
        }
        if (_items.isEmpty) return DEmpty(icon: Icons.inbox_outlined, message: context.tr('empty_cat'));
        final tokens = tokenize(widget.filter);
        final List<MediaItem> list = tokens.isEmpty
            ? _items
            : [for (var i = 0; i < _items.length; i++) if (matchesTokens(_norm[i], tokens)) _items[i]];
        if (list.isEmpty) return DEmpty(icon: Icons.search_off_rounded, message: context.tr('no_results'));
        return GridView.builder(
          padding: const EdgeInsets.fromLTRB(D.s32, D.s16, D.s32, D.s48),
          gridDelegate: live ? dChannelGrid() : dPosterGrid(),
          itemCount: list.length,
          itemBuilder: (context, i) => live
              ? DChannelTile(item: list[i], onTap: () => openItem(context, list[i], queue: list))
              : DPoster(item: list[i], onTap: () => openItem(context, list[i])),
        );
      },
    );
  }
}
