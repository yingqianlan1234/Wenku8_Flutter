import 'package:flutter/material.dart';
import 'app_ui.dart';
import 'book_documents.dart';
import 'feature_pages.dart';
import 'local_book_scanner.dart';

class LocalScanPage extends StatelessWidget {
  const LocalScanPage({
    super.key,
    required this.documents,
    required this.changes,
    required this.isBusy,
    required this.progress,
    required this.result,
    required this.failure,
    required this.onScan,
  });
  final BookDocuments documents;
  final Listenable changes;
  final bool Function() isBusy;
  final (int, int)? Function() progress;
  final LocalScanResult? Function() result;
  final String? Function() failure;
  final Future<void> Function(BuildContext) onScan;

  @override
  Widget build(BuildContext context) => ArchiveFeaturePage(
    title: '扫描目录',
    code: 'LOCAL / SCAN',
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ContentPanel(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const AppText(
                '当前源码构建未包含自动扫描管理页面，可直接使用“从文件选择”导入本地 EPUB/TXT 书籍。',
                style: TextStyle(fontSize: 14, height: 1.7),
              ),
              const SizedBox(height: 16),
              GlassTextButton(
                onPressed: () => Navigator.pop(context),
                child: const AppText('返回'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
