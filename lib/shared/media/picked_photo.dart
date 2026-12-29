import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_picker/image_picker.dart';

import 'media_src.dart';

/// Gym photos picked on this device, from the picker to the data URIs the
/// server stores.
///
/// In a browser a picked photo is a `blob:` address and not a file, so
/// dart:io can't read or draw it. The gym owner forms used to do just that,
/// and every photo added in a browser was dropped without a word. Here the
/// browser reads the bytes instead; phones keep reading the file.

const int _fullMaxDimension = 1280;
const int _fullWebpQuality = 80;
const int _thumbMaxDimension = 320;
const int _thumbWebpQuality = 70;

/// One gym photo as sent to the server: data URIs, full size and small.
typedef EncodedPhoto = ({String full, String thumbnail});

/// Compresses [bytes] to fit [maxDimension]. The browser's own compressor,
/// replaced in tests.
typedef PhotoCompressor =
    Future<Uint8List> Function(
      Uint8List bytes, {
      required int maxDimension,
      required int quality,
      required CompressFormat format,
    });

/// Up to [room] photos from the gallery (more may come back: some pickers
/// have no limit).
Future<List<XFile>> pickGymPhotos(ImagePicker picker, int room) =>
    picker.pickMultiImage(
      maxWidth: 1024,
      // The browser path has no second resize by height, and the server
      // refuses anything over 2048 px a side.
      maxHeight: kIsWeb ? _fullMaxDimension.toDouble() : null,
      imageQuality: 80,
      limit: room > 1 ? room : null,
    );

/// [file] as data URIs, or null when it can't be read as a photo.
Future<EncodedPhoto?> encodePickedPhoto(
  XFile file, {
  @visibleForTesting bool web = kIsWeb,
  @visibleForTesting PhotoCompressor compress = _compressBytes,
}) async {
  try {
    return web ? await _encodeBytes(file, compress) : await _encodeFile(file);
  } catch (_) {
    return null;
  }
}

/// A picked photo's preview, before it is sent.
Widget pickedPhotoPreview(XFile file, {required double size}) {
  Widget broken(BuildContext _, Object _, StackTrace? _) =>
      SizedBox.square(dimension: size, child: const Icon(Icons.broken_image));
  return kIsWeb
      ? Image.network(
          file.path,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: broken,
        )
      : Image.file(
          File(file.path),
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: broken,
        );
}

// ── Phones ──────────────────────────────────────────────────────────────────

Future<EncodedPhoto?> _encodeFile(XFile file) async {
  final f = File(file.path);
  if (!await f.exists()) return null;
  final full = await _fileToWebp(
    file.path,
    maxDimension: _fullMaxDimension,
    quality: _fullWebpQuality,
  );
  if (full == null) {
    // No native compression here: the picked bytes as they are.
    final ext = file.path.split('.').last.toLowerCase();
    final mime = ext == 'png' ? 'image/png' : 'image/jpeg';
    final uri = 'data:$mime;base64,${base64Encode(await f.readAsBytes())}';
    return (full: uri, thumbnail: uri);
  }
  final thumb = await _fileToWebp(
    file.path,
    maxDimension: _thumbMaxDimension,
    quality: _thumbWebpQuality,
  );
  return (full: full, thumbnail: thumb ?? full);
}

Future<String?> _fileToWebp(
  String path, {
  required int maxDimension,
  required int quality,
}) async {
  try {
    final bytes = await FlutterImageCompress.compressWithFile(
      path,
      minWidth: maxDimension,
      minHeight: maxDimension,
      quality: quality,
      format: CompressFormat.webp,
    );
    if (bytes == null) return null;
    return 'data:image/webp;base64,${base64Encode(bytes)}';
  } catch (_) {
    return null;
  }
}

// ── Browsers ────────────────────────────────────────────────────────────────

Future<EncodedPhoto?> _encodeBytes(XFile file, PhotoCompressor compress) async {
  final bytes = await file.readAsBytes();
  // The picker already resized the photo, so its own bytes will do when the
  // browser can't compress it (too big or not a photo: null).
  final full =
      await _bytesToSmallUri(
        bytes,
        compress,
        maxDimension: _fullMaxDimension,
        quality: _fullWebpQuality,
      ) ??
      _dataUri(bytes);
  if (full == null) return null;
  final thumb = await _bytesToSmallUri(
    bytes,
    compress,
    maxDimension: _thumbMaxDimension,
    quality: _thumbWebpQuality,
  );
  return (full: full, thumbnail: thumb ?? full);
}

/// WebP where the browser can write it. Safari can't and hands back a PNG,
/// several times the size, so there it is a JPEG.
Future<String?> _bytesToSmallUri(
  Uint8List bytes,
  PhotoCompressor compress, {
  required int maxDimension,
  required int quality,
}) async {
  for (final (format, mime) in const [
    (CompressFormat.webp, 'image/webp'),
    (CompressFormat.jpeg, 'image/jpeg'),
  ]) {
    try {
      final out = await compress(
        bytes,
        maxDimension: maxDimension,
        quality: quality,
        format: format,
      );
      if (rasterMimeOf(out) == mime) return _dataUri(out);
    } catch (_) {
      // Try the next format.
    }
  }
  return null;
}

/// A data URI the server accepts, or null: PNG, JPEG or WebP by the bytes
/// themselves (never the file's name) and not over the size cap.
String? _dataUri(Uint8List bytes) {
  final mime = rasterMimeOf(bytes);
  if (mime == null || bytes.length > kMediaSrcMaxBytes) return null;
  return 'data:$mime;base64,${base64Encode(bytes)}';
}

Future<Uint8List> _compressBytes(
  Uint8List bytes, {
  required int maxDimension,
  required int quality,
  required CompressFormat format,
}) => FlutterImageCompress.compressWithList(
  bytes,
  minWidth: maxDimension,
  minHeight: maxDimension,
  quality: quality,
  format: format,
);
