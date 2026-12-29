import 'package:flutter/material.dart';

import '../models/episode.dart';
import '../models/show.dart';
import '../services/audio_player_service.dart';
import '../services/storage_service.dart';
import '../ui/player/player_hero_cover.dart';
import '../ui/theme/app_theme_tokens.dart';
import '../utils/platform_utils.dart';
import '../widgets/action_strip.dart';
import '../widgets/episode_list_item.dart';
import '../widgets/readable_width.dart';
import '../widgets/show_list_item.dart';

class ShowDetailScreen extends StatefulWidget {
  final Show show;
  final AudioPlayerService playerService;
  final StorageService storageService;
  final VoidCallback? onPlayEpisode;
  final VoidCallback? onBack;
  const ShowDetailScreen({
    super.key,
    required this.show,
    required this.playerService,
    required this.storageService,
    this.onPlayEpisode,
    this.onBack,
  });

  @override
  State<ShowDetailScreen> createState() => _ShowDetailScreenState();
}

class _ShowDetailScreenState extends State<ShowDetailScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Episode> _filterEpisodes(List<Episode> episodes) {
    if (_searchQuery.isEmpty) return episodes;
    return episodes
        .where(
          (episode) =>
              episode.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
              episode.show.toLowerCase().contains(_searchQuery.toLowerCase()),
        )
        .toList();
  }

  Future<void> _playLatest() async {
    if (widget.show.episodes.isEmpty) return;
    final latest = widget.show.episodes.first;
    await widget.playerService.playEpisode(
      latest,
      showEpisodes: widget.show.episodes,
    );
    if (!mounted || widget.onBack != null) return;
    if (ModalRoute.of(context)?.isCurrent == true) {
      Navigator.pop(context);
      widget.onPlayEpisode?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final filteredEpisodes = _filterEpisodes(widget.show.episodes);

    final episodeCount = widget.show.episodes.length;
    final inline = widget.onBack != null;
    final parts = widget.show.name.split(' - ');
    final splitHost = inline && parts.length == 2;

    return ColoredBox(
      color: inline ? Colors.transparent : context.appStyle.background,
      child: ReadableWidth(
        child: Scaffold(
          appBar: AppBar(
            leading: widget.onBack == null
                ? null
                : BackButton(onPressed: widget.onBack),
            title: !inline
                ? null
                : Text(
                    context.appStyle.isShortwave ? 'RECORDINGS' : 'Recordings',
                    style: context.appStyle.display(size: 26)),
          ),
          body: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                  child: Container(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                decoration: BoxDecoration(
                  color:
                      inline ? Colors.transparent : context.appStyle.background,
                  border: Border(
                      bottom: BorderSide(color: context.appStyle.outline)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        PlayerHeroCover(
                            name: widget.show.name,
                            size: inline
                                ? (PlatformUtils.isMacOS ? 88 : 114)
                                : 74),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                splitHost ? parts.first : widget.show.name,
                                style: theme.textTheme.displaySmall,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                [
                                  if (splitHost) parts.last,
                                  '$episodeCount ${episodeCount == 1 ? 'episode' : 'episodes'}'
                                ].join('  ·  '),
                                style: theme.textTheme.bodyMedium,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    ActionStrip(children: [
                      if (widget.show.episodes.isNotEmpty)
                        StripAction(
                          onPressed: _playLatest,
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: 'Play latest',
                          color: context.appStyle.signal,
                        ),
                      ValueListenableBuilder<int>(
                        valueListenable:
                            widget.storageService.followedShowsListenable,
                        builder: (context, version, _) => FollowShowButton(
                          isFollowed: widget.storageService
                              .isShowFollowedSync(widget.show.id),
                          onPressed: () => widget.storageService
                              .toggleFollowShow(widget.show.id),
                        ),
                      ),
                    ]),
                    const SizedBox(height: AppSpacing.sm),
                    TextField(
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText: 'Search episodes',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear),
                                tooltip: 'Clear search',
                                onPressed: () {
                                  setState(() {
                                    _searchController.clear();
                                    _searchQuery = '';
                                  });
                                },
                              )
                            : null,
                      ),
                      onChanged: (value) {
                        setState(() {
                          _searchQuery = value;
                        });
                      },
                    ),
                  ],
                ),
              )),
              if (filteredEpisodes.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                      child: Text('No episodes match "$_searchQuery"',
                          style: theme.textTheme.bodyLarge)),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.only(bottom: 16),
                  sliver: SliverList.builder(
                    itemCount: filteredEpisodes.length,
                    itemBuilder: (context, index) {
                      final episode = filteredEpisodes[index];
                      return EpisodeListItem(
                        key: ValueKey(episode.id),
                        episode: episode,
                        show: widget.show,
                        showShowName: false,
                        playerService: widget.playerService,
                        storageService: widget.storageService,
                        onOpenPlayer: widget.onBack != null
                            ? null
                            : () {
                                if (ModalRoute.of(context)?.isCurrent != true) {
                                  return;
                                }
                                Navigator.pop(context);
                                widget.onPlayEpisode?.call();
                              },
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
