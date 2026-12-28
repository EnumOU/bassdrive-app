import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../services/audio_player_service.dart';
import '../theme/app_theme_tokens.dart';
import '../theme/interaction.dart';

class VolumeControl extends StatelessWidget {
  const VolumeControl({super.key, required this.playerService});

  final AudioPlayerService playerService;

  @override
  Widget build(BuildContext context) {
    final style = context.appStyle;
    final shortwave = style.isShortwave;
    final player = playerService;
    final volume = player.effectiveVolume;
    final percent = (volume * 100).round();
    final icon = switch (volume) {
      0 => Icons.volume_off_rounded,
      < 0.5 => Icons.volume_down_rounded,
      _ => Icons.volume_up_rounded,
    };

    return LayoutBuilder(builder: (context, bounds) {
      final compact = bounds.maxWidth < 240;
      final jacket = !compact && !shortwave;
      final gap = jacket ? 2.0 : (compact ? 6.0 : AppSpacing.xs);
      return Row(children: [
        SizedBox(
          width: jacket ? 46 : null,
          child: IconButton(
            icon: Icon(icon,
                size: compact ? 18 : 21,
                color: volume == 0 ? style.signal : style.textSecondary),
            tooltip: player.isMuted ? 'Unmute' : 'Mute',
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            onPressed: player.toggleMute,
          ),
        ),
        SizedBox(width: gap),
        Expanded(
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight:
                  shortwave ? (compact ? 20 : 27) : (compact ? 12 : 16),
              padding: shortwave ? EdgeInsets.zero : null,
              trackShape: _VolumeTrack(style: style, compact: compact),
              thumbShape: SliderComponentShape.noThumb,
              overlayShape:
                  RoundSliderOverlayShape(overlayRadius: shortwave ? 16 : 10),
            ),
            child: InteractionLayer(
                child: Semantics(
              label: 'Volume',
              child: SizedBox(
                height: 44,
                child: compact
                    ? _CompactSlider(
                        volume: volume, onChanged: player.setVolume)
                    : Slider(value: volume, onChanged: player.setVolume),
              ),
            )),
          ),
        ),
        if (!compact) ...[
          SizedBox(width: gap),
          ExcludeSemantics(
            child: SizedBox(
              width: jacket ? 46 : 42,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerEnd,
                child: Text.rich(
                  TextSpan(text: '$percent', children: [
                    TextSpan(
                      text: ' %',
                      style: style.kicker(
                          size: 10,
                          letterSpacing: 0,
                          color: style.textSecondary),
                    ),
                  ]),
                  style: shortwave
                      ? style.display(size: 21, weight: FontWeight.w900)
                      : Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: style.signal, fontFeatures: AppStyle.tabular),
                ),
              ),
            ),
          ),
        ],
      ]);
    });
  }
}

/// Keep the mini-player track full width and float its percentage above
/// the dock, outside the mini-player's clipped Material.
class _CompactSlider extends StatefulWidget {
  const _CompactSlider({required this.volume, required this.onChanged});

  final double volume;
  final ValueChanged<double> onChanged;

  @override
  State<_CompactSlider> createState() => _CompactSliderState();
}

class _CompactSliderState extends State<_CompactSlider> {
  final _popup = OverlayPortalController();
  final _link = LayerLink();
  final _states = <WidgetState>{};

  void _update(WidgetState state, bool active) {
    if (active) {
      _states.add(state);
    } else {
      _states.remove(state);
    }
    if (_states.isEmpty) {
      _popup.hide();
    } else if (!_popup.isShowing) {
      _popup.show();
    }
  }

  @override
  Widget build(BuildContext context) {
    return OverlayPortal(
      controller: _popup,
      overlayChildBuilder: (context) => IgnorePointer(
        child: CompositedTransformFollower(
          link: _link,
          targetAnchor: Alignment.topRight,
          followerAnchor: Alignment.bottomRight,
          offset: const Offset(0, -12),
          showWhenUnlinked: false,
          child: Align(
            alignment: Alignment.bottomRight,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                color: context.appStyle.surfaceRaised,
                borderRadius: BorderRadius.circular(AppRadii.sm),
              ),
              child: ExcludeSemantics(
                child: Text('${(widget.volume * 100).round()}%',
                    style: context.appStyle.display(size: 17)),
              ),
            ),
          ),
        ),
      ),
      child: CompositedTransformTarget(
        link: _link,
        child: MouseRegion(
          onEnter: (_) => _update(WidgetState.hovered, true),
          onExit: (_) => _update(WidgetState.hovered, false),
          child: Focus(
            canRequestFocus: false,
            onFocusChange: (focused) => _update(WidgetState.focused, focused),
            child: Slider(
              value: widget.volume,
              onChanged: widget.onChanged,
              onChangeStart: (_) => _update(WidgetState.dragged, true),
              onChangeEnd: (_) => _update(WidgetState.dragged, false),
            ),
          ),
        ),
      ),
    );
  }
}

/// Both tracks keep Slider's continuous gestures, keyboard and semantics.
class _VolumeTrack extends SliderTrackShape with BaseSliderTrackShape {
  const _VolumeTrack({required this.style, required this.compact});

  final AppStyle style;
  final bool compact;

  @override
  void paint(
    PaintingContext context,
    Offset offset, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    required Offset thumbCenter,
    required TextDirection textDirection,
    Offset? secondaryOffset,
    bool isEnabled = false,
    bool isDiscrete = false,
  }) {
    final track = getPreferredRect(
        parentBox: parentBox, offset: offset, sliderTheme: sliderTheme);
    if (track.isEmpty) return;
    final rtl = textDirection == TextDirection.rtl;
    final filled =
        rtl ? track.right - thumbCenter.dx : thumbCenter.dx - track.left;
    final canvas = context.canvas;
    canvas.save();
    canvas.translate(rtl ? track.right : track.left, track.center.dy);
    if (rtl) canvas.scale(-1, 1);
    if (style.isShortwave) {
      _paintBars(canvas, track.size, filled);
    } else {
      _paintDial(canvas, track.size, filled);
    }
    canvas.restore();
  }

  /// The ticks mark the scale, but the record moves continuously.
  void _paintDial(Canvas canvas, Size track, double filled) {
    // Keep a major mark every 10% as the window narrows.
    final subdivisions = (track.width / 44).round().clamp(2, 5);
    final intervals = 10 * subdivisions;
    final radius = track.height / 2;
    final tick = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = math.min(2.4, track.width / intervals * .55);
    for (var i = 0; i <= intervals; i++) {
      final x = track.width * i / intervals;
      if ((x - filled).abs() < radius + 3) continue;
      final half = radius * (i % subdivisions == 0 ? .85 : .45);
      tick.color = x < filled ? style.signal : style.outlineStrong;
      canvas.drawLine(Offset(x, -half), Offset(x, half), tick);
    }
    final disc = Paint()..color = style.signal;
    final center = Offset(filled, 0);
    canvas.drawCircle(center, radius, disc);
    canvas.drawCircle(center, radius * .32, disc..color = style.onSignal);
  }

  /// Keep the fractional fill on the last lit Shortwave bar.
  void _paintBars(Canvas canvas, Size track, double filled) {
    final count = compact ? 18 : 36;
    final step = track.width / count;
    final gap = math.min(step * .4, compact ? 2.0 : 2.4);
    final active = Paint()..color = style.signal;
    final inactive = Paint()..color = style.outlineStrong;
    canvas.skew(-.13, 0);
    for (var i = 0; i < count; i++) {
      final height = track.height * (.2 + .8 * i / (count - 1));
      final rect =
          Rect.fromLTWH(i * step + gap / 2, -height / 2, step - gap, height);
      final bar = RRect.fromRectAndRadius(rect, const Radius.circular(1));
      final fraction = filled / step - i;
      canvas.drawRRect(bar, fraction >= 1 ? active : inactive);
      if (fraction > 0 && fraction < 1) {
        canvas.save();
        canvas.clipRect(
            Rect.fromLTWH(rect.left, rect.top, rect.width * fraction, height));
        canvas.drawRRect(bar, active);
        canvas.restore();
      }
    }
  }
}
