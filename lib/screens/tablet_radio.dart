import 'dart:async';

import 'package:flutter/material.dart';

import '../models/api_response.dart';
import '../models/broadcast_schedule.dart';
import '../models/episode.dart';
import '../models/listening_progress.dart';
import '../models/scheduled_show.dart';
import '../models/show.dart';
import '../models/show_index.dart';
import '../services/archive_controller.dart';
import '../services/audio_player_service.dart';
import '../services/storage_service.dart';
import '../ui/player/player_hero_cover.dart';
import '../ui/theme/app_theme_tokens.dart';
import '../ui/theme/interaction.dart';
import '../utils/platform_utils.dart';
import '../widgets/episode_list_item.dart';
import '../widgets/mac_layout.dart';
import '../widgets/tablet_layout.dart';

/// Live schedule and listening history share the space beside the player.
/// Only today's archive day is requested until the listener browses further.
class TabletRadio extends StatefulWidget {
  const TabletRadio({
    super.key,
    required this.archive,
    required this.index,
    required this.player,
    required this.storage,
    required this.onOpenShow,
    required this.onOpenSlot,
    required this.onPanel,
    required this.onArchive,
    this.historyOnly = false,
    this.onDone,
  });

  final ArchiveController archive;
  final ShowIndex index;
  final AudioPlayerService player;
  final StorageService storage;
  final ValueChanged<Show> onOpenShow;
  final ValueChanged<String> onOpenSlot;
  final ValueChanged<TabletPanel> onPanel;
  final VoidCallback onArchive;
  final bool historyOnly;
  final VoidCallback? onDone;

  @override
  State<TabletRadio> createState() => _TabletRadioState();
}

class _TabletRadioState extends State<TabletRadio> {
  late Future<List<ListeningProgress>> _history;
  Timer? _timer;
  String? _requestedDay;
  int? _generation;
  List<ScheduledShow> get _schedule =>
      widget.archive.data?.schedule ?? const [];

  @override
  void initState() {
    super.initState();
    _history = _readHistory();
    widget.storage.progressListenable.addListener(_refresh);
    _watchSchedule();
  }

  @override
  void didUpdateWidget(TabletRadio oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.historyOnly) _watchSchedule();
  }

  void _watchSchedule() {
    if (widget.historyOnly) return;
    final now = widget.archive.now();
    final day = ApiResponse.dayOrder[now.weekday - 1];
    if (widget.archive.data != null &&
        (_requestedDay != day || _generation != widget.archive.generation)) {
      _generation = widget.archive.generation;
      _requestedDay = day;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.archive.ensureDayLoaded(day);
      });
    }
    var next = localDay(now, offset: 1);
    for (final slot in _schedule) {
      for (final at in [slot.start, slot.end]) {
        if (at.isAfter(now) && at.isBefore(next)) next = at;
      }
    }
    _timer?.cancel();
    _timer = Timer(next.difference(now), () => setState(_watchSchedule));
  }

  Future<List<ListeningProgress>> _readHistory() async {
    final entries = await widget.storage.getAllProgress();
    return entries.values
        .where((progress) =>
            !progress.isCompleted && progress.position > Duration.zero)
        .toList()
      ..sort((a, b) => b.lastPlayed.compareTo(a.lastPlayed));
  }

  void _refresh() {
    final updated = _readHistory();
    setState(() {
      _history = updated;
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    widget.storage.progressListenable.removeListener(_refresh);
    super.dispose();
  }

  Episode _episode(ListeningProgress p) =>
      widget.index.episodes[p.episodeId] ??
      Episode(
          name: p.episodeName,
          show: p.showName,
          url: p.episodeId,
          encodedUrl: p.episodeId);

  bool get _mac => PlatformUtils.isMacOS;
  double _coverSize(bool small) => _mac ? (small ? 48 : 60) : (small ? 55 : 70);

  Widget _heading(String title, String action, VoidCallback? onTap) {
    final style = context.appStyle;
    final shortwave = style.isShortwave;
    return Row(children: [
      Expanded(
          child: Text(shortwave ? title.toUpperCase() : title,
              style: style.display(
                  size: _mac
                      ? (shortwave ? 28 : 23)
                      : shortwave
                          ? 32
                          : 28))),
      TextButton(
          onPressed: onTap,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(action,
                style: TextStyle(
                    fontSize: _mac ? 14 : 16, fontWeight: FontWeight.w600)),
            if (action != 'Done')
              const Icon(Icons.chevron_right_rounded, size: 20),
          ])),
    ]);
  }

  Widget _slot(ScheduledShow slot, DateTime now, bool first, bool small) {
    final style = context.appStyle;
    final show = widget.index.scheduleShows.match(slot);
    final parts = show?.name.split(' - ');
    final info = [
      if (parts != null && parts.length == 2) parts.last,
      if (slot.location != null) slot.location!,
    ].join('  ·  ');
    final when = slot.start.toLocal();
    final time = TimeOfDay.fromDateTime(when).format(context);
    final label = !slot.start.isAfter(now)
        ? 'On air'
        : localDay(now) == localDay(when)
            ? time
            : '${MaterialLocalizations.of(context).formatShortMonthDay(when)}\n$time';
    return AppInkWell(
      onTap: () =>
          show == null ? widget.onOpenSlot(slot.name) : widget.onOpenShow(show),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: small ? 9 : 11),
        child: Row(children: [
          PlayerHeroCover(
              name: show?.name ?? slot.name, size: _coverSize(small)),
          const SizedBox(width: 16),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(slot.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontSize: _mac
                            ? (small ? 16 : 18)
                            : small
                                ? 19
                                : 21,
                        height: 1.16,
                        letterSpacing: -.45)),
                if (info.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(info,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontSize: _mac
                              ? (small ? 13 : 14)
                              : small
                                  ? 15
                                  : 16,
                          height: 1.2,
                          color: style.textMuted)),
                ]
              ])),
          const SizedBox(width: 8),
          Text(label,
              textAlign: TextAlign.right,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontSize: _mac
                      ? 14
                      : small
                          ? 15
                          : 17,
                  color: first ? style.signal : style.textSecondary)),
          const SizedBox(width: 9),
          Icon(Icons.chevron_right_rounded, size: 21, color: style.textMuted),
        ]),
      ),
    );
  }

  Widget _shelf(List<ListeningProgress> recent, DateTime now, bool small) {
    final day = ApiResponse.dayOrder[now.weekday - 1];
    final shows = widget.index.archive[day]?.shows ?? const <Show>[];
    final history = recent.isNotEmpty;
    final count = history ? recent.length : shows.length;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (history)
        _heading('Continue listening', 'See all',
            () => widget.onPanel(TabletPanel.history))
      else
        _heading('$day shows', 'Archive', widget.onArchive),
      SizedBox(height: small ? 8 : 14),
      if (count == 0)
        if (widget.archive.loadingDays.contains(day))
          const LinearProgressIndicator()
        else if (widget.archive.failedDays.contains(day))
          TextButton.icon(
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'),
              onPressed: () => widget.archive.ensureDayLoaded(day))
        else
          Text('Explore the archive to find a recording.',
              style: Theme.of(context).textTheme.bodyLarge)
      else
        LayoutBuilder(builder: (context, bounds) {
          final gap = small ? 15.0 : 18.0;
          final columns = MediaQuery.textScalerOf(context).scale(16) > 22 ||
                  bounds.maxWidth < (_mac ? 350 : 430)
              ? 2
              : 3;
          final width = (bounds.maxWidth - gap * (columns - 1)) / columns;
          return Wrap(spacing: gap, children: [
            for (var i = 0; i < columns && i < count; i++)
              SizedBox(
                  width: width,
                  child: history
                      ? _resumeCard(recent[i])
                      : _ShelfCover(
                          name: shows[i].name,
                          onTap: () => widget.onOpenShow(shows[i]))),
          ]);
        }),
    ]);
  }

  Widget _resumeCard(ListeningProgress p) {
    final episode = _episode(p);
    final show = widget.index.shows[episode.show];
    return _ShelfCover(
        name: p.showName,
        episode: episode,
        show: show,
        progress: p,
        onTap: () =>
            widget.player.playEpisode(episode, showEpisodes: show?.episodes));
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<ListeningProgress>>(
      future: _history,
      builder: (context, snapshot) {
        final player = widget.player;
        final recording = !player.isLive && player.currentEpisode != null;
        final recent = (snapshot.data ?? const <ListeningProgress>[])
            .where(
                (p) => !recording || p.episodeId != player.currentEpisode?.id)
            .toList();
        if (widget.historyOnly) {
          return Column(children: [
            _heading('Continue listening', 'Done', widget.onDone),
            Expanded(
                child: recent.isEmpty
                    ? const Center(child: Text('No unfinished recordings'))
                    : ListView.builder(
                        itemCount: recent.length,
                        itemBuilder: (_, i) {
                          final episode = _episode(recent[i]);
                          return EpisodeListItem(
                              key: ValueKey(episode.id),
                              episode: episode,
                              show: widget.index.shows[episode.show],
                              playerService: player,
                              storageService: widget.storage,
                              feed: true);
                        })),
          ]);
        }
        final size = MediaQuery.sizeOf(context);
        final stacked = size.width < (_mac ? MacLayout.splitWidth : 700);
        final small = stacked || (_mac && size.height < 700);
        final now = widget.archive.now();
        final slots = _schedule
            .where((slot) =>
                recording ? slot.end.isAfter(now) : slot.start.isAfter(now))
            .take(stacked ? (recording ? 1 : 2) : 3)
            .toList();
        return ListView(
            padding: EdgeInsets.fromLTRB(16, small ? 0 : 8, 16, 20),
            children: [
              if (slots.isNotEmpty) ...[
                _heading(recording ? 'Live radio' : 'Up next', 'Full schedule',
                    () => widget.onPanel(TabletPanel.schedule)),
                SizedBox(height: small ? 4 : 8),
                for (final (i, slot) in slots.indexed) ...[
                  if (i > 0) Divider(height: 1, indent: _coverSize(small) + 16),
                  _slot(slot, now, i == 0, small),
                ],
                SizedBox(height: small ? 12 : 26),
              ],
              _shelf(recent, now, small),
            ]);
      });
}

class _ShelfCover extends StatelessWidget {
  const _ShelfCover(
      {required this.name,
      required this.onTap,
      this.episode,
      this.show,
      this.progress});
  final String name;
  final VoidCallback onTap;
  final Episode? episode;
  final Show? show;
  final ListeningProgress? progress;

  String _remaining(ListeningProgress p) {
    final duration = p.duration;
    if (duration == null || duration <= p.position) {
      return 'At ${p.formattedPosition}';
    }
    final minutes = countdownMinutes(duration - p.position);
    final hours = minutes ~/ 60;
    return [
      if (hours > 0) '${hours}h',
      if (minutes % 60 != 0) '${minutes % 60}m',
      'left'
    ].join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final parts = name.split(' - ');
    final p = progress;
    return Semantics(
        button: true,
        child: AppInkWell(
            onTap: onTap,
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              AspectRatio(
                  aspectRatio: 1,
                  child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Stack(fit: StackFit.expand, children: [
                        PlayerHeroCover(
                            name: name, episode: episode, show: show),
                        if (p != null) ...[
                          const Positioned(
                              bottom: 13,
                              right: 11,
                              child: CircleAvatar(
                                  radius: 19,
                                  backgroundColor: Colors.black54,
                                  child: Icon(Icons.play_arrow_rounded,
                                      color: Colors.white))),
                          Positioned(
                              left: 0,
                              right: 0,
                              bottom: 0,
                              child: LinearProgressIndicator(
                                  value: p.progressPercentage,
                                  backgroundColor: Colors.white24,
                                  color: context.appStyle.signal)),
                        ],
                      ]))),
              const SizedBox(height: 10),
              Text(parts.first,
                  style: PlatformUtils.isMacOS
                      ? theme.titleMedium
                      : theme.titleLarge,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
              const SizedBox(height: 3),
              Text(
                  p != null
                      ? _remaining(p)
                      : parts.length == 2
                          ? parts.last
                          : 'View show',
                  style: theme.bodyMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
            ])));
  }
}
