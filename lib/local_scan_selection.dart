import 'package:flutter/material.dart';
import 'app_ui.dart';
import 'book_documents.dart';
import 'feature_pages.dart';

class LocalScanSelection extends StatelessWidget {
  const LocalScanSelection({super.key, required this.snapshot});
  final BookScanSnapshot snapshot;

  @override
  Widget build(BuildContext context) => ArchiveFeaturePage(
    title: '选择扫描书籍',
    code: 'LOCAL / SCAN',
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ContentPanel(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppText('发现 ${snapshot.books.length} 个待导入文件'),
              const SizedBox(height: 16),
              GlassTextButton(
                onPressed: () => Navigator.pop<Set<String>>(
                  context,
                  snapshot.books.map((e) => e.token).toSet(),
                ),
                child: const AppText('全部导入'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
