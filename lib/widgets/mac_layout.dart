import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../ui/player/station_wordmark.dart';
import '../ui/player/tablet_player.dart';
import '../ui/theme/app_theme_tokens.dart';
import '../ui/theme/interaction.dart';
import 'adaptive_navigation.dart';
import 'enum_support.dart';
import 'readable_width.dart';
import 'tablet_layout.dart';

/// Mac windows keep the player and library mounted, including during live resize.
class MacLayout extends StatefulWidget {
  const MacLayout({
    super.key,
    required this.player,
    required this.library,
    required this.tint,
    required this.recording,
    required this.destinations,
    required this.selected,
    required this.panel,
    required this.hasSchedule,
    required this.onSelect,
    required this.onPanel,
    required this.onSettings,
    required this.onBack,
  });

  final Widget player, library;
  final Color tint;
  final bool recording, hasSchedule;
  final List<NavigationItem> destinations;
  final int selected;
  final TabletPanel? panel;
  final ValueChanged<int> onSelect;
  final ValueChanged<TabletPanel> onPanel;
  final VoidCallback onSettings;
  final VoidCallback? onBack;

  // Allow for the rail, player, split handle and the narrower library views.
  static const splitWidth = 790.0;

  static TabletPlayerMode modeFor(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= splitWidth
          ? TabletPlayerMode.side
          : TabletPlayerMode.compact;

  @override
  State<MacLayout> createState() => _MacLayoutState();
}

class _MacLayoutState extends State<MacLayout> {
  static const _menu = MethodChannel('io.maido.bassdrive/library');
  bool _collapsed = false;
  double? _fraction;

  bool get _canExpand => MediaQuery.sizeOf(context).width >= 1050;

  @override
  void initState() {
    super.initState();
    _menu.setMethodCallHandler(_menuCommand);
    FocusManager.instance.addEarlyKeyEventHandler(_navigationKey);
  }

  @override
  void dispose() {
    FocusManager.instance.removeEarlyKeyEventHandler(_navigationKey);
    _menu.setMethodCallHandler(null);
    super.dispose();
  }

  Future<void> _menuCommand(MethodCall call) async {
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    switch (call.method) {
      case 'search':
        widget.onPanel(TabletPanel.search);
      case 'settings':
        widget.onSettings();
    }
  }

  void _toggleSidebar() => setState(() => _collapsed = !_collapsed);

  KeyEventResult _navigationKey(KeyEvent event) {
    if (event is! KeyDownEvent || ModalRoute.of(context)?.isCurrent != true) {
      return KeyEventResult.ignored;
    }
    final keys = HardwareKeyboard.instance;
    if (keys.isShiftPressed || keys.isControlPressed) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (keys.isMetaPressed &&
        keys.isAltPressed &&
        key == LogicalKeyboardKey.keyS &&
        _canExpand) {
      _toggleSidebar();
      return KeyEventResult.handled;
    }
    if (keys.isAltPressed) return KeyEventResult.ignored;
    if (!keys.isMetaPressed) {
      if (key != LogicalKeyboardKey.escape || widget.onBack == null) {
        return KeyEventResult.ignored;
      }
      widget.onBack!();
      return KeyEventResult.handled;
    }
    switch (key) {
      case LogicalKeyboardKey.keyF:
        widget.onPanel(TabletPanel.search);
      case LogicalKeyboardKey.comma:
        widget.onSettings();
      case LogicalKeyboardKey.bracketLeft when widget.onBack != null:
        widget.onBack!();
      default:
        final index = const [
          LogicalKeyboardKey.digit1,
          LogicalKeyboardKey.digit2,
          LogicalKeyboardKey.digit3,
          LogicalKeyboardKey.digit4,
        ].indexOf(key);
        if (index < 0 || index >= widget.destinations.length) {
          return KeyEventResult.ignored;
        }
        widget.onSelect(widget.destinations[index].index);
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final style = context.appStyle;
    final size = MediaQuery.sizeOf(context);
    final side = MacLayout.modeFor(context) == TabletPlayerMode.side;
    final slim = !_canExpand || _collapsed;
    final width = slim ? (size.width < 550 ? 52.0 : 64.0) : 204.0;
    final background = style.isShortwave
        ? style.background
        : Color.lerp(style.background, widget.tint, .53)!;
    return Scaffold(
      body: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: width,
          child: _MacSidebar(
            layout: widget,
            slim: slim,
            toggle: _canExpand ? _toggleSidebar : null,
          ),
        ),
        VerticalDivider(width: 1, color: style.outline),
        Expanded(
            child: DecoratedBox(
          decoration: BoxDecoration(
              gradient: RadialGradient(
            center:
                side ? const Alignment(-.62, -.54) : const Alignment(-.65, -1),
            radius: side ? .84 : .95,
            colors: [background, style.background],
          )),
          child: SafeArea(
            left: false,
            child: LayoutBuilder(builder: (context, box) {
              final total = box.maxWidth;
              const minWidth = 308.0;
              final maxWidth = math.max(minWidth, total - 405);
              final preferred = _fraction == null
                  ? math.min(640.0, total * .465)
                  : total * _fraction!;
              final playerWidth = preferred.clamp(minWidth, maxWidth);
              void resize(double delta) {
                final current = _fraction == null
                    ? playerWidth
                    : (total * _fraction!).clamp(minWidth, maxWidth);
                setState(() => _fraction =
                    (current + delta).clamp(minWidth, maxWidth) / total);
              }

              final playerHeight = widget.recording ? 160.0 : 124.0;
              final padding = side && total - playerWidth > 480 ? 18.0 : 4.0;
              return Flex(
                direction: side ? Axis.horizontal : Axis.vertical,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: side ? playerWidth : null,
                    height: side ? null : playerHeight,
                    child: widget.player,
                  ),
                  if (side)
                    _SplitHandle(
                      onResize: resize,
                      reset: () => setState(() => _fraction = null),
                    )
                  else
                    Divider(
                        height: 1,
                        indent: 18,
                        endIndent: 18,
                        color: style.outline),
                  Expanded(
                      child: Padding(
                    padding:
                        EdgeInsets.fromLTRB(padding, side ? 12 : 6, padding, 0),
                    child: ReadableWidth(child: widget.library),
                  )),
                ],
              );
            }),
          ),
        )),
      ]),
    );
  }
}

class _SplitHandle extends StatelessWidget {
  const _SplitHandle({required this.onResize, required this.reset});
  final ValueChanged<double> onResize;
  final VoidCallback reset;

  @override
  Widget build(BuildContext context) {
    final style = context.appStyle;
    return Semantics(
      label: 'Player width',
      onIncrease: () => onResize(32),
      onDecrease: () => onResize(-32),
      child: MouseRegion(
        cursor: SystemMouseCursors.resizeColumn,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragUpdate: (event) => onResize(event.delta.dx),
          onDoubleTap: reset,
          child: SizedBox(
              width: 10,
              child: Stack(alignment: Alignment.center, children: [
                VerticalDivider(
                    width: 1, indent: 24, endIndent: 32, color: style.outline),
                Container(
                    width: 3,
                    height: 32,
                    decoration: BoxDecoration(
                        color: style.outlineStrong,
                        borderRadius: BorderRadius.circular(2))),
              ])),
        ),
      ),
    );
  }
}

class _MacSidebar extends StatelessWidget {
  const _MacSidebar({required this.layout, required this.slim, this.toggle});

  final MacLayout layout;
  final bool slim;
  final VoidCallback? toggle;

  @override
  Widget build(BuildContext context) {
    final style = context.appStyle;
    final theme = Theme.of(context).textTheme;
    final short = MediaQuery.sizeOf(context).height < 665;
    final shape =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(9));

    Widget item(IconData icon, String label, VoidCallback onTap,
        {bool active = false, String? hint, bool search = false}) {
      final color = active ? style.signal : style.textSecondary;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 1),
        child: Semantics(
          button: true,
          selected: active,
          child: Tooltip(
            message: hint ?? label,
            child: Material(
              color: active
                  ? style.signalSurface
                  : search && !slim
                      ? style.textPrimary.withValues(alpha: .055)
                      : Colors.transparent,
              shape: shape,
              child: AppInkWell(
                onTap: onTap,
                shape: shape,
                child: Container(
                  constraints: BoxConstraints(minHeight: short ? 34 : 40),
                  padding: EdgeInsets.symmetric(horizontal: slim ? 0 : 12),
                  child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(icon, size: slim ? 21 : 19, color: color),
                        if (!slim) ...[
                          const SizedBox(width: 10),
                          Expanded(
                              child: Text(label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.titleMedium?.copyWith(
                                      color: color,
                                      fontWeight: active
                                          ? FontWeight.w700
                                          : FontWeight.w500))),
                          if (search) ...[
                            Icon(Icons.keyboard_command_key,
                                size: 13, color: style.textMuted),
                            Text('F', style: theme.labelMedium),
                          ]
                        ],
                      ]),
                ),
              ),
            ),
          ),
        ),
      );
    }

    Widget destination(NavigationItem tab) => item(
          tab.icon,
          tab.label,
          () => layout.onSelect(tab.index),
          active: layout.panel == null && layout.selected == tab.index,
          hint: '${tab.label}  ⌘${tab.index + 1}',
        );
    Widget panel(IconData icon, String label, TabletPanel type) => item(
        icon, label, () => layout.onPanel(type),
        active: layout.panel == type,
        hint: type == TabletPanel.search ? 'Search shows and episodes' : label,
        search: type == TabletPanel.search);

    Widget heading(String text) => slim
        ? Divider(height: short ? 14 : 24)
        : Padding(
            padding: EdgeInsets.fromLTRB(12, short ? 13 : 25, 0, short ? 4 : 9),
            child: Text(text, style: style.kicker(size: 10.5)),
          );

    return Material(
      color: style.backgroundDeep,
      child: SafeArea(
          right: false,
          child: Padding(
            padding: EdgeInsets.symmetric(
                horizontal: slim ? 6 : 12, vertical: short ? 6 : 14),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: EdgeInsets.only(bottom: short ? 9 : 18),
                    child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (!slim)
                            const Expanded(
                                child:
                                    Center(child: StationWordmark(width: 122))),
                          if (toggle != null)
                            IconButton(
                                tooltip: slim
                                    ? 'Expand sidebar'
                                    : 'Collapse sidebar',
                                icon: Icon(
                                    slim
                                        ? Icons
                                            .keyboard_double_arrow_right_rounded
                                        : Icons
                                            .keyboard_double_arrow_left_rounded,
                                    size: 20),
                                color: style.textMuted,
                                onPressed: toggle)
                          else
                            SizedBox(
                                height: 35,
                                child: Center(
                                    child: CustomPaint(
                                        size: const Size(30, 16),
                                        painter:
                                            StationEqualizer(style.signal)))),
                        ]),
                  ),
                  Expanded(
                      child: ListView(
                    primary: false,
                    padding: EdgeInsets.zero,
                    children: [
                      panel(Icons.search_rounded, 'Search', TabletPanel.search),
                      heading('STATION'),
                      destination(layout.destinations.first),
                      if (layout.hasSchedule)
                        panel(Icons.calendar_month_outlined, 'Schedule',
                            TabletPanel.schedule),
                      destination(layout.destinations[1]),
                      heading('LIBRARY'),
                      for (final tab in layout.destinations.skip(2))
                        destination(tab),
                      panel(Icons.bookmarks_outlined, 'Moments',
                          TabletPanel.moments),
                      panel(Icons.history_rounded, 'History',
                          TabletPanel.history),
                      panel(Icons.queue_music_rounded, 'Queue',
                          TabletPanel.queue),
                    ],
                  )),
                  Divider(height: short ? 12 : 24),
                  item(Icons.volunteer_activism_outlined, 'Donate',
                      () => donateToBassdrive(context),
                      hint: stationDonationTooltip),
                  item(Icons.settings_outlined, 'Settings', layout.onSettings,
                      hint: 'Settings  ⌘,'),
                ]),
          )),
    );
  }
}
