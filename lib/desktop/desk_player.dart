import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:provider/provider.dart';
import 'package:window_manager/window_manager.dart';

import '../core/strings.dart';
import '../data/text_utils.dart';
import '../screens/player_screen.dart' show PlayEntry;
import '../state/app_state.dart';
import 'd_theme.dart';
import 'd_widgets.dart';

/// Desktop player: click to pause, double-click for full screen, full keyboard
/// control, wheel for volume, and a control bar that hides with the cursor.
class DeskPlayer extends StatefulWidget {
  const DeskPlayer({super.key, required this.queue, this.index = 0});
  final List<PlayEntry> queue;
  final int index;

  @override
  State<DeskPlayer> createState() => _DeskPlayerState();
}

class _DeskPlayerState extends State<DeskPlayer> {
  final Player _player = Player();
  late final VideoController _video = VideoController(_player);
  late final AppState _state;
  final List<StreamSubscription<dynamic>> _subs = [];
  final ValueNotifier<Duration> _pos = ValueNotifier(Duration.zero);
  final ValueNotifier<Duration> _dur = ValueNotifier(Duration.zero);

  late int _index;
  bool _controls = true;
  bool _playing = false;
  bool _buffering = true;
  bool _fullscreen = false;
  bool _muted = false;
  double _volume = 100;
  double? _drag;
  BoxFit _fit = BoxFit.contain;
  String? _error;
  String _epgNow = '';
  String? _flash;
  Duration? _pendingSeek;
  bool _usedAlt = false;
  int _token = 0;

  Timer? _hideTimer;
  Timer? _saveTimer;
  Timer? _flashTimer;

  PlayEntry get _entry => widget.queue[_index];
  bool get _live => _entry.live;

  @override
  void initState() {
    super.initState();
    _state = context.read<AppState>();
    _index = widget.index.clamp(0, widget.queue.length - 1).toInt();
    _subs.addAll([
      _player.stream.playing.listen((v) {
        if (mounted) setState(() => _playing = v);
        if (v) _scheduleHide();
      }),
      _player.stream.buffering.listen((v) {
        if (mounted) setState(() => _buffering = v);
      }),
      _player.stream.position.listen((v) => _pos.value = v),
      _player.stream.duration.listen(_onDuration),
      _player.stream.completed.listen((done) {
        if (done) _onCompleted();
      }),
      _player.stream.error.listen(_onError),
    ]);
    _saveTimer = Timer.periodic(const Duration(seconds: 10), (_) => _persist());
    _open();
  }

  // ---------- playback ----------

  Future<void> _open() async {
    final e = _entry;
    final token = ++_token;
    _usedAlt = false;
    _pos.value = Duration.zero;
    _dur.value = Duration.zero;
    _pendingSeek = e.start > Duration.zero ? e.start : null;
    if (mounted) {
      setState(() {
        _error = null;
        _buffering = true;
        _epgNow = '';
      });
    }
    _loadEpg(token);
    _wake();
    try {
      await _player.open(Media(e.url, httpHeaders: const {'User-Agent': 'StreamX/1.0'}));
      await _player.setVolume(_muted ? 0 : _volume);
    } catch (err) {
      if (token == _token) _onError('$err');
    }
  }

  Future<void> _loadEpg(int token) async {
    if (!_live) return;
    final api = _state.api;
    if (api == null) return;
    try {
      final list = await api.getShortEpg(_entry.item.id);
      if (!mounted || token != _token || list.isEmpty) return;
      final now = list.firstWhere((e) => e.isNow, orElse: () => list.first);
      setState(() => _epgNow = now.title);
    } catch (_) {}
  }

  void _onDuration(Duration d) {
    _dur.value = d;
    final p = _pendingSeek;
    if (p != null && d > Duration.zero) {
      _pendingSeek = null;
      if (p < d) _player.seek(p);
    }
  }

  void _onError(String msg) {
    if (msg.isEmpty || !mounted) return;
    final alt = _entry.altUrl;
    if (_live && !_usedAlt && alt != null) {
      _usedAlt = true;
      setState(() => _buffering = true);
      _player.open(Media(alt, httpHeaders: const {'User-Agent': 'StreamX/1.0'}));
      return;
    }
    setState(() {
      _error = msg;
      _buffering = false;
      _controls = true;
    });
  }

  void _onCompleted() {
    if (_live || !mounted) return;
    if (_index + 1 < widget.queue.length) {
      _go(_index + 1);
    } else {
      _state.clearProgress(_entry.item);
      Navigator.of(context).maybePop();
    }
  }

  void _go(int i) {
    if (i < 0 || i >= widget.queue.length) return;
    _persist();
    setState(() => _index = i);
    _open();
  }

  void _persist() {
    if (_live) return;
    final d = _dur.value;
    if (d <= Duration.zero) return;
    final p = _pos.value;
    final e = _entry;
    if (p.inMilliseconds >= d.inMilliseconds * 0.95) {
      if (_index + 1 >= widget.queue.length) _state.clearProgress(e.item);
      return;
    }
    _state.saveProgress(e.item, episodeId: e.episodeId, episodeTitle: e.episodeTitle, positionMs: p.inMilliseconds, durationMs: d.inMilliseconds);
  }

  // ---------- controls ----------

  void _wake() {
    if (!_controls && mounted) setState(() => _controls = true);
    _scheduleHide();
  }

  void _scheduleHide() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(milliseconds: 2600), () {
      if (mounted && _playing && _drag == null && _error == null) setState(() => _controls = false);
    });
  }

  void _togglePlay() {
    _player.playOrPause();
    _wake();
  }

  void _seekBy(int seconds) {
    if (_live) return;
    final d = _dur.value;
    if (d <= Duration.zero) return;
    final target = _pos.value.inMilliseconds + seconds * 1000;
    _player.seek(Duration(milliseconds: math.max(0, math.min(target, d.inMilliseconds))));
    _flashText(seconds > 0 ? '+$seconds ${context.tr('sec')}' : '$seconds ${context.tr('sec')}');
    _wake();
  }

  void _setVolume(double v) {
    final nv = math.min(100.0, math.max(0.0, v));
    setState(() {
      _volume = nv;
      _muted = nv == 0;
    });
    _player.setVolume(nv);
    _flashText('${context.tr('volume')} ${nv.round()}%');
    _wake();
  }

  void _toggleMute() {
    setState(() => _muted = !_muted);
    _player.setVolume(_muted ? 0 : _volume);
    _flashText(_muted ? context.tr('mute') : '${context.tr('volume')} ${_volume.round()}%');
    _wake();
  }

  Future<void> _setFullscreen(bool v) async {
    try {
      await windowManager.setFullScreen(v);
      if (mounted) setState(() => _fullscreen = v);
    } catch (_) {}
  }

  void _toggleFullscreen() => _setFullscreen(!_fullscreen);

  void _cycleFit() {
    setState(() {
      _fit = _fit == BoxFit.contain
          ? BoxFit.cover
          : _fit == BoxFit.cover
              ? BoxFit.fill
              : BoxFit.contain;
    });
    _wake();
  }

  void _escape() {
    if (_fullscreen) {
      _setFullscreen(false);
    } else {
      Navigator.of(context).maybePop();
    }
  }

  void _flashText(String t) {
    _flashTimer?.cancel();
    if (!mounted) return;
    setState(() => _flash = t);
    _flashTimer = Timer(const Duration(milliseconds: 800), () {
      if (mounted) setState(() => _flash = null);
    });
  }

  @override
  void dispose() {
    _persist();
    _token++;
    _hideTimer?.cancel();
    _saveTimer?.cancel();
    _flashTimer?.cancel();
    for (final s in _subs) {
      s.cancel();
    }
    _player.dispose();
    _pos.dispose();
    _dur.dispose();
    if (_fullscreen) {
      windowManager.setFullScreen(false);
    }
    final st = _state;
    Future.microtask(st.touch);
    super.dispose();
  }

  // ---------- UI ----------

  @override
  Widget build(BuildContext context) {
    final bindings = <ShortcutActivator, VoidCallback>{
      const SingleActivator(LogicalKeyboardKey.space): _togglePlay,
      const SingleActivator(LogicalKeyboardKey.keyK): _togglePlay,
      const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _seekBy(-10),
      const SingleActivator(LogicalKeyboardKey.arrowRight): () => _seekBy(10),
      const SingleActivator(LogicalKeyboardKey.keyJ): () => _seekBy(-10),
      const SingleActivator(LogicalKeyboardKey.keyL): () => _seekBy(10),
      const SingleActivator(LogicalKeyboardKey.arrowUp): () => _setVolume(_volume + 5),
      const SingleActivator(LogicalKeyboardKey.arrowDown): () => _setVolume(_volume - 5),
      const SingleActivator(LogicalKeyboardKey.keyM): _toggleMute,
      const SingleActivator(LogicalKeyboardKey.keyF): _toggleFullscreen,
      const SingleActivator(LogicalKeyboardKey.f11): _toggleFullscreen,
      const SingleActivator(LogicalKeyboardKey.escape): _escape,
      const SingleActivator(LogicalKeyboardKey.keyN): () => _go(_index + 1),
      const SingleActivator(LogicalKeyboardKey.keyP): () => _go(_index - 1),
      const SingleActivator(LogicalKeyboardKey.pageDown): () => _go(_index + 1),
      const SingleActivator(LogicalKeyboardKey.pageUp): () => _go(_index - 1),
    };

    // Transport controls keep the same physical layout in both languages.
    return Directionality(
      textDirection: TextDirection.ltr,
      child: CallbackShortcuts(
        bindings: bindings,
        child: Focus(
          autofocus: true,
          child: Scaffold(
            backgroundColor: Colors.black,
            body: Listener(
              onPointerSignal: (e) {
                if (e is PointerScrollEvent) _setVolume(_volume + (e.scrollDelta.dy < 0 ? 5 : -5));
              },
              child: MouseRegion(
                cursor: _controls ? SystemMouseCursors.basic : SystemMouseCursors.none,
                onHover: (_) => _wake(),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Video(controller: _video, controls: NoVideoControls, fit: _fit, fill: Colors.black),
                    Positioned.fill(
                      child: GestureDetector(
                        behavior: HitTestBehavior.translucent,
                        onTap: _togglePlay,
                        onDoubleTap: () {
                          _togglePlay(); // the first click of the double-click already toggled
                          _toggleFullscreen();
                        },
                      ),
                    ),
                    if (_buffering && _error == null)
                      const IgnorePointer(child: Center(child: CircularProgressIndicator(color: Colors.white))),
                    Positioned.fill(
                      child: AnimatedOpacity(
                        opacity: _controls ? 1 : 0,
                        duration: dur(context, 180),
                        child: IgnorePointer(
                          ignoring: !_controls,
                          child: Stack(children: [_topBar(), _bottomBar()]),
                        ),
                      ),
                    ),
                    if (_flash != null)
                      IgnorePointer(
                        child: Align(
                          alignment: const Alignment(0, -0.6),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            decoration: BoxDecoration(color: const Color(0xCC000000), borderRadius: BorderRadius.circular(10)),
                            child: Text(_flash!, style: D.label().copyWith(fontSize: 16)),
                          ),
                        ),
                      ),
                    if (_error != null) _errorOverlay(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _topBar() {
    final e = _entry;
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: const EdgeInsets.fromLTRB(D.s16, D.s12, D.s16, D.s32),
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xCC000000), Color(0x00000000)]),
        ),
        child: Row(
          children: [
            DIconButton(icon: Icons.arrow_back_rounded, tooltip: context.tr('back_hint'), onTap: () => Navigator.of(context).maybePop()),
            const SizedBox(width: D.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(e.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: D.lead()),
                  if (e.subtitle.isNotEmpty || e.episodeTitle.isNotEmpty)
                    Text(
                      [if (e.subtitle.isNotEmpty) e.subtitle, if (e.episodeTitle.isNotEmpty) e.episodeTitle].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: D.caption(color: const Color(0xFFD6D9E3)),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bottomBar() {
    final hasPrev = _index > 0;
    final hasNext = _index + 1 < widget.queue.length;
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: Container(
        padding: const EdgeInsets.fromLTRB(D.s24, D.s32, D.s24, D.s12),
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [Color(0xDD000000), Color(0x00000000)]),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _live ? _liveRow() : _seekRow(),
            const SizedBox(height: D.s4),
            Row(
              children: [
                if (widget.queue.length > 1) DIconButton(icon: Icons.skip_previous_rounded, tooltip: context.tr('previous'), onTap: hasPrev ? () => _go(_index - 1) : null),
                DIconButton(
                  icon: _playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  tooltip: context.tr('sc_playpause'),
                  onTap: _togglePlay,
                  size: 44,
                ),
                if (widget.queue.length > 1) DIconButton(icon: Icons.skip_next_rounded, tooltip: context.tr('next'), onTap: hasNext ? () => _go(_index + 1) : null),
                const SizedBox(width: D.s8),
                DIconButton(
                  icon: _muted || _volume == 0 ? Icons.volume_off_rounded : (_volume < 50 ? Icons.volume_down_rounded : Icons.volume_up_rounded),
                  tooltip: context.tr('mute'),
                  onTap: _toggleMute,
                ),
                SizedBox(
                  width: 110,
                  child: Slider(value: _muted ? 0 : _volume, min: 0, max: 100, onChanged: _setVolume),
                ),
                const Spacer(),
                DIconButton(icon: Icons.aspect_ratio_rounded, tooltip: context.tr('fit'), onTap: _cycleFit),
                DIconButton(
                  icon: _fullscreen ? Icons.fullscreen_exit_rounded : Icons.fullscreen_rounded,
                  tooltip: _fullscreen ? context.tr('exit_fullscreen') : context.tr('fullscreen'),
                  onTap: _toggleFullscreen,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _liveRow() {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: BoxDecoration(color: D.live, borderRadius: BorderRadius.circular(6)),
          child: Text(context.tr('live_badge'), style: D.label(color: Colors.white).copyWith(letterSpacing: 0.5)),
        ),
        const SizedBox(width: D.s12),
        Expanded(child: Text(_epgNow, maxLines: 1, overflow: TextOverflow.ellipsis, style: D.label(color: const Color(0xFFD6D9E3), w: FontWeight.w500))),
      ],
    );
  }

  Widget _seekRow() {
    return ValueListenableBuilder<Duration>(
      valueListenable: _dur,
      builder: (context, dur, _) => ValueListenableBuilder<Duration>(
        valueListenable: _pos,
        builder: (context, pos, __) {
          final maxMs = dur.inMilliseconds.toDouble();
          final cur = math.min(math.max(_drag ?? pos.inMilliseconds.toDouble(), 0.0), maxMs > 0 ? maxMs : 1.0);
          final timeStyle = D.label().copyWith(fontFeatures: D.tabular);
          return Row(
            children: [
              SizedBox(width: 64, child: Text(formatDuration(Duration(milliseconds: cur.round())), style: timeStyle)),
              Expanded(
                child: Slider(
                  value: cur,
                  min: 0,
                  max: maxMs > 0 ? maxMs : 1.0,
                  onChangeStart: (_) => _hideTimer?.cancel(),
                  onChanged: maxMs > 0 ? (v) => setState(() => _drag = v) : null,
                  onChangeEnd: (v) {
                    _player.seek(Duration(milliseconds: v.round()));
                    setState(() => _drag = null);
                    _scheduleHide();
                  },
                ),
              ),
              SizedBox(width: 64, child: Text(formatDuration(dur), textAlign: TextAlign.end, style: timeStyle)),
            ],
          );
        },
      ),
    );
  }

  Widget _errorOverlay() {
    return Positioned.fill(
      child: ColoredBox(
        color: const Color(0xE6000000),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline_rounded, size: 40, color: D.live),
              const SizedBox(height: D.s12),
              Text(context.tr('playback_error'), style: D.lead()),
              const SizedBox(height: D.s24),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DButton(label: context.tr('back'), icon: Icons.arrow_back_rounded, onTap: () => Navigator.of(context).maybePop()),
                  const SizedBox(width: D.s12),
                  DButton(label: context.tr('retry'), icon: Icons.refresh_rounded, kind: DButtonKind.primary, onTap: _open),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
