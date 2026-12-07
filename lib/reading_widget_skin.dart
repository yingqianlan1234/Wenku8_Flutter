enum ReadingWidgetSkin {
  original('原版'),
  seasons('四时');

  const ReadingWidgetSkin(this.label);
  final String label;

  static ReadingWidgetSkin fromId(String? value) =>
      values.where((skin) => skin.name == value).firstOrNull ?? original;
}

int readingDailyGoal(int? value) =>
    value == null || value <= 0 ? 0 : value.clamp(1, 1440);

String readingGoalCaption(int goalMinutes, int? verifiedTodaySeconds) {
  final doneMinutes = (verifiedTodaySeconds ?? 0) ~/ 60;
  return '每日目标 $goalMinutes 分钟 · 今日已读 $doneMinutes 分钟';
}
