import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/strings.dart';
import '../state/app_state.dart';
import 'd_theme.dart';
import 'd_widgets.dart';
import 'desk_browse.dart';
import 'desk_home.dart';
import 'desk_library.dart';
import 'desk_search.dart';
import 'desk_settings.dart';

class DLogo extends StatelessWidget {
  const DLogo({super.key, this.size = 32});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: D.accent, borderRadius: BorderRadius.circular(size * 0.28)),
      child: Icon(Icons.play_arrow_rounded, color: D.onAccent, size: size * 0.7),
    );
  }
}

class _NavSpec {
  const _NavSpec(this.icon, this.selected, this.key);
  final IconData icon;
  final IconData selected;
  final String key;
}

const _digits = [
  LogicalKeyboardKey.digit1,
  LogicalKeyboardKey.digit2,
  LogicalKeyboardKey.digit3,
  LogicalKeyboardKey.digit4,
  LogicalKeyboardKey.digit5,
  LogicalKeyboardKey.digit6,
];

const _nav = [
  _NavSpec(Icons.home_outlined, Icons.home_rounded, 'home'),
  _NavSpec(Icons.live_tv_outlined, Icons.live_tv_rounded, 'live'),
  _NavSpec(Icons.movie_outlined, Icons.movie_rounded, 'movies'),
  _NavSpec(Icons.video_library_outlined, Icons.video_library_rounded, 'series'),
  _NavSpec(Icons.bookmark_border_rounded, Icons.bookmark_rounded, 'my_list'),
];

class DeskShell extends StatefulWidget {
  const DeskShell({super.key});

  @override
  State<DeskShell> createState() => _DeskShellState();
}

class _DeskShellState extends State<DeskShell> {
  int _tab = 0; // 0..4 nav, 5 settings
  final Set<int> _visited = {0};
  final TextEditingController _searchCtl = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  final Debouncer _deb = Debouncer(220);
  String _query = '';
  int _gen = 0;

  @override
  void dispose() {
    _deb.dispose();
    _searchCtl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _select(int i) => setState(() {
        _visited.add(i);
        _tab = i;
        if (_query.isNotEmpty) {
          _searchCtl.clear();
          _query = '';
        }
      });

  void _focusSearch() {
    _searchFocus.requestFocus();
    _searchCtl.selection = TextSelection(baseOffset: 0, extentOffset: _searchCtl.text.length);
  }

  Widget _page(int i) {
    switch (i) {
      case 0:
        return const DeskHome();
      case 1:
        return const DeskBrowse(kindIndex: 0);
      case 2:
        return const DeskBrowse(kindIndex: 1);
      case 3:
        return const DeskBrowse(kindIndex: 2);
      case 4:
        return const DeskLibrary();
      default:
        return const DeskSettings();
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
              const DLogo(size: 56),
              const SizedBox(height: D.s24),
              Text(context.tr('connecting'), style: D.body(color: D.muted)),
            ],
          ),
        ),
      );
    }
    if (state.status == SessionStatus.failed) {
      return Scaffold(
        body: DErrorView(
          message: errorText(context, state.error),
          onRetry: () => state.connect(),
          secondaryLabel: context.tr('sign_out'),
          onSecondary: () => state.signOut(),
        ),
      );
    }

    final rail = MediaQuery.sizeOf(context).width < 1080;
    final bindings = <ShortcutActivator, VoidCallback>{
      const SingleActivator(LogicalKeyboardKey.keyK, control: true): _focusSearch,
      const SingleActivator(LogicalKeyboardKey.keyF, control: true): _focusSearch,
      for (var i = 0; i < _digits.length; i++) SingleActivator(_digits[i], alt: true): () => _select(i),
    };

    return Scaffold(
      backgroundColor: D.canvas,
      body: CallbackShortcuts(
        bindings: bindings,
        child: Focus(
          autofocus: true,
          child: Row(
            children: [
              _Sidebar(rail: rail, selected: _tab, onSelect: _select),
              Expanded(
                child: Column(
                  children: [
                    _TopBar(
                      controller: _searchCtl,
                      focusNode: _searchFocus,
                      onChanged: (v) => _deb.run(() {
                        if (mounted) setState(() => _query = v);
                      }),
                      onRefresh: () {
                        state.api?.clearCache();
                        setState(() => _gen++);
                      },
                    ),
                    Expanded(
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: IndexedStack(
                              index: _tab,
                              children: [
                                for (var i = 0; i < 6; i++)
                                  _visited.contains(i)
                                      ? KeyedSubtree(key: ValueKey('p$i-$_gen'), child: _page(i))
                                      : const SizedBox.shrink(),
                              ],
                            ),
                          ),
                          if (_query.trim().isNotEmpty)
                            Positioned.fill(
                              child: ColoredBox(color: D.canvas, child: DeskSearchPage(query: _query)),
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
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.controller, required this.focusNode, required this.onChanged, required this.onRefresh});
  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: D.s32),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: D.line))),
      child: Row(
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SizedBox(
              width: 520,
              child: DSearchField(
                controller: controller,
                focusNode: focusNode,
                hint: '${context.tr('search_desk')}  (Ctrl+K)',
                onChanged: onChanged,
              ),
            ),
          ),
          const Spacer(),
          DIconButton(icon: Icons.refresh_rounded, tooltip: context.tr('clear_cache'), onTap: onRefresh),
        ],
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.rail, required this.selected, required this.onSelect});
  final bool rail;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final acc = context.select<AppState, String>((s) => s.active?.name ?? '');
    final host = context.select<AppState, String>((s) => s.active?.host ?? '');
    return Container(
      width: rail ? 76 : 244,
      color: D.side,
      padding: EdgeInsets.fromLTRB(rail ? D.s12 : D.s16, D.s16, rail ? D.s12 : D.s16, D.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: rail ? 0 : D.s8, vertical: D.s8),
            child: Row(
              mainAxisAlignment: rail ? MainAxisAlignment.center : MainAxisAlignment.start,
              children: [
                const DLogo(size: 34),
                if (!rail) ...[
                  const SizedBox(width: D.s12),
                  Text('StreamX', style: D.title()),
                ],
              ],
            ),
          ),
          const SizedBox(height: D.s24),
          for (var i = 0; i < _nav.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: D.s4),
              child: _NavItem(spec: _nav[i], label: context.tr(_nav[i].key), rail: rail, selected: selected == i, onTap: () => onSelect(i)),
            ),
          const Spacer(),
          _NavItem(
            spec: const _NavSpec(Icons.settings_outlined, Icons.settings_rounded, 'settings'),
            label: context.tr('settings'),
            rail: rail,
            selected: selected == 5,
            onTap: () => onSelect(5),
          ),
          const SizedBox(height: D.s8),
          DPressable(
            onTap: () => onSelect(5),
            builder: (context, hover, focus) => focusRing(
              focus: focus,
              radius: 10,
              child: Container(
                padding: const EdgeInsets.all(D.s8),
                decoration: BoxDecoration(color: hover ? D.elev : Colors.transparent, borderRadius: BorderRadius.circular(10)),
                child: Row(
                  mainAxisAlignment: rail ? MainAxisAlignment.center : MainAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 16,
                      backgroundColor: D.elev2,
                      child: Text(acc.isEmpty ? '?' : String.fromCharCode(acc.runes.first).toUpperCase(), style: D.label()),
                    ),
                    if (!rail) ...[
                      const SizedBox(width: D.s12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(acc, maxLines: 1, overflow: TextOverflow.ellipsis, style: D.label()),
                            Text(host, maxLines: 1, overflow: TextOverflow.ellipsis, style: D.caption()),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.spec, required this.label, required this.rail, required this.selected, required this.onTap});
  final _NavSpec spec;
  final String label;
  final bool rail;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final item = DPressable(
      onTap: onTap,
      builder: (context, hover, focus) => focusRing(
        focus: focus,
        radius: 10,
        child: AnimatedContainer(
          duration: dur(context, 150),
          height: 44,
          padding: EdgeInsets.symmetric(horizontal: rail ? 0 : D.s12),
          decoration: BoxDecoration(
            color: selected ? D.elev2 : (hover ? D.elev : Colors.transparent),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisAlignment: rail ? MainAxisAlignment.center : MainAxisAlignment.start,
            children: [
              Icon(selected ? spec.selected : spec.icon, size: 22, color: selected ? D.accent : (hover ? D.text : D.muted)),
              if (!rail) ...[
                const SizedBox(width: D.s12),
                Expanded(
                  child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: D.label(color: selected || hover ? D.text : D.muted).copyWith(fontSize: 14)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    return rail ? Tooltip(message: label, child: item) : item;
  }
}
