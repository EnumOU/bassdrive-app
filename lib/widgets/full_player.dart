import 'dart:async';

import 'package:flutter/material.dart';

import '../models/episode.dart';
import '../models/scheduled_show.dart';
import '../models/show.dart';
import '../models/show_index.dart';
import '../services/audio_player_service.dart';
import '../services/download_service.dart';
import '../services/storage_service.dart';
import '../ui/player/player_primitives.dart';
import '../ui/player/record_jacket.dart';
import '../ui/player/tablet_player.dart';
import '../ui/player/volume_control.dart';
import '../ui/theme/app_theme_tokens.dart';
import '../ui/theme/interaction.dart';
import '../utils/copy_link.dart';
import '../utils/platform_utils.dart';
import 'action_strip.dart';
import 'broadcast_schedule.dart';
import 'enum_support.dart';
import 'episode_download_button.dart';
import 'interactive_tile.dart';
import 'live_moments.dart';
import 'played_badge.dart';
import 'played_menu_item.dart';
import 'player_transport.dart';
import 'settings_sheet.dart';
import 'tablet_layout.dart';

class FullPlayer extends StatefulWidget {
  final AudioPlayerService playerService;
  final StorageService storageService;
  final DownloadService? downloadService;
  final String? liveStreamUrl;
  final String? nowPlaying;
  final bool hasSidebar;
  final TabletPlayerMode? tabletMode;
  final ValueChanged<TabletPanel>? onPanel;
  final DateTime Function() now;
  final List<ScheduledShow> schedule;
  final List<Show> archiveShows;
  final ValueNotifier<ShowIndex>? showIndex;
  final VoidCallback? onScheduleOpened;
  final VoidCallback? onScheduleClosed;
  final void Function(Episode episode)? onOpenShow;
  final void Function(Show show)? onOpenArchiveShow;
  final ValueChanged<String>? onOpenLiveShow;

  const FullPlayer({
    super.key,
    required this.playerService,
    required this.storageService,
    required this.liveStreamUrl,
    this.downloadService,
    this.nowPlaying,
    this.hasSidebar = false,
    this.tabletMode,
    this.onPanel,
    this.now = DateTime.now,
    this.schedule = const [],
    this.archiveShows = const [],
    this.showIndex,
    this.onScheduleOpened,
    this.onScheduleClosed,
    this.onOpenShow,
    this.onOpenArchiveShow,
    this.onOpenLiveShow,
  });

  Future<void> openMoments(BuildContext context) async {
    if (onPanel != null) {
      onPanel!(TabletPanel.moments);
      return;
    }
    final closed = onScheduleClosed;
    final storage = storageService;
    final player = playerService;
    final index = showIndex;
    if (index == null) return;
    onScheduleOpened?.call();
    try {
      await Navigator.push<void>(
          context,
          MaterialPageRoute(
              builder: (_) =>
                  LiveMoments(storage: storage, player: player, index: index)));
    } finally {
      closed?.call();
    }
  }

  Future<void> openBroadcastSchedule(BuildContext context) async {
    if (onPanel != null) {
      onPanel!(TabletPanel.schedule);
      return;
    }
    final liveUrl = liveStreamUrl;
    final canTuneLive =
        liveUrl != null && !(playerService.isLive && playerService.isPlaying);
    final closed = onScheduleClosed;
    var opened = false;
    try {
      await showBroadcastSchedule(
        context,
        schedule,
        onOpened: () {
          opened = true;
          onScheduleOpened?.call();
        },
        archiveShows: archiveShows,
        showIndex: showIndex,
        storage: storageService,
        onOpenShow: onOpenArchiveShow,
        onTuneLive:
            canTuneLive ? () => playerService.playLiveStream(liveUrl) : null,
      );
    } finally {
      if (opened) closed?.call();
    }
  }

  Widget options(BuildContext context, {Episode? episode, String? link}) {
    PopupMenuItem<VoidCallback> item(
            IconData icon, String label, VoidCallback action) =>
        AppMenuItem(
            value: action,
            child: Row(children: [
              Icon(icon, size: 20),
              const SizedBox(width: 12),
              Flexible(child: Text(label)),
            ]));
    return PopupMenuButton<VoidCallback>(
      style: const ButtonStyle(overlayColor: InteractionLayer.transparent),
      tooltip: 'Player options',
      icon: Icon(Icons.more_horiz, color: context.appStyle.textPrimary),
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        if (episode != null)
          playedMenuItem<VoidCallback>(context, storageService, episode),
        if (showIndex != null)
          item(Icons.bookmarks_outlined, 'Saved moments',
              () => openMoments(context)),
        if (onPanel != null) ...[
          item(Icons.queue_music_rounded, 'Queue',
              () => onPanel!(TabletPanel.queue)),
          item(Icons.history, 'Listening history',
              () => onPanel!(TabletPanel.history)),
          if (episode != null && DownloadService.isSupported)
            item(
                Icons.download_outlined,
                'Download episode',
                () => downloadEpisodeWithFeedback(
                    context, episode, downloadService ?? DownloadService())),
          item(Icons.volunteer_activism_outlined, 'Donate',
              () => donateToBassdrive(context)),
        ],
        item(Icons.bedtime_outlined, 'Sleep timer',
            () => _showSleepTimerSheet(context)),
        if (schedule.isNotEmpty)
          item(Icons.calendar_month_outlined, 'Broadcast schedule',
              () => openBroadcastSchedule(context)),
        if (link != null)
          item(
              Icons.share_outlined,
              'Copy link',
              () => copyLink(context, link,
                  successMessage:
                      episode != null ? 'Episode link copied' : 'Link copied')),
        item(Icons.settings_outlined, 'Settings',
            () => showSettingsSheet(context, storageService: storageService)),
      ],
    );
  }

  void _showSleepTimerSheet(BuildContext context) {
    final service = playerService;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.appStyle.surface,
      showDragHandle: true,
      useSafeArea: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.xl)),
      ),
      builder: (context) {
        void select(VoidCallback action) {
          action();
          Navigator.pop(context);
        }

        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: ListenableBuilder(
              listenable: service,
              builder: (context, _) => Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      0,
                      AppSpacing.md,
                      AppSpacing.sm,
                    ),
                    child: Text(
                      'Sleep timer',
                      style: context.appStyle.display(size: 28),
                    ),
                  ),
                  for (final minutes in [15, 30, 45, 60])
                    InteractiveTile(
                      leading: const Icon(Icons.bedtime_outlined),
                      title: Text('$minutes minutes'),
                      onTap: () => select(
                        () => service.setSleepTimer(Duration(minutes: minutes)),
                      ),
                    ),
                  if (service.currentEpisode != null && !service.isLive)
                    InteractiveTile(
                      leading: const Icon(Icons.skip_next_outlined),
                      title: const Text('End of episode'),
                      onTap: () => select(service.setSleepTimerEndOfEpisode),
                    ),
                  if (service.sleepTimerRemaining != null)
                    InteractiveTile(
                      leading: const Icon(Icons.more_time),
                      title: const Text('+5 minutes'),
                      onTap: () => select(
                        () => service
                            .extendSleepTimer(const Duration(minutes: 5)),
                      ),
                    ),
                  if (service.hasSleepTimer) ...[
                    Divider(color: context.appStyle.outline),
                    InteractiveTile(
                      leading: const Icon(Icons.timer_off_outlined),
                      title: const Text('Turn off timer'),
                      iconColor: context.appStyle.error,
                      textColor: context.appStyle.error,
                      onTap: () => select(service.cancelSleepTimer),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  State<FullPlayer> createState() => _FullPlayerState();
}

class _FullPlayerState extends State<FullPlayer> {
  bool _isFavourite = false;
  Timer? _slotChange;

  void _watchSlot() {
    _slotChange?.cancel();
    final now = widget.now();
    DateTime? next;
    for (final show in widget.schedule) {
      for (final boundary in [show.start, show.end]) {
        if (boundary.isAfter(now) &&
            (next == null || boundary.isBefore(next))) {
          next = boundary;
        }
      }
    }
    if (next != null) {
      _slotChange = Timer(next.difference(now), () {
        setState(() {});
        _watchSlot();
      });
    }
  }

  @override
  void didUpdateWidget(FullPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.schedule != oldWidget.schedule) _watchSlot();
  }

  String? _loadedEpisodeId;

  @override
  void initState() {
    super.initState();
    _watchSlot();
    _syncEpisodeStatus();
    widget.playerService.addListener(_syncEpisodeStatus);
    widget.storageService.favouritesListenable
        .addListener(_onFavouritesChanged);
  }

  @override
  void dispose() {
    _slotChange?.cancel();
    widget.playerService.removeListener(_syncEpisodeStatus);
    widget.storageService.favouritesListenable
        .removeListener(_onFavouritesChanged);
    super.dispose();
  }

  void _onFavouritesChanged() {
    final episodeId = widget.playerService.currentEpisode?.id;
    if (episodeId == null || !mounted) return;
    final fav = widget.storageService.isFavouriteSync(episodeId);
    if (fav != _isFavourite) {
      setState(() => _isFavourite = fav);
    }
  }

  Future<void> _syncEpisodeStatus() async {
    final episodeId = widget.playerService.currentEpisode?.id;
    if (episodeId == _loadedEpisodeId) return;
    _loadedEpisodeId = episodeId;
    if (episodeId == null) {
      if (mounted) setState(() => _isFavourite = false);
      return;
    }
    final fav = await widget.storageService.isFavourite(episodeId);
    if (mounted && _loadedEpisodeId == episodeId) {
      setState(() => _isFavourite = fav);
    }
  }

  Future<void> _toggleFavourite() async {
    final episode = widget.playerService.currentEpisode;
    if (episode == null) return;
    await widget.storageService.toggleFavourite(episode.id);
    final fav = await widget.storageService.isFavourite(episode.id);
    if (mounted) {
      setState(() => _isFavourite = fav);
    }
  }

  Widget _buildSleepTimerButton(BuildContext context) {
    final service = widget.playerService;
    void openSheet() => widget._showSleepTimerSheet(context);

    final remaining = service.sleepTimerRemaining;
    final label = remaining == null ? 'END' : _formatSleepCountdown(remaining);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: StripAction(
        tooltip: 'Sleep timer',
        icon: const Icon(Icons.bedtime),
        label: label,
        semanticsLabel: remaining == null ? 'End of episode' : null,
        color: context.appStyle.signal,
        onPressed: openSheet,
      ),
    );
  }

  String _formatSleepCountdown(Duration remaining) {
    final totalSeconds =
        (remaining.inMicroseconds / Duration.microsecondsPerSecond).ceil();
    final hours = totalSeconds ~/ 3600;
    final minutes = totalSeconds ~/ 60 % 60;
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return hours > 0
        ? '$hours:${minutes.toString().padLeft(2, '0')}:$seconds'
        : '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.playerService,
      builder: (context, _) => _buildPlayer(context),
    );
  }

  Widget _donateButton() => Tooltip(
        message: stationDonationTooltip,
        child: TextButton(
          onPressed: () => donateToBassdrive(context),
          style: TextButton.styleFrom(
            minimumSize: const Size(54, 46),
            padding: const EdgeInsets.symmetric(horizontal: 6),
          ),
          child: const Text('Donate'),
        ),
      );

  Widget _actions(Episode? episode) {
    final player = widget.playerService;
    final actions = <Widget>[
      if (episode == null && player.isLive && player.isPlaying)
        SaveMomentButton(
            playerService: player,
            storageService: widget.storageService,
            schedule: widget.schedule,
            nowPlaying: widget.nowPlaying),
      if (episode != null) ...[
        StripAction(
          tooltip:
              _isFavourite ? 'Remove from favourites' : 'Add to favourites',
          icon: Icon(_isFavourite ? Icons.favorite : Icons.favorite_border),
          label: _isFavourite ? 'Saved' : 'Favourite',
          selected: _isFavourite,
          onPressed: _toggleFavourite,
        ),
        if (DownloadService.isSupported)
          EpisodeDownloadButton(
              episode: episode,
              service: widget.downloadService ?? DownloadService()),
      ],
      StripAction(
        tooltip: 'Up Next',
        icon: const Icon(Icons.queue_music_rounded),
        label: 'Queue',
        count: player.queue.length,
        onPressed: () =>
            showUpNextSheet(context, player, widget.storageService),
      ),
    ];
    return context.appStyle.isShortwave
        ? ActionStrip(children: actions)
        : ActionStrip.player(children: actions);
  }

  Widget _transport(PlayerViewState state, PlayerLayoutScale scale) =>
      PlayerTransport(
        playerService: widget.playerService,
        storageService: widget.storageService,
        state: state,
        scale: scale,
        schedule: widget.schedule,
        nowPlaying: widget.nowPlaying,
        liveStreamUrl: widget.liveStreamUrl,
      );

  Widget _switchToLive(String liveUrl) {
    return OutlinedButton.icon(
      onPressed: () => widget.playerService.playLiveStream(liveUrl),
      icon: Icon(Icons.graphic_eq_rounded,
          size: 18, color: context.appStyle.onAir),
      label:
          Text(widget.tabletMode == null ? 'Switch to live' : 'Back to live'),
      style: InteractionLayer.buttonStyle(InteractionLayer.row)
          .merge(OutlinedButton.styleFrom(
        foregroundColor: widget.tabletMode == null
            ? context.appStyle.textPrimary
            : context.appStyle.signal,
        backgroundColor: widget.tabletMode == null
            ? context.appStyle.background.withValues(alpha: 0.19)
            : context.appStyle.signalSurface,
        shape: widget.tabletMode == null ? null : const StadiumBorder(),
        side: widget.tabletMode != null
            ? BorderSide.none
            : BorderSide(
                color: context.appStyle.textPrimary.withValues(alpha: 0.5)),
        textStyle:
            Theme.of(context).textTheme.labelLarge?.copyWith(fontSize: 14),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        minimumSize: const Size(64, 34),
        visualDensity: VisualDensity.standard,
        tapTargetSize: MaterialTapTargetSize.padded,
      )),
    );
  }

  Widget _poster(
      PlayerViewState state, Episode? episode, double height, double top) {
    final player = widget.playerService;
    final liveUrl = widget.liveStreamUrl;
    final open = _openArchive(state, episode);
    final cover = PlayerHeroCover(
      name: state.coverName,
      episode: episode,
      show: widget.showIndex?.value.shows[episode?.show],
      topInset: top,
    );
    return Stack(children: [
      SizedBox(
        height: height + top,
        width: double.infinity,
        child: open == null
            ? cover
            : Semantics(
                label: 'Open show archive',
                button: true,
                child: AppInkWell(onTap: open, child: cover),
              ),
      ),
      if (episode != null)
        Positioned(
          right: 16,
          bottom: 12,
          child: EpisodePlayedBadge(
              episode: episode,
              storage: widget.storageService,
              style: PlayedStyle.poster),
        ),
      SafeArea(
        bottom: false,
        minimum: const EdgeInsets.only(top: 6),
        child: Padding(
          padding: const EdgeInsets.only(left: 20, right: 10),
          child: Row(children: [
            if (episode != null)
              Expanded(
                  flex: 4,
                  child: Text('FROM ARCHIVE',
                      style: context.appStyle
                          .kicker(color: context.appStyle.textPrimary)))
            else if (!widget.hasSidebar)
              const Expanded(
                  child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: StationWordmark(width: 144))),
            if (episode != null && liveUrl != null)
              Expanded(
                flex: 5,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: _switchToLive(liveUrl),
                ),
              )
            else if (player.isReconnecting)
              const Flexible(child: Text('Reconnecting…')),
            if (widget.hasSidebar && episode == null) const Spacer(),
            if (!widget.hasSidebar && episode == null) _donateButton(),
            widget.options(context,
                episode: episode, link: episode?.streamUrl ?? liveUrl),
          ]),
        ),
      ),
    ]);
  }

  String? _detail(BuildContext context, PlayerViewState state) {
    final slot = state.slot;
    if (slot == null) return state.detail;
    String time(DateTime at) =>
        TimeOfDay.fromDateTime(at.toLocal()).format(context);
    return [
      '${time(slot.start)} — ${time(slot.end)}',
      if (slot.location != null) slot.location,
    ].join('   /   ').toUpperCase();
  }

  Widget _buildShortwave(
      PlayerViewState state, Episode? episode, String subtitle) {
    final player = widget.playerService;
    return Scaffold(
      body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width.clamp(0.0, 620.0)),
            child: LayoutBuilder(builder: (context, bounds) {
              final top = MediaQuery.paddingOf(context).top;
              final scale = PlayerLayoutScale.forViewport(
                  bounds.maxWidth, bounds.maxHeight - top,
                  shortwave: true);
              final artHeight = scale.posterHeight(archive: episode != null);
              final transport = _transport(state, scale);
              return SingleChildScrollView(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _poster(state, episode, artHeight, top),
                      SafeArea(
                          top: false,
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                                20, scale.metadataTopSpacing, 20, 16),
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (player.hasError)
                                    _PlaybackErrorBanner(
                                        message: player.error ??
                                            'Playback stopped. Try again.'),
                                  ShortwaveTrackMeta(
                                    title: state.title,
                                    subtitle: subtitle,
                                    detail: _detail(context, state),
                                    transport:
                                        episode == null ? transport : null,
                                    onSubtitleTap: episode != null &&
                                            widget.onOpenShow != null
                                        ? () => widget.onOpenShow!(episode)
                                        : null,
                                  ),
                                  if (episode != null) ...[
                                    TimelineProgressRow(
                                        viewState: state,
                                        scale: scale,
                                        onSeek: player.seek),
                                    Center(
                                        child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: transport)),
                                  ],
                                  SizedBox(height: scale.actionsTopSpacing),
                                  _actions(episode),
                                  if (player.hasSleepTimer)
                                    Align(
                                        alignment: Alignment.centerRight,
                                        child: _buildSleepTimerButton(context)),
                                  if (episode == null &&
                                      widget.schedule.isNotEmpty)
                                    UpcomingBroadcast(
                                        schedule: widget.schedule,
                                        showIndex: widget.showIndex?.value,
                                        archiveShows: widget.archiveShows,
                                        onTap: () => widget
                                            .openBroadcastSchedule(context)),
                                  if (PlatformUtils.supportsVolumeControl) ...[
                                    const SizedBox(height: 12),
                                    VolumeControl(playerService: player),
                                  ],
                                ]),
                          )),
                    ]),
              );
            }),
          )),
    );
  }

  Widget _header(Episode? episode) => SizedBox(
        height: 48,
        child: NavigationToolbar(
          middleSpacing: 8,
          leading: widget.schedule.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Open schedule',
                  icon: Icon(Icons.calendar_today_outlined,
                      size: 20, color: context.appStyle.textSecondary),
                  onPressed: () => widget.openBroadcastSchedule(context)),
          middle: widget.hasSidebar ? null : const StationWordmark(width: 142),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            if (!widget.hasSidebar && episode == null) _donateButton(),
            widget.options(context,
                episode: episode,
                link: episode?.streamUrl ?? widget.liveStreamUrl)
          ]),
        ),
      );

  Widget _source(PlayerViewState state, Episode? episode) {
    final label = Theme.of(context).textTheme.bodyMedium?.copyWith(
        fontSize: widget.tabletMode == null
            ? null
            : widget.tabletMode == TabletPlayerMode.side
                ? 17
                : 15,
        color: context.appStyle.textSecondary,
        fontFeatures: AppStyle.tabular);
    if (episode != null) {
      final liveUrl = widget.liveStreamUrl;
      return Row(children: [
        Expanded(child: Text(state.detail ?? 'Recorded set', style: label)),
        if (liveUrl != null)
          Flexible(
              child: Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton.icon(
              onPressed: () => widget.playerService.playLiveStream(liveUrl),
              icon: const Icon(Icons.sensors_rounded, size: 19),
              label: const Text('Switch to live'),
              style: OutlinedButton.styleFrom(
                  side: BorderSide.none,
                  backgroundColor: Colors.transparent,
                  foregroundColor: context.appStyle.signal,
                  padding: const EdgeInsets.symmetric(horizontal: 6)),
            ),
          )),
      ]);
    }
    final slot = state.slot;
    String time(DateTime at) =>
        TimeOfDay.fromDateTime(at.toLocal()).format(context);
    return Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 4,
        children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.circle, size: 8, color: context.appStyle.signal),
            const SizedBox(width: 6),
            Text('LIVE',
                style: context.appStyle.kicker(
                    size: widget.tabletMode == null ? 12 : 14,
                    color: context.appStyle.signal)),
          ]),
          if (widget.playerService.isReconnecting)
            Text('Reconnecting…', style: label)
          else if (slot != null)
            Text('${time(slot.start)} – ${time(slot.end)}', style: label),
        ]);
  }

  VoidCallback? _openArchive(PlayerViewState state, Episode? episode) {
    if (episode != null) {
      final open = widget.onOpenShow;
      return open == null ? null : () => open(episode);
    }
    final open = widget.onOpenLiveShow;
    if (open == null ||
        (state.slot == null && state.coverName == 'Bassdrive')) {
      return null;
    }
    return () => open(state.slot?.name ?? state.title);
  }

  Widget _cover(PlayerViewState state, Episode? episode) => PlayedOverlay(
        badge: episode == null
            ? null
            : EpisodePlayedBadge(
                episode: episode,
                storage: widget.storageService,
                style: PlayedStyle.cover),
        child: PlayerHeroCover(
          name: state.coverName,
          episode: episode,
          show: widget.showIndex?.value.shows[episode?.show],
        ),
      );

  Widget _buildPlayer(BuildContext context) {
    final player = widget.playerService;
    final now = widget.now();
    final slot = widget.schedule
        .where((s) => !s.start.isAfter(now) && s.end.isAfter(now))
        .firstOrNull;
    final state = PlayerViewState.fromService(player,
        nowPlaying: widget.nowPlaying, slot: slot);
    final episode = state.isLive ? null : player.currentEpisode;
    final liveUrl = widget.liveStreamUrl;
    final mode = widget.tabletMode;
    if (mode != null) {
      final compact = mode == TabletPlayerMode.compact;
      final onPanel = widget.onPanel;
      final style = context.appStyle;
      final size = MediaQuery.sizeOf(context);
      final scale = PlayerLayoutScale.forViewport(size.width, size.height);
      return TabletPlayer(
        mode: mode,
        state: state,
        onOpen: _openArchive(state, episode),
        cover: _cover(state, episode),
        source: episode == null
            ? _source(state, null)
            : Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                children: [
                  Text('ARCHIVE',
                      style: style.kicker(size: 13, color: style.signal)),
                  if (liveUrl != null) _switchToLive(liveUrl),
                ],
              ),
        timeline: episode == null
            ? null
            : TimelineProgressRow(
                key: ValueKey(episode.id),
                viewState: state,
                scale: scale,
                dense: compact,
                onSeek: player.seek),
        transport: PlayerTransport(
          playerService: player,
          storageService: widget.storageService,
          state: state,
          scale: scale,
          schedule: widget.schedule,
          liveStreamUrl: liveUrl,
          nowPlaying: widget.nowPlaying,
          compact: compact ||
              (mode == TabletPlayerMode.across &&
                  (size.width < 740 || episode != null)),
          hideSkip: compact,
          favourite: episode == null
              ? null
              : IconButton(
                  tooltip: _isFavourite
                      ? 'Remove from favourites'
                      : 'Add to favourites',
                  icon: Icon(
                      _isFavourite ? Icons.favorite : Icons.favorite_border),
                  color: _isFavourite ? style.signal : style.textPrimary,
                  onPressed: _toggleFavourite),
          onQueue: onPanel == null ? null : () => onPanel(TabletPanel.queue),
        ),
        timer: player.hasSleepTimer ? _buildSleepTimerButton(context) : null,
        error: player.hasError
            ? _PlaybackErrorBanner(
                message: player.error ?? 'Playback stopped. Try again.')
            : null,
      );
    }
    final location = state.slot?.location;
    final subtitle = liveUrl == null && !state.hasContent
        ? (DownloadService.isSupported
            ? 'Choose an episode from Downloads'
            : 'Check your connection and try again')
        : context.appStyle.isShortwave
            ? state.subtitle
            : [
                state.byline,
                if (location != null && location.isNotEmpty) location
              ].join('  ·  ');
    if (context.appStyle.isShortwave) {
      return _buildShortwave(state, episode, subtitle);
    }
    final open = _openArchive(state, episode);

    final footerWidth =
        (MediaQuery.sizeOf(context).width * .9).clamp(0.0, 400.0);
    final footer = Column(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.xs,
      children: [
        if (episode != null)
          _actions(episode)
        else if (widget.schedule.isNotEmpty)
          SizedBox(
            width: footerWidth,
            child: UpcomingBroadcast(
              schedule: widget.schedule,
              showIndex: widget.showIndex?.value,
              archiveShows: widget.archiveShows,
              onTap: () => widget.openBroadcastSchedule(context),
            ),
          ),
        if (PlatformUtils.supportsVolumeControl)
          SizedBox(
            width: footerWidth,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              child: VolumeControl(playerService: player),
            ),
          ),
      ],
    );
    final view = LayoutBuilder(builder: (context, bounds) {
      final scale =
          PlayerLayoutScale.forViewport(bounds.maxWidth, bounds.maxHeight);
      final archive = episode != null;
      final gap = scale.gap;
      final jacket = RecordJacket(
        side: scale.posterHeight(archive: archive),
        onOpen: open,
        cover: _cover(state, episode),
      );
      final controls = Column(children: [
        if (player.hasError)
          _PlaybackErrorBanner(
              message: player.error ?? 'Playback stopped. Try again.'),
        _source(state, episode),
        SizedBox(height: archive ? gap * .25 : gap + 3),
        TrackMetaBlock(
            title: state.title,
            subtitle: subtitle,
            onSubtitleTap: archive ? open : null),
        SizedBox(height: archive ? gap : gap * 2 + 8),
        jacket,
        if (archive) ...[
          SizedBox(height: gap * .65),
          TimelineProgressRow(
              viewState: state, scale: scale, onSeek: player.seek),
        ] else
          SizedBox(height: gap * 2 + 10),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: _transport(state, scale),
        ),
        if (player.hasSleepTimer) _buildSleepTimerButton(context),
      ]);
      return SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: bounds.maxHeight),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Padding(
                  padding:
                      EdgeInsets.symmetric(horizontal: 12, vertical: gap * .5),
                  child: _header(episode)),
              Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: controls),
              Padding(
                  padding: EdgeInsets.fromLTRB(20, gap, 20, gap),
                  child: footer),
            ],
          ),
        ),
      );
    });
    return Scaffold(
      body: SafeArea(
          child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560), child: view),
      )),
    );
  }
}

class _PlaybackErrorBanner extends StatelessWidget {
  const _PlaybackErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        margin: const EdgeInsets.only(bottom: AppSpacing.md),
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          color: context.appStyle.error.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(AppRadii.sm),
          border:
              Border.all(color: context.appStyle.error.withValues(alpha: 0.4)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, color: context.appStyle.error, size: 20),
            const SizedBox(width: AppSpacing.xs),
            Flexible(
              child: Text(
                message,
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: context.appStyle.error),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
