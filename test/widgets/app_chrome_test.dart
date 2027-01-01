import 'dart:async';

import 'package:bassdrive_radio/main.dart';
import 'package:bassdrive_radio/models/app_design.dart';
import 'package:bassdrive_radio/services/archive_controller.dart';
import 'package:bassdrive_radio/ui/player/record_jacket.dart';
import 'package:bassdrive_radio/ui/theme/app_theme_tokens.dart';
import 'package:bassdrive_radio/widgets/sunset_landscape.dart';
import 'package:bassdrive_radio/models/api_response.dart';
import 'package:bassdrive_radio/models/episode.dart';
import 'package:bassdrive_radio/models/archive_day.dart';
import 'package:bassdrive_radio/models/listening_progress.dart';
import 'package:bassdrive_radio/models/scheduled_show.dart';
import 'package:bassdrive_radio/models/show.dart';
import 'package:bassdrive_radio/screens/show_detail_screen.dart';
import 'package:bassdrive_radio/screens/favourites_screen.dart';
import 'package:bassdrive_radio/screens/tablet_radio.dart';
import 'package:bassdrive_radio/screens/listening_stats_screen.dart';
import 'package:bassdrive_radio/widgets/full_player.dart';
import 'package:bassdrive_radio/services/api_service.dart';
import 'package:bassdrive_radio/services/audio_player_service.dart';
import 'package:bassdrive_radio/services/download_service.dart';
import 'package:bassdrive_radio/services/storage_service.dart';
import 'package:bassdrive_radio/services/sync/sync_record.dart';
import 'package:bassdrive_radio/ui/player/horizon_painter.dart';
import 'package:bassdrive_radio/ui/player/player_hero_cover.dart';
import 'package:bassdrive_radio/ui/player/show_art.dart';
import 'package:bassdrive_radio/ui/player/station_wordmark.dart';
import 'package:bassdrive_radio/ui/player/tablet_player.dart';
import 'package:bassdrive_radio/utils/platform_utils.dart';
import 'package:bassdrive_radio/utils/theme.dart';
import 'package:bassdrive_radio/utils/app_safe_area.dart';
import 'package:bassdrive_radio/widgets/adaptive_navigation.dart';
import 'package:bassdrive_radio/widgets/episode_list_item.dart';
import 'package:bassdrive_radio/widgets/mini_player.dart';
import 'package:bassdrive_radio/widgets/player_transport.dart';
import 'package:bassdrive_radio/widgets/show_list_item.dart';
import 'package:bassdrive_radio/widgets/tablet_layout.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart' as audio;
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_player_queue.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService().initialize();
  });

  group('iPad and Mac', () {
    setUpAll(AppStyle.loadFonts);

    final now = DateTime(2026, 12, 28, 8);
    final data = _archiveResponse({
      'Monday': 'The Prague Connection - Blofeld',
      'Tuesday': 'Translation Sound - Rogue State'
    }).withSchedule([
      ScheduledShow(
          name: 'The Prague Connection',
          start: now.subtract(const Duration(hours: 1)),
          end: now.add(const Duration(hours: 1)),
          location: 'Prague, Czechia'),
      ScheduledShow(
          name: 'Translation Sound',
          start: now.add(const Duration(hours: 1)),
          end: now.add(const Duration(hours: 3)),
          location: 'London, UK'),
    ]);

    Future<_FakeAudioPlayerService> mount(WidgetTester tester,
        {AppStyle style = AppStyle.jacket,
        ApiService? api,
        bool live = true,
        Size size = const Size(1194, 834)}) async {
      final mac = defaultTargetPlatform == TargetPlatform.macOS;
      PlatformUtils.debugIsDesktopOverride = mac;
      addTearDown(() => PlatformUtils.debugIsDesktopOverride = null);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      tester.view.padding = mac
          ? const FakeViewPadding(top: 28)
          : const FakeViewPadding(top: 24, bottom: 20);
      addTearDown(tester.view.reset);
      final player = _FakeAudioPlayerService()
        ..isLive = live
        ..playbackState = live ? PlayerState.playing : PlayerState.idle;
      await tester.pumpWidget(MaterialApp(
          theme: AppTheme.forStyle(style),
          home: HomeScreen(
              apiService: api ?? _RefreshApiService(data, data),
              playerService: player,
              storageService: StorageService(),
              now: () => now)));
      await tester.pumpAndSettle();
      return player;
    }

    Future<void> tap(WidgetTester tester, Finder target) async {
      await tester.tap(target);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    for (final style in [AppStyle.jacket, AppStyle.shortwave]) {
      testWidgets(
          '${style.design.name} keeps playback beside the library and above it after rotation',
          (tester) async {
        final player = await mount(tester, style: style);
        final deck = find.byType(TabletPlayer);
        final library = find.byType(TabletRadio);
        final full = tester.state(find.byType(FullPlayer));
        expect(
            tester.getRect(deck).right, lessThan(tester.getRect(library).left));
        expect(find.byType(MiniPlayer), findsNothing);
        expect(find.byType(RecordJacket),
            style.isShortwave ? findsNothing : findsOneWidget);
        expect(find.text('Full schedule'), findsOneWidget);
        await tap(tester, find.byTooltip('Open show archive'));
        expect(find.byType(ShowDetailScreen), findsOneWidget);
        await tap(tester, find.text('Play latest'));
        expect(player.currentEpisode,
            same(data.archive['Monday']!.shows.first.episodes.first));
        expect(player.episodeStarts, 1);
        expect(find.byType(ShowDetailScreen), findsOneWidget);
        expect(find.byType(Slider), findsOneWidget);
        await tap(tester, find.byTooltip('Forward 10 seconds'));
        expect(player.skips, [const Duration(seconds: 10)]);
        await tester.enterText(find.byType(TextField), 'Prague');
        await tester.pump();
        tester.view.physicalSize = const Size(834, 1194);
        await tester.pumpAndSettle();
        expect(find.text('Prague'), findsOneWidget);
        expect(tester.getRect(deck).bottom,
            lessThan(tester.getRect(find.byType(ShowDetailScreen)).top));
        expect(tester.state(find.byType(FullPlayer)), same(full));
        tester.view.physicalSize = const Size(586, 834);
        await tester.pumpAndSettle();
        expect(
            tester.widget<TabletPlayer>(deck).mode, TabletPlayerMode.compact);
        expect(find.text('Prague'), findsOneWidget);
        await tap(tester, find.bySemanticsLabel('Pause'));
        expect(player.playPauseCalls, 1);
        await tap(tester, find.text('Back to live'));
        expect(player.liveStarts, [data.live]);
        expect(find.byType(ShowDetailScreen), findsOneWidget);
        await tap(tester, find.byType(BackButton));
        expect(library, findsOneWidget);
        expect(tester.widget<TabletPlayer>(deck).mode, TabletPlayerMode.across);
        expect(player.episodeStarts, 1);
      }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
    }

    testWidgets('browser, queue, schedule and search stay in the library',
        (tester) async {
      final player = await mount(tester);
      await tap(tester, find.text('Full schedule'));
      expect(find.text('Broadcast schedule'), findsOneWidget);
      await tap(tester, find.byTooltip('Close'));
      await tap(tester, find.text('Translation Sound').first);
      expect(find.byType(ShowDetailScreen), findsOneWidget);
      await tap(tester, find.byType(BackButton));
      await tap(tester, find.text('Archive').first);
      expect(find.byType(ShowListItem), findsOneWidget);
      await tap(tester, find.byTooltip('Filter by weekday'));
      await tap(
          tester, find.widgetWithText(CheckedPopupMenuItem<String>, 'Tuesday'));
      expect(tester.widget<ShowListItem>(find.byType(ShowListItem)).show.id,
          'Translation Sound - Rogue State');
      await tap(tester, find.byTooltip('Follow show'));
      await tap(tester, find.text('Following'));
      expect(find.byTooltip('Unfollow show'), findsOneWidget);
      await tap(tester, find.byTooltip('Search shows and episodes'));
      await tester.enterText(find.byType(TextField), 'Prague');
      await tester.pumpAndSettle();
      await tap(tester, find.byType(ShowListItem));
      expect(find.byType(ShowDetailScreen), findsOneWidget);
      await tap(tester, find.byType(BackButton));
      expect(find.text('Prague'), findsOneWidget);
      await tap(tester, find.text('Done'));
      expect(find.byTooltip('Unfollow show'), findsOneWidget);
      await tap(tester, find.text('Latest'));
      expect(find.byType(ShowListItem), findsNWidgets(2));
      await tap(tester, find.byTooltip('Up Next'));
      expect(find.byType(EpisodeQueue), findsOneWidget);
      await tap(tester, find.byTooltip('Close queue'));
      await tap(tester, find.text('Favourites').first);
      expect(find.text('No favourites yet'), findsOneWidget);
      await tap(tester, find.text('Downloads').first);
      expect(find.text('No Downloads'), findsOneWidget);
      await tap(tester, find.byTooltip('Player options'));
      await tap(tester, find.text('Saved moments'));
      expect(find.byType(TabletPlayer), findsOneWidget);
      await tap(tester, find.text('Done'));
      expect(find.text('No Downloads'), findsOneWidget);
      expect(player.episodeStarts, 0);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets(
        'recent sets react to saved progress and omit played or current recordings',
        (tester) async {
      final player = await mount(tester);
      final storage = StorageService();
      final episode = data.archive['Tuesday']!.shows.first.episodes.first;
      expect(find.text('Monday shows'), findsOneWidget);
      await storage.saveProgress(_progressFor(episode, now));
      await tester.pumpAndSettle();
      expect(find.text('Continue listening'), findsOneWidget);
      await tap(tester, find.text('See all'));
      expect(find.byType(EpisodeListItem), findsOneWidget);
      await tap(tester, find.text('Done'));
      // The service restores the stored position before reporting playback.
      player.emitPosition(const Duration(minutes: 12));
      await tap(tester, find.text('46m left'));
      expect(player.currentEpisode?.id, episode.id);
      expect(find.text('Continue listening'), findsNothing);
      await tap(tester, find.text('Back to live'));
      expect(find.text('Continue listening'), findsOneWidget);
      await storage.markEpisodeCompleted(episode.id);
      await tester.pumpAndSettle();
      expect(find.text('Continue listening'), findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets(
        'loads one day for discovery and resolves the full show on demand',
        (tester) async {
      final api = _V2ProgressiveApiService(updated: now, days: data.archive);
      await mount(tester, api: api);
      expect(api.dayFetchCalls, ['Monday']);
      await tap(tester, find.text('The Prague Connection').first);
      expect(api.dayFetchCalls, ['Monday', 'Tuesday']);
      expect(find.byType(ShowDetailScreen), findsOneWidget);
      expect(find.byType(TabletPlayer), findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets(
        'resizing and the keyboard leave the library usable with larger text',
        (tester) async {
      final player = await mount(tester);
      await tap(tester, find.text('Downloads').first);
      await tap(tester, find.text('Favourites').first);
      await tap(tester, find.text('Archive').first);
      await tap(tester, find.byType(ShowListItem));
      await tap(tester, find.text('Play latest'));
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      for (final (width, height, scale) in [
        (1024, 768, 1.1),
        (744, 1133, 1.1),
        (520, 700, 1.4),
        (980, 600, 1.4),
        (1366, 1024, 1.6),
        (834, 1194, 1.6),
      ]) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        tester.view.physicalSize = Size(width.toDouble(), height.toDouble());
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'at $width x $height');
        expect(find.byType(ShowDetailScreen), findsOneWidget);
        expect(find.bySemanticsLabel('Pause'), findsOneWidget);
      }
      tester.view.viewInsets = const FakeViewPadding(bottom: 360);
      await tap(tester, find.byTooltip('Search shows and episodes'));
      await tester.enterText(find.byType(TextField), 'Prague');
      await tester.pumpAndSettle();
      expect(find.byType(ShowListItem), findsOneWidget);
      expect(player.episodeStarts, 1);
      expect(
          tester.getRect(find.byType(TextField)).bottom, lessThan(1194 - 360));
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets(
        'empty libraries fit a short window and the navigation scales down',
        (tester) async {
      await mount(tester);
      await tap(tester, find.text('Downloads').first);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      for (final (width, height, scale) in [
        (994, 768, 1.12),
        (773, 1024, 1.12),
        (553, 834, 1.12),
        (520, 640, 1.45),
        (977, 529, 1.6),
      ]) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        tester.view.physicalSize = Size(width.toDouble(), height.toDouble());
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'at $width x $height');
      }
      await tap(
          tester,
          find
              .descendant(
                  of: find.byType(TabletLayout),
                  matching: find.byIcon(Icons.favorite_outline))
              .first);
      expect(find.text('No favourites yet'), findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets(
        'a first launch can tune live from the library without starting audio on its own',
        (tester) async {
      final player = await mount(tester, live: false);
      expect(player.liveStarts, isEmpty);
      expect(find.text('Monday shows'), findsOneWidget);
      await tap(tester, find.text('Archive').first);
      await tap(tester, find.bySemanticsLabel('Play'));
      expect(player.liveStarts, [data.live]);
      expect(find.byType(ShowListItem), findsOneWidget);
      expect(find.byType(MiniPlayer), findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets(
        'a saved recording and the queue use the same persistent player',
        (tester) async {
      final episode = data.archive['Monday']!.shows.first.episodes.first;
      final queued = data.archive['Tuesday']!.shows.first.episodes.first;
      final player = await mount(tester);
      await tap(tester, find.byTooltip('Open show archive'));
      await tap(tester, find.text('Play latest'));
      await tap(
          tester,
          find.descendant(
              of: find.byType(TabletPlayer),
              matching: find.byTooltip('Add to favourites')));
      await tap(tester, find.text('Favourites').first);
      final saved = find.byType(EpisodeListItem);
      expect(tester.widget<EpisodeListItem>(saved).episode.id, episode.id);
      await tap(tester,
          find.descendant(of: saved, matching: find.byType(PlayerHeroCover)));
      expect(player.playPauseCalls, 1);
      expect(player.episodeStarts, 1);
      player.addToQueue(queued);
      await tester.pumpAndSettle();
      await tap(tester, find.byTooltip('Up Next'));
      final art = find.descendant(
          of: find.byType(EpisodeQueue),
          matching: find.byType(PlayerHeroCover));
      expect(tester.widget<PlayerHeroCover>(art).episode, same(queued));
      await tap(tester, find.text(queued.title));
      expect(player.currentEpisode, same(queued));
      expect(player.queue, isEmpty);
      await tap(tester, find.byTooltip('Close queue'));
      expect(saved, findsOneWidget);
      expect(player.episodeStarts, 2);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('a phone in either orientation keeps mobile navigation',
        (tester) async {
      await mount(tester, size: const Size(440, 956));
      for (final size in [
        const Size(440, 956),
        const Size(956, 440),
        const Size(390, 834)
      ]) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        expect(find.byType(AdaptiveNavigation), findsOneWidget);
        expect(find.byType(TabletLayout), findsNothing);
      }
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    for (final style in [AppStyle.jacket, AppStyle.shortwave]) {
      testWidgets(
          'macOS ${style.design.name} keeps the show, transport and volume through resizing',
          (tester) async {
        final player = await mount(tester, style: style);
        final deck = find.byType(TabletPlayer);
        final full = tester.state(find.byType(FullPlayer));
        final divider = find.bySemanticsLabel('Player width');
        final width = tester.getSize(deck).width;
        expect(tester.getRect(deck).right,
            lessThan(tester.getRect(find.byType(TabletRadio)).left));
        expect(tester.getTopLeft(deck).dy, 28);
        expect(find.byType(MiniPlayer), findsNothing);
        await tester.drag(divider, const Offset(-85, 0));
        await tester.pumpAndSettle();
        expect(tester.getSize(deck).width, lessThan(width - 40));
        await tester.tap(divider);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(divider);
        await tester.pumpAndSettle();
        expect(tester.getSize(deck).width, width);
        await tap(tester, find.byTooltip('Collapse sidebar'));
        expect(tester.getSize(deck).width, greaterThan(width));
        await tap(tester, find.byTooltip('Expand sidebar'));
        await tap(tester, find.byTooltip('Mute'));
        expect(player.isMuted, isTrue);
        await tap(tester, find.byTooltip('Unmute'));
        await tap(tester, find.byType(Slider));
        expect(player.volume, closeTo(.5, .05));
        await tap(tester, find.byTooltip('Open show archive'));
        await tap(tester, find.text('Play latest'));
        await tap(tester, find.byTooltip('Forward 10 seconds'));
        expect(player.skips, [const Duration(seconds: 10)]);
        await tester.enterText(find.byType(TextField), 'Prague');
        for (final size in [
          const Size(1024, 700),
          const Size(800, 600),
          const Size(570, 680),
          const Size(400, 560),
          const Size(1240, 780)
        ]) {
          tester.view.physicalSize = size;
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(tester.state(find.byType(FullPlayer)), same(full));
          expect(find.byType(ShowDetailScreen), findsOneWidget);
          expect(find.text('Prague'), findsOneWidget);
          expect(find.byType(Slider), findsNWidgets(2));
          expect(find.byTooltip('Mute').hitTestable(), findsOneWidget);
          expect(
              tester.widget<TabletPlayer>(deck).mode,
              size.width < 790
                  ? TabletPlayerMode.compact
                  : TabletPlayerMode.side);
        }
        expect(player.episodeStarts, 1);
        await tap(tester, find.text('Back to live'));
        expect(player.liveStarts, [data.live]);
        expect(find.byType(ShowDetailScreen), findsOneWidget);
      }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
    }

    testWidgets(
        'macOS keyboard and menu commands respect text input and dialogs',
        (tester) async {
      final player = await mount(tester);
      Future<void> command(LogicalKeyboardKey key) async {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
        await tester.sendKeyEvent(key);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
        await tester.pumpAndSettle();
      }

      Future<void> menu(String name) async {
        await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
            'io.maido.bassdrive/library',
            const StandardMethodCodec().encodeMethodCall(MethodCall(name)),
            null);
        await tester.pumpAndSettle();
      }

      await command(LogicalKeyboardKey.digit2);
      expect(find.byType(ShowListItem), findsOneWidget);
      await command(LogicalKeyboardKey.keyF);
      expect(
          tester
              .widget<EditableText>(find.byType(EditableText))
              .focusNode
              .hasFocus,
          isTrue);
      await tester.enterText(find.byType(TextField), 'Prague');
      await tester.sendKeyEvent(LogicalKeyboardKey.keyM);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(player.playPauseCalls, 0);
      expect(player.isMuted, isFalse);
      await tap(tester, find.byType(ShowListItem));
      await command(LogicalKeyboardKey.bracketLeft);
      expect(find.text('Prague'), findsOneWidget);
      await menu('search');
      expect(
          tester
              .widget<EditableText>(find.byType(EditableText))
              .focusNode
              .hasFocus,
          isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byTooltip('Filter by weekday'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      expect(player.playPauseCalls, 1);
      await menu('settings');
      expect(find.byType(Dialog), findsOneWidget);
      await command(LogicalKeyboardKey.keyF);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyM);
      expect(player.isMuted, isFalse);
      expect(find.text('Search shows and episodes'), findsNothing);
      await tap(tester, find.byType(CloseButton));
      await tap(tester, find.byTooltip('Player options'));
      await tap(tester, find.text('Sleep timer'));
      expect(find.byType(Dialog), findsOneWidget);
      await tap(tester, find.byType(CloseButton));
      expect(find.byType(Dialog), findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

    testWidgets('macOS supports larger text and a long broadcast name',
        (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final player = await mount(tester, size: const Size(800, 560));
      player.emitIcyTitle(
          'The Worldwide Drum and Bass Showcase - A very long host name');
      await tester.pumpAndSettle();
      await tap(tester, find.byTooltip('Archive  ⌘2'));
      tester.view.physicalSize = const Size(400, 560);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tap(tester, find.byTooltip('Filter by weekday'));
      await tap(
          tester, find.widgetWithText(CheckedPopupMenuItem<String>, 'Tuesday'));
      await tap(tester, find.byType(ShowListItem));
      expect(find.byType(ShowDetailScreen), findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

    testWidgets('macOS compact window has usable filters and sidebar actions',
        (tester) async {
      await mount(tester, size: const Size(400, 560));
      await tap(tester, find.byTooltip('Archive  ⌘2'));
      await tap(tester, find.byTooltip('Filter by weekday'));
      await tap(
          tester, find.widgetWithText(CheckedPopupMenuItem<String>, 'Tuesday'));
      await tap(tester, find.byType(ShowListItem));
      await tap(tester, find.text('Play latest'));
      await tap(
          tester,
          find.descendant(
              of: find.byType(TabletPlayer),
              matching: find.byTooltip('Add to favourites')));
      await tap(tester, find.byTooltip('Favourites  ⌘3'));
      await tap(tester, find.byTooltip('Sort favourites'));
      await tap(tester,
          find.widgetWithText(CheckedPopupMenuItem<SortOption>, 'Oldest'));
      expect(find.text('Oldest'), findsOneWidget);
      await tap(tester, find.byTooltip('Up Next'));
      expect(find.byType(EpisodeQueue), findsOneWidget);
      await tap(tester, find.byTooltip('Schedule'));
      expect(find.text('Broadcast schedule'), findsOneWidget);
      await tap(tester, find.byTooltip('Radio  ⌘1'));
      await tap(tester, find.text('Back to live'));
      expect(find.byType(TabletRadio), findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
  });

  group('paired designs', () {
    setUpAll(AppStyle.loadFonts);
    const channel = MethodChannel('io.maido.bassdrive/appIcon');
    final icons = <String>[];
    var allowIcon = true;
    final storage = StorageService();

    setUp(() {
      icons.clear();
      allowIcon = true;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'setIcon');
        icons.add(call.arguments as String);
        return allowIcon;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    });

    Future<_FakeAudioPlayerService> pumpApp(WidgetTester tester,
        {bool desktop = false}) async {
      PlatformUtils.debugIsDesktopOverride = desktop;
      addTearDown(() => PlatformUtils.debugIsDesktopOverride = null);
      tester.view.physicalSize =
          desktop ? const Size(1280, 800) : const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final data = _archiveResponse({'Monday': 'Saved show'});
      final archive = ArchiveController(
          api: _RefreshApiService(data, data), storage: storage);
      await archive.load();
      final player = _FakeAudioPlayerService()
        ..currentEpisode = data.archive['Monday']!.shows.first.episodes.first
        ..playbackState = PlayerState.playing
        ..duration = const Duration(hours: 2)
        ..emitPosition(const Duration(minutes: 27));
      await tester
          .pumpWidget(BassDriveApp(playerService: player, archive: archive));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pump();
      return player;
    }

    Future<void> tap(WidgetTester tester, Finder finder) async {
      await tester.tap(finder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pump();
    }

    testWidgets('App title uses the station name', (tester) async {
      await pumpApp(tester);
      expect(tester.widget<MaterialApp>(find.byType(MaterialApp)).title,
          'BassDrive Radio');
    });

    testWidgets(
        'iOS Settings reveals the new player without restarting playback',
        (tester) async {
      final player = await pumpApp(tester);
      final home = tester.state(find.byType(HomeScreen));
      expect(find.byType(RecordJacket), findsOneWidget);
      await tap(tester, find.byTooltip('Player options'));
      await tap(tester, find.text('Settings'));
      expect(find.text('Theme and app icon'), findsOneWidget);
      await tap(tester, find.text('Shortwave'));
      expect(storage.design, AppDesign.shortwave);
      expect(icons, ['shortwave']);
      expect(find.text('Settings'), findsNothing);
      expect(find.byType(RecordJacket), findsNothing);
      expect(find.byType(SunsetLandscape), findsOneWidget);
      expect(find.text('FROM ARCHIVE'), findsOneWidget);
      await tap(tester, find.byTooltip('Player options'));
      await tap(tester, find.text('Settings'));
      await tap(tester, find.text('Jacket'));
      expect(icons, ['shortwave', 'jacket']);
      expect(find.text('Settings'), findsNothing);
      expect(find.byType(RecordJacket), findsOneWidget);
      expect(tester.state(find.byType(HomeScreen)), same(home));
      expect(player.position, const Duration(minutes: 27));
      expect(player.isPlaying, isTrue);
      expect(player.episodeStarts, 0);
      expect(player.playPauseCalls, 0);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('desktop switches the archive and keeps the selected day',
        (tester) async {
      final player = await pumpApp(tester, desktop: true);
      await tap(tester, find.text('Archive'));
      await tap(tester, find.text('Mon'));
      expect(
          tester.widget<ShowListItem>(find.byType(ShowListItem)).grid, isTrue);
      expect(find.byType(MiniPlayer), findsOneWidget);
      await tap(tester, find.text('Settings'));
      await tap(tester, find.text('Shortwave'));
      expect(find.byType(MiniPlayer), findsNothing);
      expect(
          tester.widget<ShowListItem>(find.byType(ShowListItem)).grid, isFalse);
      expect(find.text('MONDAY'), findsOneWidget);
      expect(find.text('FROM ARCHIVE'), findsOneWidget);
      await tap(tester, find.text('Clear all app state'));
      await tap(tester, find.text('Clear'));
      expect(storage.design, AppDesign.jacket);
      expect(icons, ['shortwave', 'jacket']);
      expect(
          tester.widget<ShowListItem>(find.byType(ShowListItem)).grid, isTrue);
      expect(find.byType(MiniPlayer), findsOneWidget);
      expect(player.episodeStarts, 0);
    });

    testWidgets('Settings outlives the side player that opened it',
        (tester) async {
      await storage.setDesign(AppDesign.shortwave);
      await pumpApp(tester, desktop: true);
      await tap(tester, find.text('Archive'));
      await tap(tester, find.byTooltip('Player options'));
      await tap(tester, find.text('Settings').last);
      await tap(tester, find.text('Jacket'));
      expect(find.byType(MiniPlayer), findsOneWidget);
      await tap(tester, find.text('Listening stats'));
      await tester.pump(const Duration(milliseconds: 450));
      expect(find.byType(ListeningStatsScreen), findsOneWidget);
    });

    testWidgets(
        'a declined icon change can be retried without losing the layout',
        (tester) async {
      allowIcon = false;
      await storage.setDesign(AppDesign.shortwave);
      await pumpApp(tester);
      expect(find.byType(SunsetLandscape), findsOneWidget);
      await tap(tester, find.byTooltip('Player options'));
      await tap(tester, find.text('Settings'));
      await tap(tester, find.text('Jacket'));
      expect(find.text('Icon unchanged'), findsOneWidget);
      expect(storage.design, AppDesign.jacket);
      allowIcon = true;
      await tap(tester, find.text('Retry'));
      expect(icons, ['jacket', 'jacket']);
      expect(find.text('Icon unchanged'), findsNothing);
      expect(find.text('Settings'), findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  });

  testWidgets(
      'save a live moment, add a note and delete it without interrupting playback',
      (tester) async {
    final player = _FakeAudioPlayerService()
      ..isLive = true
      ..playbackState = PlayerState.playing;
    final data = _archiveResponse({'Monday': 'Saved show'});
    await tester.pumpWidget(
        _archiveTestApp(_RefreshApiService(data, data), player: player));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byTooltip('Save moment'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Moment saved'), findsOneWidget);
    expect(
        find.descendant(
            of: find.byTooltip('Save moment'),
            matching: find.byIcon(Icons.check_rounded)),
        findsOneWidget);
    await tester.tap(find.text('Add note'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(find.byType(TextFormField), 'Great track');
    await tester.tap(find.text('Save'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byTooltip('Player options'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Saved moments'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Great track'), findsOneWidget);
    await tester.tap(find.byTooltip('Delete moment'));
    await tester.pump();
    expect(StorageService().moments, isEmpty);
    expect(player.episodeStarts, 0);
    expect(player.playPauseCalls, 0);
  });

  testWidgets('desktop playback keys work outside search and modifier chords',
      (tester) async {
    PlatformUtils.debugIsDesktopOverride = true;
    addTearDown(() => PlatformUtils.debugIsDesktopOverride = null);
    final archive = _archiveResponse({'Monday': 'Saved show'});
    final episode = archive.archive['Monday']!.shows.single.episodes.single;
    final player = _FakeAudioPlayerService();
    await tester.pumpWidget(_archiveTestApp(
      _RefreshApiService(archive, archive),
      player: player,
    ));
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(player.liveStarts, [archive.live]);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(player.playPauseCalls, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    expect(player.skips, isEmpty);

    player.playbackState = PlayerState.paused;
    await player.playEpisode(episode);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    expect(player.skips, [
      const Duration(seconds: -10),
      const Duration(seconds: 10),
    ]);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    expect(player.volume, closeTo(0.9, 0.001));
    await tester.sendKeyEvent(LogicalKeyboardKey.keyM);
    expect(player.isMuted, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    expect(player.volume, 1.0);
    expect(player.isMuted, isFalse);

    for (final modifier in [
      LogicalKeyboardKey.controlLeft,
      LogicalKeyboardKey.metaLeft,
      LogicalKeyboardKey.altLeft,
    ]) {
      await tester.sendKeyDownEvent(modifier);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyM);
      await tester.sendKeyUpEvent(modifier);
      expect(player.isMuted, isFalse);
    }

    await tester.sendKeyEvent(LogicalKeyboardKey.keyL);
    expect(player.liveStarts, [archive.live, archive.live]);
    await player.playEpisode(episode);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Archive'), findsOneWidget);
    await tester.tap(find.byTooltip('Search shows and episodes'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Saved mix');
    await tester.pumpAndSettle();
    expect(find.text('Saved mix'), findsOneWidget);
    for (final shortcut in [
      LogicalKeyboardKey.space,
      LogicalKeyboardKey.arrowLeft,
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.arrowUp,
      LogicalKeyboardKey.keyM,
      LogicalKeyboardKey.keyL,
    ]) {
      await tester.sendKeyEvent(shortcut);
    }
    expect(player.playPauseCalls, 1);
    expect(player.skips, hasLength(2));
    expect(player.volume, 1.0);
    expect(player.isMuted, isFalse);
    expect(player.liveStarts, hasLength(2));
    expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        'Saved mix');
  });

  testWidgets(
      'a live sleeve loads the archive on tap and opens the matching show',
      (tester) async {
    const name = 'Night Shift - DJ One';
    final data = _archiveResponse({'Monday': name});
    final api = _V2ProgressiveApiService(
        updated: DateTime.utc(2026, 12, 3), days: data.archive);
    final player = _FakeAudioPlayerService()
      ..isLive = true
      ..emitIcyTitle('The Night Shift hosted by DJ One');
    await tester.pumpWidget(_archiveTestApp(api, player: player));
    await tester.pumpAndSettle();
    expect(api.dayFetchCalls, isEmpty);
    await tester.tap(find.byTooltip('Open show archive'));
    await tester.pumpAndSettle();
    expect(api.dayFetchCalls, ['Monday']);
    final page = tester.widget<ShowDetailScreen>(find.byType(ShowDetailScreen));
    expect(page.show.name, name);
    expect(page.show.episodes.single.show, name);
    expect(player.isLive, isTrue);
    expect(player.episodeStarts, 0);
    await tester.pageBack();
    await tester.pumpAndSettle();
    player.emitIcyTitle('Unlisted show');
    await tester.pump();
    await tester.tap(find.byTooltip('Open show archive'));
    await tester.pumpAndSettle();
    expect(find.byType(ShowDetailScreen), findsNothing);
    expect(find.text('No recordings found for Unlisted show'), findsOneWidget);
    expect(api.dayFetchCalls, ['Monday']);
  });

  for (final archived in [true, false]) {
    testWidgets(
        'record sleeve opens the ${archived ? 'matched' : 'fallback'} show',
        (tester) async {
      final archive = _archiveResponse({'Monday': 'Saved show'});
      final show = archive.archive['Monday']!.shows.single;
      final episode = archived
          ? show.episodes.single
          : _archiveEpisode('Older mix', 'Older show', 'older');
      final expectedEpisodes = archived ? show.episodes : [episode];
      final player = _FakeAudioPlayerService();
      await player.playEpisode(episode);
      await tester.pumpWidget(_archiveTestApp(
        _RefreshApiService(archive, archive),
        player: player,
      ));
      await tester.pumpAndSettle();

      final sleeve = find.byTooltip('Open show archive');
      await tester.ensureVisible(sleeve);
      await tester.tap(sleeve);
      await tester.pumpAndSettle();
      final detail =
          tester.widget<ShowDetailScreen>(find.byType(ShowDetailScreen));
      expect(detail.show.name, episode.show);
      expect(detail.show.episodes, expectedEpisodes);

      if (archived) {
        PlatformUtils.debugIsDesktopOverride = true;
        addTearDown(() => PlatformUtils.debugIsDesktopOverride = null);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyM);
        expect(player.isMuted, isTrue);
        await tester.enterText(find.byType(TextField), 'Saved');
        await tester.sendKeyEvent(LogicalKeyboardKey.keyM);
        expect(player.isMuted, isTrue);
      }
    });
  }

  for (final completed in [false, true]) {
    testWidgets(
        'HomeScreen ${completed ? 'skips completed' : 'restores paused'} episodes',
        (tester) async {
      final episode = _archiveResponse({'Monday': 'Saved show'})
          .archive['Monday']!
          .shows
          .single
          .episodes
          .single;
      final storage = StorageService();
      final lastPlayed = DateTime.utc(2026, 12, 1);
      await storage.saveLastPlayedEpisode(episode);
      await storage.saveProgress(_progressFor(episode, lastPlayed));
      if (completed) await storage.markEpisodeCompleted(episode.id);
      final player = AudioPlayerService(player: _IdleAudioBackend());
      addTearDown(player.dispose);

      await tester
          .pumpWidget(_archiveTestApp(_FailingApiService(), player: player));
      await tester.pumpAndSettle();

      if (completed) {
        expect(player.state, PlayerState.idle);
        expect(player.currentEpisode, isNull);
        expect(await storage.getLastPlayedEpisode(), isNull);
        expect(find.byType(FullPlayer), findsNothing);
      } else {
        expect(player.state, PlayerState.paused);
        expect(player.currentEpisode?.id, episode.id);
        expect(player.position, const Duration(minutes: 12));
        expect(player.duration, const Duration(minutes: 58));
        expect(find.text(episode.title), findsOneWidget);

        await tester.pump(const Duration(seconds: 5));
        expect((await storage.getProgress(episode.id))?.lastPlayed, lastPlayed);
      }
    });
  }

  testWidgets(
      'same-day artwork survives filtering, playback and an offline restart',
      (tester) async {
    const name = 'Night shift';
    final first = _archiveEpisode('20261201-010000-Part one', name, 'a');
    final second = _archiveEpisode('20261201-020000-Part two', name, 'b');
    final data = ApiResponse(live: 'https://example.com/live', archive: {
      'Tuesday': ArchiveDay(day: 'Tuesday', shows: [
        Show(name: name, episodes: [second, first]),
      ]),
    });
    final storage = StorageService();
    await storage.addToFavourites(second.id);
    final player = _FakeAudioPlayerService()
      ..duration = const Duration(hours: 1);
    await tester.pumpWidget(
        _archiveTestApp(_RefreshApiService(data, data), player: player));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Latest'));
    await tester.pumpAndSettle();

    List<Horizon> scenes(Episode episode) {
      final covers = find.byWidgetPredicate(
          (w) => w is PlayerHeroCover && w.episode?.id == episode.id);
      final paintings = tester.widgetList<CustomPaint>(
          find.descendant(of: covers, matching: find.byType(CustomPaint)));
      return paintings
          .map((w) => (w.painter as HorizonPainter).art.scene)
          .toList();
    }

    final scene = scenes(second).single;
    expect(scene, isNot(scenes(first).single));
    expect(scene, isNot(ShowArt.forEpisode(second).scene));
    await tester.tap(find.text('Favourites'));
    await tester.pumpAndSettle();
    expect(scenes(second), [scene]);
    await player.playEpisode(second);
    await tester.pumpAndSettle();
    expect(scenes(second), [scene, scene]);
    await tester.tap(find.text('Radio'));
    await tester.pumpAndSettle();
    expect(scenes(second), [scene]);

    await tester.pumpWidget(const SizedBox.shrink());
    await storage.initialize();
    final offline = _archiveEpisode(second.displayName, name, 'b');
    await tester.pumpWidget(
        Center(child: PlayerHeroCover(name: name, episode: offline, size: 48)));
    expect(scenes(offline), [scene]);
  });

  testWidgets(
      'played status follows the exact recording across archive and favourites',
      (tester) async {
    final storage = StorageService();
    const name = 'Night shift';
    final older = _archiveEpisode('[2026.11.01] Older', name, 'old');
    final newer = _archiveEpisode('[2026.11.08] Newer', name, 'new');
    final data = ApiResponse(live: 'https://example.com/live', archive: {
      'Monday': ArchiveDay(day: 'Monday', shows: [
        Show(name: name, episodes: [older, newer]),
      ]),
    });
    await storage.markEpisodeCompleted(older.id);
    await storage.addToFavourites(older.id);
    final player = _FakeAudioPlayerService()
      ..duration = const Duration(hours: 1);
    await tester.pumpWidget(
        _archiveTestApp(_RefreshApiService(data, data), player: player));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Latest played'), findsNothing);
    await tester.tap(find.text('Latest'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Played'), findsOneWidget);
    final row = find.ancestor(
        of: find.byTooltip('Played'), matching: find.byType(ShowListItem));
    expect(tester.widget<ShowListItem>(row).recording?.id, older.id);
    final artwork = tester.getRect(
        find.descendant(of: row, matching: find.byType(PlayerHeroCover)));
    expect(find.text('PLAYED'), findsOneWidget);
    final mark = tester.getRect(find.byType(PlayedWordmark));
    expect(mark.top, greaterThan(artwork.center.dy));
    expect(artwork.contains(mark.topLeft), isTrue);
    expect(mark.right, lessThanOrEqualTo(artwork.right));
    expect(mark.bottom, lessThanOrEqualTo(artwork.bottom));
    final firstRow = find.byType(ShowListItem).first;
    final originalBounds = tester.getRect(firstRow);
    await tester.tap(find.byTooltip('More options').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark as played'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Played'), findsNWidgets(2));
    expect(tester.getRect(firstRow), originalBounds);
    expect(player.episodeStarts, 0);
    await tester.tap(find.text('Favourites'));
    await tester.pumpAndSettle();
    expect(
        find.descendant(
            of: find.byType(EpisodeListItem),
            matching: find.byTooltip('Played')),
        findsOneWidget);
    await player.playEpisode(older);
    player.emitPosition(const Duration(minutes: 5));
    await tester.pumpAndSettle();
    expect(
        find.descendant(
            of: find.byType(EpisodeListItem),
            matching: find.byTooltip('Played')),
        findsOneWidget);
    expect(find.byTooltip('Played'), findsNWidgets(2));
    expect(find.byType(PlayedWordmark), findsNWidgets(2));
    expect(find.textContaining('% played'), findsNothing);
    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark as unplayed'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Played'), findsNothing);
    expect(find.byType(PlayedWordmark), findsNothing);
    expect(await storage.getProgress(older.id), isNull);
    expect(await storage.isEpisodeCompleted(newer.id), isTrue);
    expect(player.position, const Duration(minutes: 5));
    expect(player.queue, isEmpty);
    await tester.tap(find.text('Radio'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Player options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark as played'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Played'), findsOneWidget);
    expect(find.byType(PlayedWordmark), findsOneWidget);
    expect(player.episodeStarts, 1);
  });

  testWidgets('imported completion and reset refresh the row and shelf',
      (tester) async {
    final storage = StorageService();
    final archive = _archiveResponse({'Friday': 'Followed'});
    final mix = archive.archive['Friday']!.shows.single.episodes.single;
    await storage.followShow(mix.show);
    await storage.saveProgress(_progressFor(mix, DateTime.now()));
    await storage.linkSync('test', []);
    final state = storage.syncState!;
    final timestamp = state.records['progress:${mix.id}']!.changedAt + 1;
    await tester.pumpWidget(
      _archiveTestApp(_RefreshApiService(archive, archive)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(Tab, 'Following'));
    await tester.pumpAndSettle();
    expect(find.text('Continue listening'), findsOneWidget);
    expect(find.textContaining('% played'), findsOneWidget);
    await storage.mergeSync(state.device, {
      'relay': [
        SyncRecord(SyncField.completed, mix.id, true, timestamp,
            'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa'),
      ],
    }, {
      'relay'
    });
    await tester.pumpAndSettle();
    expect(find.text('Continue listening'), findsNothing);
    expect(find.byTooltip('Played'), findsOneWidget);
    await storage.mergeSync(state.device, {
      'relay': [
        SyncRecord(SyncField.progressReset, '', true, timestamp + 1,
            'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa'),
      ],
    }, {
      'relay'
    });
    await tester.pumpAndSettle();
    expect(find.byTooltip('Played'), findsNothing);
    expect(find.text('Continue listening'), findsNothing);
  });

  testWidgets('Archive shelf shows recent unfinished episodes and opens Radio',
      (tester) async {
    final storage = StorageService();
    final archive = _archiveResponse({
      'Monday': 'Current episode',
      'Tuesday': 'Finished episode',
      'Wednesday': 'Unstarted episode',
    });
    final recent = archive.archive['Monday']!.shows.single.episodes.single;
    final completed = archive.archive['Tuesday']!.shows.single.episodes.single;
    final unstarted =
        archive.archive['Wednesday']!.shows.single.episodes.single;
    final older = Episode(
      name: 'Older episode',
      show: 'Retired show',
      url: 'https://example.com/older.mp3',
      encodedUrl: 'https://example.com/older.mp3',
    );
    final player = _FakeAudioPlayerService();
    final api = _RefreshApiService(archive, archive);

    await storage.saveProgress(_progressFor(recent, DateTime.utc(2026, 12, 2))
        .copyWith(episodeName: 'Old metadata'));
    await storage.saveProgress(_progressFor(older, DateTime.utc(2026, 12, 1)));
    await storage
        .saveProgress(_progressFor(completed, DateTime.utc(2026, 12, 3)));
    await storage.markEpisodeCompleted(completed.id);
    await storage.saveProgress(
        _progressFor(unstarted, DateTime.utc(2026, 12, 4))
            .copyWith(position: Duration.zero));

    await tester.pumpWidget(_archiveTestApp(api, player: player));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();

    final shelf = find.text('Continue listening');
    final recentCard = find.text(recent.title);
    final olderCard = find.text(older.title);
    expect(shelf, findsOneWidget);
    expect(tester.getTopLeft(recentCard).dx,
        lessThan(tester.getTopLeft(olderCard).dx));
    expect(find.text('12:00 / 58:00'), findsNWidgets(2));
    expect(find.text(completed.title), findsNothing);
    expect(find.text(unstarted.title), findsNothing);
    expect(find.text('Old metadata'), findsNothing);

    await tester.tap(find.byTooltip('Search shows and episodes'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Current');
    await tester.pumpAndSettle();
    expect(shelf, findsNothing);
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    expect(shelf, findsOneWidget);

    await storage.markEpisodeCompleted(recent.id);
    await tester.pumpAndSettle();
    expect(recentCard, findsNothing);
    expect(olderCard, findsOneWidget);

    await tester.tap(olderCard);
    await tester.pumpAndSettle();
    expect(player.episodeStarts, 1);
    expect(player.currentEpisode?.toJson(), older.toJson());
    expect(
        tester
            .widget<AdaptiveNavigation>(find.byType(AdaptiveNavigation))
            .currentIndex,
        0);
    expect(find.byType(FullPlayer), findsOneWidget);

    await storage.clearProgress(older.id);
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();
    expect(shelf, findsNothing);
  });

  testWidgets('HomeScreen loading state uses status copy', (
    tester,
  ) async {
    final pendingApi = _PendingApiService();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: HomeScreen(
          apiService: pendingApi,
          playerService: _FakeAudioPlayerService(),
          storageService: StorageService(),
        ),
      ),
    );

    expect(find.text('Tuning in'), findsOneWidget);
    expect(
        find.text('Loading the live stream and show archive.'), findsOneWidget);
    expect(find.byType(FullPlayer), findsNothing);
    if (DownloadService.isSupported) {
      await tester.tap(find.text('Downloads'));
      await tester.pumpAndSettle();
      expect(find.text('No Downloads'), findsOneWidget);
      final autoCache = find.text('Auto-cache played episodes');
      expect(StorageService().autoDownloadEnabled, isFalse);
      await tester.tap(autoCache);
      await tester.pumpAndSettle();
      expect(StorageService().autoDownloadEnabled, isTrue);
    }
    await tester.pumpWidget(const SizedBox());
    pendingApi._completer.completeError(Exception('late response'));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Radio retries the connection and supports offline playback', (
    tester,
  ) async {
    final failingApi = _FailingApiService();
    final player = _FakeAudioPlayerService();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: HomeScreen(
          apiService: failingApi,
          playerService: player,
          storageService: StorageService(),
        ),
      ),
    );

    await tester.pump();

    expect(find.text("Can't reach BassDrive"), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await tester.pump();
    expect(failingApi.fetchCallCount, 2);
    if (DownloadService.isSupported) {
      await tester.tap(find.text('Downloads'));
      await tester.pumpAndSettle();
      expect(find.text('No Downloads'), findsOneWidget);
      await tester.tap(find.text('Radio'));
      await tester.pumpAndSettle();
      expect(find.text("Can't reach BassDrive"), findsOneWidget);
    }

    await player.playEpisode(Episode(
      name: 'Offline mix',
      show: 'Night shift',
      url: 'https://example.com/offline',
      encodedUrl: 'https://example.com/offline',
    ));
    await tester.pumpAndSettle();
    expect(find.byType(FullPlayer), findsOneWidget);
    expect(find.text('Offline mix'), findsOneWidget);
    expect(find.text("Can't reach BassDrive"), findsNothing);
    expect(find.text('Switch to live'), findsNothing);
  });

  testWidgets('Radio shows and refreshes live metadata', (tester) async {
    final api = _PendingApiService()
      ..nowPlaying = 'First show - hosted by DJ A';
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.darkTheme,
      home: HomeScreen(
        apiService: api,
        playerService: _FakeAudioPlayerService(),
        storageService: StorageService(),
      ),
    ));
    expect(find.text('Tuning in'), findsOneWidget);
    api._completer.complete(
      ApiResponse(live: 'https://example.com/live', archive: {}),
    );
    await tester.pumpAndSettle();
    expect(find.byType(FullPlayer), findsOneWidget);
    expect(find.text('First show'), findsOneWidget);
    expect(find.text('DJ A'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.play_arrow));
    await tester.pumpAndSettle();
    expect(find.text('First show'), findsOneWidget);
    expect(find.text('DJ A'), findsOneWidget);

    api.nowPlaying = 'Next show - hosted by DJ B';
    await tester.pump(const Duration(minutes: 2));
    expect(find.text('Next show'), findsOneWidget);
    expect(find.text('DJ B'), findsOneWidget);

    api.nowPlaying = null;
    await tester.pump(const Duration(minutes: 2));
    expect(
        find.text('Worldwide drum & bass, around the clock'), findsOneWidget);
  });

  testWidgets('FullPlayer and MiniPlayer show ICY updates before the next poll',
      (tester) async {
    final api = _PendingApiService()..nowPlaying = 'Scheduled show';
    final player = _FakeAudioPlayerService();
    addTearDown(player.dispose);
    await tester.pumpWidget(_archiveTestApp(api, player: player));
    api._completer.complete(_archiveResponse({'Monday': 'Monday show'}));
    await tester.pumpAndSettle();
    await player.playLiveStream('https://example.com/live');
    await tester.pump();
    expect(find.text('Scheduled show'), findsOneWidget);

    player.emitIcyTitle('First live mix');
    await tester.pump();
    expect(find.text('First live mix'), findsOneWidget);

    await tester.tap(find.text('Archive'));
    await tester.pump();
    expect(find.text('First live mix'), findsOneWidget);

    player.emitIcyTitle('Next live mix');
    await tester.pump();
    expect(find.text('Next live mix'), findsOneWidget);

    player.emitIcyTitle(null);
    await tester.pump();
    expect(find.text('Scheduled show'), findsOneWidget);
  });

  testWidgets('FullPlayer and MiniPlayer show live reconnect status',
      (tester) async {
    final api = _PendingApiService();
    final player = _FakeAudioPlayerService();
    addTearDown(player.dispose);
    await tester.pumpWidget(_archiveTestApp(api, player: player));
    api._completer.complete(_archiveResponse({'Monday': 'Monday show'}));
    await tester.pumpAndSettle();
    await player.playLiveStream('https://example.com/live');

    player.emitReconnecting(true);
    await tester.pump();
    expect(find.text('Reconnecting…'), findsOneWidget);

    await tester.tap(find.text('Archive'));
    await tester.pump();
    expect(find.text('Reconnecting…'), findsOneWidget);

    player.emitReconnecting(false);
    await tester.pump();
    expect(find.text('Reconnecting…'), findsNothing);
  });

  testWidgets('Offline startup shows saved Archive and Favourites', (
    tester,
  ) async {
    final api = _FailingApiService();
    final storage = StorageService();
    final cached = _archiveResponse({'Monday': 'Saved show'});
    final episode = cached.archive['Monday']!.shows.single.episodes.single;
    await storage.saveCachedArchive(cached);
    await storage.addToFavourites(episode.id);

    await tester.pumpWidget(_archiveTestApp(api));
    await tester.pumpAndSettle();
    expect(api.fetchCallCount, 1);
    expect(find.text("Can't reach BassDrive"), findsNothing);

    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();
    expect(find.text('Saved show'), findsOneWidget);

    await tester.tap(find.text('Favourites'));
    await tester.pumpAndSettle();
    expect(find.text(episode.title), findsOneWidget);
    expect(find.text("Can't reach BassDrive"), findsNothing);
  });

  testWidgets('Startup shows the cache while fetching and saves fresh data', (
    tester,
  ) async {
    final api = _PendingApiService();
    final storage = StorageService();
    final player = _FakeAudioPlayerService();
    final cached = _archiveResponse(
      {'Monday': 'Saved Monday', 'Friday': 'Saved Friday'},
      live: 'https://example.com/cached-live',
    );
    await storage.saveCachedArchive(cached);

    await tester.pumpWidget(_archiveTestApp(api, player: player));
    await tester.pumpAndSettle();
    expect(player.registeredLiveStreamUrl, cached.live);
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fri'));
    await tester.pumpAndSettle();
    expect(find.text('Saved Friday'), findsOneWidget);

    final fresh = _archiveResponse({
      'Friday': 'Fresh Friday',
      'Monday': 'Fresh Monday',
    });
    api._completer.complete(fresh);
    await tester.pumpAndSettle();
    expect(player.registeredLiveStreamUrl, fresh.live);
    expect(find.text('Fresh Friday'), findsOneWidget);
    expect(find.text('Saved Friday'), findsNothing);
    await (await SharedPreferences.getInstance()).reload();
    final saved = await storage.getCachedArchive();
    expect(saved?.toJson(), fresh.toJson());
    expect(saved?.days, fresh.days);
  });

  testWidgets('Fresh hourly cache skips API fetch until TTL expires', (
    tester,
  ) async {
    final storage = StorageService();
    final now = DateTime.utc(2026, 12, 3, 6, 30);
    final cached = _archiveResponse({'Monday': 'Cached Monday'});
    await storage.saveCachedArchive(
      cached,
      fetchedAt: DateTime.utc(2026, 12, 3, 6, 0),
    );

    final freshApi = _RefreshApiService(
      _archiveResponse({'Monday': 'Fresh Monday'}),
      _archiveResponse({'Monday': 'Refreshed Monday'}),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: HomeScreen(
          apiService: freshApi,
          playerService: _FakeAudioPlayerService(),
          storageService: storage,
          now: () => now,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(freshApi.fetchCallCount, 0);
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();
    expect(find.text('Cached Monday'), findsOneWidget);

    // Once an hour has passed, startup refreshes from the API.
    final staleApi = _RefreshApiService(
      _archiveResponse({'Monday': 'Fresh Monday'}),
      _archiveResponse({'Monday': 'Refreshed Monday'}),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: HomeScreen(
          key: UniqueKey(),
          apiService: staleApi,
          playerService: _FakeAudioPlayerService(),
          storageService: storage,
          now: () => DateTime.utc(2026, 12, 3, 7, 1),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(staleApi.fetchCallCount, 1);
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();
    expect(find.text('Fresh Monday'), findsOneWidget);
  });

  testWidgets('Friday launch requests Friday first', (tester) async {
    final friday = DateTime.utc(2026, 12, 4);
    final api = _V2ProgressiveApiService(updated: friday, days: {
      for (final day in ['Monday', 'Friday'])
        day: ArchiveDay(day: day, shows: []),
    });
    await tester.pumpWidget(_archiveTestApp(api, now: friday));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();
    expect(api.dayFetchCalls, ['Friday']);
  });

  testWidgets('v2 API loads Radio first, fetches days on demand and retries', (
    tester,
  ) async {
    final storage = StorageService();
    final mondayShow = Show(
      name: 'Monday Beats',
      episodes: [
        Episode(
          name: '[2026.12.01] Opening',
          show: 'Monday Beats',
          url: 'https://example.com/monday.mp3',
          encodedUrl: 'https://example.com/monday.mp3',
        ),
      ],
    );
    final fridayShow = Show(
      name: 'Friday Bass',
      episodes: [
        Episode(
          name: '[2026.12.02] Guest Mix',
          show: 'Friday Bass',
          url: 'https://example.com/friday.mp3',
          encodedUrl: 'https://example.com/friday.mp3',
        ),
      ],
    );
    final api = _V2ProgressiveApiService(
      updated: DateTime.utc(2026, 12, 3, 5),
      days: {
        'Monday': ArchiveDay(day: 'Monday', shows: [mondayShow]),
        'Friday': ArchiveDay(day: 'Friday', shows: [fridayShow]),
      },
      failingDaysOnce: {'Friday'},
    );

    await tester.pumpWidget(_archiveTestApp(api));
    await tester.pumpAndSettle();

    // First load shows Radio immediately without fetching any archive days.
    expect(find.byType(FullPlayer), findsOneWidget);
    expect(api.manifestCalls, 1);
    expect(api.dayFetchCalls, isEmpty);

    // Opening Archive fetches only the active day tab (Monday, since today is
    // not in the two-day test manifest and ArchiveScreen falls back to index 1).
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();
    expect(api.dayFetchCalls, ['Monday']);
    expect(find.text('Monday Beats'), findsOneWidget);

    // Switching to Friday fetches Friday on demand; first attempt fails and
    // offers a retry button that recovers cleanly.
    await tester.tap(find.text('Fri'));
    await tester.pumpAndSettle();
    expect(api.dayFetchCalls, ['Monday', 'Friday']);
    expect(find.text('Could not load Friday archive'), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(api.dayFetchCalls, ['Monday', 'Friday', 'Friday']);
    expect(find.text('Friday Bass'), findsOneWidget);

    // Both days are persisted in the cache.
    final cached = await storage.getCachedArchive();
    expect(cached?.archive.keys.toList(), ['Monday', 'Friday']);
  });

  for (final scenario in [
    'manifest first',
    'day first',
    'new version',
    'empty',
  ]) {
    testWidgets('pending Friday survives refresh: $scenario', (tester) async {
      final api = _ControlledApi();
      final storage = StorageService();
      final version = DateTime.utc(2020);
      final empty = scenario == 'empty';
      final changed = scenario == 'new version';
      final urls = {
        if (!empty) 'Monday': 'https://example.com/monday',
        'Friday': 'https://example.com/friday',
      };
      await storage.saveCachedArchive(ApiResponse(
        live: 'https://example.com/live',
        archiveDayUrls: urls,
        updated: version,
        archive: empty ? {} : _archiveResponse({'Monday': 'Saved'}).archive,
      ));
      await tester.pumpWidget(_archiveTestApp(api));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Archive'));
      await tester.pump();
      await tester.pump();
      await tester.tap(find.text('Fri'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(api.days.keys, ['Friday']);
      final requests = api.days['Friday']!;
      final friday =
          _archiveResponse({'Friday': 'Friday mix'}).archive['Friday']!;
      if (scenario == 'day first') {
        requests.single.complete(friday);
        await tester.pump();
      }
      api.manifest.complete(ApiResponse(
        live: 'https://example.com/live',
        archiveDayUrls: urls,
        updated: changed ? DateTime.utc(2021) : version,
        archive: const {},
      ));
      await tester.pump();
      await tester.pump();
      expect(requests, hasLength(changed ? 2 : 1));
      if (changed) {
        requests.first.complete(
          _archiveResponse({'Friday': 'Stale'}).archive['Friday']!,
        );
        await tester.pump();
        expect(find.text('Stale'), findsNothing);
      }
      if (!requests.last.isCompleted) requests.last.complete(friday);
      await tester.pumpAndSettle();
      expect(find.text('Friday mix'), findsOneWidget);
      final saved = (await storage.getCachedArchive())!;
      expect(saved.archive['Friday']!.shows.single.name, 'Friday mix');
      expect(saved.archive.containsKey('Monday'), !empty && !changed);
    });
  }

  testWidgets('a new stream supersedes the cached metadata poll',
      (tester) async {
    final api = _ControlledApi()..deferPolls = true;
    final player = _FakeAudioPlayerService();
    await StorageService().saveCachedArchive(
      _archiveResponse({'Monday': 'Saved'}, live: 'https://example.com/old'),
    );
    await tester.pumpWidget(_archiveTestApp(api, player: player));
    await tester.pumpAndSettle();
    expect(api.polls, 1);
    api.manifest.complete(_archiveResponse({'Monday': 'Fresh'}));
    await tester.pumpAndSettle();
    expect(api.polls, 2);
    api.pendingPolls.last.complete('Current title');
    await tester.pump();
    api.pendingPolls.first.complete('Obsolete title');
    await tester.pumpAndSettle();
    expect(player.liveNowPlaying, 'Current title');
    await tester.pump(const Duration(minutes: 2));
    expect(api.polls, 3);
    api.pendingPolls.last.complete('Next title');
    await tester.pumpAndSettle();
    expect(player.liveNowPlaying, 'Next title');
  });

  for (final following in [true, false]) {
    final tab = following ? 'Following' : 'Favourites';
    testWidgets('$tab loads missing days when the first synced item arrives',
        (tester) async {
      final storage = StorageService();
      await storage.linkSync('test', []);
      final days =
          _archiveResponse({'Monday': 'First', 'Friday': 'Late'}).archive;
      final mix = days['Friday']!.shows.single.episodes.single;
      final api = _V2ProgressiveApiService(
        updated: DateTime.utc(2026, 12, 3),
        days: days,
        failingDaysOnce: {'Friday'},
      );
      await tester.pumpWidget(_archiveTestApp(api));
      await tester.pumpAndSettle();
      if (following) {
        await tester.tap(find.text('Archive'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text(tab));
      await tester.pumpAndSettle();
      expect(api.dayFetchCalls, isNot(contains('Friday')));
      await storage.mergeSync(storage.syncState!.device, {
        'relay': [
          SyncRecord(
              following ? SyncField.followedShow : SyncField.favourite,
              following ? mix.show : mix.id,
              true,
              123000,
              'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa'),
        ],
      }, {
        'relay'
      });
      await tester.pumpAndSettle();
      expect(api.dayFetchCalls, ['Monday', 'Friday']);
      expect(find.text('Retry missing days'), findsOneWidget);
      await tester.tap(find.text('Retry missing days'));
      await tester.pumpAndSettle();
      expect(api.dayFetchCalls, ['Monday', 'Friday', 'Friday']);
      expect(
          tester
              .widget<EpisodeListItem>(find.byType(EpisodeListItem))
              .episode
              .id,
          mix.id);
    });
  }

  testWidgets('offstage Following defers new archive requests until visible',
      (tester) async {
    final api = _V2ProgressiveApiService(
      updated: DateTime.utc(2026, 12, 3),
      days: _archiveResponse({'Monday': 'Early', 'Friday': 'Late'}).archive,
    );
    await tester.pumpWidget(_archiveTestApp(api));
    await tester.pumpAndSettle();
    for (final tab in ['Archive', 'Following', 'Radio']) {
      await tester.tap(find.text(tab));
      await tester.pumpAndSettle();
    }
    await StorageService().followShow('Late');
    await tester.pumpAndSettle();
    expect(api.dayFetchCalls, ['Monday']);
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();
    expect(api.dayFetchCalls, ['Monday', 'Friday']);
    expect(find.byKey(const ValueKey('filter-Late')), findsOneWidget);
  });

  testWidgets(
      'search keeps partial results visible while retrying missing days',
      (tester) async {
    final api = _V2ProgressiveApiService(
      updated: DateTime.utc(2026, 12, 3),
      days: _archiveResponse({'Monday': 'Early', 'Friday': 'Late'}).archive,
      failingDaysOnce: {'Friday'},
    );
    await tester.pumpWidget(_archiveTestApp(api));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Search shows and episodes'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'mix');
    await tester.pumpAndSettle();
    expect(find.byType(EpisodeListItem), findsOneWidget);
    await tester.tap(find.text('Retry missing days'));
    await tester.pumpAndSettle();
    expect(find.byType(EpisodeListItem), findsNWidgets(2));
    expect(api.dayFetchCalls, ['Monday', 'Friday', 'Friday']);
    expect(find.text('Retry missing days'), findsNothing);
  });

  testWidgets('Radio plays while the optional schedule is pending',
      (tester) async {
    final api = _ControlledApi();
    final player = _FakeAudioPlayerService();
    api.manifest.complete(ApiResponse(
      live: 'https://example.com/live',
      archive: const {},
      scheduleUrl: 'https://example.com/schedule',
    ));
    await tester.pumpWidget(_archiveTestApp(api, player: player));
    await tester.pumpAndSettle();
    expect(api.scheduleCalls, 1);
    await tester.tap(find.byIcon(Icons.play_arrow));
    await tester.pump();
    expect(player.liveStarts, ['https://example.com/live']);
    expect(api.days, isEmpty);
    api.schedule.completeError(Exception('offline'));
    await tester.pumpAndSettle();
    expect(player.registeredLiveStreamUrl, player.liveStarts.single);
  });

  testWidgets('an older schedule cannot overwrite a refreshed schedule',
      (tester) async {
    final api = _ControlledApi();
    final pending = api.schedule;
    api.manifest.complete(ApiResponse(
      live: 'https://example.com/live',
      archive: _archiveResponse({'Friday': 'Show'}).archive,
      scheduleUrl: 'https://example.com/schedule',
    ));
    await tester.pumpWidget(_archiveTestApp(api));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();
    api.schedule = Completer<List<ScheduledShow>>();
    await tester
        .widget<RefreshIndicator>(find.byType(RefreshIndicator))
        .onRefresh();
    expect(api.scheduleCalls, 2);
    final start = DateTime.now().add(const Duration(hours: 1));
    api.schedule.complete([
      ScheduledShow(
          name: 'New', start: start, end: start.add(const Duration(hours: 1))),
    ]);
    await tester.pumpAndSettle();
    pending.complete([]);
    await tester.pumpAndSettle();
    final saved = (await StorageService().getCachedArchive())!;
    expect(saved.schedule.single.name, 'New');
  });

  testWidgets('cached radio polls through failed refresh and keeps slots',
      (tester) async {
    final api = _ControlledApi();
    final player = _FakeAudioPlayerService();
    final start = DateTime.now().add(const Duration(hours: 1));
    await StorageService().saveCachedArchive(ApiResponse(
      live: 'https://example.com/live',
      archive: const {},
      schedule: [
        ScheduledShow(
            name: 'Saved',
            start: start,
            end: start.add(const Duration(hours: 1))),
      ],
    ));
    await tester.pumpWidget(_archiveTestApp(api, player: player));
    await tester.pumpAndSettle();
    expect(api.polls, 1);
    api.manifest.completeError(Exception('offline'));
    await tester.pump(const Duration(minutes: 2));
    expect(api.polls, 2);
    expect(player.registeredLiveStreamUrl, 'https://example.com/live');
    expect(find.byTooltip('Broadcast schedule'), findsOneWidget);
  });

  testWidgets('schedule failure retains slots and merges newly loaded days',
      (tester) async {
    final api = _ControlledApi();
    final start = DateTime.now().add(const Duration(hours: 1));
    await StorageService().saveCachedArchive(ApiResponse(
      live: 'https://example.com/live',
      archive: const {},
      schedule: [
        ScheduledShow(
            name: 'Saved',
            start: start,
            end: start.add(const Duration(hours: 1))),
      ],
    ));
    api.manifest.complete(ApiResponse(
      live: 'https://example.com/live',
      archive: const {},
      scheduleUrl: 'https://example.com/schedule',
      archiveDayUrls: const {'Friday': 'https://example.com/friday'},
    ));
    await tester.pumpWidget(_archiveTestApp(api));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive'));
    await tester.pump();
    await tester.pump();
    api.days['Friday']!.single
        .complete(_archiveResponse({'Friday': 'Loaded'}).archive['Friday']!);
    await tester.pumpAndSettle();
    api.schedule.completeError(Exception('offline'));
    await tester.pumpAndSettle();
    final cached = (await StorageService().getCachedArchive())!;
    expect(cached.schedule.single.name, 'Saved');
    expect(cached.archive.keys, ['Friday']);
  });

  testWidgets('dismissing Schedule during its entrance skips the archive load',
      (tester) async {
    final api = _ControlledApi();
    final start = DateTime.now().add(const Duration(hours: 1));
    api.manifest.complete(ApiResponse(
      live: 'https://example.com/live',
      archive: const {},
      archiveDayUrls: const {'Friday': 'https://example.com/friday'},
      schedule: [
        ScheduledShow(
            name: 'Radio show',
            start: start,
            end: start.add(const Duration(hours: 1))),
      ],
    ));
    await tester.pumpWidget(_archiveTestApp(api));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Broadcast schedule'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Broadcast schedule'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Broadcast schedule'), findsNothing);
    expect(api.days, isEmpty);
  });

  testWidgets('cold schedule resolves followed shows as archive days arrive',
      (tester) async {
    const name = 'Miles Ahead Radio - Will Miles';
    await StorageService().followShow(name);
    final api = _ControlledApi();
    final start = DateTime.now().add(const Duration(days: 1));
    api.manifest.complete(ApiResponse(
      live: 'https://example.com/live',
      archive: const {},
      archiveDayUrls: const {
        'Friday': 'https://example.com/friday',
        'Saturday': 'https://example.com/saturday',
        'Sunday': 'https://example.com/sunday',
      },
      schedule: [
        for (final title in ['Miles Ahead Radio', 'Unmatched'])
          ScheduledShow(
              name: title,
              start: start,
              end: start.add(const Duration(hours: 1))),
      ],
    ));
    await tester.pumpWidget(_archiveTestApp(api));
    await tester.pumpAndSettle();
    expect(api.days, isEmpty);
    await tester.tap(find.byTooltip('Broadcast schedule'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Miles Ahead Radio'), findsWidgets);
    expect(api.days, isEmpty);
    await tester.pumpAndSettle();
    expect(api.days.keys, unorderedEquals(['Friday', 'Saturday', 'Sunday']));
    expect(find.text('FOLLOWING'), findsNothing);
    final unmatched = tester.widget<Text>(find.text('Unmatched'));
    final header = tester.widget<Text>(find.text('Broadcast schedule'));
    api.days['Sunday']!.single.completeError(Exception('offline'));
    api.days['Friday']!.single
        .complete(_archiveResponse({'Friday': name}).archive['Friday']!);
    await tester.pumpAndSettle();
    expect(find.text('FOLLOWING'), findsOneWidget);
    expect(tester.widget(find.text('Unmatched')), same(unmatched));
    expect(tester.widget(find.text('Broadcast schedule')), same(header));
    expect(find.byTooltip('Open show archive'), findsOneWidget);
    await tester.tap(find.byTooltip('Open show archive'));
    await tester.pumpAndSettle();
    api.days['Saturday']!.single
        .complete(_archiveResponse({'Saturday': name}).archive['Saturday']!);
    await tester.pumpAndSettle();
    final detail =
        tester.widget<ShowDetailScreen>(find.byType(ShowDetailScreen));
    expect(detail.show.episodes, hasLength(2));
  });

  testWidgets(
      'one-tap play keeps Archive open and passes the ordered show to the queue',
      (tester) async {
    const name = 'Night shift';
    final older = _archiveEpisode('[2026.11.01] Older', name, 'old');
    final newer = _archiveEpisode('[2026.11.08] Newer', name, 'new');
    final other = _archiveEpisode('[2026.11.04] Guest', 'Day shift', 'guest');
    final api = _PendingApiService();
    api._completer
        .complete(ApiResponse(live: 'https://example.com/live', archive: {
      'Monday': ArchiveDay(day: 'Monday', shows: [
        Show(name: name, episodes: [older, newer]),
        Show(name: 'No recordings', episodes: []),
      ]),
      'Tuesday': ArchiveDay(day: 'Tuesday', shows: [
        Show(name: name, episodes: [older]),
        Show(name: other.show, episodes: [other]),
      ]),
    }));
    final player = _FakeAudioPlayerService();
    await tester.pumpWidget(_archiveTestApp(api, player: player));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Play latest from No recordings'), findsNothing);
    await StorageService().markEpisodeCompleted(newer.id);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Latest played'), findsOneWidget);
    final play = find.byTooltip('Play latest from $name');
    await tester.tap(play);
    await tester.pumpAndSettle();
    expect(player.currentEpisode, same(newer));
    expect(player.lastShow, [newer, older]);
    expect(find.byType(ShowDetailScreen), findsNothing);
    expect(find.byType(MiniPlayer), findsOneWidget);
    final control = find.ancestor(of: play, matching: find.byType(IconButton));
    final button = tester.widget<IconButton>(control);
    player.emitPosition(const Duration(seconds: 1));
    await tester.pump();
    expect(tester.widget(control), same(button));
    await tester.tap(play);
    await tester.pumpAndSettle();
    expect(player.playPauseCalls, 1);
    expect(player.episodeStarts, 1);

    await tester.tap(find.text('Latest'));
    await tester.pumpAndSettle();
    expect(
        tester
            .widgetList<ShowListItem>(find.byType(ShowListItem))
            .map((row) => row.recording),
        [newer, other, older]);
    await tester.tap(find.byTooltip('Play Older 1 November 2026'));
    await tester.pumpAndSettle();
    expect(player.currentEpisode, same(older));
    expect(player.episodeStarts, 2);
    await tester.tap(find.text(name).first);
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<ShowDetailScreen>(find.byType(ShowDetailScreen))
            .show
            .episodes,
        [newer, older]);
    for (final episode in [newer, older]) {
      final row = find.widgetWithText(EpisodeListItem, episode.title);
      final cover =
          find.descendant(of: row, matching: find.byType(PlayerHeroCover));
      expect(tester.widget<PlayerHeroCover>(cover).name, name);
      expect(
          find.descendant(
              of: row, matching: find.text('Aired ${episode.dateLabel}')),
          findsOneWidget);
      expect(find.descendant(of: row, matching: find.byType(PlayedWordmark)),
          episode == newer ? findsOneWidget : findsNothing);
    }
    expect(find.text("NOV '26"), findsNothing);
    expect(find.byTooltip('Add to favourites'), findsNWidgets(2));
    expect(player.episodeStarts, 2);
  });

  testWidgets(
      'Latest loads remaining days on demand and keeps playable results during retry',
      (tester) async {
    final api = _V2ProgressiveApiService(
      updated: DateTime.utc(2026, 12, 3),
      days: _archiveResponse({'Monday': 'Early', 'Friday': 'Late'}).archive,
      failingDaysOnce: {'Friday'},
    );
    await tester.pumpWidget(_archiveTestApp(api));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();
    expect(api.dayFetchCalls, ['Monday']);
    await tester.tap(find.text('Latest'));
    await tester.pumpAndSettle();
    expect(api.dayFetchCalls, ['Monday', 'Friday']);
    expect(find.byTooltip('Play Early mix'), findsOneWidget);
    await tester.tap(find.text('Retry missing days'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Play Late mix'), findsOneWidget);
    expect(api.dayFetchCalls, ['Monday', 'Friday', 'Friday']);
  });

  for (final design in AppDesign.values) {
    testWidgets(
        'Donate opens the station PayPal checkout in both layouts ($design)',
        (tester) async {
      PlatformUtils.debugIsDesktopOverride = true;
      addTearDown(() => PlatformUtils.debugIsDesktopOverride = null);
      await StorageService().setDesign(design);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      const channel = MethodChannel('plugins.flutter.io/url_launcher');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final links = <Uri>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        links.add(Uri.parse(call.arguments['url']));
        return true;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final data = _archiveResponse({'Monday': 'Night shift'});
      await tester.pumpWidget(_archiveTestApp(_RefreshApiService(data, data)));
      for (final width in [1024.0, 320.0]) {
        tester.view.physicalSize = Size(width, 720);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Donate'));
        await tester.pumpAndSettle();
        final link = links.single;
        expect(link.origin, 'https://www.paypal.com');
        expect(link.path, '/cgi-bin/webscr');
        expect(link.queryParameters['business'], 'donate@bassdrive.com');
        expect(link.queryParameters['item_name'], 'BASSDRIVE DONATIONS');
        expect(link.queryParameters['currency_code'], 'USD');
        expect(link.queryParameters, isNot(contains('amount')));
        links.clear();
      }
    });
  }

  testWidgets('Radio shows one wordmark as the sidebar appears and disappears',
      (tester) async {
    PlatformUtils.debugIsDesktopOverride = true;
    addTearDown(() => PlatformUtils.debugIsDesktopOverride = null);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(720, 800);
    addTearDown(tester.view.reset);
    final data = _archiveResponse({'Monday': 'Night shift'});
    await tester.pumpWidget(_archiveTestApp(_RefreshApiService(data, data)));
    await tester.pumpAndSettle();

    final logo = find.byType(StationWordmark);
    final playerLogo =
        find.descendant(of: find.byType(FullPlayer), matching: logo);
    expect(logo, findsOneWidget);
    expect(playerLogo, findsNothing);

    tester.view.physicalSize = const Size(719, 800);
    await tester.pumpAndSettle();
    expect(logo, findsOneWidget);
    expect(playerLogo, findsOneWidget);
  });

  testWidgets('Archive keeps one bottom player across desktop and phone widths',
      (tester) async {
    PlatformUtils.debugIsDesktopOverride = true;
    addTearDown(() => PlatformUtils.debugIsDesktopOverride = null);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 800);
    addTearDown(tester.view.reset);
    final data = _archiveResponse({'Monday': 'Night shift'});
    final player = _FakeAudioPlayerService();
    await tester.pumpWidget(
        _archiveTestApp(_RefreshApiService(data, data), player: player));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Play latest from Night shift'));
    await tester.pumpAndSettle();
    expect(find.byType(FullPlayer, skipOffstage: false), findsOneWidget);
    final dock = find.byType(MiniPlayer);
    expect(dock, findsOneWidget);
    expect(tester.getSize(dock).width, 1280);
    expect(tester.getRect(dock).bottom, 800);
    expect(find.byType(FullPlayer), findsNothing);
    expect(find.text('Night shift mix'), findsOneWidget);
    tester.view.physicalSize = const Size(900, 720);
    await tester.pumpAndSettle();
    expect(find.byType(FullPlayer), findsNothing);
    expect(find.byType(MiniPlayer), findsOneWidget);
    for (final width in [720.0, 719.0, 400.0, 1099.0, 1100.0]) {
      tester.view.physicalSize = Size(width, 560);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(dock, findsOneWidget);
      expect(find.byType(FullPlayer), findsNothing);
      expect(find.byIcon(Icons.replay_10),
          width >= 720 ? findsOneWidget : findsNothing);
    }
    expect(player.episodeStarts, 1);
  });

  testWidgets(
      'weekday sleeves stay square and adapt to the available space and text size',
      (tester) async {
    PlatformUtils.debugIsDesktopOverride = true;
    addTearDown(() => PlatformUtils.debugIsDesktopOverride = null);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final shows = [
      for (final name in [
        'The longest show in the catalogue - DJ One',
        'Subfactory - DJ Two',
        'Rinse N Wash - DJ Three'
      ])
        Show(name: name, episodes: [
          _archiveEpisode('[2026.11.06] A long recording title', name, name)
        ])
    ];
    final data = ApiResponse(
        live: 'https://example.com/live',
        archive: {'Monday': ArchiveDay(day: 'Monday', shows: shows)});
    await tester.pumpWidget(_archiveTestApp(_RefreshApiService(data, data)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();
    final covers = find.descendant(
        of: find.byType(ShowListItem), matching: find.byType(PlayerHeroCover));
    Rect cover(int i) => tester.getRect(covers.at(i));
    expect(cover(0).height, closeTo(cover(0).width, .01));
    expect(cover(1).top, cover(0).top);
    expect(cover(2).top, greaterThan(cover(0).bottom));
    tester.view.physicalSize = const Size(1140, 790);
    await tester.pumpAndSettle();
    expect(cover(2).top, cover(0).top);
    tester.view.physicalSize = const Size(320, 640);
    tester.platformDispatcher.textScaleFactorTestValue = 1.8;
    await tester.pumpAndSettle();
    expect(cover(1).top, greaterThan(cover(0).bottom));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Play latest starts the newest valid date from a saved show',
      (tester) async {
    const name = 'Xposure';
    final newest = _archiveEpisode('20261209-220110-New', name, 'new');
    final player = _FakeAudioPlayerService();
    final archive = ApiResponse(live: 'https://example.com/live', archive: {
      'Friday': ArchiveDay(day: 'Friday', shows: [
        Show(name: name, episodes: [
          _archiveEpisode('[2026.13.02] Invalid', name, 'invalid'),
          _archiveEpisode('Undated', name, 'undated'),
          _archiveEpisode('[2026.11.24] Old', name, 'old'),
          newest,
        ]),
      ]),
    });
    await tester.pumpWidget(
        _archiveTestApp(_RefreshApiService(archive, archive), player: player));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(name));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Play latest'));
    await tester.pumpAndSettle();
    expect(player.currentEpisode?.id, newest.id);
  });

  testWidgets('Stale cache with unchanged v2 updated preserves cached days', (
    tester,
  ) async {
    final storage = StorageService();
    final updated = DateTime.utc(2026, 12, 3, 5);
    final cached = ApiResponse(
      live: 'https://example.com/live',
      updated: updated,
      archiveDayUrls: const {
        'Monday': 'https://bd.maido.io/v2/archive/monday.json',
      },
      archive: {
        'Monday': ArchiveDay(
          day: 'Monday',
          shows: [Show(name: 'Preserved Show', episodes: [])],
        ),
      },
    );
    await storage.saveCachedArchive(
      cached,
      fetchedAt: DateTime.utc(2026, 12, 3, 5, 0),
    );

    final api = _V2ProgressiveApiService(
      updated: updated,
      days: {
        'Monday': ArchiveDay(
          day: 'Monday',
          shows: [Show(name: 'Should Not Refetch', episodes: [])],
        ),
      },
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: HomeScreen(
          apiService: api,
          playerService: _FakeAudioPlayerService(),
          storageService: storage,
          now: () => DateTime.utc(2026, 12, 3, 6, 30),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(api.manifestCalls, 1);
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();
    expect(api.dayFetchCalls, isEmpty);
    expect(find.text('Preserved Show'), findsOneWidget);
  });

  testWidgets('Archive pull-to-refresh handles empty days and failed fetches', (
    tester,
  ) async {
    final initial = _archiveResponse({'Friday': null});
    final refreshed = _archiveResponse({
      'Monday': 'New Monday',
      'Friday': 'New Friday',
    });
    final api = _RefreshApiService(initial, refreshed);
    await tester.pumpWidget(_archiveTestApp(api));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();
    expect(find.text('No shows on Friday'), findsOneWidget);
    expect(api.fetchCallCount, 1);

    await tester.drag(find.byType(RefreshIndicator), const Offset(0, 320));
    await tester.pumpAndSettle();
    expect(api.fetchCallCount, 2);
    expect(api.nowPlayingCallCount, 2);
    expect(find.text('New Friday'), findsOneWidget);
    expect(
      (await StorageService().getCachedArchive())?.toJson(),
      refreshed.toJson(),
    );

    await tester.drag(find.byType(RefreshIndicator), const Offset(0, 320));
    await tester.pumpAndSettle();
    expect(api.fetchCallCount, 3);
    expect(find.text('New Friday'), findsOneWidget);
    expect(
      find.text('Could not refresh archive. Showing saved copy.'),
      findsOneWidget,
    );
    expect(
      (await StorageService().getCachedArchive())?.toJson(),
      refreshed.toJson(),
    );
  });

  testWidgets(
      'selecting an episode in the archive opens its player and reopens it without restarting',
      (tester) async {
    final api = _PendingApiService();
    final player = _FakeAudioPlayerService();
    final mix = Episode(
        name: 'Midnight mix',
        show: 'Night shift',
        url: 'https://example.com/mix',
        encodedUrl: 'https://example.com/mix');
    api._completer
        .complete(ApiResponse(live: 'https://example.com/live', archive: {
      'Monday': ArchiveDay(day: 'Monday', shows: [
        Show(name: mix.show, episodes: [mix])
      ])
    }));
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.darkTheme,
        home: HomeScreen(
            apiService: api,
            playerService: player,
            storageService: StorageService())));
    await tester.pumpAndSettle();

    for (var selection = 0; selection < 2; selection++) {
      await tester.tap(find.text('Archive'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(mix.show));
      await tester.pumpAndSettle();
      await tester.tap(find.text(mix.name));
      await tester.pumpAndSettle();
      expect(find.byType(FullPlayer), findsOneWidget);
      expect(find.text(mix.name), findsOneWidget);
      expect(player.episodeStarts, 1);
    }
  });

  testWidgets('following from show pages and rows builds the latest feed',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final older = _archiveEpisode('[2026.11.20] Older set', 'Night shift', '1');
    final newest =
        _archiveEpisode('[2026.12.02] Newest set', 'Night shift', '2');
    final middle =
        _archiveEpisode('[2026.11.25] Another set', 'Day shift', '3');
    final undated = _archiveEpisode('Undated set', 'Day shift', '4');
    final api = _PendingApiService();
    api._completer.complete(ApiResponse(
      live: 'https://example.com/live',
      archive: {
        'Monday': ArchiveDay(day: 'Monday', shows: [
          Show(name: older.show, episodes: [older, newest]),
        ]),
        'Friday': ArchiveDay(day: 'Friday', shows: [
          Show(name: middle.show, episodes: [undated, middle]),
        ]),
      },
    ));
    await tester.pumpWidget(_archiveTestApp(api));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Following'));
    await tester.pumpAndSettle();
    expect(find.text('No followed shows yet'), findsOneWidget);
    expect(find.byType(RefreshIndicator), findsOneWidget);

    await tester.tap(find.text('Mon'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(older.show));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Follow'));
    await tester.pumpAndSettle();
    expect(find.text('Following'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byTooltip('Unfollow show'), findsOneWidget);

    await tester.tap(find.text('Fri'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Follow show'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Unfollow show'), findsOneWidget);

    await tester.tap(find.widgetWithText(Tab, 'Following'));
    await tester.pumpAndSettle();
    expect(find.text('LATEST FROM YOUR SHOWS'), findsOneWidget);
    expect(
      tester
          .widgetList<EpisodeListItem>(find.byType(EpisodeListItem))
          .map((row) => row.episode.id),
      [newest.id, middle.id, older.id, undated.id],
    );

    await StorageService().saveProgress(_progressFor(middle, DateTime.now()));
    await tester.pumpAndSettle();
    final cover = find.byKey(ValueKey('filter-${older.show}'));
    await tester.tap(cover);
    await tester.pumpAndSettle();
    expect(find.text('All shows'), findsOneWidget);
    expect(find.text('Continue listening'), findsOneWidget);
    expect(find.text(middle.title), findsOneWidget);
    expect(
        tester
            .widgetList<EpisodeListItem>(find.byType(EpisodeListItem))
            .map((row) => row.episode.id),
        [newest.id, older.id]);
    expect(find.text('Wed, 2 Dec 2026'), findsOneWidget);
    await StorageService().clearProgress(middle.id);
    await tester.pumpAndSettle();
    await tester.tap(cover);
    await tester.pumpAndSettle();
    expect(find.text(middle.title), findsOneWidget);
    await tester.tap(cover);
    await tester.pumpAndSettle();
    await tester.tap(find.text('All shows'));
    await tester.pumpAndSettle();
    expect(find.text(middle.title), findsOneWidget);
    await tester.tap(cover);
    await tester.pumpAndSettle();
    await tester.longPress(cover);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Following'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(cover, findsNothing);
    expect(find.text(newest.title), findsNothing);
    expect(find.text(middle.title), findsOneWidget);
  });

  testWidgets('archive search groups matching shows and plays guest results',
      (tester) async {
    final player = _FakeAudioPlayerService();
    final older =
        _archiveEpisode('[2026.11.20] Guest B2B set', 'Day shift', '1');
    final newest =
        _archiveEpisode('Guest [2026.12.02]B2B session', 'Night shift', '2');
    final api = _PendingApiService();
    api._completer.complete(ApiResponse(
      live: 'https://example.com/live',
      archive: {
        'Monday': ArchiveDay(day: 'Monday', shows: [
          Show(name: 'Guest B2B Radio', episodes: []),
          Show(name: older.show, episodes: [older]),
        ]),
        'Friday': ArchiveDay(day: 'Friday', shows: [
          Show(name: newest.show, episodes: [newest]),
        ]),
      },
    ));
    await tester.pumpWidget(_archiveTestApp(api, player: player));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Search shows and episodes'));
    await tester.pumpAndSettle();
    final search = find.byType(TextField);
    await tester.enterText(search, 'no match');
    await tester.pumpAndSettle();
    expect(find.text('No shows or episodes match "no match"'), findsOneWidget);

    await tester.enterText(search, 'gUeSt B2b');
    await tester.pumpAndSettle();
    expect(find.text('SHOWS'), findsOneWidget);
    expect(find.text('EPISODES'), findsOneWidget);
    final showRow = tester.widget<ShowListItem>(find.byType(ShowListItem));
    expect(showRow.show.name, 'Guest B2B Radio');
    expect(showRow.dayLabel, 'Monday');
    expect(
      tester
          .widgetList<EpisodeListItem>(find.byType(EpisodeListItem))
          .map((row) => row.episode.id),
      [newest.id, older.id],
    );

    await tester.tap(find.text(newest.title));
    await tester.pumpAndSettle();
    expect(player.currentEpisode, same(newest));
    expect(player.episodeStarts, 1);
    expect(find.byType(FullPlayer), findsOneWidget);
  });

  testWidgets('Desktop adaptive navigation highlights the Radio destination', (
    tester,
  ) async {
    PlatformUtils.debugIsDesktopOverride = true;
    addTearDown(() => PlatformUtils.debugIsDesktopOverride = null);
    int? selectedIndex;

    const destinations = [
      NavigationItem(
        icon: Icons.radio_outlined,
        selectedIcon: Icons.radio,
        label: 'Radio',
        index: 0,
        isProminent: true,
      ),
      NavigationItem(
        icon: Icons.library_music_outlined,
        selectedIcon: Icons.library_music,
        label: 'Archive',
        index: 1,
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: AdaptiveNavigation(
          currentIndex: 0,
          onDestinationSelected: (index) => selectedIndex = index,
          destinations: destinations,
          content: const SizedBox.shrink(),
        ),
      ),
    );

    final Icon activeRadioIcon = tester.widget(find.byIcon(Icons.radio));
    expect(activeRadioIcon.color, isNotNull);

    await tester.tap(find.text('Archive'));
    await tester.pump();
    expect(selectedIndex, 1);
  });

  testWidgets('MiniPlayer dock appears on browse tabs while audio is active', (
    tester,
  ) async {
    final api = _PendingApiService();
    final player = _FakeAudioPlayerService();
    final mix = Episode(
      name: '[2026.11.16] Midnight mix',
      show: 'Night shift',
      url: 'https://example.com/mix',
      encodedUrl: 'https://example.com/mix',
    );
    api._completer.complete(
      ApiResponse(
        live: 'https://example.com/live',
        archive: {
          'Monday': ArchiveDay(
            day: 'Monday',
            shows: [
              Show(name: mix.show, episodes: [mix]),
            ],
          ),
        },
      ),
    );

    await player.playEpisode(mix);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: HomeScreen(
          apiService: api,
          playerService: player,
          storageService: StorageService(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(FullPlayer), findsOneWidget);
    expect(find.byType(MiniPlayer), findsNothing);

    for (final label in [
      'Archive',
      'Favourites',
      if (DownloadService.isSupported) 'Downloads',
    ]) {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(find.byType(MiniPlayer), findsOneWidget);
    }

    await tester.tap(find.descendant(
        of: find.byType(MiniPlayer), matching: find.byType(PlayerHeroCover)));
    await tester.pumpAndSettle();
    expect(find.byType(FullPlayer), findsOneWidget);
    expect(find.byType(MiniPlayer), findsNothing);
  });

  testWidgets('HomeScreen aligns supported mobile destinations evenly', (
    tester,
  ) async {
    PlatformUtils.debugIsDesktopOverride = false;
    addTearDown(() => PlatformUtils.debugIsDesktopOverride = null);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final api = _PendingApiService();
    api._completer.complete(
      ApiResponse(live: 'https://example.com/live', archive: {}),
    );

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.darkTheme,
      home: HomeScreen(
        apiService: api,
        playerService: _FakeAudioPlayerService(),
        storageService: StorageService(),
      ),
    ));
    await tester.pumpAndSettle();

    final navigation =
        tester.widget<AdaptiveNavigation>(find.byType(AdaptiveNavigation));
    final labels = [
      'Radio',
      'Archive',
      'Favourites',
      if (DownloadService.isSupported) 'Downloads',
    ];
    expect(navigation.destinations.map((item) => item.label), labels);
    expect(
      navigation.destinations.map((item) => item.index),
      List.generate(labels.length, (index) => index),
    );
    expect(
        navigation.destinations.singleWhere((item) => item.isProminent).label,
        'Radio');

    final centers =
        labels.map((label) => tester.getCenter(find.text(label))).toList();
    final spacing = centers[1].dx - centers[0].dx;
    for (var index = 1; index < centers.length; index++) {
      expect(centers[index].dy, closeTo(centers[0].dy, 0.5));
      expect(centers[index].dx - centers[index - 1].dx, closeTo(spacing, 1.5));
    }
  });

  testWidgets(
      'HomeScreen preserves tab state across switches and ignores position-only ticks',
      (tester) async {
    final api = _PendingApiService();
    final player = _FakeAudioPlayerService();
    final storage = StorageService();
    final mix = Episode(
      name: '[2026.11.16] Midnight mix',
      show: 'Night shift',
      url: 'https://example.com/mix',
      encodedUrl: 'https://example.com/mix',
    );
    api._completer.complete(
      ApiResponse(
        live: 'https://example.com/live',
        archive: {
          'Monday': ArchiveDay(
            day: 'Monday',
            shows: [
              Show(name: mix.show, episodes: [mix]),
            ],
          ),
        },
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: HomeScreen(
          apiService: api,
          playerService: player,
          storageService: storage,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Open Archive, enter a search query, switch to Radio, and return to Archive.
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Search shows and episodes'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Night');
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ShowListItem, 'Night shift'), findsOneWidget);

    await tester.tap(find.text('Radio'));
    await tester.pumpAndSettle();
    expect(find.byType(FullPlayer), findsOneWidget);

    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();
    // Search query is preserved because the tab stayed mounted in IndexedStack.
    expect(find.text('Night'), findsOneWidget);

    // Open Favourites while empty, then favourite an episode via StorageService:
    // FavouritesScreen should update reactively without needing to recreate the tab.
    await tester.tap(find.text('Favourites'));
    await tester.pumpAndSettle();
    expect(find.text('No favourites yet'), findsOneWidget);

    await storage.addToFavourites(mix.id);
    await tester.pumpAndSettle();
    expect(find.text('Midnight mix'), findsOneWidget);

    // Emit position ticks and verify the widget tree stays healthy without errors.
    player.emitPosition(const Duration(seconds: 5));
    player.emitPosition(const Duration(seconds: 10));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'title bar inset moves controls and preserves state in full screen',
      (tester) async {
    final inset = ValueNotifier(EdgeInsets.zero);
    addTearDown(inset.dispose);
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => AppSafeAreaMediaQuery(
        insetsOverride: inset,
        child: child!,
      ),
      home: const Scaffold(body: SafeArea(child: TextField())),
    ));
    final field = find.byType(TextField);
    final state = tester.state(field);
    for (final height in [32.0, 0.0]) {
      inset.value = EdgeInsets.only(top: height);
      await tester.pump();
      expect(tester.getTopLeft(field).dy, height);
      expect(tester.state(field), same(state));
    }
  });

  test('mergeAppSafeArea avoids double padding and respects keyboard insets',
      () {
    const base = MediaQueryData(
      size: Size(393, 852),
      viewPadding: EdgeInsets.only(top: 20),
      padding: EdgeInsets.only(top: 20),
    );
    final merged = mergeAppSafeArea(
      base,
      const EdgeInsets.only(top: 59, bottom: 34),
    );
    expect(merged.viewPadding, const EdgeInsets.only(top: 59, bottom: 34));
    expect(merged.padding, const EdgeInsets.only(top: 59, bottom: 34));

    // When a native/future Flutter web view already provides the same insets,
    // merging must not double-pad.
    final alreadyPadded = mergeAppSafeArea(
      merged,
      const EdgeInsets.only(top: 59, bottom: 34),
    );
    expect(
      alreadyPadded.viewPadding,
      const EdgeInsets.only(top: 59, bottom: 34),
    );
    expect(alreadyPadded.padding, const EdgeInsets.only(top: 59, bottom: 34));

    // When the soft keyboard is visible, bottom padding collapses to zero
    // while viewPadding preserves the hardware inset.
    final withKeyboard = mergeAppSafeArea(
      base.copyWith(viewInsets: const EdgeInsets.only(bottom: 300)),
      const EdgeInsets.only(top: 59, bottom: 34),
    );
    expect(
      withKeyboard.viewPadding,
      const EdgeInsets.only(top: 59, bottom: 34),
    );
    expect(withKeyboard.padding, const EdgeInsets.only(top: 59, bottom: 0));
  });

  testWidgets(
      'AppSafeAreaMediaQuery lifts mobile bottom nav above iOS home indicator',
      (tester) async {
    PlatformUtils.debugIsDesktopOverride = false;
    addTearDown(() => PlatformUtils.debugIsDesktopOverride = null);
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final insets = ValueNotifier<EdgeInsets>(
      const EdgeInsets.only(top: 59, bottom: 34),
    );
    addTearDown(insets.dispose);

    const destinations = [
      NavigationItem(
        icon: Icons.radio_outlined,
        selectedIcon: Icons.radio,
        label: 'Radio',
        index: 0,
        isProminent: true,
      ),
      NavigationItem(
        icon: Icons.library_music_outlined,
        selectedIcon: Icons.library_music,
        label: 'Archive',
        index: 1,
      ),
      NavigationItem(
        icon: Icons.favorite_outline,
        selectedIcon: Icons.favorite,
        label: 'Favourites',
        index: 2,
      ),
      NavigationItem(
        icon: Icons.download_outlined,
        selectedIcon: Icons.download,
        label: 'Downloads',
        index: 3,
      ),
    ];

    int? selectedIndex;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        builder: (context, child) => AppSafeAreaMediaQuery(
          insetsOverride: insets,
          child: child ?? const SizedBox.shrink(),
        ),
        home: AdaptiveNavigation(
          currentIndex: 0,
          onDestinationSelected: (index) => selectedIndex = index,
          destinations: destinations,
          content: const SizedBox.shrink(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Every nav item's label must sit completely clear of the 34px Home Indicator zone.
    const homeIndicatorTop = 852.0 - 34.0;
    for (final label in ['Radio', 'Archive', 'Favourites', 'Downloads']) {
      final rect = tester.getRect(find.text(label));
      expect(
        rect.bottom,
        lessThan(homeIndicatorTop),
        reason: '$label overlaps the iPhone Home Indicator zone',
      );
    }

    await tester.tap(find.text('Archive'));
    await tester.pump();
    expect(selectedIndex, 1);

    await tester.tap(find.text('Favourites'));
    await tester.pump();
    expect(selectedIndex, 2);

    await tester.tap(find.text('Downloads'));
    await tester.pump();
    expect(selectedIndex, 3);
  });
}

Widget _archiveTestApp(ApiService api,
        {AudioPlayerService? player, DateTime? now}) =>
    MaterialApp(
      theme: AppTheme.darkTheme,
      home: HomeScreen(
        apiService: api,
        playerService: player ?? _FakeAudioPlayerService(),
        now: () => now ?? DateTime.utc(2026, 12, 3),
        storageService: StorageService(),
      ),
    );

Episode _archiveEpisode(String name, String show, String path) {
  final url = 'https://example.com/$path.mp3';
  return Episode(name: name, show: show, url: url, encodedUrl: url);
}

ListeningProgress _progressFor(Episode episode, DateTime lastPlayed) =>
    ListeningProgress(
      episodeId: episode.id,
      episodeName: episode.name,
      showName: episode.show,
      position: const Duration(minutes: 12),
      duration: const Duration(minutes: 58),
      lastPlayed: lastPlayed,
    );

class _IdleAudioBackend extends Fake implements audio.AudioPlayer {
  @override
  Stream<audio.PlayerEvent> get playerEventStream => const Stream.empty();
  @override
  Stream<audio.IcyMetadata?> get icyMetadataStream => const Stream.empty();
  @override
  Stream<audio.PlayerState> get playerStateStream => const Stream.empty();
  @override
  Stream<Duration> get positionStream => const Stream.empty();
  @override
  Stream<Duration?> get durationStream => const Stream.empty();
  @override
  Stream<audio.PlayerException> get errorStream => const Stream.empty();
  @override
  Future<void> setVolume(double volume) async {}
  @override
  Future<void> dispose() async {}
}

ApiResponse _archiveResponse(
  Map<String, String?> showsByDay, {
  String live = 'https://example.com/live',
}) =>
    ApiResponse(
      live: live,
      updated: DateTime.utc(2026, 3, 19),
      archive: {
        for (final MapEntry(key: day, value: showName) in showsByDay.entries)
          day: ArchiveDay(
            day: day,
            shows: [
              if (showName != null)
                Show(
                  name: showName,
                  episodes: [
                    Episode(
                      name: '$showName mix',
                      show: showName,
                      url: 'https://example.com/$day.mp3',
                      encodedUrl: 'https://example.com/$day.mp3',
                    ),
                  ],
                ),
            ],
          ),
      },
    );

class _ControlledApi extends ApiService {
  final manifest = Completer<ApiResponse>();
  var schedule = Completer<List<ScheduledShow>>();
  final days = <String, List<Completer<ArchiveDay>>>{};
  int polls = 0;
  bool deferPolls = false;
  final pendingPolls = <Completer<String?>>[];
  int scheduleCalls = 0;

  @override
  Future<ApiResponse> fetchArchive() => manifest.future;

  @override
  Future<List<ScheduledShow>> fetchSchedule(String url) {
    scheduleCalls++;
    return schedule.future;
  }

  @override
  Future<ArchiveDay> fetchArchiveDay(String day, String url) {
    final pending = Completer<ArchiveDay>();
    (days[day] ??= []).add(pending);
    return pending.future;
  }

  @override
  Future<String?> fetchNowPlaying() async {
    polls++;
    if (!deferPolls) return null;
    final pending = Completer<String?>();
    pendingPolls.add(pending);
    return pending.future;
  }
}

class _RefreshApiService extends ApiService {
  _RefreshApiService(this.initial, this.refreshed);

  final ApiResponse initial;
  final ApiResponse refreshed;
  int fetchCallCount = 0;
  int nowPlayingCallCount = 0;

  @override
  Future<ApiResponse> fetchArchive() async {
    switch (++fetchCallCount) {
      case 1:
        return initial;
      case 2:
        return refreshed;
      default:
        throw Exception('backend unreachable');
    }
  }

  @override
  Future<String?> fetchNowPlaying() async {
    nowPlayingCallCount++;
    return null;
  }
}

class _PendingApiService extends ApiService {
  final Completer<ApiResponse> _completer = Completer<ApiResponse>();
  String? nowPlaying;

  @override
  Future<ApiResponse> fetchArchive() => _completer.future;

  @override
  Future<String?> fetchNowPlaying() async => nowPlaying;
}

class _FailingApiService extends ApiService {
  @override
  Future<String?> fetchNowPlaying() async => null;

  int fetchCallCount = 0;

  @override
  Future<ApiResponse> fetchArchive() {
    fetchCallCount += 1;
    throw Exception('backend unreachable');
  }
}

class _V2ProgressiveApiService extends ApiService {
  _V2ProgressiveApiService({
    required this.updated,
    required this.days,
    Set<String> failingDaysOnce = const {},
  }) : _failingDaysOnce = Set.of(failingDaysOnce);

  final DateTime updated;
  final Map<String, ArchiveDay> days;
  final Set<String> _failingDaysOnce;
  int manifestCalls = 0;
  final List<String> dayFetchCalls = [];

  @override
  Future<String?> fetchNowPlaying() async => null;

  @override
  Future<ApiResponse> fetchArchive() async {
    manifestCalls++;
    return ApiResponse(
      live: 'https://example.com/live',
      archive: const {},
      archiveDayUrls: {
        for (final day in days.keys)
          day: 'https://bd.maido.io/v2/archive/${day.toLowerCase()}.json',
      },
      updated: updated,
    );
  }

  @override
  Future<ArchiveDay> fetchArchiveDay(String day, String url) async {
    dayFetchCalls.add(day);
    if (_failingDaysOnce.remove(day)) {
      throw Exception('temporary failure for $day');
    }
    return days[day]!;
  }
}

class _FakeAudioPlayerService extends ChangeNotifier with FakePlayerQueue {
  String? _icyTitle;
  String? _fallbackTitle;
  final liveStarts = <String>[];
  final skips = <Duration>[];
  int playPauseCalls = 0;
  PlayerState playbackState = PlayerState.idle;

  @override
  String? get liveNowPlaying => (isLive ? _icyTitle : null) ?? _fallbackTitle;

  @override
  void updateLiveMetadata(String? title) {
    _fallbackTitle = title;
    notifyListeners();
  }

  void emitIcyTitle(String? title) {
    _icyTitle = title;
    notifyListeners();
  }

  @override
  PlayerState get state =>
      isReconnecting ? PlayerState.buffering : playbackState;

  @override
  bool get isEpisodeRestored => false;

  @override
  bool get hasSleepTimer => false;

  @override
  Duration? get sleepTimerRemaining => null;

  @override
  bool get sleepTimerEndOfEpisode => false;

  @override
  Episode? currentEpisode;

  int episodeStarts = 0;
  List<Episode>? lastShow;

  @override
  bool isLive = false;

  @override
  bool isReconnecting = false;

  void emitReconnecting(bool value) {
    isReconnecting = value;
    notifyListeners();
  }

  Duration _position = Duration.zero;

  @override
  Duration get position => _position;

  void emitPosition(Duration next) {
    _position = next;
    notifyListeners();
  }

  @override
  Duration duration = Duration.zero;

  @override
  String? get error => null;

  @override
  bool get hasError => false;

  @override
  bool get isPlaying => playbackState == PlayerState.playing;

  @override
  bool get isLoading => isReconnecting;

  @override
  Future<void> pause() async {}

  @override
  Future<void> play() async {}

  @override
  Future<void> playEpisode(
    Episode episode, {
    Duration? startPosition,
    List<Episode>? showEpisodes,
  }) async {
    isLive = false;
    currentEpisode = episode;
    lastShow = showEpisodes;
    episodeStarts++;
    notifyListeners();
  }

  @override
  Future<void> playLiveStream(String url) async {
    liveStarts.add(url);
    isLive = true;
    currentEpisode = null;
    notifyListeners();
  }

  @override
  Future<void> seek(Duration position) async {}

  @override
  Future<void> skipBackward(Duration duration) async => skips.add(-duration);

  @override
  Future<void> skipForward(Duration duration) async => skips.add(duration);

  @override
  Future<void> stop() async {}

  @override
  Future<void> togglePlayPause() async {
    playPauseCalls++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
