import 'package:flutter/material.dart';
import 'app_ui.dart';
import 'catalog.dart';
import 'feature_pages.dart';
import 'library_state.dart';
import 'reading_report_range.dart';

class ReadingReportPage extends StatelessWidget {
  const ReadingReportPage({
    super.key,
    required this.state,
    required this.repository,
    this.now,
    this.initialRange = const ReadingReportRange(),
  });
  final LibraryState state;
  final NovelRepository repository;
  final DateTime? now;
  final ReadingReportRange initialRange;

  @override
  Widget build(BuildContext context) => const ArchiveFeaturePage(
    title: '阅读报告',
    code: 'PERSONAL / REPORT',
    child: Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: ContentPanel(
          child: AppText(
            '当前社区源码构建未包含图片报告导出模块。',
            style: TextStyle(fontSize: 14, height: 1.7),
          ),
        ),
      ),
    ),
  );
}
