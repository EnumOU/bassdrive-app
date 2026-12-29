import 'package:flutter/material.dart';

import '../models/episode.dart';
import '../models/show.dart';
import '../services/storage_service.dart';
import '../ui/player/player_hero_cover.dart';
import '../ui/theme/app_theme_tokens.dart';
import '../ui/theme/interaction.dart';
import 'action_strip.dart';
import 'played_badge.dart';
import 'played_menu_item.dart';

class ShowListItem extends StatelessWidget {
  final Show show;
  final StorageService storageService;
  final VoidCallback onTap;
  final String? dayLabel;
  final bool isFollowed;
  final VoidCallback? onToggleFollow;
  final Widget? playback;
  final Episode? recording;
  final bool grid;
  final bool tablet;

  const ShowListItem({
    super.key,
    required this.show,
    required this.storageService,
    required this.onTap,
    this.dayLabel,
    this.isFollowed = false,
    this.onToggleFollow,
    this.playback,
    this.recording,
    this.grid = false,
    this.tablet = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final count = show.episodes.length;
    final episode = recording ?? show.episodes.firstOrNull;
    final date = episode?.date;
    final when = date == null
        ? null
        : '${date.day} ${Episode.monthNames[date.month - 1].substring(0, 3)} ${date.year}';
    // Many sets repeat "Show - Host" as "Show with Host". Keep the
    // broadcast date and any genuinely distinct title visible instead.
    final parts = show.name.split(' - ');
    final title = recording?.title;
    final repeatsShow = title == show.name || title == parts.join(' with ');
    final showHost = repeatsShow && parts.length == 2;
    final meta = [
      if (dayLabel != null) dayLabel!,
      if (showHost) parts.last,
      if (recording == null) '$count ${count == 1 ? 'set' : 'sets'}',
      if (when != null) recording == null ? 'Latest $when' : when,
      if (title != null && !repeatsShow) title,
      if (recording != null && when == null && repeatsShow) 'Undated set',
    ];
    final badge = episode == null
        ? null
        : EpisodePlayedBadge(
            episode: episode,
            storage: storageService,
            style: PlayedStyle.cover,
            latest: recording == null);
    final more = recording == null
        ? null
        : PopupMenuButton<void>(
            tooltip: 'More options',
            icon: const Icon(Icons.more_vert, size: 20),
            itemBuilder: (context) =>
                [playedMenuItem<void>(context, storageService, recording!)]);
    if (grid) {
      final split = parts.length == 2 && (recording == null || repeatsShow);
      final cover = PlayedOverlay(
        badge: badge,
        child: PlayerHeroCover(name: show.name, episode: recording, show: show),
      );
      return _gridItem(
        context,
        theme.textTheme,
        title: split ? parts.first : show.name,
        caption: recording == null && split ? parts.last : meta.join(' · '),
        cover: recording == null && split
            ? Tooltip(message: meta.join(' · '), child: cover)
            : cover,
        menu: more,
      );
    }
    return Material(
      color: Colors.transparent,
      child: AppInkWell(
        inset: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
          decoration: BoxDecoration(
              border:
                  Border(bottom: BorderSide(color: context.appStyle.outline))),
          child: Row(children: [
            PlayedOverlay(
              badge: badge,
              child: PlayerHeroCover(
                  name: show.name, episode: recording, show: show, size: 48),
            ),
            const SizedBox(width: 12),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(showHost ? parts.first : show.name,
                      style: theme.textTheme.titleMedium,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 4),
                  Text(meta.join(' · '),
                      style: theme.textTheme.bodySmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis),
                ])),
            if (onToggleFollow != null || playback != null) ...[
              const SizedBox(width: AppSpacing.xs),
              ActionStrip.compact(children: [
                if (onToggleFollow != null)
                  FollowShowButton(
                      isFollowed: isFollowed, onPressed: onToggleFollow!),
                if (playback != null) playback!,
                if (more != null) more,
              ]),
            ],
          ]),
        ),
      ),
    );
  }

  Widget _gridItem(BuildContext context, TextTheme theme,
      {required String title,
      required String caption,
      required Widget cover,
      Widget? menu}) {
    final action = menu ??
        (onToggleFollow == null
            ? null
            : IconButton(
                tooltip: isFollowed ? 'Unfollow show' : 'Follow show',
                onPressed: onToggleFollow,
                icon: Icon(isFollowed ? Icons.check_rounded : Icons.add_rounded,
                    size: 19,
                    color: isFollowed
                        ? context.appStyle.signal
                        : context.appStyle.textPrimary),
              ));
    final artwork = Stack(fit: StackFit.expand, children: [
      if (tablet)
        ClipRRect(borderRadius: BorderRadius.circular(10), child: cover)
      else
        cover,
      if (tablet && playback != null)
        Positioned(
            bottom: 5,
            right: 5,
            child: DecoratedBox(
                decoration: const BoxDecoration(
                    color: Colors.black54, shape: BoxShape.circle),
                child: playback!)),
      if (action != null)
        Positioned(
          top: 0,
          right: 0,
          child: Stack(alignment: Alignment.center, children: [
            const DecoratedBox(
              decoration: BoxDecoration(
                  color: Color(0x800b1918), shape: BoxShape.circle),
              child: SizedBox.square(dimension: 28),
            ),
            action,
          ]),
        ),
    ]);
    final labels =
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: theme.titleMedium?.copyWith(
              fontSize: tablet ? 17 : null, height: 1.2, letterSpacing: -.35)),
      const SizedBox(height: 2),
      Text(caption,
          maxLines: recording == null ? 1 : 2,
          overflow: TextOverflow.ellipsis,
          style: theme.bodySmall?.copyWith(
              fontSize: tablet ? 15 : null,
              height: 1.3,
              color: context.appStyle.textSecondary)),
    ]);
    return Material(
      type: MaterialType.transparency,
      child: AppInkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(aspectRatio: 1, child: artwork),
            const SizedBox(height: 8),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: labels),
              if (!tablet && playback != null)
                SizedBox.square(dimension: 44, child: playback!),
            ]),
          ],
        ),
      ),
    );
  }
}

/// Explicit follow toggle for shows, distinct from the heart used to favourite
/// individual episodes.
class FollowShowButton extends StatelessWidget {
  const FollowShowButton({
    super.key,
    required this.isFollowed,
    required this.onPressed,
  });

  final bool isFollowed;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return StripAction(
      tooltip: isFollowed ? 'Unfollow show' : 'Follow show',
      icon: Icon(isFollowed ? Icons.check_rounded : Icons.add_rounded),
      label: isFollowed ? 'Following' : 'Follow',
      selected: isFollowed,
      onPressed: onPressed,
    );
  }
}

/// Two-letter mark for a show, cut from its name like a record-label stamp.
class ShowMonogram extends StatelessWidget {
  const ShowMonogram({super.key, required this.name, required this.size});

  final String name;
  final double size;

  static String initialsFor(String name) {
    const skip = {'the', 'a', 'an', 'with', 'and', '&', '-', 'show'};
    final words = name
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty && !skip.contains(w.toLowerCase()))
        .toList();
    if (words.isEmpty) return name.isEmpty ? '?' : name[0].toUpperCase();
    final letters = words.take(2).map((w) => w.characters.first.toUpperCase());
    return letters.join();
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: context.appStyle.surfaceRaised,
          borderRadius: BorderRadius.circular(AppRadii.sm),
          border: Border.all(color: context.appStyle.outlineStrong),
        ),
        child: Text(
          initialsFor(name),
          style: context.appStyle.display(
            size: size * 0.46,
            weight: FontWeight.w800,
            color: context.appStyle.signal,
            height: 1,
          ),
        ),
      ),
    );
  }
}
