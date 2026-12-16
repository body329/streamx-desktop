import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../desktop/desk_details.dart';
import '../desktop/desk_player.dart';
import 'platform.dart';
import '../screens/details_screen.dart';
import '../screens/player_screen.dart';
import '../screens/search_screen.dart';
import '../state/app_state.dart';

Route<T> fadeRoute<T>(Widget page, {int ms = 320}) => PageRouteBuilder<T>(
      transitionDuration: Duration(milliseconds: ms),
      reverseTransitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (_, __, ___) => page,
      transitionsBuilder: (_, a, __, child) {
        final curved = a.drive(CurveTween(curve: Curves.easeOutCubic));
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: curved.drive(Tween<Offset>(begin: const Offset(0, 0.04), end: Offset.zero)),
            child: child,
          ),
        );
      },
    );

/// Opens a title: live channels start playing, movies/series open their page.
void openItem(BuildContext context, MediaItem item, {List<MediaItem>? queue, bool autoPlay = false}) {
  if (item.kind == MediaKind.live) {
    final list = queue ?? [item];
    var idx = list.indexWhere((c) => c.id == item.id);
    if (idx < 0) idx = 0;
    playLive(context, list, idx);
    return;
  }
  Navigator.of(context).push(fadeRoute(isDesktop ? DeskDetails(item: item, autoPlay: autoPlay) : DetailsScreen(item: item, autoPlay: autoPlay)));
}

void playLive(BuildContext context, List<MediaItem> channels, int index) {
  final api = context.read<AppState>().api;
  if (api == null || channels.isEmpty) return;
  final queue = [
    for (final c in channels)
      PlayEntry(
        item: c,
        title: c.name,
        url: api.liveUrl(c.id),
        altUrl: api.liveUrl(c.id, hls: !api.preferHls),
      ),
  ];
  openPlayer(context, queue, index);
}

/// Opens the right player for the platform.
void openPlayer(BuildContext context, List<PlayEntry> queue, int index) {
  if (queue.isEmpty) return;
  Navigator.of(context).push(fadeRoute(isDesktop ? DeskPlayer(queue: queue, index: index) : PlayerScreen(queue: queue, index: index), ms: 240));
}

void openSearch(BuildContext context, {MediaKind kind = MediaKind.movie}) {
  Navigator.of(context).push(fadeRoute(SearchScreen(initialKind: kind)));
}
