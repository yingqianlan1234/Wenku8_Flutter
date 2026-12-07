import 'package:flutter/material.dart';
import 'app_ui.dart';
import 'reading_widget_snapshot.dart';

enum ReadingDesktopSize { small, medium, large }

class ReadingDesktopCard extends StatelessWidget {
  const ReadingDesktopCard({
    super.key,
    required this.data,
    required this.size,
    required this.brightness,
    this.quoteText,
    this.quoteSource = '',
    this.quoteCount = 0,
  });
  final ReadingWidgetSnapshot data;
  final ReadingDesktopSize size;
  final Brightness brightness;
  final String? quoteText;
  final String quoteSource;
  final int quoteCount;

  @override
  Widget build(BuildContext context) => Container(
    width: switch (size) {
      ReadingDesktopSize.small => 170,
      ReadingDesktopSize.medium => 364,
      ReadingDesktopSize.large => 364,
    },
    height: switch (size) {
      ReadingDesktopSize.small => 170,
      ReadingDesktopSize.medium => 170,
      ReadingDesktopSize.large => 364,
    },
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: brightness == Brightness.dark
          ? const Color(0xFF1E1E1E)
          : const Color(0xFFF6F4EF),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        AppText(
          data.design.label,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: brightness == Brightness.dark
                ? Colors.white
                : const Color(0xFF222222),
          ),
        ),
        if (quoteText != null && quoteText!.isNotEmpty) ...[
          const SizedBox(height: 8),
          AppText(
            quoteText!,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              color: brightness == Brightness.dark
                  ? Colors.white70
                  : const Color(0xFF555555),
            ),
          ),
        ],
      ],
    ),
  );
}
