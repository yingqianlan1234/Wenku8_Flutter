import 'catalog.dart';
import 'book_documents.dart';
import 'local_books.dart';

typedef LocalImportNotice = ({String name, String message});
typedef LocalImportFailure = ({String name, String message});

class LocalImportReport {
  const LocalImportReport({
    required this.bookIds,
    required this.added,
    required this.existing,
    this.failures = const [],
    this.notices = const [],
  });
  final List<int> bookIds;
  final int added;
  final int existing;
  final List<LocalImportFailure> failures;
  final List<LocalImportNotice> notices;

  String get summary {
    final parts = <String>[];
    if (added > 0) parts.add('新增 $added 本');
    if (existing > 0) parts.add('已有 $existing 本');
    if (failures.isNotEmpty) parts.add('未导入 ${failures.length} 个');
    return parts.isEmpty ? '本次未导入书籍' : parts.join(' · ');
  }
}

class LocalImportGroup {
  const LocalImportGroup({
    required this.seed,
    required this.title,
    this.targetId,
    this.needsTarget = false,
    this.volumes = const [],
  });
  final int seed;
  final String title;
  final int? targetId;
  final bool needsTarget;
  final List<({int bookId, String title})> volumes;
}

List<LocalImportGroup> localImportGroups(
  LocalBookStore books,
  List<int> bookIds,
) => const [];

Future<LocalImportReport> importLocalDocuments({
  required List<BookDocumentSelection> selections,
  required BookDocuments documents,
  required LocalBookStore books,
  required Future<Novel> Function(String name, String path) importFile,
  required Future<Novel> Function(BookDocumentSelection selection)
      importSelection,
  bool releaseSources = false,
  void Function(List<BookDocumentSelection> failed)? onCleanupFailed,
  void Function(int done, int total)? onProgress,
}) async {
  final bookIds = <int>[];
  var added = 0;
  var existing = 0;
  final failures = <LocalImportFailure>[];
  final failedCleanup = <BookDocumentSelection>[];
  final total = selections.length;
  for (var i = 0; i < total; i++) {
    final raw = selections[i];
    onProgress?.call(i, total);
    if (raw.error != null) {
      failures.add((name: raw.name, message: raw.error!));
      continue;
    }
    try {
      final staged = await documents.stageForImport(raw);
      final prepared = await documents.prepareBook(staged);
      for (final item in prepared) {
        if (item.error != null) {
          failures.add((name: item.name, message: item.error!));
          continue;
        }
        final beforeCount = books.originals.length;
        final novel = await importSelection(item);
        if (!bookIds.contains(novel.id)) {
          bookIds.add(novel.id);
        }
        if (books.originals.length > beforeCount) {
          added++;
        } else {
          existing++;
        }
      }
      if (releaseSources) {
        try {
          await documents.releaseBooks(prepared);
        } catch (_) {
          failedCleanup.addAll(prepared);
        }
      }
    } catch (error) {
      failures.add((name: raw.name, message: '$error'));
    }
  }
  if (failedCleanup.isNotEmpty) {
    onCleanupFailed?.call(failedCleanup);
  }
  onProgress?.call(total, total);
  return LocalImportReport(
    bookIds: bookIds,
    added: added,
    existing: existing,
    failures: failures,
  );
}
