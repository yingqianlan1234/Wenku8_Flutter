import '../catalog.dart';
import '../publication_catalog.dart';
import 'book_source.dart';
import 'book_source_manager.dart';
import 'http_source_client.dart';

class NoveliaSource {
  NoveliaSource({required this.client, required this.manager});

  static const String baseUrl = 'https://n.novelia.cc';
  static const String defaultProviders =
      'kakuyomu,syosetu,novelup,hameln,pixiv,alphapolis';

  static const List<PublicationLibrary> libraries = [
    PublicationLibrary(1, '成为小说家吧 · syosetu'),
    PublicationLibrary(2, 'Kakuyomu · 角川Web'),
    PublicationLibrary(3, 'Pixiv 小说'),
    PublicationLibrary(4, 'Hameln · 同人'),
    PublicationLibrary(5, 'Novelup+'),
    PublicationLibrary(6, 'Alphapolis'),
  ];

  static String? providerForLibrary(int libraryId) => switch (libraryId) {
    1 => 'syosetu',
    2 => 'kakuyomu',
    3 => 'pixiv',
    4 => 'hameln',
    5 => 'novelup',
    6 => 'alphapolis',
    _ => null,
  };

  final HttpSourceClient client;
  final BookSourceManager manager;

  Map<String, String> _authHeaders() {
    final token = manager.noveliaToken;
    if (token.isEmpty) return const {};
    return {
      'Authorization': token.startsWith('Bearer ') ? token : 'Bearer $token',
    };
  }

  int get _accessLevel => manager.noveliaToken.isNotEmpty ? 0 : 1;

  int _sortCode(NovelSort sort) => switch (sort) {
    NovelSort.lastUpdate || NovelSort.postDate => 0,
    NovelSort.allVisit ||
    NovelSort.monthVisit ||
    NovelSort.weekVisit ||
    NovelSort.dayVisit ||
    NovelSort.size ||
    NovelSort.fullFlag => 1,
    NovelSort.allVote ||
    NovelSort.monthVote ||
    NovelSort.weekVote ||
    NovelSort.dayVote ||
    NovelSort.goodNum => 2,
  };

  Future<NovelPage> browse({
    NovelSort sort = NovelSort.lastUpdate,
    int page = 1,
    String query = '',
    String? provider,
  }) async {
    final providers = Uri.encodeQueryComponent(provider ?? defaultProviders);
    final encodedQuery = Uri.encodeQueryComponent(query);
    final url =
        '$baseUrl/api/novel?page=${page - 1}&pageSize=20&query=$encodedQuery'
        '&provider=$providers&type=0&level=$_accessLevel&translate=0&sort=${_sortCode(sort)}';
    final raw = await client.getJson(url, headers: _authHeaders());
    return parseNovelListJson(
      raw,
      page: page,
      registerBook: (ref) => manager.registerBook(ref),
    );
  }

  Future<Novel> detail(Novel novel) async {
    final ref = manager.refForBook(novel.id);
    if (ref == null || ref.sourceId != noveliaSourceId) {
      throw const FormatException('书籍标识已过期，请从书源列表重新打开');
    }
    final provider = ref.providerId;
    if (provider == null || provider.isEmpty) {
      throw const FormatException('缺少站点来源标识，请重新搜索打开');
    }
    final url = '$baseUrl/api/novel/$provider/${ref.remoteId}';
    final raw = await client.getJson(url, headers: _authHeaders());
    if (raw is! Map<String, dynamic>) {
      throw const FormatException('小说详情数据格式异常');
    }
    return parseNovelDetailJson(
      raw,
      novelId: novel.id,
      fallback: novel,
      registerChapter: (rawChapterId, fallbackIndex) =>
          manager.registerChapterKey(
            novel.id,
            rawChapterId,
            preferredIntId: fallbackIndex,
          ),
    );
  }

  Future<List<NovelChapter>> chapters(int novelId) async {
    final ref = manager.refForBook(novelId);
    if (ref == null || ref.sourceId != noveliaSourceId) {
      throw const FormatException('书籍标识已过期，请重新打开');
    }
    final loaded = await detail(
      Novel(
        id: novelId,
        title: '',
        author: '',
        genre: '',
        summary: '',
        colors: spinePaletteFor('$novelId'),
      ),
    );
    return loaded.chapters;
  }

  Future<String> chapterContent(int novelId, NovelChapter chapter) async {
    final ref = manager.refForBook(novelId);
    if (ref == null || ref.sourceId != noveliaSourceId) {
      throw const FormatException('书籍标识已过期，请重新打开');
    }
    final provider = ref.providerId ?? '';
    final rawChapterId =
        manager.rawChapterKey(novelId, chapter.id) ?? '${chapter.id}';
    final url =
        '$baseUrl/api/novel/$provider/${ref.remoteId}/chapter/$rawChapterId';
    final raw = await client.getJson(url, headers: _authHeaders());
    if (raw is! Map<String, dynamic>) {
      throw const FormatException('章节内容格式异常');
    }
    return parseChapterJson(raw, mode: manager.noveliaLangMode);
  }

  static NovelPage parseNovelListJson(
    dynamic json, {
    required int page,
    required int Function(RemoteBookRef ref) registerBook,
  }) {
    if (json is! Map) {
      throw const FormatException('列表数据格式无效');
    }
    final itemsRaw = json['items'];
    if (itemsRaw is! List) {
      return NovelPage(items: const [], page: page, totalPages: page);
    }
    final items = <Novel>[];
    for (final raw in itemsRaw) {
      if (raw is! Map) continue;
      final providerId = '${raw['providerId'] ?? ''}'.trim();
      final novelId = '${raw['novelId'] ?? ''}'.trim();
      if (providerId.isEmpty || novelId.isEmpty) continue;
      final titleZh = '${raw['titleZh'] ?? ''}'.trim();
      final titleJp = '${raw['titleJp'] ?? ''}'.trim();
      final title = titleZh.isNotEmpty ? titleZh : titleJp;
      if (title.isEmpty) continue;
      final tags = <String>[
        providerId,
        if (raw['attentions'] is List)
          for (final a in raw['attentions'] as List)
            if ('$a'.trim().isNotEmpty) '$a'.trim(),
        if (raw['keywords'] is List)
          for (final k in (raw['keywords'] as List).take(6))
            if ('$k'.trim().isNotEmpty) '$k'.trim(),
      ];
      final typeLabel = '${raw['type'] ?? ''}'.trim();
      final isComplete = typeLabel.contains('完结');
      final remoteId = '$providerId:$novelId';
      final localId = registerBook(
        RemoteBookRef(
          sourceId: noveliaSourceId,
          remoteId: novelId,
          providerId: providerId,
          bookUrl: '$baseUrl/novel/$providerId/$novelId',
        ),
      );
      items.add(
        Novel(
          id: localId,
          title: title,
          author: _formatAuthorFromItem(raw, providerId),
          genre: tags.join(' '),
          summary: titleJp.isNotEmpty && titleJp != title ? titleJp : '',
          colors: spinePaletteFor(remoteId),
          isComplete: isComplete,
          lastUpdate: _formatEpoch(raw['updateAt']),
          chapterCount: raw['total'] is int ? raw['total'] as int : 0,
        ),
      );
    }
    final pageNumber = json['pageNumber'] is int
        ? json['pageNumber'] as int
        : null;
    return NovelPage(
      items: List.unmodifiable(items),
      page: page,
      totalPages: pageNumber != null && pageNumber > 0 ? pageNumber : null,
    );
  }

  static Novel parseNovelDetailJson(
    Map<String, dynamic> json, {
    required int novelId,
    required Novel fallback,
    required int Function(String rawChapterId, int fallbackIndex)
    registerChapter,
  }) {
    final titleZh = '${json['titleZh'] ?? ''}'.trim();
    final titleJp = '${json['titleJp'] ?? ''}'.trim();
    final title = titleZh.isNotEmpty
        ? titleZh
        : (titleJp.isNotEmpty ? titleJp : fallback.title);

    var author = fallback.author;
    final authorsRaw = json['authors'];
    if (authorsRaw is List && authorsRaw.isNotEmpty) {
      final names = <String>[];
      for (final item in authorsRaw) {
        if (item is Map && '${item['name'] ?? ''}'.trim().isNotEmpty) {
          names.add('${item['name']}'.trim());
        } else if (item is String && item.trim().isNotEmpty) {
          names.add(item.trim());
        }
      }
      if (names.isNotEmpty) author = names.join(' / ');
    }

    final introZh = '${json['introductionZh'] ?? ''}'.trim();
    final introJp = '${json['introductionJp'] ?? ''}'.trim();
    final summary = [
      if (introZh.isNotEmpty) introZh,
      if (introJp.isNotEmpty && introJp != introZh) introJp,
    ].join('\n\n');

    final tags = <String>[
      if (json['attentions'] is List)
        for (final a in json['attentions'] as List)
          if ('$a'.trim().isNotEmpty) '$a'.trim(),
      if (json['keywords'] is List)
        for (final k in json['keywords'] as List)
          if ('$k'.trim().isNotEmpty) '$k'.trim(),
    ];

    final chapters = <NovelChapter>[];
    final toc = json['toc'];
    var volumeId = 1;
    var volumeTitle = '';
    var chapterSeq = 1;
    if (toc is List) {
      for (final entry in toc) {
        if (entry is! Map) continue;
        final cTitleZh = '${entry['titleZh'] ?? ''}'.trim();
        final cTitleJp = '${entry['titleJp'] ?? ''}'.trim();
        final cTitle = cTitleZh.isNotEmpty
            ? cTitleZh
            : (cTitleJp.isNotEmpty ? cTitleJp : '未命名章节');
        final rawCid = entry['chapterId']?.toString().trim() ?? '';
        if (rawCid.isEmpty) {
          volumeId++;
          volumeTitle = cTitle;
          continue;
        }
        final cid = registerChapter(rawCid, chapterSeq);
        chapterSeq++;
        chapters.add(
          NovelChapter(
            cTitle,
            '',
            id: cid,
            volumeId: volumeId,
            volumeTitle: volumeTitle,
          ),
        );
      }
    }

    final typeLabel = '${json['type'] ?? ''}'.trim();
    return Novel(
      id: novelId,
      title: title,
      author: author,
      genre: tags.isNotEmpty ? tags.join(' ') : fallback.genre,
      summary: summary.isNotEmpty ? summary : fallback.summary,
      colors: fallback.colors,
      chapters: List.unmodifiable(chapters),
      isComplete: typeLabel.contains('完结') || fallback.isComplete,
      coverUrl: fallback.coverUrl,
      lastUpdate: _formatEpoch(json['updateAt']) ?? fallback.lastUpdate,
      chapterCount: chapters.isNotEmpty ? chapters.length : fallback.chapterCount,
    );
  }

  static String parseChapterJson(
    Map<String, dynamic> json, {
    NoveliaLangMode mode = NoveliaLangMode.zh,
  }) {
    final jp = _asStringList(json['paragraphs']);
    final zh = _pickTranslation(json);
    final length = jp.length > zh.length ? jp.length : zh.length;
    if (length == 0) {
      throw const FormatException('该章节暂无可用文本内容');
    }
    final output = <String>[];
    final imgPattern = RegExp(
      r'^<图片>(https?://.+)$',
      caseSensitive: false,
    );
    for (var i = 0; i < length; i++) {
      final rawJp = i < jp.length ? jp[i].trim() : '';
      final rawZh = i < zh.length ? zh[i].trim() : '';
      final imgMatch =
          imgPattern.firstMatch(rawJp) ?? imgPattern.firstMatch(rawZh);
      if (imgMatch != null) {
        final imageUrl = imgMatch.group(1)!.trim();
        output.add('<!--image-->$imageUrl<!--image-->');
        continue;
      }
      switch (mode) {
        case NoveliaLangMode.jp:
          if (rawJp.isNotEmpty) output.add(rawJp);
        case NoveliaLangMode.zhJp:
          final line = [
            if (rawZh.isNotEmpty) rawZh,
            if (rawJp.isNotEmpty && rawJp != rawZh) rawJp,
          ].join('\n');
          if (line.isNotEmpty) output.add(line);
        case NoveliaLangMode.zh:
          final text = rawZh.isNotEmpty ? rawZh : rawJp;
          if (text.isNotEmpty) output.add(text);
      }
    }
    if (output.isEmpty) {
      throw const FormatException('该章节尚未完成翻译或内容为空');
    }
    return output.join('\n\n');
  }

  static List<String> _asStringList(Object? raw) {
    if (raw is! List) return const [];
    return [for (final item in raw) item == null ? '' : '$item'];
  }

  static List<String> _pickTranslation(Map<String, dynamic> json) {
    for (final key in const [
      'sakuraParagraphs',
      'gptParagraphs',
      'youdaoParagraphs',
      'baiduParagraphs',
    ]) {
      final list = _asStringList(json[key]);
      if (list.any((line) => line.trim().isNotEmpty)) return list;
    }
    return const [];
  }

  static String _formatAuthorFromItem(Map raw, String providerId) {
    final sakura = raw['sakura'] is int ? raw['sakura'] as int : 0;
    final total = raw['total'] is int ? raw['total'] as int : 0;
    if (total > 0) return '$providerId · 已译 $sakura/$total 话';
    return providerId;
  }

  static String? _formatEpoch(Object? value) {
    if (value is! num) return null;
    final seconds = value.toInt();
    if (seconds <= 0) return null;
    final dt = DateTime.fromMillisecondsSinceEpoch(seconds * 1000);
    String two(int n) => n < 10 ? '0$n' : '$n';
    return '${dt.year}-${two(dt.month)}-${two(dt.day)}';
  }
}
