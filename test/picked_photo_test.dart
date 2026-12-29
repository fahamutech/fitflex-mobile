// Gym photos picked in a browser (29 Dec 2026). A pick there is a blob
// address, which dart:io can't read, so the gym owner forms dropped every
// photo added in a browser and said nothing. The browser path is run here
// with a stand-in for the browser's own compressor.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fitflexmobile/shared/media/media_src.dart';
import 'package:fitflexmobile/shared/media/picked_photo.dart';

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGA'
  'WjR9awAAAABJRU5ErkJggg==',
);
final _webp = Uint8List.fromList([
  ...ascii.encode('RIFF'),
  0, 0, 0, 0, //
  ...ascii.encode('WEBP'),
  1,
]);
final _jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 1]);

XFile _picked(List<int> bytes, {String name = 'gym.png'}) =>
    XFile.fromData(Uint8List.fromList(bytes), name: name, path: 'blob:x');

void main() {
  Future<EncodedPhoto?> encode(XFile file, PhotoCompressor compress) =>
      encodePickedPhoto(file, web: true, compress: compress);

  Future<Uint8List> webp(
    Uint8List bytes, {
    required int maxDimension,
    required int quality,
    required CompressFormat format,
  }) async => Uint8List.fromList([..._webp, maxDimension ~/ 10]);

  Future<Uint8List> fails(
    Uint8List bytes, {
    required int maxDimension,
    required int quality,
    required CompressFormat format,
  }) async => throw StateError('no compressor');

  group('in a browser', () {
    test('a pick becomes a WebP photo and a smaller thumbnail', () async {
      final out = await encode(_picked(_png), webp);
      expect(out!.full, startsWith('data:image/webp;base64,'));
      expect(out.thumbnail, startsWith('data:image/webp;base64,'));
      expect(out.thumbnail, isNot(out.full));
      expect(isAllowedMediaSrc(out.full), isTrue);
    });

    test('Safari, which answers WebP with a PNG, sends a JPEG', () async {
      final out = await encode(
        _picked(_png),
        (
          bytes, {
          required maxDimension,
          required quality,
          required format,
        }) async => format == CompressFormat.webp ? _png : _jpeg,
      );
      expect(out!.full, 'data:image/jpeg;base64,${base64Encode(_jpeg)}');
    });

    test('without a compressor the picked bytes go, typed by what they are, '
        'not by the name', () async {
      final out = await encode(_picked(_png, name: 'gym.jpg'), fails);
      expect(out!.full, 'data:image/png;base64,${base64Encode(_png)}');
      expect(out.thumbnail, out.full);
    });

    test('a file that is no photo, or too big to send, is refused', () async {
      expect(await encode(_picked([1, 2, 3, 4]), fails), isNull);
      final big = Uint8List(kMediaSrcMaxBytes + 1)..setAll(0, _jpeg);
      expect(await encode(_picked(big), fails), isNull);
    });
  });

  test('on a phone the file is still read from its path', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final dir = await Directory.systemTemp.createTemp('picked_photo');
    addTearDown(() => dir.delete(recursive: true));
    final file = await File('${dir.path}/gym.png').writeAsBytes(_png);
    final out = await encodePickedPhoto(XFile(file.path), web: false);
    expect(out!.full, 'data:image/png;base64,${base64Encode(_png)}');
    expect(
      await encodePickedPhoto(XFile('${dir.path}/gone.png'), web: false),
      isNull,
    );
  });

  test('the gym owner forms have no file access of their own', () {
    // Both forms go through picked_photo.dart; dart:io here is what broke.
    for (final path in [
      'lib/screens/owner/owner_registration_page.dart',
      'lib/shared/widgets/gym_form_page.dart',
    ]) {
      expect(
        File(path).readAsStringSync(),
        isNot(contains("import 'dart:io'")),
        reason: path,
      );
    }
  });
}
