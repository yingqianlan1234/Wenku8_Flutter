import 'book_documents.dart';
import 'local_import_batch.dart';

class LocalScanResult {
  const LocalScanResult({
    required this.report,
    this.total = 0,
    this.unchanged = 0,
    this.warnings = const [],
    this.pending = 0,
  });
  final LocalImportReport report;
  final int total;
  final int unchanged;
  final List<String> warnings;
  final int pending;

  String get summary => report.summary;
}

Future<LocalScanResult> scanLocalBooks({
  required BookDocuments documents,
  required BookScanSnapshot snapshot,
  required Set<String> selectedTokens,
  required bool linkText,
  required Future<LocalImportReport> Function(BookDocumentSelection source)
      importSource,
  required bool Function() current,
  void Function(int done, int total)? onProgress,
}) async {
  final tokens = selectedTokens.toList();
  final bookIds = <int>[];
  var added = 0;
  var existing = 0;
  final failures = <LocalImportFailure>[];
  final notices = <LocalImportNotice>[];
  for (var i = 0; i < tokens.length; i++) {
    if (!current()) break;
    onProgress?.call(i, tokens.length);
    final token = tokens[i];
    try {
      final selection = linkText
          ? await documents.linkScanBook(token)
          : await documents.stageScanBook(token);
      final part = await importSource(selection);
      bookIds.addAll(part.bookIds);
      added += part.added;
      existing += part.existing;
      failures.addAll(part.failures);
      notices.addAll(part.notices);
      if (part.failures.isEmpty) {
        await documents.markScanBook(token);
      }
    } catch (error) {
      failures.add((name: token, message: '$error'));
    }
  }
  await documents.finishBookScan();
  onProgress?.call(tokens.length, tokens.length);
  return LocalScanResult(
    report: LocalImportReport(
      bookIds: bookIds,
      added: added,
      existing: existing,
      failures: failures,
      notices: notices,
    ),
    total: snapshot.total,
    unchanged: snapshot.unchanged,
    warnings: snapshot.warnings,
  );
}
