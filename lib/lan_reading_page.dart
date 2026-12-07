import 'package:flutter/material.dart';
import 'app_ui.dart';
import 'feature_pages.dart';
import 'lan_reading_sync.dart';

class LanReadingPage extends StatelessWidget {
  const LanReadingPage({
    super.key,
    required this.sync,
    this.reduceMotion = false,
  });
  final LanReadingSync sync;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) => const ArchiveFeaturePage(
    title: '局域网续读',
    code: 'SYNC / NEARBY',
    child: Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: ContentPanel(
          child: AppText(
            '当前社区源码构建未包含局域网续读模块，可使用本地备份或 S3 云端同步功能。',
            style: TextStyle(fontSize: 14, height: 1.7),
          ),
        ),
      ),
    ),
  );
}
