import 'package:flutter/widgets.dart';
import 'app_interactions.dart';
import 'library_state.dart';
import 'local_books.dart';

Future<void> openLocalBookBatch(
  BuildContext context, {
  required LocalBookStore books,
  required LibraryState library,
  Set<int>? selected,
}) async {
  showNovelFeedback(context, '当前社区源码构建未包含批量管理页面');
}
