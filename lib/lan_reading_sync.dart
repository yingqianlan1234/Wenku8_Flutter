import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'catalog.dart';
import 'library_state.dart';
import 'local_books.dart';

class LanHandoffReceipt {
  const LanHandoffReceipt({this.online});
  final Object? online;
}

class LanHandoffResolved {
  const LanHandoffResolved({required this.book, required this.position});
  final Novel book;
  final ReadingPosition position;
}

class LanHandoffController {
  LanHandoffReceipt? get received => null;
  void dismissReceipt() {}
  Future<LanHandoffResolved> resolveReceipt(LanHandoffReceipt receipt) =>
      Future.error(const FormatException('当前构建未包含局域网续读模块'));
}

class LanReadingSync {
  LanReadingSync({
    required this.state,
    required this.preferences,
    this.books,
    required this.repository,
  });
  final LibraryState state;
  final SharedPreferences preferences;
  final LocalBookStore? books;
  final NovelRepository repository;
  final LanHandoffController handoff = LanHandoffController();

  Future<void> initialize() async {}
  void dispose() {}
}

class LanSyncScope extends InheritedWidget {
  const LanSyncScope({super.key, required this.sync, required super.child});
  final LanReadingSync? sync;

  static LanReadingSync? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LanSyncScope>()?.sync;

  @override
  bool updateShouldNotify(LanSyncScope oldWidget) => sync != oldWidget.sync;
}
