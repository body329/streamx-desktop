import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/strings.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import 'd_theme.dart';

/// Focusable, hoverable tap target (mouse, keyboard Enter/Space, right-click).
class DPressable extends StatefulWidget {
  const DPressable({
    super.key,
    required this.builder,
    this.onTap,
    this.onSecondaryTap,
    this.autofocus = false,
  });

  final Widget Function(BuildContext context, bool hover, bool focus) builder;
  final VoidCallback? onTap;
  final void Function(Offset globalPosition)? onSecondaryTap;
  final bool autofocus;

  @override
  State<DPressable> createState() => _DPressableState();
}

class _DPressableState extends State<DPressable> {
  bool _hover = false;
  bool _focus = false;

  @override
  Widget build(BuildContext context) {
    return FocusableActionDetector(
      enabled: widget.onTap != null,
      autofocus: widget.autofocus,
      mouseCursor: widget.onTap != null ? SystemMouseCursors.click : MouseCursor.defer,
      onShowHoverHighlight: (v) => setState(() => _hover = v),
      onShowFocusHighlight: (v) => setState(() => _focus = v),
      actions: <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) {
          widget.onTap?.call();
          return null;
        }),
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onSecondaryTapDown: widget.onSecondaryTap == null ? null : (d) => widget.onSecondaryTap!(d.globalPosition),
        child: widget.builder(context, _hover, _focus),
      ),
    );
  }
}

/// Keyboard-focus ring in the accent colour.
Widget focusRing({required bool focus, required double radius, required Widget child}) {
  return Container(
    foregroundDecoration: focus
        ? BoxDecoration(borderRadius: BorderRadius.circular(radius), border: Border.all(color: D.accent, width: 2))
        : null,
    child: child,
  );
}

enum DButtonKind { primary, secondary, ghost }

class DButton extends StatelessWidget {
  const DButton({
    super.key,
    required this.label,
    this.icon,
    this.onTap,
    this.kind = DButtonKind.secondary,
    this.loading = false,
    this.autofocus = false,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final DButtonKind kind;
  final bool loading;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null && !loading;
    return DPressable(
      autofocus: autofocus,
      onTap: enabled ? onTap : null,
      builder: (context, hover, focus) {
        final Color bg;
        final Color fg;
        BorderSide side = BorderSide.none;
        switch (kind) {
          case DButtonKind.primary:
            bg = hover ? const Color(0xFFFFC46B) : D.accent;
            fg = D.onAccent;
          case DButtonKind.secondary:
            bg = hover ? D.elev2 : D.elev;
            fg = D.text;
            side = const BorderSide(color: D.line);
          case DButtonKind.ghost:
            bg = hover ? D.elev : Colors.transparent;
            fg = D.text;
        }
        return Opacity(
          opacity: onTap == null ? 0.45 : 1,
          child: focusRing(
            focus: focus,
            radius: 10,
            child: AnimatedContainer(
              duration: dur(context, 150),
              height: 42,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10), border: Border.fromBorderSide(side)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (loading)
                    SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: fg))
                  else if (icon != null)
                    Icon(icon, size: 20, color: fg),
                  if (loading || icon != null) const SizedBox(width: 8),
                  Flexible(
                    child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: D.label(color: fg).copyWith(fontSize: 14)),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class DIconButton extends StatelessWidget {
  const DIconButton({super.key, required this.icon, required this.tooltip, this.onTap, this.active = false, this.size = 38});
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final bool active;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: DPressable(
        onTap: onTap,
        builder: (context, hover, focus) => focusRing(
          focus: focus,
          radius: 10,
          child: AnimatedContainer(
            duration: dur(context, 150),
            width: size,
            height: size,
            decoration: BoxDecoration(color: hover ? D.elev2 : Colors.transparent, borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, size: 21, color: active ? D.accent : (hover ? D.text : D.muted)),
          ),
        ),
      ),
    );
  }
}

class DSkeleton extends StatefulWidget {
  const DSkeleton({super.key, this.width, this.height, this.radius = 10});
  final double? width;
  final double? height;
  final double radius;

  @override
  State<DSkeleton> createState() => _DSkeletonState();
}

class _DSkeletonState extends State<DSkeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started && !MediaQuery.disableAnimationsOf(context)) {
      _started = true;
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = _c.value;
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.radius),
            gradient: LinearGradient(
              begin: Alignment(-1.6 + 3.2 * t, 0),
              end: Alignment(-0.4 + 3.2 * t, 0),
              colors: const [D.elev, D.elev2, D.elev],
            ),
          ),
        );
      },
    );
  }
}

class DImage extends StatelessWidget {
  const DImage({super.key, required this.url, this.fit = BoxFit.cover, this.cacheWidth, this.icon = Icons.movie_outlined});
  final String url;
  final BoxFit fit;
  final int? cacheWidth;
  final IconData icon;

  Widget _fallback() => Container(color: D.elev, alignment: Alignment.center, child: Icon(icon, color: D.faint, size: 30));

  @override
  Widget build(BuildContext context) {
    if (!url.startsWith('http')) return _fallback();
    return CachedNetworkImage(
      imageUrl: url,
      fit: fit,
      memCacheWidth: cacheWidth,
      fadeInDuration: dur(context, 220),
      placeholder: (context, _) => const DSkeleton(radius: 0),
      errorWidget: (context, _, __) => _fallback(),
    );
  }
}

class DRating extends StatelessWidget {
  const DRating({super.key, required this.rating});
  final double rating;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.star_rounded, size: 15, color: D.star),
        const SizedBox(width: 3),
        Text(rating.toStringAsFixed(1), style: D.label().copyWith(fontFeatures: D.tabular)),
      ],
    );
  }
}

class DMeta extends StatelessWidget {
  const DMeta({super.key, required this.parts, this.rating = 0});
  final List<String> parts;
  final double rating;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final p in parts) Text(p, style: D.label(color: D.muted)),
        if (rating > 0) DRating(rating: rating),
      ],
    );
  }
}

/// Poster tile. The tile itself never moves on hover; only the artwork inside
/// it eases in, so a pointer near the edge is never dodged.
class DPoster extends StatelessWidget {
  const DPoster({super.key, required this.item, required this.onTap, this.progress});
  final MediaItem item;
  final VoidCallback onTap;
  final double? progress;

  Future<void> _menu(BuildContext context, Offset pos) async {
    final state = context.read<AppState>();
    final fav = state.isFavorite(item);
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    final choice = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(pos & const Size(1, 1), Offset.zero & overlay.size),
      items: [
        PopupMenuItem<String>(value: 'open', child: Text(context.tr('details'))),
        PopupMenuItem<String>(value: 'fav', child: Text(fav ? context.tr('in_list') : context.tr('add_list'))),
      ],
    );
    if (choice == 'fav') state.toggleFavorite(item);
    if (choice == 'open') onTap();
  }

  @override
  Widget build(BuildContext context) {
    return DPressable(
      onTap: onTap,
      onSecondaryTap: (p) => _menu(context, p),
      builder: (context, hover, focus) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 2 / 3,
            child: focusRing(
              focus: focus,
              radius: 12,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AnimatedScale(
                      scale: hover ? 1.05 : 1,
                      duration: dur(context, 220),
                      curve: Curves.easeOutCubic,
                      child: DImage(url: item.image, cacheWidth: 420),
                    ),
                    AnimatedOpacity(
                      opacity: hover ? 1 : 0,
                      duration: dur(context, 150),
                      child: const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0x00000000), Color(0xB3000000)],
                            stops: [0.4, 1],
                          ),
                        ),
                        child: Align(
                          alignment: Alignment.bottomLeft,
                          child: Padding(
                            padding: EdgeInsets.all(10),
                            child: Icon(Icons.play_circle_fill_rounded, color: D.accent, size: 34),
                          ),
                        ),
                      ),
                    ),
                    if (item.rating > 0)
                      PositionedDirectional(
                        top: 8,
                        end: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(color: const Color(0xB3000000), borderRadius: BorderRadius.circular(7)),
                          child: DRating(rating: item.rating),
                        ),
                      ),
                    if (progress != null)
                      PositionedDirectional(
                        start: 0,
                        end: 0,
                        bottom: 0,
                        child: LinearProgressIndicator(value: progress, minHeight: 3, backgroundColor: Colors.black54, color: D.accent),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.topStart,
              child: Text(
                item.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: D.label(color: hover ? D.text : const Color(0xFFD6D9E3)).copyWith(height: 1.3),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class DChannelTile extends StatelessWidget {
  const DChannelTile({super.key, required this.item, required this.onTap});
  final MediaItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DPressable(
      onTap: onTap,
      builder: (context, hover, focus) => focusRing(
        focus: focus,
        radius: 12,
        child: AnimatedContainer(
          duration: dur(context, 150),
          padding: const EdgeInsetsDirectional.only(start: 10, end: 4),
          decoration: BoxDecoration(color: hover ? D.elev2 : D.elev, borderRadius: BorderRadius.circular(12)),
          child: Row(
            children: [
              SizedBox(
                width: 52,
                height: 52,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: ColoredBox(
                    color: D.canvas,
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: DImage(url: item.image, fit: BoxFit.contain, cacheWidth: 140, icon: Icons.tv_rounded),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: D.label().copyWith(fontSize: 14))),
              DFav(item: item),
            ],
          ),
        ),
      ),
    );
  }
}

class DFav extends StatelessWidget {
  const DFav({super.key, required this.item});
  final MediaItem item;

  @override
  Widget build(BuildContext context) {
    final fav = context.select<AppState, bool>((s) => s.isFavorite(item));
    return DIconButton(
      icon: fav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
      tooltip: fav ? context.tr('in_list') : context.tr('add_list'),
      active: fav,
      onTap: () => context.read<AppState>().toggleFavorite(item),
    );
  }
}

class DEmpty extends StatelessWidget {
  const DEmpty({super.key, required this.icon, required this.message, this.hint});
  final IconData icon;
  final String message;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(D.s32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 40, color: D.faint),
              const SizedBox(height: D.s12),
              Text(message, textAlign: TextAlign.center, style: D.body(color: D.muted)),
              if (hint != null) ...[
                const SizedBox(height: D.s8),
                Text(hint!, textAlign: TextAlign.center, style: D.caption(color: D.faint)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class DErrorView extends StatelessWidget {
  const DErrorView({super.key, required this.message, this.onRetry, this.secondaryLabel, this.onSecondary});
  final String message;
  final VoidCallback? onRetry;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(D.s32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_rounded, size: 40, color: D.faint),
              const SizedBox(height: D.s16),
              Text(message, textAlign: TextAlign.center, style: D.body(color: D.muted)),
              if (onRetry != null) ...[
                const SizedBox(height: D.s24),
                DButton(label: context.tr('retry'), icon: Icons.refresh_rounded, kind: DButtonKind.primary, onTap: onRetry),
              ],
              if (onSecondary != null) ...[
                const SizedBox(height: D.s12),
                DButton(label: secondaryLabel ?? '', onTap: onSecondary),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class DSectionTitle extends StatelessWidget {
  const DSectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: D.lead())),
        if (trailing != null) trailing!,
      ],
    );
  }
}

/// Text tabs with an underline on the selected one.
class DTabs extends StatelessWidget {
  const DTabs({super.key, required this.labels, required this.selected, required this.onSelect});
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < labels.length; i++)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: D.s24),
            child: DPressable(
              onTap: () => onSelect(i),
              builder: (context, hover, focus) => focusRing(
                focus: focus,
                radius: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: i == selected ? D.accent : Colors.transparent, width: 2)),
                  ),
                  child: Text(
                    labels[i],
                    style: D.label(color: i == selected ? D.text : (hover ? D.text : D.muted)).copyWith(fontSize: 15),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Horizontal poster row that loads when first built; chevrons for mouse users.
class DRow extends StatefulWidget {
  const DRow({super.key, required this.title, required this.load, required this.onOpen, this.limit = 30});
  final String title;
  final Future<List<MediaItem>> Function() load;
  final void Function(MediaItem item) onOpen;
  final int limit;

  @override
  State<DRow> createState() => _DRowState();
}

const double kDPosterW = 168;
const double kDRowH = kDPosterW * 1.5 + 54;

class _DRowState extends State<DRow> {
  late Future<List<MediaItem>> _f = widget.load();
  final ScrollController _sc = ScrollController();

  @override
  void dispose() {
    _sc.dispose();
    super.dispose();
  }

  void _scroll(int dir) {
    if (!_sc.hasClients) return;
    final step = _sc.position.viewportDimension * 0.85 * dir;
    final target = (_sc.offset + step).clamp(0.0, _sc.position.maxScrollExtent).toDouble();
    _sc.animateTo(target, duration: dur(context, 320), curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<MediaItem>>(
      future: _f,
      builder: (context, snap) {
        final loading = snap.connectionState != ConnectionState.done;
        final items = snap.data ?? const <MediaItem>[];
        if (!loading && !snap.hasError && items.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DSectionTitle(
              widget.title,
              trailing: loading || snap.hasError
                  ? null
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        DIconButton(icon: Icons.chevron_left_rounded, tooltip: '', onTap: () => _scroll(-1), size: 32),
                        DIconButton(icon: Icons.chevron_right_rounded, tooltip: '', onTap: () => _scroll(1), size: 32),
                      ],
                    ),
            ),
            const SizedBox(height: D.s12),
            SizedBox(
              height: kDRowH,
              child: loading
                  ? ListView.separated(
                      physics: const NeverScrollableScrollPhysics(),
                      scrollDirection: Axis.horizontal,
                      itemCount: 8,
                      separatorBuilder: (_, __) => const SizedBox(width: D.s16),
                      itemBuilder: (_, __) => const SizedBox(
                        width: kDPosterW,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AspectRatio(aspectRatio: 2 / 3, child: DSkeleton(radius: 12)),
                            SizedBox(height: 10),
                            DSkeleton(height: 10, width: 90, radius: 5),
                          ],
                        ),
                      ),
                    )
                  : snap.hasError
                      ? Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(child: Text(errorText(context, snap.error), style: D.body(color: D.muted))),
                              const SizedBox(width: D.s12),
                              DButton(label: context.tr('retry'), onTap: () => setState(() => _f = widget.load())),
                            ],
                          ),
                        )
                      : ListView.separated(
                          controller: _sc,
                          scrollDirection: Axis.horizontal,
                          itemCount: items.length < widget.limit ? items.length : widget.limit,
                          separatorBuilder: (_, __) => const SizedBox(width: D.s16),
                          itemBuilder: (context, i) => SizedBox(
                            width: kDPosterW,
                            child: DPoster(item: items[i], onTap: () => widget.onOpen(items[i])),
                          ),
                        ),
            ),
          ],
        );
      },
    );
  }
}

/// Grid delegate shared by every poster grid on desktop.
SliverGridDelegate dPosterGrid() => const SliverGridDelegateWithMaxCrossAxisExtent(
      maxCrossAxisExtent: 176,
      childAspectRatio: 0.55,
      crossAxisSpacing: D.s16,
      mainAxisSpacing: D.s24,
    );

SliverGridDelegate dChannelGrid() => const SliverGridDelegateWithMaxCrossAxisExtent(
      maxCrossAxisExtent: 380,
      mainAxisExtent: 68,
      crossAxisSpacing: D.s12,
      mainAxisSpacing: D.s12,
    );

class DSkeletonGrid extends StatelessWidget {
  const DSkeletonGrid({super.key, this.live = false});
  final bool live;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(D.s24),
      gridDelegate: live ? dChannelGrid() : dPosterGrid(),
      itemCount: live ? 18 : 24,
      itemBuilder: (context, _) => live
          ? const DSkeleton(radius: 12)
          : const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AspectRatio(aspectRatio: 2 / 3, child: DSkeleton(radius: 12)),
                SizedBox(height: 10),
                DSkeleton(height: 10, width: 90, radius: 5),
              ],
            ),
    );
  }
}

/// Reusable debounced text field used for search and filters.
class DSearchField extends StatelessWidget {
  const DSearchField({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
    this.focusNode,
    this.icon = Icons.search_rounded,
  });
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  final FocusNode? focusNode;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, v, _) => TextField(
        controller: controller,
        focusNode: focusNode,
        onChanged: onChanged,
        style: D.body(),
        cursorColor: D.accent,
        decoration: dField(
          hint: hint,
          icon: icon,
          dense: true,
          suffix: v.text.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.close_rounded, size: 18, color: D.muted),
                  onPressed: () {
                    controller.clear();
                    onChanged('');
                  },
                ),
        ),
      ),
    );
  }
}

/// Small helper for definition rows ("Genre: Action").
class DFact extends StatelessWidget {
  const DFact({super.key, required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    if (value.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: D.s8),
      child: Text.rich(
        TextSpan(children: [
          TextSpan(text: '$label  ', style: D.label(color: D.muted)),
          TextSpan(text: value, style: D.label(color: D.text, w: FontWeight.w500)),
        ]),
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

/// Debounce helper.
class Debouncer {
  Debouncer(this.ms);
  final int ms;
  Timer? _t;
  void run(VoidCallback f) {
    _t?.cancel();
    _t = Timer(Duration(milliseconds: ms), f);
  }

  void dispose() => _t?.cancel();
}

/// Copies a key handler list into a Shortcuts map (keeps call sites short).
Map<ShortcutActivator, VoidCallback> keys(Map<LogicalKeyboardKey, VoidCallback> m) => {
      for (final e in m.entries) SingleActivator(e.key): e.value,
    };
