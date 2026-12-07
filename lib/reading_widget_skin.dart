enum ReadingWidgetSkin {
  original('原版'),
  seasons('四时');

  const ReadingWidgetSkin(this.label);
  final String label;

  static ReadingWidgetSkin fromId(String? value) =>
      values.where((skin) => skin.name == value).firstOrNull ?? original;
}
