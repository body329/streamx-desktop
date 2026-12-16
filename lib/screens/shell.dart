import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/strings.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'browse_screen.dart';
import 'home_screen.dart';
import 'library_screen.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _tab = 0;
  final Set<int> _visited = {0};

  Widget _page(int i) {
    switch (i) {
      case 0:
        return const HomeScreen();
      case 1:
        return const BrowseScreen(kind: MediaKind.live);
      case 2:
        return const BrowseScreen(kind: MediaKind.movie);
      case 3:
        return const BrowseScreen(kind: MediaKind.series);
      default:
        return const LibraryScreen();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    if (state.status == SessionStatus.connecting || state.status == SessionStatus.idle) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const LogoMark(size: 88, pulse: true),
              const SizedBox(height: 22),
              Text(context.tr('connecting'), style: const TextStyle(color: C.muted)),
            ],
          ),
        ),
      );
    }

    if (state.status == SessionStatus.failed) {
      return Scaffold(
        body: SafeArea(
          child: ErrorView(
            message: errorText(context, state.error),
            onRetry: () => state.connect(),
            secondaryLabel: context.tr('sign_out'),
            onSecondary: () => state.signOut(),
          ),
        ),
      );
    }

    return PopScope(
      canPop: _tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _tab = 0);
      },
      child: Scaffold(
        body: IndexedStack(
          index: _tab,
          children: [
            for (var i = 0; i < 5; i++) _visited.contains(i) ? _page(i) : const SizedBox.shrink(),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() {
            _visited.add(i);
            _tab = i;
          }),
          destinations: [
            NavigationDestination(icon: const Icon(Icons.home_outlined), selectedIcon: const Icon(Icons.home_rounded), label: context.tr('home')),
            NavigationDestination(icon: const Icon(Icons.live_tv_outlined), selectedIcon: const Icon(Icons.live_tv_rounded), label: context.tr('live')),
            NavigationDestination(icon: const Icon(Icons.movie_outlined), selectedIcon: const Icon(Icons.movie_rounded), label: context.tr('movies')),
            NavigationDestination(icon: const Icon(Icons.video_library_outlined), selectedIcon: const Icon(Icons.video_library_rounded), label: context.tr('series')),
            NavigationDestination(icon: const Icon(Icons.bookmark_border_rounded), selectedIcon: const Icon(Icons.bookmark_rounded), label: context.tr('library')),
          ],
        ),
      ),
    );
  }
}
