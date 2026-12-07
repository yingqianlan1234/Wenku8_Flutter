import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'reading_widget_reference.dart';
import 'reading_widget_snapshot.dart';

Future<void> warmReadingDesktopImages(ReadingWidgetSnapshot value) async {}

Future<Map<String, Uint8List>> renderReadingDesktopCards(
  ReadingWidgetSnapshot value,
) async => const {};

Future<Uint8List> renderReadingDesktopCard(
  ReadingWidgetSnapshot value,
  ReadingDesktopSize size, {
  required Brightness brightness,
  bool paintQuote = true,
}) async => Uint8List(0);
