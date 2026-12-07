import 'package:flutter/material.dart';
import '../app_ui.dart';
import '../feature_pages.dart';
import 'controller.dart';
import 'custom_tts.dart';

class CustomSpeechPage extends StatelessWidget {
  const CustomSpeechPage({
    super.key,
    required this.settings,
    required this.controller,
  });
  final CustomSpeechSettings settings;
  final ListeningController controller;

  @override
  Widget build(BuildContext context) => const ArchiveFeaturePage(
    title: '自定义语音接口',
    code: 'LISTENING / CUSTOM',
    child: Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: ContentPanel(
          child: AppText(
            '当前社区源码构建未包含自定义语音接口模块，请在听书设置中使用在线 Edge 音色或系统朗读引擎。',
            style: TextStyle(fontSize: 14, height: 1.7),
          ),
        ),
      ),
    ),
  );
}
