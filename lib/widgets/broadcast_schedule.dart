import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;

import '../models/broadcast_schedule.dart';
import '../models/scheduled_show.dart';
import '../models/show.dart';
import '../models/show_index.dart';
import '../services/storage_service.dart';
import '../ui/player/player_hero_cover.dart';
import '../ui/theme/app_theme_tokens.dart';
import '../ui/theme/interaction.dart';
import '../utils/copy_link.dart';
import 'action_strip.dart';
import 'listenable_selector.dart';

export '../models/broadcast_schedule.dart' show matchArchiveShow;

/// Compact, interactive broadcast readout on the Radio deck showing what is
/// up next (or currently on air if it is the last scheduled slot) and opening
/// the full broadcast schedule on tap.
class UpcomingBroadcast extends StatefulWidget {
  const UpcomingBroadcast({
    super.key,
    required this.schedule,
    this.archiveShows = const [],
    this.showIndex,
    this.onTap,
    this.clock = DateTime.now,
  });

  final List<ScheduledShow> schedule;
  final Iterable<Show> archiveShows;
  final ShowIndex? showIndex;
  final VoidCallback? onTap;
  final DateTime Function() clock;

  @override
  State<UpcomingBroadcast> createState() => _UpcomingBroadcastState();
}

class _UpcomingBroadcastState extends State<UpcomingBroadcast> {
  Timer? _timer;

  @override
  void didUpdateWidget(covariant UpcomingBroadcast oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.schedule != oldWidget.schedule) {
      _timer?.cancel();
      _timer = null;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _scheduleNextTick(DateTime now, DateTime boundary) {
    _timer?.cancel();
    _timer = Timer(nextBroadcastTick(now, boundary), () {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final now = widget.clock();
    final schedule = BroadcastSchedule(widget.schedule, now);
    if (schedule.readout.isEmpty) return const SizedBox.shrink();

    final isFallbackOnAir = schedule.onAirFallback;
    final primary = schedule.readout.first;
    final match = widget.showIndex == null
        ? matchArchiveShow(primary, widget.archiveShows)
        : widget.showIndex!.scheduleShows.match(primary);
    final sharedSlotCount = schedule.readout.length;
    _scheduleNextTick(now, schedule.boundary);

    final kickerLabel = isFallbackOnAir ? 'On air' : 'Up next';

    final timeMeta = isFallbackOnAir
        ? 'until ${_formatTime(context, primary.end.toLocal())}'
        : _formatUpcomingMeta(context, now, primary.start.toLocal());

    final showLabel = sharedSlotCount > 1
        ? '${primary.name} +${sharedSlotCount - 1}'
        : primary.name;

    if (context.appStyle.isShortwave) {
      final accentColor =
          isFallbackOnAir ? context.appStyle.onAir : context.appStyle.signal;
      return Padding(
        padding: const EdgeInsets.only(top: 18),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Divider(),
          const SizedBox(height: 6),
          Tooltip(
            message: widget.onTap != null ? 'Broadcast schedule' : '',
            child: AppInkWell(
              onTap: widget.onTap,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Row(children: [
                    Expanded(
                        child: Text(kickerLabel.toUpperCase(),
                            style: context.appStyle.kicker(
                                color: context.appStyle.textSecondary))),
                    if (widget.onTap != null) ...[
                      Text('Schedule',
                          style: Theme.of(context)
                              .textTheme
                              .labelLarge
                              ?.copyWith(color: context.appStyle.signal)),
                      Icon(Icons.chevron_right,
                          color: context.appStyle.signal, size: 20),
                    ],
                  ]),
                  const SizedBox(height: 12),
                  Row(children: [
                    PlayerHeroCover(
                      name: match?.name ?? primary.name,
                      size: 48,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text(showLabel,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleMedium),
                          Text(timeMeta,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                      color: accentColor,
                                      fontFeatures: AppStyle.tabular)),
                        ])),
                  ]),
                ]),
              ),
            ),
          ),
        ]),
      );
    }
    final style = context.appStyle;
    final theme = Theme.of(context).textTheme;
    final shortTime = MediaQuery.sizeOf(context).width < 500 &&
        !isFallbackOnAir &&
        localDay(now) == localDay(primary.start.toLocal());
    final time =
        shortTime ? _formatTime(context, primary.start.toLocal()) : timeMeta;
    const shape = RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(AppRadii.lg)));
    return Tooltip(
      message: widget.onTap != null ? 'Broadcast schedule' : '',
      child: Material(
        color: style.surface,
        shape: shape,
        child: AppInkWell(
          shape: shape,
          onTap: widget.onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(children: [
              PlayerHeroCover(name: match?.name ?? primary.name, size: 46),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text.rich(
                      TextSpan(children: [
                        TextSpan(
                          text: kickerLabel.toUpperCase(),
                          style: style.kicker(size: 10.5, color: style.signal),
                        ),
                        TextSpan(text: '  ·  $time'),
                      ]),
                      semanticsLabel: '$kickerLabel, $timeMeta',
                      style: theme.labelMedium
                          ?.copyWith(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 3),
                    Text(showLabel,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.titleMedium?.copyWith(fontSize: 16)),
                  ],
                ),
              ),
              if (widget.onTap != null) ...[
                const SizedBox(width: 8),
                Icon(Icons.chevron_right_rounded,
                    size: 22, color: style.textSecondary),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

const _entranceCurve = Easing.legacyDecelerate;

/// Opens the studio-styled Bassdrive broadcast schedule bottom sheet.
Future<void> showBroadcastSchedule(
  BuildContext context,
  List<ScheduledShow> schedule, {
  Iterable<Show> archiveShows = const [],
  ValueNotifier<ShowIndex>? showIndex,
  StorageService? storage,
  Set<String> followedShowIds = const {},
  VoidCallback? onOpened,
  void Function(Show show)? onOpenShow,
  VoidCallback? onTuneLive,
  DateTime Function() clock = DateTime.now,
}) {
  final archiveChanges =
      Listenable.merge([showIndex, storage?.followedShowsListenable]);
  late final fallback = ScheduleShowIndex(archiveShows);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    sheetAnimationStyle: const AnimationStyle(curve: _entranceCurve),
    backgroundColor: context.appStyle.surface,
    constraints: const BoxConstraints(maxWidth: 680),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.xl)),
    ),
    builder: (context) => _BroadcastScheduleSheet(
      schedule: schedule,
      onOpened: onOpened,
      archiveChanges: archiveChanges,
      match: (slot) => (showIndex?.value.scheduleShows ?? fallback).match(slot),
      isFollowed: (id) =>
          followedShowIds.contains(id) ||
          storage?.isShowFollowedSync(id) == true,
      onOpenShow: onOpenShow,
      onTuneLive: onTuneLive,
      clock: clock,
    ),
  );
}

/// Reuse the date selector, live tuning and archive links in the iPad library.
Widget broadcastSchedulePanel({
  required List<ScheduledShow> schedule,
  required ValueNotifier<ShowIndex> index,
  required StorageService storage,
  required ValueChanged<Show> onOpenShow,
  required VoidCallback onDone,
  required VoidCallback? onTuneLive,
  required DateTime Function() clock,
}) =>
    _BroadcastScheduleSheet(
      schedule: schedule,
      onOpened: null,
      onDone: onDone,
      archiveChanges:
          Listenable.merge([index, storage.followedShowsListenable]),
      match: (slot) => index.value.scheduleShows.match(slot),
      isFollowed: storage.isShowFollowedSync,
      onOpenShow: onOpenShow,
      onTuneLive: onTuneLive,
      clock: clock,
    );

class _BroadcastScheduleSheet extends StatefulWidget {
  const _BroadcastScheduleSheet({
    required this.schedule,
    required this.onOpened,
    this.onDone,
    required this.archiveChanges,
    required this.match,
    required this.isFollowed,
    required this.onOpenShow,
    required this.onTuneLive,
    required this.clock,
  });

  final List<ScheduledShow> schedule;
  final VoidCallback? onOpened;
  final VoidCallback? onDone;
  final Listenable archiveChanges;
  final Show? Function(ScheduledShow) match;
  final bool Function(String) isFollowed;
  final void Function(Show show)? onOpenShow;
  final VoidCallback? onTuneLive;
  final DateTime Function() clock;

  @override
  State<_BroadcastScheduleSheet> createState() =>
      _BroadcastScheduleSheetState();
}

class _BroadcastScheduleSheetState extends State<_BroadcastScheduleSheet> {
  late BroadcastSchedule _schedule;
  DateTime? _selectedDay;
  Timer? _tickTimer;
  Animation<double>? _entrance;
  bool _entered = false;

  @override
  void initState() {
    super.initState();
    _schedule = BroadcastSchedule(widget.schedule, widget.clock());
    _selectedDay = _schedule.initialDay;
    if (_schedule.days.isNotEmpty) {
      _tickTimer = Timer.periodic(
        const Duration(seconds: 30),
        (_) => _refreshSchedule(),
      );
    }
  }

  @override
  void didUpdateWidget(_BroadcastScheduleSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.schedule != oldWidget.schedule) {
      _schedule = BroadcastSchedule(widget.schedule, widget.clock());
    }
  }

  void _refreshSchedule([DateTime? day]) {
    setState(() {
      _schedule = BroadcastSchedule(widget.schedule, widget.clock());
      if (day != null) _selectedDay = day;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.onDone != null || _entrance != null) return;
    final animation = _entrance = ModalRoute.of(context)!.animation!;
    animation.addStatusListener(_onStatus);
    _onStatus(animation.status);
  }

  // The schedule is ready to display. Let the sheet finish sliding in before
  // fetching and indexing missing archive days on the browser's main thread.
  void _onStatus(AnimationStatus status) {
    if (!status.isCompleted) return;
    _entered = true;
    _entrance!.removeStatusListener(_onStatus);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ModalRoute.isCurrentOf(context) == true) {
        widget.onOpened?.call();
      }
    });
  }

  // The header enters first. Giving the list the same visible fraction as
  // the whole sheet keeps it slightly ahead of the bottom edge of the screen.
  // Keep the full viewport once open, including during drags and dismissal.
  Widget _revealList(Widget list) {
    if (widget.onDone != null) return list;
    final animation = _entrance!;
    return AnimatedBuilder(
      animation: animation,
      child: list,
      builder: (context, child) {
        final fraction =
            _entered ? 1.0 : _entranceCurve.transform(animation.value);
        if (fraction == 0) return const SizedBox.shrink();
        return Align(
          alignment: Alignment.topCenter,
          child: FractionallySizedBox(heightFactor: fraction, child: child),
        );
      },
    );
  }

  @override
  void dispose() {
    _entrance?.removeStatusListener(_onStatus);
    _tickTimer?.cancel();
    super.dispose();
  }

  Widget _row(ScheduledShow show, SlotPhase phase, DateTime now) {
    return ListenableSelector(
      listenable: widget.archiveChanges,
      select: () {
        final match = widget.match(show);
        return (
          name: match?.name,
          followed: match != null && widget.isFollowed(match.id),
        );
      },
      builder: (context, link) => _ScheduledShowRow(
        show: show,
        phase: phase,
        now: now,
        isFollowed: link.followed,
        archiveName: link.name,
        onOpenArchive: link.name != null && widget.onOpenShow != null
            ? () {
                // Other days can add recordings without changing this row.
                final latest = widget.match(show);
                if (latest == null) return;
                if (widget.onDone == null) Navigator.pop(context);
                widget.onOpenShow!(latest);
              }
            : null,
        onTuneLive: phase == SlotPhase.onAir && widget.onTuneLive != null
            ? () {
                if (widget.onDone == null) Navigator.pop(context);
                widget.onTuneLive!();
              }
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final schedule = _schedule;
    final now = schedule.now;
    final localizations = MaterialLocalizations.of(context);
    final tzName = now.timeZoneName.trim();
    final showTz = tzName.isNotEmpty && tzName.length <= 6;
    final headerKicker = showTz ? 'LOCAL TIME ($tzName)' : 'LOCAL TIME';

    final selectedDay = schedule.byDay.containsKey(_selectedDay)
        ? _selectedDay
        : schedule.initialDay;
    final dayShows = schedule.byDay[selectedDay] ?? const <ScheduledShow>[];
    final liveDay = schedule.liveDay;
    final showJumpToLive =
        liveDay != null && selectedDay != null && liveDay != selectedDay;

    return FractionallySizedBox(
      heightFactor: widget.onDone == null ? 0.88 : 1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              0,
              AppSpacing.xs,
              AppSpacing.sm,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        headerKicker,
                        style: context.appStyle.kicker(
                          size: 10.5,
                          color: context.appStyle.signal,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Broadcast schedule',
                        style: context.appStyle.display(
                          size: 30,
                          weight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: localizations.closeButtonTooltip,
                  icon:
                      Icon(Icons.close, color: context.appStyle.textSecondary),
                  onPressed: widget.onDone ?? () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          if (schedule.days.length > 1)
            _DaySelectorStrip(
              days: schedule.days,
              selectedDay: selectedDay!,
              now: now,
              liveDay: liveDay,
              onSelectDay: _refreshSchedule,
            ),
          if (selectedDay != null)
            _DaySectionBar(
              day: selectedDay,
              now: now,
              showCount: dayShows.length,
              showJumpToLive: showJumpToLive,
              onJumpToLive:
                  liveDay == null ? null : () => _refreshSchedule(liveDay),
            ),
          Expanded(
            child: schedule.days.isEmpty
                ? const _EmptyScheduleView()
                : _revealList(ListView.builder(
                    scrollCacheExtent: const ScrollCacheExtent.viewport(.4),
                    padding: EdgeInsets.fromLTRB(
                      0,
                      AppSpacing.xs,
                      0,
                      MediaQuery.paddingOf(context).bottom + AppSpacing.md,
                    ),
                    itemCount: dayShows.length,
                    itemBuilder: (context, index) {
                      final show = dayShows[index];
                      return _row(show, schedule.phaseFor(show), now);
                    },
                  )),
          ),
        ],
      ),
    );
  }
}

class _DaySelectorStrip extends StatelessWidget {
  const _DaySelectorStrip({
    required this.days,
    required this.selectedDay,
    required this.now,
    required this.liveDay,
    required this.onSelectDay,
  });

  final List<DateTime> days;
  final DateTime selectedDay;
  final DateTime now;
  final DateTime? liveDay;
  final ValueChanged<DateTime> onSelectDay;

  @override
  Widget build(BuildContext context) {
    final today = localDay(now);
    final yesterday = localDay(now, offset: -1);
    final firstMonth = days.first.month;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: SizedBox(
        height: 62,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          itemCount: days.length,
          separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.xs),
          itemBuilder: (context, index) {
            final day = days[index];
            final isSelected = day == selectedDay;
            final isLiveDay = day == liveDay;
            final weekdayLabel = day == today
                ? 'TODAY'
                : (day == yesterday ? 'YEST' : _shortWeekday(day.weekday));
            final showMonth = day.month != firstMonth && day.day == 1;
            final dateLabel = showMonth
                ? '${day.day} ${_shortMonth(day.month)}'
                : '${day.day}';

            return Semantics(
              button: true,
              selected: isSelected,
              label: MaterialLocalizations.of(context).formatFullDate(day),
              child: Material(
                color: isSelected
                    ? context.appStyle.signalSurface
                    : context.appStyle.background,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadii.sm),
                  side: BorderSide(
                    color: isSelected
                        ? context.appStyle.signal
                        : context.appStyle.outline,
                    width: isSelected ? 1.5 : 1,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: AppInkWell(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadii.sm)),
                  onTap: () => onSelectDay(day),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 64),
                    child: Padding(
                      padding:
                          const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (isLiveDay) ...[
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: context.appStyle.onAir,
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color: context.appStyle.onAirGlow,
                                        blurRadius: 6,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 4),
                              ],
                              Text(
                                weekdayLabel,
                                style: context.appStyle.kicker(
                                  size: 9.5,
                                  color: isSelected
                                      ? context.appStyle.signal
                                      : context.appStyle.textMuted,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            dateLabel,
                            style: context.appStyle
                                .display(
                                  size: 22,
                                  weight: FontWeight.w800,
                                  color: isSelected
                                      ? context.appStyle.textPrimary
                                      : context.appStyle.textSecondary,
                                  height: 1.0,
                                )
                                .copyWith(fontFeatures: AppStyle.tabular),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _DaySectionBar extends StatelessWidget {
  const _DaySectionBar({
    required this.day,
    required this.now,
    required this.showCount,
    required this.showJumpToLive,
    required this.onJumpToLive,
  });

  final DateTime day;
  final DateTime now;
  final int showCount;
  final bool showJumpToLive;
  final VoidCallback? onJumpToLive;

  @override
  Widget build(BuildContext context) {
    final today = localDay(now);
    final tomorrow = localDay(now, offset: 1);
    final prefix =
        day == today ? 'TODAY · ' : (day == tomorrow ? 'TOMORROW · ' : '');
    final formattedDate =
        MaterialLocalizations.of(context).formatFullDate(day).toUpperCase();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: 8,
      ),
      decoration: BoxDecoration(
        color: context.appStyle.background,
        border: Border.symmetric(
          horizontal: BorderSide(color: context.appStyle.outline),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '$prefix$formattedDate',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.appStyle.kicker(
                size: 10.5,
                color: context.appStyle.signal,
              ),
            ),
          ),
          if (showJumpToLive && onJumpToLive != null) ...[
            const SizedBox(width: AppSpacing.xs),
            AppInkWell(
              onTap: onJumpToLive,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadii.xs)),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: context.appStyle.onAirSurface,
                  borderRadius: BorderRadius.circular(AppRadii.xs),
                  border: Border.all(
                    color: context.appStyle.onAir.withValues(alpha: 0.5),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        color: context.appStyle.onAir,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'ON AIR',
                      style: context.appStyle.kicker(
                        size: 9.5,
                        color: context.appStyle.onAir,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(width: AppSpacing.xs),
          Text(
            '$showCount ${showCount == 1 ? 'SHOW' : 'SHOWS'}',
            style: context.appStyle.kicker(
              size: 10.5,
              color: context.appStyle.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _ScheduledShowRow extends StatelessWidget {
  const _ScheduledShowRow({
    required this.show,
    required this.phase,
    required this.now,
    required this.isFollowed,
    required this.archiveName,
    required this.onOpenArchive,
    required this.onTuneLive,
  });

  final ScheduledShow show;
  final SlotPhase phase;
  final DateTime now;
  final bool isFollowed;
  final String? archiveName;
  final VoidCallback? onOpenArchive;
  final VoidCallback? onTuneLive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final startLocal = show.start.toLocal();
    final endLocal = show.end.toLocal();
    final crossesMidnight = localDay(startLocal) != localDay(endLocal);
    final duration = show.end.difference(show.start);
    final durationLabel = _formatDurationShort(duration);

    final isOnAir = phase == SlotPhase.onAir;
    final isUpNext = phase == SlotPhase.upNext;
    final isAired = phase == SlotPhase.aired;
    final isFeatured = isOnAir || isUpNext;

    final accentColor = switch (phase) {
      SlotPhase.onAir => context.appStyle.onAir,
      SlotPhase.upNext => context.appStyle.signal,
      SlotPhase.upcoming => context.appStyle.outlineStrong,
      SlotPhase.aired => context.appStyle.outline,
    };

    final startTimeColor = switch (phase) {
      SlotPhase.onAir => context.appStyle.onAir,
      SlotPhase.upNext => context.appStyle.signal,
      SlotPhase.upcoming => context.appStyle.textPrimary,
      SlotPhase.aired => context.appStyle.textMuted,
    };

    final titleColor =
        isAired ? context.appStyle.textSecondary : context.appStyle.textPrimary;

    final progress = isOnAir && duration > Duration.zero
        ? (now.difference(show.start).inMilliseconds / duration.inMilliseconds)
            .clamp(0.0, 1.0)
        : null;
    final use24Hour = MediaQuery.alwaysUse24HourFormatOf(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.6);
    final timeColumnWidth = (use24Hour ? 54.0 : 72.0) * textScale;

    // Let the content determine the height in a single layout pass. Only the
    // accent needs to stretch, so position it in the gap beside the time.
    final barWidth = isFeatured ? 3.0 : 2.0;
    final rowContent = Stack(children: [
      PositionedDirectional(
        start: timeColumnWidth + AppSpacing.xs,
        width: barWidth,
        top: 2,
        bottom: 2,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: accentColor,
            borderRadius: BorderRadius.circular(AppRadii.xs),
            boxShadow: isOnAir
                ? [
                    BoxShadow(
                      color: context.appStyle.onAirGlow,
                      blurRadius: 8,
                    ),
                  ]
                : null,
          ),
        ),
      ),
      Row(
        children: [
          // Keep the artwork in the time column so titles retain their width.
          SizedBox(
            width: timeColumnWidth,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                PlayerHeroCover(
                  name: archiveName ?? show.name,
                  size: 48,
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  _formatTime(context, startLocal),
                  maxLines: 1,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: startTimeColor,
                    fontWeight: FontWeight.w700,
                    fontFeatures: AppStyle.tabular,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _formatTime(context, endLocal),
                  maxLines: 1,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: context.appStyle.textMuted,
                    fontFeatures: AppStyle.tabular,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: AppSpacing.xs + barWidth + AppSpacing.sm),
          // Main show details
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isOnAir || isUpNext || isAired || isFollowed) ...[
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (isOnAir)
                        _StatusBadge(
                          label: 'ON AIR NOW',
                          color: context.appStyle.onAir,
                          fill: context.appStyle.onAirSurface,
                          showLiveDot: true,
                        ),
                      if (isOnAir)
                        Text(
                          '${_formatRelativeDuration(show.end.difference(now))} left',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: context.appStyle.textSecondary,
                            fontWeight: FontWeight.w600,
                            fontFeatures: AppStyle.tabular,
                          ),
                        ),
                      if (isUpNext)
                        _StatusBadge(
                          label: 'UP NEXT',
                          color: context.appStyle.signal,
                          fill: context.appStyle.signalSurface,
                        ),
                      if (isUpNext &&
                          show.start.difference(now) <=
                              const Duration(hours: 24))
                        Text(
                          'in ${_formatRelativeDuration(show.start.difference(now))}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: context.appStyle.signal,
                            fontWeight: FontWeight.w600,
                            fontFeatures: AppStyle.tabular,
                          ),
                        ),
                      if (isAired)
                        Text(
                          'AIRED',
                          style: context.appStyle.kicker(
                            size: 9.5,
                            color: context.appStyle.textMuted,
                          ),
                        ),
                      if (isFollowed)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.check_rounded,
                              size: 13,
                              color: context.appStyle.signal,
                            ),
                            const SizedBox(width: 2),
                            Text(
                              'FOLLOWING',
                              style: context.appStyle.kicker(
                                size: 9.5,
                                color: context.appStyle.signal,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                  const SizedBox(height: 5),
                ],
                Text(
                  show.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: titleColor,
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (show.location case final location?)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.place_outlined,
                            size: 13,
                            color: isAired
                                ? context.appStyle.textMuted
                                : context.appStyle.textSecondary,
                          ),
                          const SizedBox(width: 3),
                          Flexible(
                            child: Text(
                              location,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: isAired
                                    ? context.appStyle.textMuted
                                    : context.appStyle.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    if (show.location != null)
                      Text(
                        '·',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: context.appStyle.textMuted,
                        ),
                      ),
                    Text(
                      crossesMidnight ? '$durationLabel · +1d' : durationLabel,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: context.appStyle.textMuted,
                        fontFeatures: AppStyle.tabular,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          // Trailing action
          if (onTuneLive != null) ...[
            const SizedBox(width: AppSpacing.xs),
            Center(
              child: StripAction(
                onPressed: onTuneLive,
                icon: const Icon(Icons.play_arrow_rounded),
                label: 'Live',
                color: context.appStyle.onAir,
              ),
            ),
          ] else if (onOpenArchive != null) ...[
            const SizedBox(width: AppSpacing.xs),
            Center(
              child: Tooltip(
                message: 'Open show archive',
                child: Icon(
                  Icons.chevron_right_rounded,
                  color: context.appStyle.textMuted,
                  size: 20,
                ),
              ),
            ),
          ] else if (show.url case final url?) ...[
            const SizedBox(width: AppSpacing.xxs),
            Center(
              child: IconButton(
                icon: Icon(Icons.link_rounded,
                    size: 18, color: context.appStyle.textMuted),
                tooltip: 'Copy show link',
                visualDensity: VisualDensity.compact,
                onPressed: () => copyLink(
                  context,
                  url,
                  successMessage: 'Show link copied',
                ),
              ),
            ),
          ],
        ],
      ),
    ]);

    if (isFeatured) {
      return Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 5,
        ),
        child: Material(
          color: isOnAir
              ? Color.alphaBlend(
                  context.appStyle.onAir.withValues(alpha: 0.09),
                  context.appStyle.surfaceRaised,
                )
              : context.appStyle.surfaceRaised,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.md),
            side: BorderSide(
              color: isOnAir
                  ? context.appStyle.onAir.withValues(alpha: 0.55)
                  : context.appStyle.signal.withValues(alpha: 0.4),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: AppInkWell(
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadii.md)),
            onTap: onOpenArchive,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: 12,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  rowContent,
                  if (progress != null) ...[
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 3,
                        color: context.appStyle.onAir,
                        backgroundColor: context.appStyle.outline,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Material(
      color: Colors.transparent,
      child: AppInkWell(
        inset: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        onTap: onOpenArchive,
        child: Container(
          padding: const EdgeInsets.symmetric(
            // Align artwork and titles with the inset live and up-next rows.
            horizontal: AppSpacing.md + AppSpacing.sm,
            vertical: 12,
          ),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: context.appStyle.outline)),
          ),
          child: rowContent,
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({
    required this.label,
    required this.color,
    required this.fill,
    this.showLiveDot = false,
  });

  final String label;
  final Color color;
  final Color fill;
  final bool showLiveDot;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(AppRadii.xs),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showLiveDot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: context.appStyle.onAirGlow,
                    blurRadius: 6,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: context.appStyle.kicker(size: 9.5, color: color),
          ),
        ],
      ),
    );
  }
}

class _EmptyScheduleView extends StatelessWidget {
  const _EmptyScheduleView();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: context.appStyle.surfaceRaised,
                borderRadius: BorderRadius.circular(AppRadii.md),
                border: Border.all(color: context.appStyle.outlineStrong),
              ),
              child: Icon(
                Icons.event_busy_outlined,
                color: context.appStyle.textMuted,
                size: 24,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'No schedule available',
              style:
                  context.appStyle.display(size: 26, weight: FontWeight.w800),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Check back soon for the upcoming Bassdrive broadcast lineup.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}

String _formatUpcomingMeta(
  BuildContext context,
  DateTime now,
  DateTime startLocal,
) {
  final time = _formatTime(context, startLocal);
  final delta = startLocal.difference(now);
  if (localDay(now) == localDay(startLocal)) {
    return '$time · in ${_formatRelativeDuration(delta)}';
  }
  final tomorrow = localDay(now, offset: 1);
  if (localDay(startLocal) == tomorrow) {
    return 'Tomorrow · $time';
  }
  return '${_shortWeekday(startLocal.weekday)} · $time';
}

String _formatRelativeDuration(Duration duration) {
  final totalMinutes = countdownMinutes(duration);
  final hours = totalMinutes ~/ 60;
  final minutes = totalMinutes % 60;
  if (hours == 0) return '${minutes}m';
  if (minutes == 0) return '${hours}h';
  return '${hours}h ${minutes}m';
}

String _formatDurationShort(Duration duration) {
  final totalMinutes = duration.inMinutes;
  final hours = totalMinutes ~/ 60;
  final minutes = totalMinutes % 60;
  if (hours == 0) return '${minutes}m';
  if (minutes == 0) return '${hours}h';
  return '${hours}h ${minutes}m';
}

String _formatTime(BuildContext context, DateTime local) =>
    MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(local),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );

String _shortWeekday(int weekday) => const [
      'MON',
      'TUE',
      'WED',
      'THU',
      'FRI',
      'SAT',
      'SUN',
    ][weekday - 1];

String _shortMonth(int month) => const [
      'JAN',
      'FEB',
      'MAR',
      'APR',
      'MAY',
      'JUN',
      'JUL',
      'AUG',
      'SEP',
      'OCT',
      'NOV',
      'DEC',
    ][month - 1];
