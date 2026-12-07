import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;

import '../catalog.dart';
import '../publication_catalog.dart';
import 'book_source.dart';
import 'book_source_manager.dart';
import 'http_source_client.dart';

class LinovelNetSource {
  LinovelNetSource({required this.client, required this.manager});

  static const String baseUrl = 'https://www.linovel.net';

  static const List<PublicationLibrary> libraries = [
    PublicationLibrary(-1, '全部分类'),
    PublicationLibrary(2000, '文库精选'),
    PublicationLibrary(1, '幻想'),
    PublicationLibrary(2, '战斗'),
    PublicationLibrary(3, '恋爱'),
    PublicationLibrary(4, '异界'),
    PublicationLibrary(5, '搞笑'),
    PublicationLibrary(6, '日常'),
    PublicationLibrary(7, '校园'),
    PublicationLibrary(10, '科幻'),
    PublicationLibrary(11, '治愈'),
    PublicationLibrary(21, '百合'),
  ];

  final HttpSourceClient client;
  final BookSourceManager manager;

  String _sortKey(NovelSort sort) => switch (sort) {
    NovelSort.lastUpdate || NovelSort.postDate => 'updates',
    NovelSort.allVisit ||
    NovelSort.monthVisit ||
    NovelSort.weekVisit ||
    NovelSort.dayVisit ||
    NovelSort.fullFlag => 'hot',
    NovelSort.goodNum => 'fav',
    NovelSort.allVote ||
    NovelSort.monthVote ||
    NovelSort.weekVote ||
    NovelSort.dayVote => 'supp',
    NovelSort.size => 'words',
  };

  Future<NovelPage> browse({
    NovelSort sort = NovelSort.lastUpdate,
    int categoryId = -1,
    int page = 1,
  }) async {
    final url =
        '$baseUrl/cat/$categoryId.html?sort=${_sortKey(sort)}&sign=-1&page=$page';
    final html = await client.getText(url, headers: {'Referer': '$baseUrl/'});
    return parseCategoryPageHtml(
      html,
      page: page,
      registerBook: (ref) => manager.registerBook(ref),
    );
  }

  Future<NovelPage> search(String query, {int page = 1}) async {
    final kw = Uri.encodeQueryComponent(query);
    final url = '$baseUrl/search/index?kw=$kw&page=$page';
    final html = await client.getText(url, headers: {'Referer': '$baseUrl/'});
    return parseSearchPageHtml(
      html,
      page: page,
      registerBook: (ref) => manager.registerBook(ref),
    );
  }

  Future<Novel> detail(Novel novel) async {
    final ref = manager.refForBook(novel.id);
    if (ref == null || ref.sourceId != linovelNetSourceId) {
      throw const FormatException('书籍标识已过期，请从轻之文库列表重新打开');
    }
    final url = '$baseUrl/book/${ref.remoteId}.html';
    final html = await client.getText(url, headers: {'Referer': '$baseUrl/'});
    return parseDetailHtml(
      html,
      novelId: novel.id,
      fallback: novel,
      registerChapter: (rawChapterId, preferredId) =>
          manager.registerChapterKey(
            novel.id,
            rawChapterId,
            preferredIntId: preferredId,
          ),
    );
  }

  Future<List<NovelChapter>> chapters(int novelId) async {
    final ref = manager.refForBook(novelId);
    if (ref == null || ref.sourceId != linovelNetSourceId) {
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
    if (ref == null || ref.sourceId != linovelNetSourceId) {
      throw const FormatException('书籍标识已过期，请重新打开');
    }
    final rawCid =
        manager.rawChapterKey(novelId, chapter.id) ?? '${chapter.id}';
    final url = '$baseUrl/book/${ref.remoteId}/$rawCid.html';
    final html = await client.getText(
      url,
      headers: {'Referer': '$baseUrl/book/${ref.remoteId}.html'},
    );
    return parseChapterHtml(html, baseUrl: url);
  }

  static NovelPage parseCategoryPageHtml(
    String html, {
    required int page,
    required int Function(RemoteBookRef ref) registerBook,
  }) {
    final doc = html_parser.parse(html);
    final cards = doc.querySelectorAll('.rank-book-list .rank-book');
    final items = <Novel>[];
    for (final card in cards) {
      final link = card.querySelector('a.book-name');
      final href = link?.attributes['href'] ?? '';
      final bookId = _extractBookId(href);
      if (bookId == null) continue;
      final title = link!.text.trim();
      if (title.isEmpty) continue;
      final cover = _resolveUrl(
        card.querySelector('.book-cover img')?.attributes['src'],
      );
      final tags = [
        for (final tag in card.querySelectorAll('.book-tags .book-tag'))
          if (tag.text.trim().isNotEmpty) tag.text.trim(),
      ];
      final intro = (card.querySelector('.book-intro')?.text ?? '').trim();
      final extra = (card.querySelector('.book-extra')?.text ?? '').trim();
      final (author, updated) = _splitExtra(extra);
      final localId = registerBook(
        RemoteBookRef(
          sourceId: linovelNetSourceId,
          remoteId: bookId,
          bookUrl: '$baseUrl/book/$bookId.html',
          coverUrl: cover,
        ),
      );
      items.add(
        Novel(
          id: localId,
          title: title,
          author: author,
          genre: tags.join(' '),
          summary: intro,
          colors: spinePaletteFor('$linovelNetSourceId:$bookId'),
          coverUrl: cover,
          lastUpdate: updated,
        ),
      );
    }
    return NovelPage(
      items: List.unmodifiable(items),
      page: page,
      totalPages: _parseTotalPages(doc, page, items.isNotEmpty),
    );
  }

  static NovelPage parseSearchPageHtml(
    String html, {
    required int page,
    required int Function(RemoteBookRef ref) registerBook,
  }) {
    final doc = html_parser.parse(html);
    final cards = doc.querySelectorAll('.rank-book-list a.search-book');
    final items = <Novel>[];
    for (final card in cards) {
      final href = card.attributes['href'] ?? '';
      final bookId = _extractBookId(href);
      if (bookId == null) continue;
      final title = (card.querySelector('.book-name')?.text ?? '').trim();
      if (title.isEmpty) continue;
      final cover = _resolveUrl(
        card.querySelector('.book-cover img')?.attributes['src'],
      );
      final tags = [
        for (final tag in card.querySelectorAll('.book-tags .book-tag'))
          if (tag.text.trim().isNotEmpty)
            tag.text.trim().replaceFirst(RegExp(r'^#+'), ''),
      ];
      final intro = (card.querySelector('.book-intro')?.text ?? '').trim();
      final extra = (card.querySelector('.book-extra')?.text ?? '').trim();
      final (author, updated) = _splitExtra(extra);
      final localId = registerBook(
        RemoteBookRef(
          sourceId: linovelNetSourceId,
          remoteId: bookId,
          bookUrl: '$baseUrl/book/$bookId.html',
          coverUrl: cover,
        ),
      );
      items.add(
        Novel(
          id: localId,
          title: title,
          author: author,
          genre: tags.toSet().join(' '),
          summary: intro,
          colors: spinePaletteFor('$linovelNetSourceId:$bookId'),
          coverUrl: cover,
          lastUpdate: updated,
        ),
      );
    }
    return NovelPage(
      items: List.unmodifiable(items),
      page: page,
      totalPages: _parseTotalPages(doc, page, items.isNotEmpty),
    );
  }

  static Novel parseDetailHtml(
    String html, {
    required int novelId,
    required Novel fallback,
    required int Function(String rawChapterId, int? preferredId)
    registerChapter,
  }) {
    final doc = html_parser.parse(html);
    final title =
        (doc.querySelector('h1.book-title')?.text ?? '').trim().isNotEmpty
        ? doc.querySelector('h1.book-title')!.text.trim()
        : fallback.title;
    var author = fallback.author;
    final authorLink = doc.querySelector('.breadcrumb a[href*="/user/info"]');
    if (authorLink != null) {
      author = authorLink.text.trim().replaceFirst(RegExp(r'的作品$'), '').trim();
    }
    final cover =
        _resolveUrl(
          doc.querySelector('.meta-info .book-cover img')?.attributes['src'],
        ) ??
        fallback.coverUrl;
    final tags = [
      for (final a in doc.querySelectorAll('.meta-info .book-cats a'))
        if (a.text.trim().isNotEmpty) a.text.trim(),
    ];
    final dataText = doc.querySelector('.meta-info .book-data')?.text ?? '';
    final isComplete = dataText.contains('已完结') || fallback.isComplete;
    final summary =
        (doc
                    .querySelector('.book-intro .text-content-actual')
                    ?.text ??
                doc.querySelector('.about-text')?.text ??
                fallback.summary)
            .trim();

    final chapters = <NovelChapter>[];
    final sections = doc.querySelectorAll('.section-list .section');
    var volumeId = 1;
    for (final section in sections) {
      final volumeTitle =
          (section.querySelector('.volume-title')?.text ?? '').trim();
      for (final link in section.querySelectorAll('.chapter-list .chapter a')) {
        final href = link.attributes['href'] ?? '';
        final cidMatch = RegExp(r'/book/\d+/(\d+)\.html').firstMatch(href);
        if (cidMatch == null) continue;
        final rawCid = cidMatch.group(1)!;
        final cid = registerChapter(rawCid, int.tryParse(rawCid));
        final cTitle = link.text.trim().isNotEmpty
            ? link.text.trim()
            : '第 ${chapters.length + 1} 章';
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
      volumeId++;
    }

    return Novel(
      id: novelId,
      title: title,
      author: author,
      genre: tags.isNotEmpty ? tags.join(' ') : fallback.genre,
      summary: summary,
      colors: fallback.colors,
      chapters: List.unmodifiable(chapters),
      isComplete: isComplete,
      coverUrl: cover,
      lastUpdate: fallback.lastUpdate,
      chapterCount: chapters.isNotEmpty ? chapters.length : fallback.chapterCount,
    );
  }

  static String parseChapterHtml(String html, {String baseUrl = LinovelNetSource.baseUrl}) {
    final doc = html_parser.parse(html);
    final article = doc.querySelector('.article-text');
    if (article == null) {
      throw const FormatException('未能解析出章节正文');
    }
    final paragraphs = <String>[];
    final nodes = article.querySelectorAll('p');
    if (nodes.isEmpty) {
      final imgs = article.querySelectorAll('img');
      for (final img in imgs) {
        final src = _resolveUrl(
          img.attributes['src'] ?? img.attributes['data-original'],
          base: baseUrl,
        );
        if (src != null) paragraphs.add('<!--image-->$src<!--image-->');
      }
      final rawText = article.text.trim();
      if (rawText.isNotEmpty) paragraphs.add(rawText);
    } else {
      for (final p in nodes) {
        final imgs = p.querySelectorAll('img');
        if (imgs.isNotEmpty) {
          for (final img in imgs) {
            final src = _resolveUrl(
              img.attributes['src'] ?? img.attributes['data-original'],
              base: baseUrl,
            );
            if (src != null) paragraphs.add('<!--image-->$src<!--image-->');
          }
        }
        final text = p.text.replaceAll('\u00a0', ' ').trim();
        if (text.isNotEmpty) {
          paragraphs.add(text);
        }
      }
    }
    if (paragraphs.isEmpty) {
      throw const FormatException('该章节正文为空');
    }
    return paragraphs.join('\n\n');
  }

  static String? _extractBookId(String href) =>
      RegExp(r'/book/(\d+)\.html').firstMatch(href)?.group(1);

  static String? _resolveUrl(String? raw, {String base = baseUrl}) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.startsWith('//')) return 'https:$trimmed';
    return Uri.tryParse(base)?.resolve(trimmed).toString() ?? trimmed;
  }

  static (String, String?) _splitExtra(String extra) {
    if (extra.isEmpty) return ('', null);
    final parts = extra.split('丨');
    final author = parts.first.trim();
    final updated = parts.length > 1 ? parts[1].trim() : null;
    return (author, updated?.isEmpty == true ? null : updated);
  }

  static int? _parseTotalPages(
    dom.Document doc,
    int currentPage,
    bool hasItems,
  ) {
    var maxPage = currentPage;
    for (final link in doc.querySelectorAll('.pagination a')) {
      final value = int.tryParse(link.text.trim());
      if (value != null && value > maxPage) maxPage = value;
    }
    if (!hasItems && currentPage == 1) return 1;
    return maxPage > currentPage ? maxPage : (hasItems ? currentPage : currentPage);
  }
}
