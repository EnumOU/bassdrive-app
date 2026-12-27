/// Paired layout and app icon. This preference belongs to the device.
enum AppDesign {
  jacket('Jacket', 'assets/icon/icon.png'),
  shortwave('Shortwave', 'assets/icon/shortwave.png');

  const AppDesign(this.label, this.iconAsset);

  final String label;
  final String iconAsset;
}
