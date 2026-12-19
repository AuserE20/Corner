import 'package:path/path.dart' as p;

String? sanitizeLibraryFolderName(String rawName) {
  final clean = rawName
      .replaceAll(RegExp(r'[\\/:*?"<>|]+'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (clean.isEmpty || clean == '.' || clean == '..') return null;
  return clean;
}

String? resolveLibraryPath(String root, String relativePath) {
  if (p.isAbsolute(relativePath)) return null;
  final normalizedRoot = p.normalize(p.absolute(root));
  final resolved = p.normalize(p.join(normalizedRoot, relativePath));
  if (resolved == normalizedRoot || p.isWithin(normalizedRoot, resolved)) {
    return resolved;
  }
  return null;
}
