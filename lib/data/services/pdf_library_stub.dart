import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../models/library_models.dart';

final _uuid = const Uuid();

/// Session-scoped web PDF byte store so PDFs imported in the browser can be
/// opened, searched, zoomed, and annotated seamlessly in [PdfReaderScreen].
final Map<String, Uint8List> _webPdfBytes = {};

Future<PdfDoc?> importPdf({required String subjectId}) async {
  final result = await FilePicker.platform.pickFiles(
    type: FileType.custom,
    allowedExtensions: const ['pdf'],
    withData: true,
  );
  final file = result?.files.single;
  if (file == null) return null;
  final bytes = file.bytes;
  if (bytes == null || bytes.isEmpty) {
    throw const FormatException('Could not read the selected PDF bytes.');
  }
  if (!file.name.toLowerCase().endsWith('.pdf')) {
    throw const FormatException('Only PDF files can be added to the library.');
  }
  final id = _uuid.v4();
  final key = 'web://$id/${file.name}';
  _webPdfBytes[key] = bytes;
  return PdfDoc(
    id: id,
    filename: file.name,
    displayName: p.basenameWithoutExtension(file.name),
    subjectId: subjectId,
    localPath: key,
    dateAdded: DateTime.now(),
    fileSize: bytes.length,
  );
}

Future<void> deleteFile(String path) async {
  _webPdfBytes.remove(path);
}

bool exists(String path) => _webPdfBytes.containsKey(path);

Future<Uint8List?> readBytes(String path) async => _webPdfBytes[path];
