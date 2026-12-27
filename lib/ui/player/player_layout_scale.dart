/// Fit the sleeve around the transport, keeping short screens scrollable.
class PlayerLayoutScale {
  const PlayerLayoutScale._(this.width, this.height, this.shortwave);

  final bool shortwave;
  final double width;
  final double height;

  static PlayerLayoutScale forViewport(double width, double height,
          {bool shortwave = false}) =>
      PlayerLayoutScale._(width, height, shortwave);

  // Ease out of the compact layout as more vertical space becomes available.
  double _blend(double small, double large) =>
      small + (large - small) * ((height - 560) / 200).clamp(0.0, 1.0);

  double get metadataTopSpacing => _blend(4, 12);
  double get actionsTopSpacing => _blend(10, 20);
  double get gap => _blend(6, 18);
  double get timelineBottomSpacing => shortwave ? _blend(8, 20) : _blend(4, 12);
  double get transportGap => width < 360
      ? 14
      : shortwave
          ? 22
          : 32;

  double posterHeight({required bool archive}) {
    if (shortwave) {
      final fraction = _blend(.28, archive ? .405 : .46);
      return (height * fraction).clamp(112.0, width.clamp(112.0, 440.0));
    }
    final fraction = archive ? _blend(.205, .28) : _blend(.29, .335);
    final limit = width * (archive ? .48 : .56);
    return (height * fraction).clamp(92.0, limit.clamp(92.0, 300.0));
  }
}
