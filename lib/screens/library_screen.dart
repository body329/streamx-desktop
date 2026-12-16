import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/nav.dart';
import '../core/strings.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/lists.dart';
import 'settings_screen.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  static const _kinds = [MediaKind.movie, MediaKind.series, MediaKind.live];
  int _sel = 0;

  @override
  Widget build(BuildContext context) {
    final favs = context.select<AppState, List<MediaItem>>((s) => s.favorites);
    final cont = context.select<AppState, List<HistoryEntry>>((s) => s.continueWatching);
    final kind = _kinds[_sel];
    final shown = [for (final f in favs) if (f.kind == kind) f];

    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsetsDirectional.only(start: 20, end: 8, top: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(context.tr('library'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
                  ),
                  IconButton(
                    onPressed: () => openSearch(context),
                    icon: const Icon(Icons.search_rounded, size: 28),
                    tooltip: context.tr('search'),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).push(fadeRoute(const SettingsScreen())),
                    icon: const Icon(Icons.settings_outlined, size: 26),
                    tooltip: context.tr('settings'),
                  ),
                ],
              ),
            ),
          ),
          if (cont.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 14, bottom: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SectionHeader(context.tr('continue_watching')),
                    SizedBox(
                      height: kRowHeight,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: cont.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 12),
                        itemBuilder: (context, i) => SizedBox(
                          width: kPosterW,
                          child: Poster(
                            item: cont[i].item,
                            progress: cont[i].progress,
                            onTap: () => openItem(context, cont[i].item),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SectionHeader(context.tr('my_list')),
                  ChipBar(
                    labels: [context.tr('movies'), context.tr('series'), context.tr('live')],
                    selected: _sel,
                    onSelect: (i) => setState(() => _sel = i),
                  ),
                ],
              ),
            ),
          ),
          if (shown.isEmpty)
            SliverToBoxAdapter(child: SizedBox(height: 240, child: EmptyView(icon: Icons.bookmark_border_rounded, message: context.tr('empty_list'))))
          else
            SliverToBoxAdapter(
              child: ItemsView(items: shown, kind: kind, shrink: true),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 16)),
        ],
      ),
    );
  }
}
