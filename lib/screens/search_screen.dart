import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/strings.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../data/text_utils.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/lists.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, this.initialKind = MediaKind.movie});
  final MediaKind initialKind;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  static const _kinds = [MediaKind.movie, MediaKind.series, MediaKind.live];

  final TextEditingController _text = TextEditingController();
  late MediaKind _kind = widget.initialKind;
  Timer? _debounce;

  Future<List<MediaItem>>? _load;
  List<MediaItem> _all = const [];
  List<String> _norm = const [];
  List<MediaItem> _results = const [];
  String _query = '';
  int _token = 0;

  @override
  void initState() {
    super.initState();
    _loadKind();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _text.dispose();
    super.dispose();
  }

  void _loadKind() {
    final token = ++_token;
    final api = context.read<AppState>().api!;
    final f = api.getItems(_kind).then((items) {
      if (token == _token) {
        _all = items;
        _norm = [for (final i in items) normalizeText(i.name)];
        _filter();
      }
      return items;
    });
    setState(() {
      _all = const [];
      _norm = const [];
      _results = const [];
      _load = f;
    });
  }

  void _filter() {
    final tokens = tokenize(_query);
    final out = <MediaItem>[];
    if (tokens.isNotEmpty) {
      for (var i = 0; i < _all.length && out.length < 300; i++) {
        if (matchesTokens(_norm[i], tokens)) out.add(_all[i]);
      }
    }
    if (mounted) setState(() => _results = out);
  }

  void _onChanged(String v) {
    _query = v;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 280), _filter);
  }

  @override
  Widget build(BuildContext context) {
    final labels = [context.tr('movies'), context.tr('series'), context.tr('live')];
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(4, 6, 16, 6),
              child: Row(
                children: [
                  IconButton(onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.arrow_back)),
                  Expanded(
                    child: TextField(
                      controller: _text,
                      autofocus: true,
                      textInputAction: TextInputAction.search,
                      onChanged: _onChanged,
                      decoration: InputDecoration(
                        hintText: context.tr('search_hint'),
                        prefixIcon: const Icon(Icons.search_rounded, color: C.muted),
                        suffixIcon: _text.text.isEmpty
                            ? null
                            : IconButton(
                                icon: const Icon(Icons.close_rounded, color: C.muted),
                                onPressed: () {
                                  _text.clear();
                                  _onChanged('');
                                  setState(() {});
                                },
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            ChipBar(
              labels: labels,
              selected: math.max(0, _kinds.indexOf(_kind)),
              onSelect: (i) {
                if (_kinds[i] == _kind) return;
                _kind = _kinds[i];
                _loadKind();
              },
            ),
            const SizedBox(height: 6),
            Expanded(
              child: FutureBuilder<List<MediaItem>>(
                future: _load,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return _kind == MediaKind.live ? const SkeletonList() : const SkeletonGrid();
                  }
                  if (snap.hasError) return ErrorView(message: errorText(context, snap.error), onRetry: _loadKind);
                  if (_query.trim().isEmpty) {
                    return EmptyView(icon: Icons.manage_search_rounded, message: context.tr('search_start'));
                  }
                  return ItemsView(items: _results, kind: _kind);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
