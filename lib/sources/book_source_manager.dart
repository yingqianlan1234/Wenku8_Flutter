import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'book_source.dart';

class BookSourceManager extends ChangeNotifier {
  BookSourceManager(this.preferences) {
    _loadFromPreferences();
  }

  static BookSourceManager? shared;

  static Future<BookSourceManager> load() async {
    final prefs = await SharedPreferences.getInstance();
    final manager = BookSourceManager(prefs);
    shared = manager;
    return manager;
  }

  final SharedPreferences preferences;

  static const _activeIdKey = 'sources.active_id.v1';
  static const _noveliaTokenKey = 'sources.novelia_token.v1';
  static const _noveliaLangKey = 'sources.novelia_lang.v1';
  static const _customSourcesKey = 'sources.custom_legado.v1';
  static const _idMapKey = 'sources.id_map.v1';

  static const int minAllocatedId = 100000;
  static const int _idSpan = 800000000;

  static const List<BookSourceDescriptor> builtinSources = [
    BookSourceDescriptor(
      id: noveliaSourceId,
      name: '轻小说机翻机器人',
      subtitle: 'n.novelia.cc · 日轻 Web / AI 翻译直出（免登录可看）',
      isBuiltin: true,
    ),
    BookSourceDescriptor(
      id: linovelNetSourceId,
      name: '轻之文库',
      subtitle: 'linovel.net · 原创与文库轻小说 · 含高清插图',
      isBuiltin: true,
    ),
  ];

  String _activeSourceId = noveliaSourceId;
  String _noveliaToken = '';
  NoveliaLangMode _noveliaLangMode = NoveliaLangMode.zh;
  final List<CustomLegadoSource> _customSources = [];
  final Map<int, RemoteBookRef> _idToRef = {};
  final Map<String, int> _keyToId = {};
  final Map<String, Map<int, String>> _chapterRawIds = {};
  int _sourceRevision = 0;

  String get activeSourceId => _activeSourceId;
  String get noveliaToken => _noveliaToken;
  NoveliaLangMode get noveliaLangMode => _noveliaLangMode;
  int get sourceRevision => _sourceRevision;

  List<CustomLegadoSource> get customSources =>
      List.unmodifiable(_customSources);

  List<BookSourceDescriptor> get allSources => [
    ...builtinSources,
    for (final custom in _customSources)
      BookSourceDescriptor(
        id: custom.id,
        name: custom.name,
        subtitle: custom.hasComplexJs
            ? '${custom.url} · 含 JS 规则（可能部分不兼容）'
            : '${custom.url} · 自定义 Legado CSS 书源',
        isBuiltin: false,
        hasComplexJs: custom.hasComplexJs,
        custom: custom,
      ),
  ];

  BookSourceDescriptor get current {
    for (final item in allSources) {
      if (item.id == _activeSourceId) return item;
    }
    return builtinSources.first;
  }

  void _loadFromPreferences() {
    _activeSourceId = preferences.getString(_activeIdKey) ?? noveliaSourceId;
    _noveliaToken = preferences.getString(_noveliaTokenKey) ?? '';
    _noveliaLangMode = NoveliaLangMode.fromId(
      preferences.getString(_noveliaLangKey),
    );
    final customRaw = preferences.getString(_customSourcesKey);
    if (customRaw != null && customRaw.isNotEmpty) {
      try {
        final list = jsonDecode(customRaw);
        if (list is List) {
          for (final item in list) {
            if (item is Map) {
              try {
                _customSources.add(
                  CustomLegadoSource.fromLegadoMap(
                    Map<String, dynamic>.from(item),
                  ),
                );
              } catch (_) {}
            }
          }
        }
      } catch (_) {}
    }
    final mapRaw = preferences.getString(_idMapKey);
    if (mapRaw != null && mapRaw.isNotEmpty) {
      try {
        final decoded = jsonDecode(mapRaw);
        if (decoded is Map) {
          for (final entry in decoded.entries) {
            final id = int.tryParse('${entry.key}');
            if (id == null || id <= 0 || entry.value is! Map) continue;
            final ref = RemoteBookRef.fromJson(
              Map<String, dynamic>.from(entry.value as Map),
            );
            if (ref.sourceId.isEmpty || ref.remoteId.isEmpty) continue;
            _idToRef[id] = ref;
            _keyToId[ref.uniqueKey] = id;
          }
        }
      } catch (_) {}
    }
    if (!allSources.any((s) => s.id == _activeSourceId)) {
      _activeSourceId = noveliaSourceId;
    }
  }

  Future<void> selectSource(String id) async {
    if (!allSources.any((s) => s.id == id)) return;
    if (_activeSourceId == id) return;
    _activeSourceId = id;
    _sourceRevision++;
    await preferences.setString(_activeIdKey, id);
    notifyListeners();
  }

  Future<void> setNoveliaToken(String token) async {
    final trimmed = token.trim();
    if (_noveliaToken == trimmed) return;
    _noveliaToken = trimmed;
    _sourceRevision++;
    await preferences.setString(_noveliaTokenKey, trimmed);
    notifyListeners();
  }

  Future<void> setNoveliaLangMode(NoveliaLangMode mode) async {
    if (_noveliaLangMode == mode) return;
    _noveliaLangMode = mode;
    await preferences.setString(_noveliaLangKey, mode.name);
    notifyListeners();
  }

  Future<List<CustomLegadoSource>> importLegadoJson(String rawText) async {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('请先粘贴书源 JSON 内容');
    }
    final dynamic decoded;
    try {
      decoded = jsonDecode(trimmed);
    } catch (_) {
      throw const FormatException('JSON 格式解析失败，请检查内容是否完整');
    }
    final candidates = switch (decoded) {
      List list => list,
      Map map => [map],
      _ => throw const FormatException('书源 JSON 必须是对象或数组'),
    };
    final imported = <CustomLegadoSource>[];
    for (final item in candidates) {
      if (item is! Map) continue;
      final source = CustomLegadoSource.fromLegadoMap(
        Map<String, dynamic>.from(item),
      );
      final existingIndex = _customSources.indexWhere((s) => s.id == source.id);
      if (existingIndex >= 0) {
        _customSources[existingIndex] = source;
      } else {
        _customSources.add(source);
      }
      imported.add(source);
    }
    if (imported.isEmpty) {
      throw const FormatException('未在 JSON 中找到有效的书源对象');
    }
    await _saveCustomSources();
    notifyListeners();
    return imported;
  }

  Future<void> removeCustomSource(String id) async {
    final before = _customSources.length;
    _customSources.removeWhere((s) => s.id == id);
    if (_customSources.length == before) return;
    if (_activeSourceId == id) {
      _activeSourceId = noveliaSourceId;
      _sourceRevision++;
      await preferences.setString(_activeIdKey, _activeSourceId);
    }
    await _saveCustomSources();
    notifyListeners();
  }

  Future<void> _saveCustomSources() => preferences.setString(
    _customSourcesKey,
    jsonEncode([for (final s in _customSources) s.toJson()]),
  );

  int registerBook(RemoteBookRef ref) {
    final key = ref.uniqueKey;
    final existing = _keyToId[key];
    if (existing != null) {
      final old = _idToRef[existing];
      if (old == null ||
          (ref.bookUrl.isNotEmpty && old.bookUrl != ref.bookUrl) ||
          (ref.coverUrl != null &&
              ref.coverUrl!.isNotEmpty &&
              old.coverUrl != ref.coverUrl) ||
          (ref.providerId != null && old.providerId != ref.providerId)) {
        _idToRef[existing] = RemoteBookRef(
          sourceId: ref.sourceId,
          remoteId: ref.remoteId,
          bookUrl: ref.bookUrl.isNotEmpty ? ref.bookUrl : (old?.bookUrl ?? ''),
          coverUrl: (ref.coverUrl != null && ref.coverUrl!.isNotEmpty)
              ? ref.coverUrl
              : old?.coverUrl,
          providerId: ref.providerId ?? old?.providerId,
        );
        unawaited(_persistIdMap());
      }
      return existing;
    }
    var candidate = minAllocatedId + (_stableHash(key) % _idSpan);
    while (_idToRef.containsKey(candidate)) {
      candidate = candidate >= minAllocatedId + _idSpan - 1
          ? minAllocatedId
          : candidate + 1;
    }
    _idToRef[candidate] = ref;
    _keyToId[key] = candidate;
    unawaited(_persistIdMap());
    return candidate;
  }

  RemoteBookRef? refForBook(int id) => _idToRef[id];

  String? coverUrlForBook(int id) => _idToRef[id]?.coverUrl;

  int registerChapterKey(
    int novelId,
    String rawChapterKey, {
    int? preferredIntId,
  }) {
    final map = _chapterRawIds.putIfAbsent(
      '$novelId',
      () => <int, String>{},
    );
    for (final entry in map.entries) {
      if (entry.value == rawChapterKey) return entry.key;
    }
    var id = (preferredIntId != null && preferredIntId > 0)
        ? preferredIntId
        : (1 + (_stableHash('$novelId::$rawChapterKey') % 0x3fffffff));
    while (map.containsKey(id)) {
      id++;
    }
    map[id] = rawChapterKey;
    return id;
  }

  String? rawChapterKey(int novelId, int chapterId) =>
      _chapterRawIds['$novelId']?[chapterId];

  Future<void> _persistIdMap() async {
    if (_idToRef.length > 3000) {
      final keysToDrop = _idToRef.keys.take(_idToRef.length - 3000).toList();
      for (final k in keysToDrop) {
        final removed = _idToRef.remove(k);
        if (removed != null) _keyToId.remove(removed.uniqueKey);
      }
    }
    try {
      await preferences.setString(
        _idMapKey,
        jsonEncode({
          for (final entry in _idToRef.entries)
            '${entry.key}': entry.value.toJson(),
        }),
      );
    } catch (_) {}
  }

  static int _stableHash(String input) {
    var hash = 0x811c9dc5;
    for (final byte in utf8.encode(input)) {
      hash ^= byte;
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    return hash;
  }
}

class BookSourceScope extends InheritedNotifier<BookSourceManager> {
  const BookSourceScope({
    super.key,
    required BookSourceManager manager,
    required super.child,
  }) : super(notifier: manager);

  static BookSourceManager? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<BookSourceScope>()?.notifier;
}
