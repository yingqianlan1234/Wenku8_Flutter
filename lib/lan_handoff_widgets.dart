import 'package:flutter/material.dart';
import 'app_ui.dart';
import 'catalog.dart';
import 'lan_reading_sync.dart';
import 'library_state.dart';

class LanHandoffMonitor extends StatelessWidget {
  const LanHandoffMonitor({
    super.key,
    this.handoff,
    this.onContinue,
    this.reduceMotion = false,
    this.noticeWrapper,
    required this.child,
  });
  final LanHandoffController? handoff;
  final Future<void> Function(LanHandoffReceipt receipt)? onContinue;
  final bool reduceMotion;
  final Widget Function(Widget notice)? noticeWrapper;
  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

class LanSendBookSheet extends StatelessWidget {
  const LanSendBookSheet({
    super.key,
    required this.sync,
    required this.book,
    required this.position,
    this.reduceMotion = false,
  });
  final LanReadingSync sync;
  final Novel book;
  final ReadingPosition position;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(24),
    child: AppText(
      '当前源码构建未包含局域网续读模块。',
      style: TextStyle(fontSize: 14, height: 1.7),
    ),
  );
}
