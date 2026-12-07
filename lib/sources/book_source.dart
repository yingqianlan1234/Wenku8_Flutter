import 'dart:convert';
import 'package:flutter/material.dart';

const String noveliaSourceId = 'novelia';
const String linovelNetSourceId = 'linovel_net';

const List<List<Color>> _kSpinePalettes = [
  [Color(0xFF5E87B8), Color(0xFF222C5B)],
  [Color(0xFF66C9BC), Color(0xFF276A8F)],
  [Color(0xFFE6A5B7), Color(0xFF8F658E)],
  [Color(0xFFE9B277), Color(0xFFB76E6E)],
  [Color(0xFF7B9E89), Color(0xFF2F4858)],
  [Color(0xFFB39DDB), Color(0xFF4A3F6B)],
  [Color(0xFFD4A373), Color(0xFF6B4F3B)],
  [Color(0xFF7AA0B8), Color(0xFF2E4756)],
];

List<Color> spinePaletteFor(String seed) {
  var hash = 0x811c9dc5;
  for (final unit in utf8.encode(seed)) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0x7fffffff;
  }
  return _kSpinePalettes[hash % _kSpinePalettes.length];
}

enum NoveliaLangMode {
  zh('仅中文'),
  zhJp('中日对照'),
  jp('纯日文');

  const NoveliaLangMode(this.label);
  final String label;

  static NoveliaLangMode fromId(String? value) =>
      values.where((m) => m.name == value).firstOrNull ?? zh;
}

class RemoteBookRef {
  const RemoteBookRef({
    required this.sourceId,
    required this.remoteId,
    this.bookUrl = '',
    this.coverUrl,
    this.providerId,
  });

  final String sourceId;
  final String remoteId;
  final String bookUrl;
  final String? coverUrl;
  final String? providerId;

  String get uniqueKey => '$sourceId::$remoteId';

  RemoteBookRef copyWith({
    String? bookUrl,
    String? coverUrl,
    String? providerId,
  }) => RemoteBookRef(
    sourceId: sourceId,
    remoteId: remoteId,
    bookUrl: bookUrl ?? this.bookUrl,
    coverUrl: coverUrl ?? this.coverUrl,
    providerId: providerId ?? this.providerId,
  );

  Map<String, Object?> toJson() => {
    'sourceId': sourceId,
    'remoteId': remoteId,
    if (bookUrl.isNotEmpty) 'bookUrl': bookUrl,
    if (coverUrl != null && coverUrl!.isNotEmpty) 'coverUrl': coverUrl,
    if (providerId != null && providerId!.isNotEmpty) 'providerId': providerId,
  };

  factory RemoteBookRef.fromJson(Map<String, dynamic> json) => RemoteBookRef(
    sourceId: json['sourceId'] as String? ?? '',
    remoteId: json['remoteId'] as String? ?? '',
    bookUrl: json['bookUrl'] as String? ?? '',
    coverUrl: json['coverUrl'] as String?,
    providerId: json['providerId'] as String?,
  );
}

class CustomLegadoSource {
  const CustomLegadoSource({
    required this.id,
    required this.name,
    required this.url,
    this.group = '',
    this.searchUrl = '',
    this.exploreUrl = '',
    this.headers = const {},
    this.ruleSearch = const {},
    this.ruleExplore = const {},
    this.ruleBookInfo = const {},
    this.ruleToc = const {},
    this.ruleContent = const {},
    this.hasComplexJs = false,
    this.rawJson = const {},
  });

  final String id;
  final String name;
  final String url;
  final String group;
  final String searchUrl;
  final String exploreUrl;
  final Map<String, String> headers;
  final Map<String, dynamic> ruleSearch;
  final Map<String, dynamic> ruleExplore;
  final Map<String, dynamic> ruleBookInfo;
  final Map<String, dynamic> ruleToc;
  final Map<String, dynamic> ruleContent;
  final bool hasComplexJs;
  final Map<String, dynamic> rawJson;

  Map<String, Object?> toJson() => rawJson;

  static bool containsJsRule(Object? value) {
    if (value is String) {
      final lower = value.toLowerCase();
      return lower.contains('@js:') || lower.contains('<js>');
    }
    if (value is Map) {
      return value.values.any(containsJsRule);
    }
    if (value is List) {
      return value.any(containsJsRule);
    }
    return false;
  }

  static String buildId(String url, String name) {
    final normalized = '${url.trim().toLowerCase()}|${name.trim()}';
    var hash = 0x811c9dc5;
    for (final unit in utf8.encode(normalized)) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    return 'legado_${hash.toRadixString(16)}';
  }

  static Map<String, String> _parseHeaders(Object? raw) {
    if (raw is Map) {
      return {
        for (final entry in raw.entries)
          if (entry.key != null && entry.value != null)
            '${entry.key}': '${entry.value}',
      };
    }
    if (raw is String && raw.trim().startsWith('{')) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          return {
            for (final entry in decoded.entries)
              if (entry.key != null && entry.value != null)
                '${entry.key}': '${entry.value}',
          };
        }
      } catch (_) {}
    }
    return const {};
  }

  static Map<String, dynamic> _asMap(Object? raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) {
      return {
        for (final entry in raw.entries) '${entry.key}': entry.value,
      };
    }
    return const {};
  }

  factory CustomLegadoSource.fromLegadoMap(Map<String, dynamic> raw) {
    final url = (raw['bookSourceUrl'] as String? ?? '').trim();
    final name = (raw['bookSourceName'] as String? ?? '').trim();
    if (url.isEmpty || name.isEmpty) {
      throw const FormatException('书源缺少 bookSourceName 或 bookSourceUrl');
    }
    final searchUrl = (raw['searchUrl'] as String? ?? '').trim();
    final exploreUrl = (raw['exploreUrl'] as String? ?? '').trim();
    final ruleSearch = _asMap(raw['ruleSearch']);
    final ruleExplore = _asMap(raw['ruleExplore']);
    final ruleBookInfo = _asMap(raw['ruleBookInfo']);
    final ruleToc = _asMap(raw['ruleToc']);
    final ruleContent = _asMap(raw['ruleContent']);
    final hasJs = containsJsRule([
      searchUrl,
      exploreUrl,
      ruleSearch,
      ruleExplore,
      ruleBookInfo,
      ruleToc,
      ruleContent,
    ]);
    return CustomLegadoSource(
      id: buildId(url, name),
      name: name,
      url: url,
      group: (raw['bookSourceGroup'] as String? ?? '').trim(),
      searchUrl: searchUrl,
      exploreUrl: exploreUrl,
      headers: _parseHeaders(raw['header']),
      ruleSearch: ruleSearch,
      ruleExplore: ruleExplore,
      ruleBookInfo: ruleBookInfo,
      ruleToc: ruleToc,
      ruleContent: ruleContent,
      hasComplexJs: hasJs,
      rawJson: Map<String, dynamic>.from(raw),
    );
  }
}

class BookSourceDescriptor {
  const BookSourceDescriptor({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.isBuiltin,
    this.hasComplexJs = false,
    this.custom,
  });

  final String id;
  final String name;
  final String subtitle;
  final bool isBuiltin;
  final bool hasComplexJs;
  final CustomLegadoSource? custom;
}
