import 'package:bassdrive_radio/ui/theme/app_theme_tokens.dart';
import 'package:bassdrive_radio/widgets/adaptive_navigation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _tabs = [
  NavigationItem(
      icon: Icons.radio, label: 'Radio', index: 0, isProminent: true),
  NavigationItem(icon: Icons.library_music, label: 'Archive', index: 1),
  NavigationItem(icon: Icons.favorite, label: 'Favourites', index: 2),
  NavigationItem(icon: Icons.download, label: 'Downloads', index: 3),
];

Future<void> _pumpNavigation(WidgetTester tester,
    {bool reduceMotion = false, int count = 4}) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  var selected = 0;
  await tester.pumpWidget(MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: reduceMotion),
      child: StatefulBuilder(
        builder: (context, setState) => AdaptiveNavigation(
          currentIndex: selected,
          onDestinationSelected: (index) => setState(() => selected = index),
          destinations: _tabs.take(count).toList(),
          content: const SizedBox.shrink(),
          isAudioPlaying: true,
          isLiveAudio: true,
          bottomDock: selected == 0 ? null : const SizedBox(height: 60),
        ),
      ),
    ),
  ));
}

void main() {
  testWidgets('playback and the mini-player keep all destinations aligned',
      (tester) async {
    await _pumpNavigation(tester);
    final radio = find.byIcon(Icons.radio);
    final downloads = find.byIcon(Icons.download);
    final start = tester.getCenter(radio);
    expect(tester.widget<Icon>(radio).color, AppStyle.jacket.signal);
    await tester.tap(find.text('Downloads'));
    await tester.pumpAndSettle();
    expect(tester.getCenter(radio), start);
    expect(tester.getCenter(downloads).dy, start.dy);
    expect(tester.widget<Icon>(downloads).color, AppStyle.jacket.signal);
    expect(tester.widget<Icon>(radio).color, AppStyle.jacket.textMuted);
  });

  testWidgets('three destinations have equal space with reduced motion',
      (tester) async {
    await _pumpNavigation(tester, reduceMotion: true, count: 3);
    await tester.tap(find.text('Favourites'));
    await tester.pump();
    expect(tester.getCenter(find.byIcon(Icons.favorite)).dx, 300);
    expect(tester.widget<Icon>(find.byIcon(Icons.favorite)).color,
        AppStyle.jacket.signal);
  });
}
