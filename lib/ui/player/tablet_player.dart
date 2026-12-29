import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme_tokens.dart';
import '../theme/interaction.dart';
import 'player_view_state.dart';
import 'record_jacket.dart';

enum TabletPlayerMode { side, across, compact }

/// The same transport and timeline stay available beside every library view.
class TabletPlayer extends StatelessWidget {
  const TabletPlayer({
    super.key,
    required this.mode,
    required this.state,
    required this.cover,
    required this.onOpen,
    required this.source,
    required this.transport,
    this.timeline,
    this.error,
    this.timer,
  });

  final TabletPlayerMode mode;
  final PlayerViewState state;
  final Widget cover, source, transport;
  final Widget? timeline, error, timer;
  final VoidCallback? onOpen;

  Widget _art(BuildContext context, double side, {double? width}) {
    if (!context.appStyle.isShortwave && mode != TabletPlayerMode.compact) {
      return RecordJacket(side: side, cover: cover, onOpen: onOpen);
    }
    final art = SizedBox(
      height: side,
      width: width ?? side,
      child: ClipRRect(
          borderRadius:
              BorderRadius.circular(mode == TabletPlayerMode.side ? 0 : 10),
          child: cover),
    );
    if (onOpen == null) return art;
    return Tooltip(
        message: 'Open show archive',
        child: AppInkWell(onTap: onOpen, child: art));
  }

  @override
  Widget build(BuildContext context) {
    final style = context.appStyle;
    final shortwave = style.isShortwave;
    final vertical = mode == TabletPlayerMode.side;
    final compact = mode == TabletPlayerMode.compact;
    final recorded = state.showTimeline;
    final byline = [
      state.byline,
      if (recorded) state.detail else state.slot?.location
    ].whereType<String>().where((s) => s.isNotEmpty).join('  ·  ');
    return LayoutBuilder(builder: (context, box) {
      final width = box.maxWidth;
      final height = box.maxHeight;
      final small = !vertical && (width < 700 || height < 240);
      final titleSize = compact
          ? 20.0
          : vertical
              ? (recorded ? 35.0 : 39.0)
              : (small ? 25.0 : 31.0);
      final title = Text(shortwave ? state.title.toUpperCase() : state.title,
          maxLines: compact ? 1 : 2,
          overflow: TextOverflow.ellipsis,
          textAlign: compact ? TextAlign.left : TextAlign.center,
          style: style.display(size: titleSize * (shortwave ? 1.18 : 1)));
      final controls = FittedBox(fit: BoxFit.scaleDown, child: transport);
      final details = Column(mainAxisSize: MainAxisSize.min, children: [
        if (error != null) error!,
        source,
        SizedBox(
            height: recorded
                ? 4
                : small
                    ? 6
                    : 12),
        title,
        SizedBox(height: small ? 5 : 8),
        Text(byline,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                fontSize: vertical
                    ? 20
                    : small
                        ? 16
                        : 18,
                height: 1.25,
                color: shortwave ? style.signal : style.textSecondary)),
        if (timeline != null)
          FractionallySizedBox(
              widthFactor: vertical ? .83 : 1, child: timeline!)
        else
          SizedBox(height: small ? 14 : 30),
        controls,
        if (timer != null) timer!,
      ]);

      Widget content;
      if (compact) {
        content = Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (error != null) error!,
              Row(children: [
                _art(context, 68),
                const SizedBox(width: 14),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [source, title])),
                const SizedBox(width: 10),
                controls,
              ]),
              if (timeline != null) timeline!,
              if (timer != null) timer!,
            ]));
      } else if (vertical) {
        final room = math.max(136.0, height - (recorded ? 391 : 320));
        final side = math.min((width - 100) / 1.36,
            math.min(room, height * (recorded ? .38 : .49)));
        content = Column(mainAxisSize: MainAxisSize.min, children: [
          if (shortwave)
            _art(context, math.max(150, height - (recorded ? 381 : 291)),
                width: width)
          else ...[
            _art(context, side),
            SizedBox(height: recorded ? 23 : 40),
          ],
          Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: details),
          const SizedBox(height: 12),
        ]);
      } else {
        final pad = width < 700 ? 24.0 : 40.0;
        final side = math.min((width - 2 * pad) * .33, height * .78);
        content = Padding(
            padding: EdgeInsets.symmetric(horizontal: pad),
            child: Row(children: [
              _art(context, side, width: side * 1.36),
              SizedBox(width: small ? 14 : 26),
              Expanded(child: details),
            ]));
      }
      // Large accessibility text and errors can need more than one viewport.
      return SingleChildScrollView(
          primary: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: height),
            child: Center(child: content),
          ));
    });
  }
}
