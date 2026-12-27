import 'dart:async';

import 'package:flutter/material.dart';

import '../models/live_moment.dart';
import '../models/scheduled_show.dart';
import '../services/audio_player_service.dart';
import '../services/storage_service.dart';
import '../ui/player/player_primitives.dart';
import '../ui/theme/app_theme_tokens.dart';
import 'action_strip.dart';
import 'interactive_tile.dart';
import 'live_moments.dart';
import 'played_badge.dart';
import 'settings_sheet.dart' show EndOfEpisodeBehaviorLabel;

/// The full player and desktop bar share all playback and queue actions.
class PlayerTransport extends StatelessWidget {
  const PlayerTransport(
      {super.key,
      required this.playerService,
      required this.storageService,
      required this.state,
      required this.scale,
      required this.schedule,
      this.nowPlaying,
      this.liveStreamUrl,
      this.compact = false});
  final AudioPlayerService playerService;
  final StorageService storageService;
  final PlayerViewState state;
  final PlayerLayoutScale scale;
  final List<ScheduledShow> schedule;
  final String? nowPlaying;
  final String? liveStreamUrl;
  final bool compact;

  Future<void> _handlePlayButton() async {
    final hasContent =
        playerService.isLive || playerService.currentEpisode != null;

    if (!hasContent) {
      // Start live stream when nothing is playing
      final url = liveStreamUrl;
      if (url != null) await playerService.playLiveStream(url);
    } else {
      // Toggle play/pause when something is already loaded
      await playerService.togglePlayPause();
    }
  }

  @override
  Widget build(BuildContext context) {
    final player = playerService;
    final transport = TransportCluster(
      viewState: state,
      scale: scale,
      compact: compact,
      onPrimaryPressed:
          !state.hasContent && liveStreamUrl == null ? null : _handlePlayButton,
      onSkipBack: () => player.skipBackward(const Duration(seconds: 10)),
      onSkipForward: () => player.skipForward(const Duration(seconds: 10)),
    );
    if (state.showTimeline || context.appStyle.isShortwave) return transport;
    final gap = SizedBox(width: compact ? 10 : scale.transportGap);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      SaveMomentButton(
        playerService: playerService,
        storageService: storageService,
        nowPlaying: nowPlaying,
        schedule: schedule,
        enabled: state.isLive && state.isPlaying,
        compact: compact,
      ),
      gap,
      transport,
      gap,
      IconButton(
        tooltip: 'Up Next',
        iconSize: compact ? 24 : 28,
        color: context.appStyle.textPrimary,
        icon: Badge.count(
            count: player.queue.length,
            isLabelVisible: player.queue.isNotEmpty,
            backgroundColor: context.appStyle.signal,
            textColor: context.appStyle.onSignal,
            child: const Icon(Icons.queue_music_rounded)),
        onPressed: () => showUpNextSheet(context, player, storageService),
      ),
    ]);
  }
}

class SaveMomentButton extends StatefulWidget {
  const SaveMomentButton({
    super.key,
    required this.playerService,
    required this.storageService,
    required this.schedule,
    required this.nowPlaying,
    this.enabled = true,
    this.compact = false,
  });
  final AudioPlayerService playerService;
  final StorageService storageService;
  final List<ScheduledShow> schedule;
  final String? nowPlaying;
  final bool enabled;
  final bool compact;

  @override
  State<SaveMomentButton> createState() => _SaveMomentButtonState();
}

class _SaveMomentButtonState extends State<SaveMomentButton> {
  Timer? _momentFeedback;

  @override
  void dispose() {
    _momentFeedback?.cancel();
    super.dispose();
  }

  Future<void> _saveMoment() async {
    final moment = LiveMoment.capture(
        DateTime.now(),
        widget.playerService.liveNowPlaying ?? widget.nowPlaying,
        widget.schedule);
    final storage = widget.storageService;
    try {
      await storage.saveMoment(moment);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not save moment')));
      }
      return;
    }
    if (!mounted) return;
    _momentFeedback?.cancel();
    setState(() {
      _momentFeedback = Timer(const Duration(seconds: 2), () {
        setState(() => _momentFeedback = null);
      });
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          content: const Text('Moment saved'),
          action: SnackBarAction(
              label: 'Add note',
              onPressed: () {
                if (mounted) editNote(context, storage, moment);
              })));
  }

  @override
  Widget build(BuildContext context) {
    final saved = _momentFeedback != null;
    if (context.appStyle.isShortwave) {
      return StripAction(
        tooltip: 'Save moment',
        icon: Icon(saved ? Icons.check_rounded : Icons.bookmark_add_outlined),
        label: saved ? 'Saved' : 'Save moment',
        color: saved ? context.appStyle.signal : null,
        onPressed: widget.enabled ? _saveMoment : null,
      );
    }
    return IconButton(
      tooltip: 'Save moment',
      iconSize: widget.compact ? 24 : 28,
      icon: Icon(saved ? Icons.check_rounded : Icons.bookmark_border_rounded),
      color: saved ? context.appStyle.signal : context.appStyle.textPrimary,
      onPressed: widget.enabled ? _saveMoment : null,
    );
  }
}

void showUpNextSheet(
    BuildContext context, AudioPlayerService player, StorageService storage) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: context.appStyle.surface,
    showDragHandle: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.xl)),
    ),
    builder: (context) => SafeArea(
      top: false,
      child: ListenableBuilder(
        listenable: player,
        builder: (context, _) {
          final queue = player.queue;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                        child: Text('Up Next',
                            style: context.appStyle.display(size: 28))),
                    if (queue.isNotEmpty)
                      StripAction(
                        onPressed: player.clearQueue,
                        label: 'Clear',
                        icon: const Icon(Icons.clear_all),
                        color: context.appStyle.error,
                      ),
                  ],
                ),
              ),
              if (queue.isEmpty)
                ValueListenableBuilder<EndOfEpisodeBehavior>(
                  valueListenable: storage.endOfEpisodeBehaviorListenable,
                  builder: (context, behavior, _) => ListTile(
                    title: const Text('The queue is empty'),
                    subtitle: Text('When episode ends · ${behavior.label}'),
                  ),
                )
              else
                Flexible(
                  child: ReorderableListView.builder(
                    shrinkWrap: true,
                    buildDefaultDragHandles: false,
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    itemCount: queue.length,
                    // The service accepts the original insertion index.
                    onReorderItem: (oldIndex, newIndex) => player.reorderQueue(
                      oldIndex,
                      newIndex > oldIndex ? newIndex + 1 : newIndex,
                    ),
                    itemBuilder: (context, index) {
                      final episode = queue[index];
                      return InteractiveTile(
                        key: ValueKey(episode.id),
                        title: Text(
                          episode.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Row(children: [
                          Flexible(
                              child: Text(episode.show,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis)),
                          EpisodePlayedBadge(
                              episode: episode,
                              storage: storage,
                              style: PlayedStyle.compact),
                        ]),
                        onTap: () => player.playQueuedAt(index),
                        leading: ReorderableDragStartListener(
                          index: index,
                          child: Tooltip(
                            message: 'Reorder episode',
                            child: Icon(
                              Icons.drag_handle,
                              color: context.appStyle.textMuted,
                            ),
                          ),
                        ),
                        trailing: ActionStrip.compact(raised: true, children: [
                          StripAction(
                            icon: const Icon(Icons.close),
                            label: 'Remove from queue',
                            onPressed: () => player.removeFromQueueAt(index),
                          ),
                        ]),
                      );
                    },
                  ),
                ),
            ],
          );
        },
      ),
    ),
  );
}
