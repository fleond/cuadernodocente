import 'dart:io';
import 'package:path_provider/path_provider.dart';

/// Gestiona fotos de perfil y adjuntos locales de estudiantes dentro del
/// directorio privado de documentos de la aplicación.
class MediaStorageService {
  static String? _cachedBaseDir;

  static Future<Directory> _baseDir() async {
    if (_cachedBaseDir != null) return Directory(_cachedBaseDir!);
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(
      '${docs.path}${Platform.pathSeparator}CuadernoDocenteMedia',
    );
    if (!await dir.exists()) await dir.create(recursive: true);
    _cachedBaseDir = dir.path;
    return dir;
  }

  static String? cachedAvatarPath(String fileName) {
    if (fileName.isEmpty || _cachedBaseDir == null) return null;
    final p =
        '$_cachedBaseDir${Platform.pathSeparator}avatars${Platform.pathSeparator}$fileName';
    return File(p).existsSync() ? p : null;
  }

  static Future<void> warmUp() async {
    try {
      await _baseDir();
    } catch (_) {}
  }

  static Future<File> avatarFile(String fileName) async {
    final base = await _baseDir();
    final dir = Directory('${base.path}${Platform.pathSeparator}avatars');
    if (!await dir.exists()) await dir.create(recursive: true);
    return File('${dir.path}${Platform.pathSeparator}$fileName');
  }

  static Future<File> attachmentFile(String studentId, String fileName) async {
    final base = await _baseDir();
    final dir = Directory(
      '${base.path}${Platform.pathSeparator}attachments${Platform.pathSeparator}$studentId',
    );
    if (!await dir.exists()) await dir.create(recursive: true);
    return File('${dir.path}${Platform.pathSeparator}$fileName');
  }

  static Future<String> saveAvatarBytes(
    String studentId,
    List<int> bytes, {
    String ext = 'jpg',
  }) async {
    final safeExt = ext.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '').toLowerCase();
    final fileName = 'stu_$studentId.${safeExt.isEmpty ? 'jpg' : safeExt}';
    final f = await avatarFile(fileName);
    await f.writeAsBytes(bytes, flush: true);
    return fileName;
  }

  static Future<void> deleteAvatar(String fileName) async {
    if (fileName.isEmpty) return;
    try {
      final f = await avatarFile(fileName);
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }

  static Future<String> saveAttachmentBytes(
    String studentId,
    String originalName,
    List<int> bytes, {
    String? customFileName,
  }) async {
    final sanitized = originalName
        .replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_')
        .replaceAll(RegExp(r'_+'), '_');
    final fileName = customFileName ??
        '${DateTime.now().millisecondsSinceEpoch}_${sanitized.isEmpty ? 'archivo' : sanitized}';
    final f = await attachmentFile(studentId, fileName);
    await f.writeAsBytes(bytes, flush: true);
    return fileName;
  }

  static Future<void> deleteAttachment(String studentId, String fileName) async {
    if (fileName.isEmpty) return;
    try {
      final f = await attachmentFile(studentId, fileName);
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }

  static String guessMimeType(String fileName) {
    final lower = fileName.toLowerCase();
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.pdf')) return 'application/pdf';
    if (lower.endsWith('.txt')) return 'text/plain';
    return 'application/octet-stream';
  }
}
