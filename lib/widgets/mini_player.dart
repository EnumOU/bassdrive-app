import 'package:flutter/material.dart';

import '../models/scheduled_show.dart';
import '../models/show_index.dart';
import '../services/audio_player_service.dart';
import '../services/storage_service.dart';
import '../ui/player/player_primitives.dart';
import '../ui/player/volume_control.dart';
import '../ui/theme/app_theme_tokens.dart';
import '../ui/theme/interaction.dart';
import '../utils/platform_utils.dart';
import 'adaptive_navigation.dart';
import 'played_badge.dart';
import 'player_transport.dart';

/// The mobile now-playing tile expands to a full-width desktop transport.
class MiniPlayer extends StatelessWidget {
  final AudioPlayerService playerService;
  final StorageService storageService;
  final String? nowPlaying;
  final String? liveStreamUrl;
  final List<ScheduledShow> schedule;
  final ShowIndex? showIndex;
  final VoidCallback onTap;

  const MiniPlayer({
    super.key,
    required this.playerService,
    required this.storageService,
    this.nowPlaying,
    this.liveStreamUrl,
    this.schedule = const [],
    this.showIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: playerService,
      builder: (context, _) {
        final shortwave = context.appStyle.isShortwave;
        final desktop = !shortwave && AdaptiveNavigation.showsSidebar(context);
        final now = DateTime.now();
        final slot = schedule
            .where((show) => !show.start.isAfter(now) && show.end.isAfter(now))
            .firstOrNull;
        final state = PlayerViewState.fromService(playerService,
            nowPlaying: nowPlaying, slot: slot);
        if (!state.hasContent && (!desktop || liveStreamUrl == null)) {
          return const SizedBox.shrink();
        }
        final episode = state.isLive ? null : playerService.currentEpisode;
        final theme = Theme.of(context).textTheme;
        final progress = episode != null && state.canSeek
            ? (state.position.inMilliseconds / state.duration.inMilliseconds)
                .clamp(0.0, 1.0)
            : 0.0;
        final detail = playerService.isReconnecting
            ? 'Reconnecting…'
            : [
                if (episode == null) 'Live' else state.detail ?? 'Recorded set',
                if (!state.isPlaying && state.hasContent)
                  'Paused'
                else if (state.byline != state.title &&
                    state.hasContent &&
                    state.byline != 'BassDrive live')
                  state.byline
              ].join(' · ');
        final info = Row(children: [
          PlayedOverlay(
              badge: episode == null
                  ? null
                  : EpisodePlayedBadge(
                      episode: episode,
                      storage: storageService,
                      style: PlayedStyle.cover),
              child: PlayerHeroCover(
                  name: state.coverName,
                  episode: episode,
                  show: showIndex?.shows[episode?.show],
                  size: desktop ? 62 : 44)),
          const SizedBox(width: 12),
          Expanded(
              child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                if (shortwave)
                  Text(detail.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.appStyle.kicker(
                          size: 10,
                          color: !state.isPlaying
                              ? context.appStyle.textMuted
                              : state.isLive
                                  ? context.appStyle.onAir
                                  : context.appStyle.signal)),
                Text(state.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.titleMedium?.copyWith(
                        fontSize: desktop ? 16 : 15,
                        fontWeight: FontWeight.w600)),
                if (!shortwave)
                  Text(detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.bodySmall
                          ?.copyWith(color: context.appStyle.textSecondary)),
              ])),
        ]);
        final bar = LinearProgressIndicator(
            value: progress,
            minHeight: 2,
            color: context.appStyle.signal,
            backgroundColor: context.appStyle.outline);
        if (desktop) {
          return Material(
              color: context.appStyle.surface,
              child: SafeArea(
                  top: false,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    if (episode != null && progress > 0)
                      bar
                    else
                      const Divider(height: 1),
                    Padding(
                        padding: const EdgeInsets.symmetric(
                            vertical: 14, horizontal: 24),
                        child: Row(children: [
                          Expanded(
                              child: AppInkWell(onTap: onTap, child: info)),
                          PlayerTransport(
                              state: state,
                              compact: true,
                              playerService: playerService,
                              storageService: storageService,
                              schedule: schedule,
                              nowPlaying: nowPlaying,
                              liveStreamUrl: liveStreamUrl,
                              scale: PlayerLayoutScale.forViewport(
                                  MediaQuery.sizeOf(context).width, 90)),
                          Expanded(
                              child: Align(
                                  alignment: Alignment.centerRight,
                                  child: PlatformUtils.supportsVolumeControl
                                      ? SizedBox(
                                          width: MediaQuery.sizeOf(context)
                                                      .width >=
                                                  1000
                                              ? 240
                                              : 180,
                                          child: VolumeControl(
                                              playerService: playerService))
                                      : null))
                        ]))
                  ])));
        }
        final shape =
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(13));
        return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Material(
                color: context.appStyle.surface,
                shape: shape,
                clipBehavior: Clip.antiAlias,
                child: AppInkWell(
                    onTap: onTap,
                    shape: shape,
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 8),
                          child: Row(children: [
                            Expanded(child: info),
                            if (shortwave &&
                                AdaptiveNavigation.showsSidebar(context) &&
                                PlatformUtils.supportsVolumeControl)
                              SizedBox(
                                  width: 145,
                                  child: VolumeControl(
                                      playerService: playerService)),
                            if (state.isLoading)
                              const Padding(
                                  padding: EdgeInsets.all(14),
                                  child: SizedBox.square(
                                      dimension: 20,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2)))
                            else
                              IconButton(
                                  onPressed: playerService.togglePlayPause,
                                  tooltip: state.isPlaying ? 'Pause' : 'Play',
                                  icon: Icon(
                                      state.isPlaying
                                          ? Icons.pause_rounded
                                          : Icons.play_arrow_rounded,
                                      color: context.appStyle.signal,
                                      size: 28))
                          ])),
                      if (progress > 0) bar,
                    ]))));
      },
    );
  }
}
