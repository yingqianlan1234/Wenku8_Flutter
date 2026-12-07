import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;

import '../catalog.dart';
import 'book_source.dart';
import 'book_source_manager.dart';
import 'http_source_client.dart';

class LegadoCssSource {
  LegadoCssSource({
    required this.source,
    required this.client,
    required this.manager,
  });

  final CustomLegadoSource source;
  final HttpSourceClient client;
  final BookSourceManager manager;

  void _ensureSupportedRule(String? rule, String stage) {
    if (rule == null || rule.trim().isEmpty) return;
    final trimmed = rule.trim();
    final lower = trimmed.toLowerCase();
    if (lower.startsWith('@js:') || lower.startsWith('<js>')) {
      throw FormatException(
        '自定义书源「${source.name}」的$stage规则依赖 Legado JS 脚本，暂不支持运行，建议更换内置源或纯 CSS 规则书源',
      );
    }
  }

  Future<NovelPage> browse({int page = 1}) async {
    final exploreUrl = _firstExploreUrl(source.exploreUrl, page: page);
    if (exploreUrl == null) {
      throw FormatException(
        '自定义书源「${source.name}」未提供可用的纯 URL 发现规则，请尝试直接搜索书名',
      );
    }
    final html = await client.getText(
      exploreUrl,
      headers: {'Referer': source.url, ...source.headers},
    );
    final rule = source.ruleExplore.isNotEmpty
        ? source.ruleExplore
        : source.ruleSearch;
    return parseBookListHtml(
      html,
      baseUrl: exploreUrl,
      source: source,
      rule: rule,
      page: page,
      registerBook: (ref) => manager.registerBook(ref),
    );
  }

  Future<NovelPage> search(String query, {int page = 1}) async {
    _ensureSupportedRule(source.searchUrl, '搜索地址');
    if (source.searchUrl.isEmpty) {
      throw FormatException('自定义书源「${source.name}」未配置 searchUrl');
    }
    if (source.searchUrl.contains(',{') &&
        source.searchUrl.toLowerCase().contains('post')) {
      throw FormatException('自定义书源「${source.name}」使用 POST 搜索请求，暂不支持');
    }
    final cleanTemplate = source.searchUrl.split(',{').first.trim();
    final rawPath = cleanTemplate
        .replaceAll('{{key}}', Uri.encodeQueryComponent(query))
        .replaceAll('{{page}}', '$page');
    final requestUrl = Uri.parse(source.url).resolve(rawPath).toString();
    final html = await client.getText(
      requestUrl,
      headers: {'Referer': source.url, ...source.headers},
    );
    return parseBookListHtml(
      html,
      baseUrl: requestUrl,
      source: source,
      rule: source.ruleSearch,
      page: page,
      registerBook: (ref) => manager.registerBook(ref),
    );
  }

  Future<Novel> detail(Novel novel) async {
    final ref = manager.refForBook(novel.id);
    if (ref == null || ref.sourceId != source.id) {
      throw const FormatException('书籍标识已过期，请从书源列表重新打开');
    }
    final bookUrl = ref.bookUrl.isNotEmpty
        ? ref.bookUrl
        : Uri.parse(source.url).resolve(ref.remoteId).toString();
    final html = await client.getText(
      bookUrl,
      headers: {'Referer': source.url, ...source.headers},
    );
    final doc = html_parser.parse(html);
    final infoRule = source.ruleBookInfo;

    final name =
        extractString(doc, '${infoRule['name'] ?? ''}', baseUrl: bookUrl)
            .ifEmpty(novel.title);
    final author =
        extractString(doc, '${infoRule['author'] ?? ''}', baseUrl: bookUrl)
            .ifEmpty(novel.author);
    final intro =
        extractString(doc, '${infoRule['intro'] ?? ''}', baseUrl: bookUrl)
            .ifEmpty(novel.summary);
    final cover =
        extractString(doc, '${infoRule['coverUrl'] ?? ''}', baseUrl: bookUrl)
            .ifEmptyOrNull() ??
        novel.coverUrl;
    final kind =
        extractString(doc, '${infoRule['kind'] ?? ''}', baseUrl: bookUrl)
            .ifEmpty(novel.genre);
    final tocRuleUrl = extractString(
      doc,
      '${infoRule['tocUrl'] ?? ''}',
      baseUrl: bookUrl,
    );

    final tocHtml = tocRuleUrl.isNotEmpty && tocRuleUrl != bookUrl
        ? await client.getText(
            tocRuleUrl,
            headers: {'Referer': bookUrl, ...source.headers},
          )
        : html;
    final tocDoc = tocRuleUrl.isNotEmpty && tocRuleUrl != bookUrl
        ? html_parser.parse(tocHtml)
        : doc;
    final tocBase = tocRuleUrl.isNotEmpty ? tocRuleUrl : bookUrl;

    final chapters = parseTocHtml(
      tocDoc,
      baseUrl: tocBase,
      source: source,
      registerChapter: (rawChapterUrl) =>
          manager.registerChapterKey(novel.id, rawChapterUrl),
    );

    return Novel(
      id: novel.id,
      title: name,
      author: author,
      genre: kind,
      summary: intro,
      colors: novel.colors,
      chapters: chapters,
      coverUrl: cover,
      chapterCount: chapters.length,
    );
  }

  Future<List<NovelChapter>> chapters(int novelId) async {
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
    if (ref == null || ref.sourceId != source.id) {
      throw const FormatException('书籍标识已过期，请重新打开');
    }
    final chapterUrl = manager.rawChapterKey(novelId, chapter.id);
    if (chapterUrl == null || chapterUrl.isEmpty) {
      throw const FormatException('章节地址缺失，请刷新目录后重试');
    }
    final html = await client.getText(
      chapterUrl,
      headers: {'Referer': ref.bookUrl, ...source.headers},
    );
    return parseContentHtml(
      html,
      baseUrl: chapterUrl,
      source: source,
    );
  }

  static String? _firstExploreUrl(String exploreUrl, {required int page}) {
    final trimmed = exploreUrl.trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.toLowerCase().contains('@js:') ||
        trimmed.toLowerCase().contains('<js>')) {
      return null;
    }
    for (final rawLine in trimmed.split(RegExp(r'[\n&]+'))) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;
      final parts = line.split('::');
      final urlPart = (parts.length > 1 ? parts[1] : parts[0]).trim();
      if (urlPart.isNotEmpty && !urlPart.startsWith('http') && !urlPart.startsWith('/')) {
        continue;
      }
      if (urlPart.isNotEmpty) {
        return urlPart.replaceAll('{{page}}', '$page');
      }
    }
    return null;
  }

  static NovelPage parseBookListHtml(
    String html, {
    required String baseUrl,
    required CustomLegadoSource source,
    required Map<String, dynamic> rule,
    required int page,
    required int Function(RemoteBookRef ref) registerBook,
  }) {
    final listRule = '${rule['bookList'] ?? ''}'.trim();
    if (listRule.isEmpty) {
      throw FormatException('自定义书源「${source.name}」缺少 bookList 规则');
    }
    if (listRule.toLowerCase().startsWith('@js:') ||
        listRule.toLowerCase().startsWith('<js>')) {
      throw FormatException('自定义书源「${source.name}」的列表规则依赖 JS 脚本，暂不兼容');
    }
    final doc = html_parser.parse(html);
    final elements = selectElements(doc, listRule);
    final items = <Novel>[];
    for (final el in elements) {
      final name = extractStringFromElement(
        el,
        '${rule['name'] ?? ''}',
        baseUrl: baseUrl,
      );
      final bookUrl = extractStringFromElement(
        el,
        '${rule['bookUrl'] ?? ''}',
        baseUrl: baseUrl,
      );
      if (name.isEmpty || bookUrl.isEmpty) continue;
      final author = extractStringFromElement(
        el,
        '${rule['author'] ?? ''}',
        baseUrl: baseUrl,
      );
      final cover = extractStringFromElement(
        el,
        '${rule['coverUrl'] ?? ''}',
        baseUrl: baseUrl,
      ).ifEmptyOrNull();
      final intro = extractStringFromElement(
        el,
        '${rule['intro'] ?? ''}',
        baseUrl: baseUrl,
      );
      final kind = extractStringFromElement(
        el,
        '${rule['kind'] ?? ''}',
        baseUrl: baseUrl,
      );
      final localId = registerBook(
        RemoteBookRef(
          sourceId: source.id,
          remoteId: bookUrl,
          bookUrl: bookUrl,
          coverUrl: cover,
        ),
      );
      items.add(
        Novel(
          id: localId,
          title: name,
          author: author,
          genre: kind,
          summary: intro,
          colors: spinePaletteFor('${source.id}:$bookUrl'),
          coverUrl: cover,
        ),
      );
    }
    return NovelPage(items: List.unmodifiable(items), page: page);
  }

  static List<NovelChapter> parseTocHtml(
    dom.Document doc, {
    required String baseUrl,
    required CustomLegadoSource source,
    required int Function(String rawChapterUrl) registerChapter,
  }) {
    final tocRule = source.ruleToc;
    final listRule = '${tocRule['chapterList'] ?? ''}'.trim();
    if (listRule.isEmpty) {
      throw FormatException('自定义书源「${source.name}」缺少 chapterList 规则');
    }
    if (listRule.toLowerCase().startsWith('@js:') ||
        listRule.toLowerCase().startsWith('<js>')) {
      throw FormatException('自定义书源「${source.name}」的目录规则依赖 JS 脚本，暂不兼容');
    }
    final elements = selectElements(doc, listRule);
    final chapters = <NovelChapter>[];
    for (final el in elements) {
      final name = extractStringFromElement(
        el,
        '${tocRule['chapterName'] ?? 'text'}',
        baseUrl: baseUrl,
      );
      final url = extractStringFromElement(
        el,
        '${tocRule['chapterUrl'] ?? 'href'}',
        baseUrl: baseUrl,
      );
      if (name.isEmpty || url.isEmpty) continue;
      final cid = registerChapter(url);
      chapters.add(NovelChapter(name, '', id: cid));
    }
    return List.unmodifiable(chapters);
  }

  static String parseContentHtml(
    String html, {
    required String baseUrl,
    required CustomLegadoSource source,
  }) {
    final contentRule = '${source.ruleContent['content'] ?? ''}'.trim();
    if (contentRule.isEmpty) {
      throw FormatException('自定义书源「${source.name}」缺少正文规则');
    }
    if (contentRule.toLowerCase().startsWith('@js:') ||
        contentRule.toLowerCase().startsWith('<js>')) {
      throw FormatException('自定义书源「${source.name}」的正文规则依赖 JS 脚本，暂不兼容');
    }
    final doc = html_parser.parse(html);
    final root = doc.documentElement;
    if (root == null) throw const FormatException('正文页面为空');
    final bodyHtml = extractStringFromElement(
      root,
      contentRule,
      baseUrl: baseUrl,
      preferHtml: true,
    );
    if (bodyHtml.isEmpty) {
      throw const FormatException('未能提取到正文内容');
    }
    final fragment = html_parser.parseFragment(bodyHtml);
    final paragraphs = <String>[];
    final blocks = fragment.querySelectorAll('p, div, img');
    if (blocks.isEmpty) {
      final rawText = fragment.nodes.map((n) => n.text ?? '').join('\n');
      for (final line in rawText.split(RegExp(r'\r?\n+'))) {
        final t = line.trim();
        if (t.isNotEmpty) paragraphs.add(t);
      }
    } else {
      for (final el in blocks) {
        if (el.localName == 'img') {
          final src = _resolveMaybe(
            el.attributes['src'] ?? el.attributes['data-original'],
            baseUrl,
          );
          if (src.isNotEmpty) paragraphs.add('<!--image-->$src<!--image-->');
        } else if (el.querySelectorAll('p, div').isEmpty) {
          for (final img in el.querySelectorAll('img')) {
            final src = _resolveMaybe(
              img.attributes['src'] ?? img.attributes['data-original'],
              baseUrl,
            );
            if (src.isNotEmpty) paragraphs.add('<!--image-->$src<!--image-->');
          }
          final t = el.text.replaceAll('\u00a0', ' ').trim();
          if (t.isNotEmpty) paragraphs.add(t);
        }
      }
    }
    if (paragraphs.isEmpty) {
      throw const FormatException('未能提取到有效正文段落');
    }
    return paragraphs.join('\n\n');
  }

  static List<dom.Element> selectElements(dom.Document doc, String rule) {
    final root = doc.documentElement;
    if (root == null) return const [];
    return selectElementsFromRoot(root, rule);
  }

  static List<dom.Element> selectElementsFromRoot(
    dom.Element root,
    String rule,
  ) {
    for (final candidate in rule.split('||')) {
      final clean = candidate.trim();
      if (clean.isEmpty) continue;
      if (clean.toLowerCase().contains('@js:') ||
          clean.toLowerCase().contains('<js>')) {
        continue;
      }
      final parts = clean.split('@');
      var current = <dom.Element>[root];
      for (final part in parts) {
        final step = part.trim();
        if (step.isEmpty) continue;
        final next = <dom.Element>[];
        for (final el in current) {
          next.addAll(_queryWithOptionalIndex(el, step));
        }
        current = next;
        if (current.isEmpty) break;
      }
      if (current.isNotEmpty) return current;
    }
    return const [];
  }

  static String extractString(
    dom.Document doc,
    String rule, {
    required String baseUrl,
    bool preferHtml = false,
  }) {
    final root = doc.documentElement;
    if (root == null) return '';
    return extractStringFromElement(
      root,
      rule,
      baseUrl: baseUrl,
      preferHtml: preferHtml,
    );
  }

  static String extractStringFromElement(
    dom.Element root,
    String rule, {
    required String baseUrl,
    bool preferHtml = false,
  }) {
    final cleanRule = rule.split('@js:').first.split('<js>').first.trim();
    if (cleanRule.isEmpty) return '';
    for (final candidate in cleanRule.split('||')) {
      final branch = candidate.trim();
      if (branch.isEmpty) continue;
      final parts = branch.split('@');
      var elements = <dom.Element>[root];
      String? attr;
      for (var i = 0; i < parts.length; i++) {
        final step = parts[i].trim();
        if (step.isEmpty) continue;
        final isLast = i == parts.length - 1;
        if (isLast && _isAttributeToken(step)) {
          attr = step;
          break;
        }
        final next = <dom.Element>[];
        for (final el in elements) {
          next.addAll(_queryWithOptionalIndex(el, step));
        }
        elements = next;
        if (elements.isEmpty) break;
      }
      if (elements.isEmpty) continue;
      final value = _readAttribute(
        elements,
        attr ?? (preferHtml ? 'html' : 'text'),
        baseUrl: baseUrl,
      );
      if (value.isNotEmpty) return value;
    }
    return '';
  }

  static bool _isAttributeToken(String token) =>
      const {
        'text',
        'textNodes',
        'ownText',
        'html',
        'all',
        'href',
        'src',
        'data-src',
        'data-original',
        'content',
        'alt',
        'title',
      }.contains(token);

  static String _readAttribute(
    List<dom.Element> elements,
    String attr, {
    required String baseUrl,
  }) {
    if (elements.isEmpty) return '';
    switch (attr) {
      case 'html':
      case 'all':
        return elements.map((e) => e.innerHtml).join('\n').trim();
      case 'ownText':
        return elements
            .map(
              (e) => e.nodes
                  .whereType<dom.Text>()
                  .map((n) => n.text.trim())
                  .where((s) => s.isNotEmpty)
                  .join(' '),
            )
            .where((s) => s.isNotEmpty)
            .join('\n')
            .trim();
      case 'textNodes':
      case 'text':
        return elements
            .map((e) => e.text.trim())
            .where((s) => s.isNotEmpty)
            .join('\n')
            .trim();
      case 'href':
      case 'src':
      case 'data-src':
      case 'data-original':
        final raw = elements.first.attributes[attr]?.trim() ?? '';
        return _resolveMaybe(raw, baseUrl);
      default:
        return (elements.first.attributes[attr] ?? '').trim();
    }
  }

  static List<dom.Element> _queryWithOptionalIndex(
    dom.Element el,
    String step,
  ) {
    if (step == 'children') return el.children;
    int? index;
    var expr = step;
    final idxMatch = RegExp(r'^(.*)\.(-?\d+)$').firstMatch(step);
    if (idxMatch != null && !step.startsWith('.')) {
      expr = idxMatch.group(1)!.trim();
      index = int.tryParse(idxMatch.group(2)!);
    }
    final selector = _toCssSelector(expr);
    if (selector.isEmpty) return const [];
    try {
      final matched = el.querySelectorAll(selector);
      if (index == null) return matched;
      final resolvedIdx = index < 0 ? matched.length + index : index;
      if (resolvedIdx < 0 || resolvedIdx >= matched.length) return const [];
      return [matched[resolvedIdx]];
    } catch (_) {
      return const [];
    }
  }

  static String _toCssSelector(String expr) {
    if (expr.startsWith('class.')) {
      final classes = expr
          .substring(6)
          .trim()
          .split(RegExp(r'\s+'))
          .where((s) => s.isNotEmpty);
      return classes.map((c) => '.$c').join('');
    }
    if (expr.startsWith('id.')) {
      return '#${expr.substring(3).trim()}';
    }
    if (expr.startsWith('tag.')) {
      return expr.substring(4).trim();
    }
    return expr;
  }

  static String _resolveMaybe(String? raw, String baseUrl) {
    if (raw == null) return '';
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.startsWith('//')) return 'https:$trimmed';
    return Uri.tryParse(baseUrl)?.resolve(trimmed).toString() ?? trimmed;
  }
}

extension _StringExt on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
  String? ifEmptyOrNull() => isEmpty ? null : this;
}
