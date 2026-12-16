import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:provider/provider.dart';

import '../core/strings.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../data/text_utils.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';

/// One thing to play. For episodes [item] is the series and [episodeId] the episode.
class PlayEntry {
  const PlayEntry({
    required this.item,
    required this.title,
    required this.url,
    this.subtitle = '',
    this.altUrl,
    this.episodeId = '',
    this.episodeTitle = '',
    this.start = Duration.zero,
  });

  final MediaItem item;
  final String title;
  final String subtitle;
  final String url;
  final String? altUrl; // live fallback (m3u8 <-> ts)
  final String episodeId;
  final String episodeTitle;
  final Duration start;

  bool get live => item.kind == MediaKind.live;
}

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({super.key, required this.queue, this.index = 0});
  final List<PlayEntry> queue;
  final int index;

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> with WidgetsBindingObserver {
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
  String? _error;
  double? _drag;
  BoxFit _fit = BoxFit.contain;
  String _epgNow = '';
  String? _flash;
  Duration? _pendingSeek;
  bool _usedAlt = false;
  double _tapX = 0;
  int _openToken = 0;

  Timer? _hideTimer;
  Timer? _saveTimer;
  Timer? _flashTimer;

  PlayEntry get _entry => widget.queue[_index];
  bool get _live => _entry.live;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _state = context.read<AppState>();
    _index = widget.index.clamp(0, widget.queue.length - 1).toInt();
    SystemChrome.setPreferredOrientations(const [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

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
    final token = ++_openToken;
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
    _scheduleHide();
    try {
      await _player.open(Media(e.url, httpHeaders: const {'User-Agent': 'StreamX/1.0'}));
    } catch (err) {
      if (token == _openToken) _onError('$err');
    }
  }

  Future<void> _loadEpg(int token) async {
    if (!_live) return;
    final api = _state.api;
    if (api == null) return;
    try {
      final list = await api.getShortEpg(_entry.item.id);
      if (!mounted || token != _openToken || list.isEmpty) return;
      final now = list.firstWhere((e) => e.isNow, orElse: () => list.first);
      setState(() => _epgNow = now.title);
    } catch (_) {
      // EPG is optional.
    }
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
      // Finished this one; if it's the last item, forget it.
      if (_index + 1 >= widget.queue.length) _state.clearProgress(e.item);
      return;
    }
    _state.saveProgress(
      e.item,
      episodeId: e.episodeId,
      episodeTitle: e.episodeTitle,
      positionMs: p.inMilliseconds,
      durationMs: d.inMilliseconds,
    );
  }

  // ---------- controls ----------

  void _scheduleHide() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(milliseconds: 3800), () {
      if (mounted && _playing && _drag == null && _error == null) setState(() => _controls = false);
    });
  }

  void _toggleControls() {
    setState(() => _controls = !_controls);
    if (_controls) _scheduleHide();
  }

  void _seekBy(int seconds) {
    if (_live) return;
    final d = _dur.value;
    if (d <= Duration.zero) return;
    final target = _pos.value + Duration(seconds: seconds);
    final clamped = Duration(milliseconds: math.max(0, math.min(target.inMilliseconds, d.inMilliseconds)));
    _player.seek(clamped);
    _showFlash(seconds > 0 ? '+$seconds ${context.tr('sec')}' : '$seconds ${context.tr('sec')}');
  }

  void _showFlash(String text) {
    _flashTimer?.cancel();
    setState(() => _flash = text);
    _flashTimer = Timer(const Duration(milliseconds: 700), () {
      if (mounted) setState(() => _flash = null);
    });
  }

  void _onDoubleTap() {
    final w = MediaQuery.sizeOf(context).width;
    _seekBy(_tapX < w / 2 ? -10 : 10);
  }

  void _cycleFit() {
    setState(() {
      _fit = _fit == BoxFit.contain
          ? BoxFit.cover
          : _fit == BoxFit.cover
              ? BoxFit.fill
              : BoxFit.contain;
    });
    _scheduleHide();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.paused) _player.pause();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _persist();
    _openToken++;
    _hideTimer?.cancel();
    _saveTimer?.cancel();
    _flashTimer?.cancel();
    for (final s in _subs) {
      s.cancel();
    }
    _player.dispose();
    _pos.dispose();
    _dur.dispose();
    SystemChrome.setPreferredOrientations(const []);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    final st = _state;
    Future.microtask(st.touch);
    super.dispose();
  }

  // ---------- UI ----------

  @override
  Widget build(BuildContext context) {
    // Transport controls keep the same physical layout in both languages.
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            Video(controller: _video, controls: NoVideoControls, fit: _fit, fill: Colors.black),
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _toggleControls,
                onDoubleTapDown: (d) => _tapX = d.localPosition.dx,
                onDoubleTap: _onDoubleTap,
              ),
            ),
            if (_buffering && _error == null)
              const IgnorePointer(child: Center(child: CircularProgressIndicator(color: Colors.white))),
            Positioned.fill(
              child: AnimatedOpacity(
                opacity: _controls ? 1 : 0,
                duration: const Duration(milliseconds: 220),
                child: IgnorePointer(
                  ignoring: !_controls,
                  child: Stack(
                    children: [
                      _topBar(),
                      _centerControls(),
                      _bottomBar(),
                    ],
                  ),
                ),
              ),
            ),
            if (_flash != null)
              IgnorePointer(
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                    decoration: BoxDecoration(color: Colors.black.withAlpha(150), borderRadius: BorderRadius.circular(24)),
                    child: Text(_flash!, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
                  ),
                ),
              ),
            if (_error != null) _errorOverlay(),
          ],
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
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xCC000000), Color(0x00000000)]),
        ),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 18),
            child: Row(
              children: [
                IconButton(onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.arrow_back, color: Colors.white)),
                const SizedBox(width: 4),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(e.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                      if (e.subtitle.isNotEmpty || e.episodeTitle.isNotEmpty)
                        Text(
                          [if (e.subtitle.isNotEmpty) e.subtitle, if (e.episodeTitle.isNotEmpty) e.episodeTitle].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                    ],
                  ),
                ),
                IconButton(onPressed: _cycleFit, tooltip: context.tr('fit'), icon: const Icon(Icons.aspect_ratio_rounded, color: Colors.white)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _centerControls() {
    final hasPrev = _index > 0;
    final hasNext = _index + 1 < widget.queue.length;
    return Positioned.fill(
      child: Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.queue.length > 1) _RoundBtn(icon: Icons.skip_previous_rounded, onTap: hasPrev ? () => _go(_index - 1) : null),
            if (!_live) _RoundBtn(icon: Icons.replay_10_rounded, onTap: () {
              _seekBy(-10);
              _scheduleHide();
            }),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Pressable(
                onTap: () {
                  _player.playOrPause();
                  _scheduleHide();
                },
                child: Container(
                  width: 74,
                  height: 74,
                  decoration: const BoxDecoration(shape: BoxShape.circle, gradient: C.gradient),
                  child: Icon(_playing ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 44, color: Colors.white),
                ),
              ),
            ),
            if (!_live) _RoundBtn(icon: Icons.forward_10_rounded, onTap: () {
              _seekBy(10);
              _scheduleHide();
            }),
            if (widget.queue.length > 1) _RoundBtn(icon: Icons.skip_next_rounded, onTap: hasNext ? () => _go(_index + 1) : null),
          ],
        ),
      ),
    );
  }

  Widget _bottomBar() {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [Color(0xCC000000), Color(0x00000000)]),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
            child: _live ? _liveBar() : _seekBar(),
          ),
        ),
      ),
    );
  }

  Widget _liveBar() {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(color: C.live, borderRadius: BorderRadius.circular(8)),
          child: Text(context.tr('live_badge'), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12, letterSpacing: 0.5)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(_epgNow, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70)),
        ),
      ],
    );
  }

  Widget _seekBar() {
    return ValueListenableBuilder<Duration>(
      valueListenable: _dur,
      builder: (context, dur, _) => ValueListenableBuilder<Duration>(
        valueListenable: _pos,
        builder: (context, pos, __) {
          final maxMs = dur.inMilliseconds.toDouble();
          final cur = math.min(math.max(_drag ?? pos.inMilliseconds.toDouble(), 0.0), maxMs > 0 ? maxMs : 1.0);
          return Row(
            children: [
              SizedBox(
                width: 56,
                child: Text(formatDuration(Duration(milliseconds: cur.round())), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              ),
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
              SizedBox(
                width: 56,
                child: Text(formatDuration(dur), textAlign: TextAlign.end, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _errorOverlay() {
    return Positioned.fill(
      child: ColoredBox(
        color: Colors.black.withAlpha(215),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline_rounded, size: 44, color: C.live),
                const SizedBox(height: 10),
                Text(context.tr('playback_error'), textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                const SizedBox(height: 16),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SoftButton(label: context.tr('back'), icon: Icons.arrow_back, onTap: () => Navigator.of(context).maybePop()),
                    const SizedBox(width: 12),
                    GradientButton(label: context.tr('retry'), icon: Icons.refresh_rounded, onTap: _open),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RoundBtn extends StatelessWidget {
  const _RoundBtn({required this.icon, this.onTap});
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onTap == null ? 0.35 : 1,
      child: Pressable(
        onTap: onTap,
        child: Container(
          width: 54,
          height: 54,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(color: Colors.black.withAlpha(100), shape: BoxShape.circle),
          child: Icon(icon, size: 30, color: Colors.white),
        ),
      ),
    );
  }
}
