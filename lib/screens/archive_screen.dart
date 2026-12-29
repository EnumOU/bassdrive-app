import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../models/archive_day.dart';
import '../models/episode.dart';
import '../models/listening_progress.dart';
import '../models/show.dart';
import '../models/show_index.dart';
import '../services/audio_player_service.dart';
import '../services/storage_service.dart';
import '../ui/player/player_hero_cover.dart';
import '../ui/theme/app_theme_tokens.dart';
import '../ui/theme/interaction.dart';
import '../utils/platform_utils.dart';
import '../widgets/action_strip.dart';
import '../widgets/archive_retry.dart';
import '../widgets/episode_list_item.dart';
import '../widgets/episode_play_button.dart';
import '../widgets/show_artwork_filter.dart';
import '../widgets/show_list_item.dart';
import 'show_detail_screen.dart';

class ArchiveScreen extends StatefulWidget {
  final Map<String, ArchiveDay> archive;
  final bool tablet, searchOnly;
  final FocusNode? searchFocus;
  final VoidCallback? onCloseSearch, onHistory;
  final ShowIndex? showIndex;
  final List<String>? availableDays;
  final DateTime Function() now;
  final int generation;
  final ValueChanged<Show>? onOpenShow;
  final Set<String> loadingDays;
  final Set<String> failedDays;
  final AudioPlayerService playerService;
  final StorageService storageService;
  final VoidCallback? onPlayEpisode;
  final Future<void> Function(String day)? onRequestDay;
  final Future<void> Function()? onRequestAllDays;
  final Future<void> Function({String? activeDay, bool loadAllDays})? onRefresh;
  const ArchiveScreen({
    super.key,
    required this.archive,
    this.tablet = false,
    this.searchOnly = false,
    this.searchFocus,
    this.onCloseSearch,
    this.onHistory,
    this.showIndex,
    this.availableDays,
    this.now = DateTime.now,
    this.generation = 0,
    this.onOpenShow,
    this.loadingDays = const {},
    this.failedDays = const {},
    required this.playerService,
    required this.storageService,
    this.onPlayEpisode,
    this.onRequestDay,
    this.onRequestAllDays,
    this.onRefresh,
  });

  @override
  State<ArchiveScreen> createState() => _ArchiveScreenState();
}

class _ArchiveScreenState extends State<ArchiveScreen>
    with TickerProviderStateMixin {
  static const _weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  late TabController _tabController;
  late Future<List<ListeningProgress>> _recentProgress;
  late ShowIndex _index;
  final TextEditingController _searchController = TextEditingController();
  String? _selectedShowId;
  String _searchQuery = '';
  bool _isSearching = false;
  bool _searchOpen = false;
  static const _latestTab = 0;
  static const _followingTab = 1;
  static const _firstDayTab = 2;
  int? _lastRequestedTabIndex;
  String? _tabletDay;

  List<String> get _days =>
      widget.availableDays ?? widget.archive.keys.toList();

  @override
  void initState() {
    super.initState();
    _tabController = _createTabController(_days);
    if (widget.tablet && _tabController.index >= _firstDayTab) {
      _tabletDay = _days[_tabController.index - _firstDayTab];
    }
    _tabController.addListener(_onTabChanged);
    _index = widget.showIndex ?? ShowIndex(widget.archive);
    if (!widget.tablet) {
      _recentProgress = widget.storageService.getRecentProgress(limit: 10);
      widget.storageService.progressListenable
          .addListener(_refreshRecentProgress);
    }
    widget.storageService.followedShowsListenable
        .addListener(_refreshFollowedShows);
    _scheduleActiveTabRequest();
  }

  @override
  void didUpdateWidget(ArchiveScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.storageService != widget.storageService ||
        oldWidget.tablet != widget.tablet) {
      oldWidget.storageService.progressListenable
          .removeListener(_refreshRecentProgress);
      if (!widget.tablet) {
        widget.storageService.progressListenable
            .addListener(_refreshRecentProgress);
        _recentProgress = widget.storageService.getRecentProgress(limit: 10);
      }
      oldWidget.storageService.followedShowsListenable
          .removeListener(_refreshFollowedShows);
      widget.storageService.followedShowsListenable
          .addListener(_refreshFollowedShows);
    }
    if (oldWidget.archive != widget.archive) {
      _index = widget.showIndex ?? ShowIndex(widget.archive);
    }

    final oldDays = oldWidget.availableDays ?? oldWidget.archive.keys.toList();
    final days = _days;
    if (!listEquals(oldDays, days)) {
      final oldIndex = _tabController.index;
      final newIndex = oldIndex < _firstDayTab
          ? oldIndex
          : days.indexOf(oldDays[oldIndex - _firstDayTab]) + _firstDayTab;
      _tabController.removeListener(_onTabChanged);
      _tabController.dispose();
      _tabController = _createTabController(
        days,
        selectedIndex: oldIndex < _firstDayTab || newIndex >= _firstDayTab
            ? newIndex
            : null,
      );
      if (_tabletDay != null && !days.contains(_tabletDay)) {
        _tabletDay = _tabController.index < _firstDayTab
            ? null
            : days[_tabController.index - _firstDayTab];
      }
      _tabController.addListener(_onTabChanged);
      _lastRequestedTabIndex = null;
      _scheduleActiveTabRequest();
    } else if (oldWidget.onRequestAllDays == null &&
        widget.onRequestAllDays != null &&
        (_isSearching || _tabController.index < _firstDayTab)) {
      // A sync may have added follows while this tab was offstage.
      _scheduleActiveTabRequest();
    } else if (oldWidget.generation != widget.generation ||
        (oldWidget.archive.isNotEmpty && widget.archive.isEmpty)) {
      _lastRequestedTabIndex = null;
      _scheduleActiveTabRequest();
    }
  }

  void _scheduleActiveTabRequest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !widget.searchOnly) _requestActiveTabData();
    });
  }

  void _onTabChanged() {
    if (_tabController.index == _lastRequestedTabIndex) return;
    _requestActiveTabData();
  }

  void _requestActiveTabData() {
    _lastRequestedTabIndex = _tabController.index;
    if (_isSearching ||
        _tabController.index == _latestTab ||
        (widget.tablet &&
            _tabletDay == null &&
            _tabController.index >= _firstDayTab)) {
      widget.onRequestAllDays?.call();
      return;
    }
    if (_tabController.index == _followingTab) {
      widget.storageService.getFollowedShowIds().then((ids) {
        if (mounted && ids.isNotEmpty) {
          widget.onRequestAllDays?.call();
        }
      });
      return;
    }
    final dayIndex = _tabController.index - _firstDayTab;
    if (dayIndex >= 0 && dayIndex < _days.length) {
      widget.onRequestDay?.call(_days[dayIndex]);
    }
  }

  TabController _createTabController(List<String> days, {int? selectedIndex}) {
    final today = _weekdays[widget.now().weekday - 1];
    final todayIndex = days.indexOf(today);
    final defaultIndex = days.isEmpty
        ? 0
        : (todayIndex < 0 ? _firstDayTab : todayIndex + _firstDayTab);
    return TabController(
      length: days.length + _firstDayTab,
      vsync: this,
      initialIndex: selectedIndex ?? defaultIndex,
    );
  }

  @override
  void dispose() {
    widget.storageService.progressListenable
        .removeListener(_refreshRecentProgress);
    widget.storageService.followedShowsListenable
        .removeListener(_refreshFollowedShows);
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _refreshRecentProgress() {
    setState(() {
      _recentProgress = widget.storageService.getRecentProgress(limit: 10);
    });
  }

  void _refreshFollowedShows() {
    setState(() {
      final id = _selectedShowId;
      if (id != null && !widget.storageService.isShowFollowedSync(id)) {
        _selectedShowId = null;
      }
    });
    if (_tabController.index == _followingTab && !_isSearching) {
      _requestActiveTabData();
    }
  }

  bool get _hasMissingDays =>
      widget.loadingDays.isEmpty &&
      widget.failedDays.any((day) => !widget.archive.containsKey(day));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final days = _days;

    if (widget.tablet) return _tabletArchive(theme, days);
    final wide = !context.appStyle.isShortwave &&
        MediaQuery.sizeOf(context).width >= 1000 &&
        MediaQuery.textScalerOf(context).scale(15) <= 17;
    final tabs = TabBar(
      controller: _tabController,
      isScrollable: true,
      tabAlignment: TabAlignment.start,
      labelStyle: theme.textTheme.labelLarge,
      unselectedLabelStyle: theme.textTheme.labelLarge,
      labelColor: context.appStyle.signal,
      labelPadding: EdgeInsets.zero,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      indicatorPadding: const EdgeInsets.symmetric(horizontal: 10),
      dividerColor: wide ? Colors.transparent : null,
      tabs: [
        for (final name in [
          'Latest',
          'Following',
          for (final day in days) day.substring(0, 3)
        ])
          Builder(
              builder: (context) => InteractionLayer(
                    focused: Focus.of(context).hasPrimaryFocus,
                    inset:
                        const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
                    child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Tab(text: name, height: 44)),
                  )),
      ],
    );
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        toolbarHeight: wide ? 80 : 64,
        title: _searchOpen
            ? TextField(
                controller: _searchController,
                autofocus: true,
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                    hintText: 'Search shows and episodes',
                    prefixIcon: Icon(Icons.search)),
                onChanged: (value) {
                  setState(() {
                    _searchQuery = value;
                    _isSearching = value.isNotEmpty;
                  });
                  if (_isSearching) widget.onRequestAllDays?.call();
                },
              )
            : const Text('Archive'),
        actions: [
          if (wide && !_searchOpen) SizedBox(width: 525, child: tabs),
          IconButton(
            tooltip: _searchOpen ? 'Clear search' : 'Search shows and episodes',
            icon: Icon(_searchOpen ? Icons.close : Icons.search),
            onPressed: () {
              setState(() {
                _searchOpen = !_searchOpen;
                _searchController.clear();
                _searchQuery = '';
                _isSearching = false;
              });
              if (!_searchOpen) _requestActiveTabData();
            },
          ),
          const SizedBox(width: 8),
        ],
        bottom: _searchOpen || wide ? null : tabs,
      ),
      body: Column(
        children: [
          FutureBuilder<List<ListeningProgress>>(
            key: ObjectKey(widget.storageService),
            future: _recentProgress,
            builder: (context, snapshot) {
              if (_searchOpen || MediaQuery.sizeOf(context).height < 460) {
                return const SizedBox.shrink();
              }

              final unfinished = (snapshot.data ?? const <ListeningProgress>[])
                  // The current set already has a persistent playback bar.
                  .where((p) =>
                      !p.isCompleted &&
                      p.position > Duration.zero &&
                      (widget.playerService.isLive ||
                          p.episodeId !=
                              widget.playerService.currentEpisode?.id))
                  .toList();
              if (unfinished.isEmpty) return const SizedBox.shrink();

              return _buildContinueListening(unfinished);
            },
          ),
          Expanded(
            child: _isSearching
                ? _buildSearchResults(theme)
                : _buildSchedule(days, theme),
          ),
        ],
      ),
    );
  }

  Widget _tabletArchive(ThemeData theme, List<String> days) {
    if (widget.searchOnly) {
      return Column(children: [
        Row(children: [
          Expanded(
              child: TextField(
            controller: _searchController,
            focusNode: widget.searchFocus,
            autofocus: true,
            textInputAction: TextInputAction.search,
            decoration: const InputDecoration(
                hintText: 'Search shows and episodes',
                prefixIcon: Icon(Icons.search)),
            onChanged: (value) => setState(() => _searchQuery = value.trim()),
          )),
          TextButton(
              onPressed: widget.onCloseSearch, child: const Text('Done')),
        ]),
        const SizedBox(height: 12),
        Expanded(child: _buildSearchResults(theme)),
      ]);
    }
    final tab = _tabController.index;
    final shows = tab >= _firstDayTab;
    final day = _tabletDay;
    final style = context.appStyle;
    void select(int next, String? filter) {
      setState(() {
        _tabletDay = filter;
        if (_tabController.index == next) {
          _requestActiveTabData();
        } else {
          _tabController.index = next;
        }
      });
    }

    final mac = PlatformUtils.isMacOS;
    final weekday = tab == _followingTab || days.isEmpty
        ? null
        : PopupMenuButton<String>(
            tooltip: 'Filter by weekday',
            onSelected: (value) {
              final selected = days.indexOf(value);
              select(
                  shows
                      ? _firstDayTab + (selected < 0 ? 0 : selected)
                      : _latestTab,
                  selected < 0 ? null : value);
            },
            itemBuilder: (_) => [
              for (final name in ['All days', ...days])
                CheckedPopupMenuItem(
                    value: name,
                    checked: name == (day ?? 'All days'),
                    child: Text(name))
            ],
            child: Container(
                constraints: BoxConstraints(minHeight: mac ? 34 : 44),
                padding: EdgeInsets.symmetric(horizontal: mac ? 11 : 16),
                decoration: BoxDecoration(
                    color: style.surface,
                    borderRadius: BorderRadius.circular(24)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(day ?? 'All days',
                      style: mac
                          ? theme.textTheme.titleSmall
                          : theme.textTheme.labelLarge),
                  const Icon(Icons.expand_more_rounded, size: 20),
                ])),
          );
    Widget chip(String name, bool active, VoidCallback action) => Padding(
          padding: const EdgeInsets.only(right: 9),
          child: Semantics(
              selected: active,
              child: TextButton(
                  style: TextButton.styleFrom(
                      foregroundColor:
                          active ? style.signal : style.textSecondary,
                      backgroundColor:
                          active ? style.signalSurface : style.surface,
                      minimumSize: Size(54, mac ? 38 : 44),
                      textStyle: mac ? theme.textTheme.titleSmall : null,
                      shape: const StadiumBorder(),
                      padding: EdgeInsets.symmetric(horizontal: mac ? 14 : 16)),
                  onPressed: action,
                  child: Text(name))),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            Expanded(
                child: Text(style.isShortwave ? 'ARCHIVE' : 'Archive',
                    style: mac
                        ? theme.appBarTheme.titleTextStyle
                        : style.display(size: 32))),
            if (mac && weekday != null) weekday,
            if (!mac)
              TextButton.icon(
                  icon: const Icon(Icons.history),
                  label: const Text('History'),
                  onPressed: widget.onHistory),
          ])),
      SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
          child: Row(children: [
            if (days.isNotEmpty)
              chip('Shows', shows, () => select(_firstDayTab, null)),
            chip('Latest', tab == _latestTab, () => select(_latestTab, null)),
            chip('Following', tab == _followingTab,
                () => select(_followingTab, null)),
            if (!mac && weekday != null) weekday,
          ])),
      Expanded(
          child: KeyedSubtree(
              key: ValueKey((tab, day)),
              child: tab == _latestTab
                  ? _buildLatest()
                  : tab == _followingTab
                      ? _buildFollowing(theme)
                      : day == null
                          ? _tabletShows(_index.shows.values.toList())
                          : _buildDay(day, theme))),
    ]);
  }

  Widget _tabletShows(List<Show> shows) {
    return Column(children: [
      if (widget.loadingDays.isNotEmpty)
        const LinearProgressIndicator(minHeight: 2),
      if (_hasMissingDays) ArchiveRetry(onRetry: widget.onRequestAllDays),
      Expanded(
          child: _withRefresh(
        _coverCollection(
            shows.length, (index) => _buildShowRow(shows[index], grid: true)),
        loadAllDays: true,
      )),
    ]);
  }

  Widget _buildContinueListening(List<ListeningProgress> progress) {
    final cardHeight = 22 + MediaQuery.textScalerOf(context).scale(46);
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: context.appStyle.outline)),
      ),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Text(
              context.appStyle.isShortwave
                  ? 'CONTINUE LISTENING'
                  : 'Continue listening',
              style: context.appStyle.isShortwave
                  ? context.appStyle.kicker(color: context.appStyle.signal)
                  : Theme.of(context).textTheme.titleMedium,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          SizedBox(
            height: cardHeight,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              itemCount: progress.length,
              separatorBuilder: (context, index) =>
                  const SizedBox(width: AppSpacing.xs),
              itemBuilder: (context, index) {
                final item = progress[index];
                final episode = _index.episodes[item.episodeId] ??
                    Episode(
                      name: item.episodeName,
                      show: item.showName,
                      url: item.episodeId,
                      encodedUrl: item.episodeId,
                    );
                return _ContinueListeningCard(
                  show: _index.shows[episode.show],
                  episode: episode,
                  progress: item,
                  onTap: () {
                    widget.playerService.playEpisode(episode);
                    widget.onPlayEpisode?.call();
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSchedule(List<String> days, ThemeData theme) {
    return TabBarView(
      key: ObjectKey(_tabController),
      controller: _tabController,
      children: [
        Builder(builder: (_) => _buildLatest()),
        _buildFollowing(theme),
        for (final day in days) _buildDay(day, theme),
      ],
    );
  }

  Widget _buildDay(String day, ThemeData theme) {
    final archiveDay = widget.archive[day];
    if (archiveDay == null) {
      if (widget.failedDays.contains(day)) {
        return _buildEmptyArchive(
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Could not load $day archive',
                  style: theme.textTheme.bodyLarge,
                ),
                const SizedBox(height: AppSpacing.md),
                StripAction(
                  onPressed: () => widget.onRequestDay?.call(day),
                  icon: const Icon(Icons.refresh),
                  label: 'Try again',
                ),
              ],
            ),
          ),
          activeDay: day,
        );
      }
      return const Center(
        child: SizedBox(
          width: 28,
          height: 28,
          child: CircularProgressIndicator(strokeWidth: 2.5),
        ),
      );
    }

    final shows = archiveDay.shows;
    if (shows.isEmpty) {
      return _buildEmptyArchive(
        Text('No shows on $day', style: theme.textTheme.bodyLarge),
        activeDay: day,
      );
    }

    if (!widget.tablet && context.appStyle.isShortwave) {
      return Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: 8,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  day.toUpperCase(),
                  style: context.appStyle.kicker(
                    size: 10.5,
                    color: context.appStyle.signal,
                  ),
                ),
                Text(
                  '${shows.length} ${shows.length == 1 ? 'SHOW' : 'SHOWS'}',
                  style: context.appStyle.kicker(
                    size: 10.5,
                    color: context.appStyle.textMuted,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _withRefresh(
              ListView.builder(
                physics: widget.onRefresh == null
                    ? null
                    : const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(bottom: 16),
                itemCount: shows.length,
                itemBuilder: (context, index) => _buildShowRow(shows[index]),
              ),
              activeDay: day,
            ),
          ),
        ],
      );
    }
    return _withRefresh(
        _coverCollection(
            shows.length, (index) => _buildShowRow(shows[index], grid: true)),
        activeDay: day);
  }

  /// Keep the slipcases square and reserve room for two title lines. Large
  /// type gets fewer columns rather than clipping the controls or byline.
  Widget _coverCollection(int count, Widget Function(int) item,
      {bool recordings = false}) {
    if (!widget.tablet && context.appStyle.isShortwave) {
      return ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          itemCount: count,
          itemBuilder: (_, index) => item(index));
    }
    return LayoutBuilder(builder: (context, bounds) {
      final scaler = MediaQuery.textScalerOf(context);
      final width = bounds.maxWidth;
      final minSide = 128 + (scaler.scale(15) - 15) * 7;
      final columns = widget.tablet && count > 6 && width >= minSide * 4 + 208
          ? 4
          : width >= (widget.tablet ? 490 : 560) && width >= minSide * 3 + 80
              ? 3
              : width >= minSide * 2 + 46
                  ? 2
                  : 1;
      final gap = widget.tablet
          ? 18.0
          : columns == 3
              ? (width * .077).clamp(22.0, 80.0)
              : 18.0;
      final gutter = widget.tablet
          ? 16.0
          : width < 350
              ? 14.0
              : 20.0;
      final available = width - 2 * gutter - gap * (columns - 1);
      final side = (available / columns).clamp(
          0.0,
          columns == 1
              ? 300.0
              : widget.tablet
                  ? 265.0
                  : 212.0);
      final inset = (width - side * columns - gap * (columns - 1)) / 2;
      final caption = (13 +
              scaler.scale(widget.tablet ? 17 : 15) * 2.4 +
              scaler.scale(widget.tablet ? 15 : 13) * (recordings ? 2.6 : 1.3))
          .clamp(54.0, double.infinity);
      return GridView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(inset, 18, inset, 20),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              mainAxisExtent: side + caption,
              crossAxisSpacing: gap,
              mainAxisSpacing: columns == 3 ? 18 : 12),
          itemCount: count,
          itemBuilder: (_, index) => item(index));
    });
  }

  Widget _withRefresh(
    Widget child, {
    String? activeDay,
    bool loadAllDays = false,
  }) {
    final onRefresh = widget.onRefresh;
    if (onRefresh == null) return child;
    return RefreshIndicator(
      onRefresh: () => onRefresh(
        activeDay: activeDay,
        loadAllDays: loadAllDays,
      ),
      child: child,
    );
  }

  Widget _buildEmptyArchive(
    Widget child, {
    String? activeDay,
    bool loadAllDays = false,
  }) {
    final content = Center(child: child);
    if (widget.onRefresh == null) return content;

    return _withRefresh(
      CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverFillRemaining(hasScrollBody: false, child: content),
        ],
      ),
      activeDay: activeDay,
      loadAllDays: loadAllDays,
    );
  }

  Widget _buildLatest() {
    final day = _tabletDay;
    final episodes = !widget.tablet || day == null
        ? _index.latest
        : ((_index.archive[day]?.shows.expand((s) => s.episodes).toList() ??
            <Episode>[])
          ..sort(Episode.newestFirst));
    final loading = widget.loadingDays.isNotEmpty;
    if (episodes.isEmpty) {
      if (loading) return const Center(child: CircularProgressIndicator());
      if (_hasMissingDays) {
        return ArchiveRetry(onRetry: widget.onRequestAllDays, empty: true);
      }
      return _buildEmptyArchive(const Text('No recorded sets yet'),
          loadAllDays: true);
    }
    return Column(children: [
      if (loading) const LinearProgressIndicator(minHeight: 2),
      if (_hasMissingDays) ArchiveRetry(onRetry: widget.onRequestAllDays),
      Expanded(
          child: _withRefresh(
        _coverCollection(episodes.length, (index) {
          final episode = episodes[index];
          final show = _index.shows[episode.show] ??
              Show(name: episode.show, episodes: [episode]);
          return ShowListItem(
            storageService: widget.storageService,
            key: ValueKey(episode.id),
            show: show,
            recording: episode,
            grid: widget.tablet || !context.appStyle.isShortwave,
            tablet: widget.tablet,
            onTap: () => _openShow(show),
            playback: EpisodePlayButton(
                player: widget.playerService,
                episode: episode,
                show: show,
                outlined: widget.tablet || !context.appStyle.isShortwave),
          );
        }, recordings: true),
        loadAllDays: true,
      )),
    ]);
  }

  Widget _buildFollowing(ThemeData theme) {
    final shows = <String, Show>{};
    final episodes = <String, Episode>{};
    for (final show in _index.shows.values) {
      if (!widget.storageService.isShowFollowedSync(show.id)) continue;
      shows[show.id] = show;
      if (widget.tablet) continue;
      for (final episode in show.episodes) {
        episodes[episode.id] = episode;
      }
    }
    final isLoadingMore = widget.loadingDays.isNotEmpty;
    if (shows.isEmpty) {
      if (_hasMissingDays) {
        return ArchiveRetry(onRetry: widget.onRequestAllDays, empty: true);
      }
      if (isLoadingMore) {
        return const Center(
          child: SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
        );
      }
      return _buildEmptyArchive(
        Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.podcasts_rounded, color: context.appStyle.signal),
              const SizedBox(height: AppSpacing.sm),
              Text('No followed shows yet', style: theme.textTheme.titleMedium),
              const SizedBox(height: AppSpacing.xs),
              Text(
                widget.tablet
                    ? 'Tap + on any show to follow it here.'
                    : 'Tap + on any show to see its latest episodes here.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium,
              ),
            ],
          ),
        ),
        loadAllDays: true,
      );
    }

    final followedShows = shows.values.toList();
    if (widget.tablet) return _tabletShows(followedShows);
    final selected = shows[_selectedShowId];
    final headerCount = selected == null ? 2 : 1;
    final latestEpisodes = selected?.episodes ??
        (episodes.values.toList()..sort(Episode.newestFirst));
    return Column(
      children: [
        if (_hasMissingDays) ArchiveRetry(onRetry: widget.onRequestAllDays),
        if (isLoadingMore) const LinearProgressIndicator(minHeight: 2),
        Expanded(
          child: _withRefresh(
            ListView.builder(
              physics: widget.onRefresh == null
                  ? null
                  : const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              itemCount: latestEpisodes.length + headerCount,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return ShowArtworkFilter(
                    heading: 'FOLLOWED SHOWS',
                    shows: followedShows,
                    selectedId: selected?.id,
                    onChanged: (id) => setState(() => _selectedShowId = id),
                    onOpen: _openShow,
                  );
                }
                if (selected == null && index == 1) {
                  return _buildSectionHeader('LATEST FROM YOUR SHOWS');
                }
                return _buildEpisodeRow(latestEpisodes[index - headerCount],
                    feed: true);
              },
            ),
            loadAllDays: true,
          ),
        ),
      ],
    );
  }

  Widget _buildSearchResults(ThemeData theme) {
    final query = _searchQuery.toLowerCase();
    final shows = [
      for (final show in _index.shows.values)
        if (show.name.toLowerCase().contains(query))
          MapEntry(_index.days[show.id]!.join(', '), show),
    ];
    final episodes = widget.searchOnly && query.isEmpty
        ? <Episode>[]
        : _index.episodes.values
            .where(
              (episode) =>
                  episode.name.toLowerCase().contains(query) ||
                  episode.title.toLowerCase().contains(query),
            )
            .toList()
      ..sort(Episode.newestFirst);
    final isLoadingMore = widget.loadingDays.isNotEmpty;
    if (shows.isEmpty && episodes.isEmpty) {
      if (_hasMissingDays) {
        return ArchiveRetry(onRetry: widget.onRequestAllDays, empty: true);
      }
      if (isLoadingMore) {
        return const Center(
          child: SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
        );
      }
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Text(
            'No shows or episodes match "$_searchQuery"',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge,
          ),
        ),
      );
    }

    return Column(
      children: [
        if (_hasMissingDays) ArchiveRetry(onRetry: widget.onRequestAllDays),
        if (isLoadingMore) const LinearProgressIndicator(minHeight: 2),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            itemCount: shows.length + episodes.length + 2,
            itemBuilder: (context, index) {
              if (index == 0) {
                return _buildSectionHeader('SHOWS', count: shows.length);
              }
              if (index <= shows.length) {
                final entry = shows[index - 1];
                return _buildShowRow(entry.value, dayLabel: entry.key);
              }
              if (index == shows.length + 1) {
                return _buildSectionHeader('EPISODES', count: episodes.length);
              }
              return _buildEpisodeRow(episodes[index - shows.length - 2]);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSectionHeader(String label, {int? count}) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: context.appStyle.surface,
        border: Border(bottom: BorderSide(color: context.appStyle.outline)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: context.appStyle.kicker(color: context.appStyle.signal)),
          if (count != null)
            Text(
              '$count',
              style: context.appStyle.kicker(color: context.appStyle.textMuted),
            ),
        ],
      ),
    );
  }

  Widget _buildEpisodeRow(Episode episode, {bool feed = false}) {
    return EpisodeListItem(
      key: ValueKey(episode.id),
      episode: episode,
      show: _index.shows[episode.show],
      playerService: widget.playerService,
      storageService: widget.storageService,
      onOpenPlayer: widget.onPlayEpisode,
      showShowName: true,
      feed: feed,
    );
  }

  Widget _buildShowRow(Show show, {String? dayLabel, bool grid = false}) {
    final latest = _index.shows[show.id] ?? show;
    return ShowListItem(
      storageService: widget.storageService,
      show: latest,
      grid: grid,
      tablet: widget.tablet,
      playback: (widget.tablet && grid) || latest.episodes.isEmpty
          ? null
          : EpisodePlayButton(
              player: widget.playerService,
              episode: latest.episodes.first,
              show: latest,
              outlined: grid,
              latest: true),
      dayLabel: dayLabel,
      isFollowed: widget.storageService.isShowFollowedSync(show.id),
      onToggleFollow: () => widget.storageService.toggleFollowShow(show.id),
      onTap: () => _openShow(show),
    );
  }

  void _openShow(Show show) {
    show = _index.shows[show.id] ?? show;
    if (widget.onOpenShow != null) {
      widget.onOpenShow!(show);
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ShowDetailScreen(
          show: show,
          playerService: widget.playerService,
          storageService: widget.storageService,
          onPlayEpisode: widget.onPlayEpisode,
        ),
      ),
    );
  }
}

class _ContinueListeningCard extends StatelessWidget {
  final Show? show;
  const _ContinueListeningCard({
    required this.show,
    required this.episode,
    required this.progress,
    required this.onTap,
  });

  final Episode episode;
  final ListeningProgress progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final progressLabel = (progress.duration ?? Duration.zero) > Duration.zero
        ? '${progress.formattedPosition} / ${progress.formattedDuration}'
        : progress.formattedPosition;

    return SizedBox(
      width: (MediaQuery.sizeOf(context).width - 32).clamp(220.0, 330.0),
      child: Material(
        color: context.appStyle.surface,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: AppInkWell(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          onTap: onTap,
          child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(children: [
                PlayerHeroCover(
                    name: episode.show, episode: episode, show: show, size: 46),
                const SizedBox(width: 12),
                Expanded(
                    child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(episode.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleMedium),
                      Text(progressLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall),
                      const SizedBox(height: 6),
                      LinearProgressIndicator(
                          value: progress.progressPercentage,
                          minHeight: 3,
                          color: context.appStyle.signal,
                          backgroundColor: context.appStyle.outline),
                    ])),
                const SizedBox(width: 12),
                Icon(Icons.play_arrow_rounded,
                    color: context.appStyle.signal, size: 26),
              ])),
        ),
      ),
    );
  }
}
