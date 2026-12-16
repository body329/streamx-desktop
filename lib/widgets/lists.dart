import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/nav.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../data/models.dart';
import 'common.dart';

SliverGridDelegate posterGridDelegate() => const SliverGridDelegateWithMaxCrossAxisExtent(
      maxCrossAxisExtent: 130,
      childAspectRatio: 0.5,
      crossAxisSpacing: 10,
      mainAxisSpacing: 12,
    );

class ItemGrid extends StatelessWidget {
  const ItemGrid({super.key, required this.items, this.shrink = false, this.padding = const EdgeInsets.fromLTRB(16, 8, 16, 24)});
  final List<MediaItem> items;
  final bool shrink;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: shrink,
      physics: shrink ? const NeverScrollableScrollPhysics() : null,
      padding: padding,
      gridDelegate: posterGridDelegate(),
      itemCount: items.length,
      itemBuilder: (context, i) => Poster(item: items[i], onTap: () => openItem(context, items[i])),
    );
  }
}

class SkeletonGrid extends StatelessWidget {
  const SkeletonGrid({super.key});

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      gridDelegate: posterGridDelegate(),
      itemCount: 18,
      itemBuilder: (context, _) => const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(aspectRatio: 2 / 3, child: Skeleton(radius: 14)),
          SizedBox(height: 8),
          Skeleton(height: 10, width: 70, radius: 5),
        ],
      ),
    );
  }
}

class ChannelTile extends StatelessWidget {
  const ChannelTile({super.key, required this.item, required this.onTap});
  final MediaItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Pressable(
        onTap: onTap,
        scale: 0.98,
        child: Container(
          padding: const EdgeInsetsDirectional.only(start: 10, end: 2),
          decoration: BoxDecoration(color: C.panel, borderRadius: BorderRadius.circular(16)),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 56,
                  height: 56,
                  child: ColoredBox(
                    color: C.panel2,
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: NetImage(url: item.image, fit: BoxFit.contain, cacheWidth: 160, fallbackIcon: Icons.tv_rounded),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  item.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, height: 1.3),
                ),
              ),
              FavButton(item: item, size: 22),
              const Padding(
                padding: EdgeInsetsDirectional.only(end: 10),
                child: Icon(Icons.play_circle_fill_rounded, color: C.violet, size: 30),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ChannelList extends StatelessWidget {
  const ChannelList({super.key, required this.items, this.shrink = false, this.padding = const EdgeInsets.fromLTRB(16, 8, 16, 24)});
  final List<MediaItem> items;
  final bool shrink;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      shrinkWrap: shrink,
      physics: shrink ? const NeverScrollableScrollPhysics() : null,
      padding: padding,
      itemExtent: 76,
      itemCount: items.length,
      itemBuilder: (context, i) => ChannelTile(item: items[i], onTap: () => openItem(context, items[i], queue: items)),
    );
  }
}

class SkeletonList extends StatelessWidget {
  const SkeletonList({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemExtent: 76,
      itemCount: 10,
      itemBuilder: (context, _) => const Padding(
        padding: EdgeInsets.only(bottom: 10),
        child: Skeleton(radius: 16),
      ),
    );
  }
}

/// Ready-made results view for any list of items of one kind.
class ItemsView extends StatelessWidget {
  const ItemsView({super.key, required this.items, required this.kind, this.shrink = false, this.padding = const EdgeInsets.fromLTRB(16, 8, 16, 24)});
  final List<MediaItem> items;
  final MediaKind kind;
  final bool shrink;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return EmptyView(icon: Icons.search_off_rounded, message: context.tr('no_results'));
    return kind == MediaKind.live
        ? ChannelList(items: items, shrink: shrink, padding: padding)
        : ItemGrid(items: items, shrink: shrink, padding: padding);
  }
}

/// Horizontal row that loads its own items when first built (i.e. when scrolled near).
class LazyRow extends StatefulWidget {
  const LazyRow({super.key, required this.title, required this.load, this.limit = 24});
  final String title;
  final Future<List<MediaItem>> Function() load;
  final int limit;

  @override
  State<LazyRow> createState() => _LazyRowState();
}

class _LazyRowState extends State<LazyRow> {
  late Future<List<MediaItem>> _f = widget.load();

  void _retry() => setState(() => _f = widget.load());

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<MediaItem>>(
      future: _f,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionHeader(widget.title),
              SizedBox(
                height: kRowHeight,
                child: ListView.separated(
                  physics: const NeverScrollableScrollPhysics(),
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: 6,
                  separatorBuilder: (_, __) => const SizedBox(width: 12),
                  itemBuilder: (_, __) => const SizedBox(
                    width: kPosterW,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AspectRatio(aspectRatio: 2 / 3, child: Skeleton(radius: 14)),
                        SizedBox(height: 8),
                        Skeleton(height: 10, width: 70, radius: 5),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        }
        if (snap.hasError) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionHeader(widget.title),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        errorText(context, snap.error),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: C.muted, fontSize: 13),
                      ),
                    ),
                    IconButton(onPressed: _retry, icon: const Icon(Icons.refresh_rounded, color: C.pink)),
                  ],
                ),
              ),
            ],
          );
        }
        final items = snap.data ?? const <MediaItem>[];
        if (items.isEmpty) return const SizedBox.shrink();
        final n = math.min(items.length, widget.limit);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeader(widget.title),
            SizedBox(
              height: kRowHeight,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: n,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (context, i) => SizedBox(
                  width: kPosterW,
                  child: Poster(item: items[i], onTap: () => openItem(context, items[i])),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
