import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../ui/player/station_wordmark.dart';
import '../ui/player/tablet_player.dart';
import '../ui/theme/app_theme_tokens.dart';
import '../ui/theme/interaction.dart';
import 'adaptive_navigation.dart';

enum TabletPanel { history, schedule, moments, queue, search }

/// The library stays in the same element across rotation and window resizing.
class TabletLayout extends StatelessWidget {
  const TabletLayout({
    super.key,
    required this.mode,
    required this.browsing,
    required this.recording,
    required this.tint,
    required this.player,
    required this.library,
    required this.destinations,
    required this.selected,
    required this.onSelect,
    required this.onSearch,
    required this.menu,
  });

  final TabletPlayerMode mode;
  final bool browsing;
  final bool recording;
  final Color tint;
  final Widget player, library, menu;
  final List<NavigationItem> destinations;
  final int selected;
  final ValueChanged<int> onSelect;
  final VoidCallback onSearch;

  static bool supported(BuildContext context) {
    final window = MediaQuery.sizeOf(context);
    return !kIsWeb &&
        defaultTargetPlatform == TargetPlatform.iOS &&
        window.width >= 520 &&
        window.shortestSide >= 500;
  }

  static TabletPlayerMode modeFor(BuildContext context,
      {required bool browsing}) {
    final window = MediaQuery.sizeOf(context);
    if (window.width >= 960 && window.width >= window.height) {
      return TabletPlayerMode.side;
    }
    if ((window.width < 700 && browsing) ||
        window.height < 670 ||
        MediaQuery.viewInsetsOf(context).bottom > 0) {
      return TabletPlayerMode.compact;
    }
    return TabletPlayerMode.across;
  }

  Widget _tab(BuildContext context, NavigationItem item, double space) {
    final style = context.appStyle;
    final active = selected == item.index;
    final color = active ? style.signal : style.textSecondary;
    final labels = space >= 455 || (space >= 305 && active);
    final icons = !labels || space >= 594 || active;
    const shape = StadiumBorder();
    return Semantics(
      selected: active,
      button: true,
      label: labels ? null : item.label,
      child: Material(
        color: active ? style.signalSurface : Colors.transparent,
        shape: shape,
        child: AppInkWell(
          shape: shape,
          onTap: () => onSelect(item.index),
          child: Container(
            constraints: const BoxConstraints(minHeight: 46, minWidth: 46),
            padding: EdgeInsets.symmetric(
                horizontal: space >= 594
                    ? 19
                    : space >= 455
                        ? 13
                        : 10),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (icons)
                Icon(item.isProminent ? Icons.sensors_rounded : item.icon,
                    size: 22, color: color),
              if (labels && icons) const SizedBox(width: 8),
              if (labels)
                Text(item.label,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontSize: space >= 594 ? 17 : 15, color: color)),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    final style = context.appStyle;
    final chrome = BoxDecoration(
      color: style.textPrimary.withValues(alpha: .045),
      borderRadius: BorderRadius.circular(36),
      border: Border.all(color: style.textPrimary.withValues(alpha: .10)),
    );
    return LayoutBuilder(builder: (context, box) {
      final narrow = box.maxWidth < 750;
      final margin = narrow
          ? 14.0
          : box.maxWidth < 960
              ? 24.0
              : 36.0;
      final wing = narrow
          ? 110.0
          : box.maxWidth < 960
              ? 135.0
              : 164.0;
      final available = box.maxWidth - 2 * (margin + wing);
      final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
      final space = available / math.max(1, scale);
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: margin, vertical: 8),
        child: Row(children: [
          SizedBox(
              width: wing,
              child: Align(
                  alignment: Alignment.centerLeft,
                  child: AppInkWell(
                      onTap: () => onSelect(0),
                      child: StationWordmark(width: wing - 12)))),
          Expanded(
              child: Center(
                  child: DecoratedBox(
            decoration: chrome,
            child: Padding(
                padding: const EdgeInsets.all(5),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  for (final item in destinations) _tab(context, item, space)
                ])),
          ))),
          SizedBox(
              width: wing,
              child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                DecoratedBox(
                    decoration: chrome,
                    child: IconButton(
                        tooltip: 'Search shows and episodes',
                        icon: const Icon(Icons.search_rounded, size: 26),
                        onPressed: onSearch)),
                SizedBox(width: narrow ? 6 : 12),
                DecoratedBox(decoration: chrome, child: menu),
              ])),
        ]),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final style = context.appStyle;
    final side = mode == TabletPlayerMode.side;
    final theme = Theme.of(context);
    // Nested library screens share the player's background.
    final content = Theme(
        data: theme.copyWith(
            scaffoldBackgroundColor: Colors.transparent,
            appBarTheme: theme.appBarTheme
                .copyWith(backgroundColor: Colors.transparent)),
        child: library);
    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
            gradient: RadialGradient(
          center:
              side ? const Alignment(-.7, -.52) : const Alignment(-.55, -.82),
          radius: .86,
          colors: [
            style.isShortwave
                ? style.background
                : Color.lerp(style.background, tint, .52)!,
            style.background
          ],
        )),
        child: SafeArea(
            child: Column(children: [
          _header(context),
          Expanded(child: LayoutBuilder(builder: (context, bounds) {
            final narrow = bounds.maxWidth < 700;
            final height = switch (mode) {
              TabletPlayerMode.side => null,
              TabletPlayerMode.compact => recording ? 138.0 : 96.0,
              TabletPlayerMode.across => browsing
                  ? (recording ? 286.0 : 210.0)
                  : narrow
                      ? (recording ? 278.0 : 206.0)
                      : (bounds.maxWidth * .39).clamp(310.0, 400.0),
            };
            // Leave room for search and filters when a keyboard is showing.
            final minHeight = (height ?? 0) + 360;
            final panes = Flex(
              direction: side ? Axis.horizontal : Axis.vertical,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                    width: side ? bounds.maxWidth * .486 : null,
                    height: height,
                    child: player),
                if (side)
                  VerticalDivider(
                      width: 1, indent: 44, endIndent: 40, color: style.outline)
                else
                  Divider(
                      height: 1,
                      indent: narrow ? 24 : 40,
                      endIndent: narrow ? 24 : 40,
                      color: style.outline),
                Expanded(
                    child: Padding(
                        padding: EdgeInsets.fromLTRB(narrow ? 8 : 24,
                            side ? 26 : 10, narrow ? 8 : 24, 0),
                        child: content)),
              ],
            );
            return SingleChildScrollView(
              primary: false,
              child: SizedBox(
                  height: math.max(bounds.maxHeight, minHeight), child: panes),
            );
          })),
        ])),
      ),
    );
  }
}
