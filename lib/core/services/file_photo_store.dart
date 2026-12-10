import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:path/path.dart' as p;

import '../utilities/app_exception.dart';
import 'photo_store.dart';

class FilePhotoStore implements PhotoStore {
  FilePhotoStore(this.directory);

  final Directory directory;

  /// Plus grand côté d'une photo enregistrée, en pixels.
  static const maxSide = 480;

  @override
  File? fileFor(String? name) {
    if (name == null || name.isEmpty || name != p.basename(name)) return null;
    return File(p.join(directory.path, name));
  }

  @override
  Future<String> save(Uint8List bytes) async {
    final png = await _shrink(bytes);
    await directory.create(recursive: true);
    final name = 'eleve_${DateTime.now().microsecondsSinceEpoch}.png';
    final target = File(p.join(directory.path, name));
    final temporary = File('${target.path}.tmp');
    await temporary.writeAsBytes(png, flush: true);
    await temporary.rename(target.path);
    return name;
  }

  @override
  Future<void> delete(String? name) async {
    final file = fileFor(name);
    if (file != null && await file.exists()) await file.delete();
  }

  @override
  Future<void> deleteUnused(Set<String> inUse) async {
    if (!await directory.exists()) return;
    await for (final entity in directory.list()) {
      if (entity is! File) continue;
      if (!inUse.contains(p.basename(entity.path))) await entity.delete();
    }
  }

  Future<Uint8List> _shrink(Uint8List bytes) async {
    ui.ImmutableBuffer? buffer;
    ui.ImageDescriptor? descriptor;
    ui.Codec? codec;
    ui.Image? image;
    try {
      buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      descriptor = await ui.ImageDescriptor.encoded(buffer);
      final landscape = descriptor.width >= descriptor.height;
      final longest = landscape ? descriptor.width : descriptor.height;
      final tooBig = longest > maxSide;
      codec = await descriptor.instantiateCodec(
        targetWidth: tooBig && landscape ? maxSide : null,
        targetHeight: tooBig && !landscape ? maxSide : null,
      );
      image = (await codec.getNextFrame()).image;
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw const FormatException('image vide');
      return data.buffer.asUint8List();
    } on Exception {
      throw const AppException(
        'Cette image ne peut pas être lue. Choisissez une photo JPG ou PNG.',
      );
    } finally {
      image?.dispose();
      codec?.dispose();
      descriptor?.dispose();
      buffer?.dispose();
    }
  }
}
