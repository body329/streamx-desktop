import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/nav.dart';
import '../core/strings.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import 'd_theme.dart';
import 'd_widgets.dart';

class DeskLibrary extends StatefulWidget {
  const DeskLibrary({super.key});

  @override
  State<DeskLibrary> createState() => _DeskLibraryState();
}

class _DeskLibraryState extends State<DeskLibrary> {
  static const _kinds = [MediaKind.movie, MediaKind.series, MediaKind.live];
  int _k = 0;

  @override
  Widget build(BuildContext context) {
    final favs = context.select<AppState, List<MediaItem>>((s) => s.favorites);
    final cont = context.select<AppState, List<HistoryEntry>>((s) => s.continueWatching);
    final kind = _kinds[_k];
    final shown = [for (final f in favs) if (f.kind == kind) f];
    final live = kind == MediaKind.live;

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(D.s32, D.s24, D.s32, 0),
          sliver: SliverToBoxAdapter(child: Text(context.tr('my_list'), style: D.head())),
        ),
        if (cont.isNotEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(D.s32, D.s24, D.s32, 0),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DSectionTitle(context.tr('continue_watching')),
                  const SizedBox(height: D.s12),
                  SizedBox(
                    height: kDRowH,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: cont.length,
                      separatorBuilder: (_, __) => const SizedBox(width: D.s16),
                      itemBuilder: (context, i) => SizedBox(
                        width: kDPosterW,
                        child: DPoster(item: cont[i].item, progress: cont[i].progress, onTap: () => openItem(context, cont[i].item)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(D.s32, D.s24, D.s32, D.s8),
          sliver: SliverToBoxAdapter(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: DTabs(
                labels: [context.tr('movies'), context.tr('series'), context.tr('live')],
                selected: _k,
                onSelect: (i) => setState(() => _k = i),
              ),
            ),
          ),
        ),
        if (shown.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: DEmpty(icon: Icons.bookmark_border_rounded, message: context.tr('empty_list')),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(D.s32, D.s16, D.s32, D.s48),
            sliver: SliverGrid(
              gridDelegate: live ? dChannelGrid() : dPosterGrid(),
              delegate: SliverChildBuilderDelegate(
                (context, i) => live
                    ? DChannelTile(item: shown[i], onTap: () => openItem(context, shown[i], queue: shown))
                    : DPoster(item: shown[i], onTap: () => openItem(context, shown[i])),
                childCount: shown.length,
              ),
            ),
          ),
      ],
    );
  }
}
