import 'package:flutter_test/flutter_test.dart';
import 'package:naghm/core/library_paths.dart';
import 'package:path/path.dart' as p;

void main() {
  group('sanitizeLibraryFolderName', () {
    test('rejects empty and traversal names', () {
      expect(sanitizeLibraryFolderName('  '), isNull);
      expect(sanitizeLibraryFolderName('.'), isNull);
      expect(sanitizeLibraryFolderName('..'), isNull);
    });

    test('normalizes forbidden characters in folder names', () {
      expect(sanitizeLibraryFolderName('  Artist/Album  '), 'Artist Album');
    });
  });

  group('resolveLibraryPath', () {
    final root = p.absolute(p.join('tmp', 'naghm-library'));

    test('accepts a path within the library root', () {
      expect(
        resolveLibraryPath(root, p.join('Artist', 'Album')),
        p.join(root, 'Artist', 'Album'),
      );
    });

    test('rejects paths that escape or are absolute', () {
      expect(resolveLibraryPath(root, p.join('..', 'outside')), isNull);
      expect(resolveLibraryPath(root, p.absolute('outside')), isNull);
    });
  });
}
