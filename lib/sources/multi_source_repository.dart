import 'dart:typed_data';

import '../catalog.dart';
import '../publication_catalog.dart';
import '../tag_catalogue.dart';
import 'book_source.dart';
import 'book_source_manager.dart';
import 'http_source_client.dart';
import 'legado_css_source.dart';
import 'linovel_net_source.dart';
import 'novelia_source.dart';

class MultiSourceRepository extends NovelRepository
    implements PublicationCatalog, ProgressiveTagCatalogue {
  MultiSourceRepository({
    required this.manager,
    HttpSourceClient? client,
  }) : client = client ?? HttpSourceClient();

  final BookSourceManager manager;
  final HttpSourceClient client;

  late final NoveliaSource _novelia = NoveliaSource(
    client: client,
    manager: manager,
  );
  late final LinovelNetSource _linovelNet = LinovelNetSource(
    client: client,
    manager: manager,
  );

  LegadoCssSource _legadoFor(CustomLegadoSource custom) =>
      LegadoCssSource(source: custom, client: client, manager: manager);

  CustomLegadoSource? _findCustom(String sourceId) {
    for (final c in manager.customSources) {
      if (c.id == sourceId) return c;
    }
    return null;
  }

  String _ownerSourceFor(int novelId) =>
      manager.refForBook(novelId)?.sourceId ?? manager.activeSourceId;

  @override
  Future<List<Novel>> list() async => (await browse()).items;

  @override
  Future<NovelPage> browse({
    NovelSort sort = NovelSort.lastUpdate,
    int page = 1,
    bool refresh = false,
  }) async {
    final activeId = manager.activeSourceId;
    if (activeId == noveliaSourceId) {
      return _novelia.browse(sort: sort, page: page);
    }
    if (activeId == linovelNetSourceId) {
      return _linovelNet.browse(sort: sort, page: page);
    }
    final custom = _findCustom(activeId);
    if (custom != null) {
      return _legadoFor(custom).browse(page: page);
    }
    return _novelia.browse(sort: sort, page: page);
  }

  @override
  Future<Novel?> find(int id) async {
    final ref = manager.refForBook(id);
    if (ref == null) return null;
    return detail(
      Novel(
        id: id,
        title: ref.remoteId,
        author: '',
        genre: '',
        summary: '',
        colors: spinePaletteFor(ref.uniqueKey),
        coverUrl: ref.coverUrl,
      ),
    );
  }

  @override
  Future<List<Novel>> search(String query) async =>
      (await searchPage(query, page: 1)).items;

  @override
  Future<NovelPage> searchPage(
    String query, {
    int page = 1,
    bool refresh = false,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return NovelPage(items: const [], page: page, totalPages: 1);
    }
    final activeId = manager.activeSourceId;
    if (activeId == noveliaSourceId) {
      return _novelia.browse(query: trimmed, page: page);
    }
    if (activeId == linovelNetSourceId) {
      return _linovelNet.search(trimmed, page: page);
    }
    final custom = _findCustom(activeId);
    if (custom != null) {
      return _legadoFor(custom).search(trimmed, page: page);
    }
    return _novelia.browse(query: trimmed, page: page);
  }

  @override
  Future<Novel> detail(Novel novel) async {
    final owner = _ownerSourceFor(novel.id);
    if (owner == noveliaSourceId) return _novelia.detail(novel);
    if (owner == linovelNetSourceId) return _linovelNet.detail(novel);
    final custom = _findCustom(owner);
    if (custom != null) return _legadoFor(custom).detail(novel);
    throw const FormatException('该书籍所属的自定义书源已被移除，无法从远程更新');
  }

  @override
  Future<List<NovelChapter>> chapters(int id) async {
    final owner = _ownerSourceFor(id);
    if (owner == noveliaSourceId) return _novelia.chapters(id);
    if (owner == linovelNetSourceId) return _linovelNet.chapters(id);
    final custom = _findCustom(owner);
    if (custom != null) return _legadoFor(custom).chapters(id);
    throw const FormatException('该书籍所属的自定义书源已被移除');
  }

  @override
  Future<String> chapterContent(int novelId, NovelChapter chapter) async {
    final owner = _ownerSourceFor(novelId);
    if (owner == noveliaSourceId) {
      return _novelia.chapterContent(novelId, chapter);
    }
    if (owner == linovelNetSourceId) {
      return _linovelNet.chapterContent(novelId, chapter);
    }
    final custom = _findCustom(owner);
    if (custom != null) return _legadoFor(custom).chapterContent(novelId, chapter);
    throw const FormatException('该书籍所属的自定义书源已被移除');
  }

  @override
  Future<List<PublicationLibrary>> publicationLibraries({
    bool refresh = false,
  }) async {
    final activeId = manager.activeSourceId;
    if (activeId == noveliaSourceId) return NoveliaSource.libraries;
    if (activeId == linovelNetSourceId) return LinovelNetSource.libraries;
    return const [];
  }

  @override
  Future<NovelPage> browsePublication(
    int libraryId, {
    int page = 1,
    bool refresh = false,
  }) async {
    final activeId = manager.activeSourceId;
    if (activeId == noveliaSourceId) {
      return _novelia.browse(
        provider: NoveliaSource.providerForLibrary(libraryId),
        page: page,
      );
    }
    if (activeId == linovelNetSourceId) {
      return _linovelNet.browse(categoryId: libraryId, page: page);
    }
    return browse(page: page, refresh: refresh);
  }

  @override
  Future<NovelPage> tagPage(
    String tag, {
    int page = 1,
    bool refresh = false,
    bool Function()? current,
    void Function(TagSearchProgress)? onProgress,
  }) => searchPage(tag, page: page, refresh: refresh);

  Future<Uint8List> fetchImageBytes(String url) {
    final uri = Uri.tryParse(url);
    final referer = uri != null && uri.hasScheme
        ? '${uri.scheme}://${uri.host}/'
        : null;
    return client.getBytes(url, referer: referer);
  }
}
