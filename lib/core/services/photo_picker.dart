import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../utilities/app_exception.dart';

/// Ouvre le sélecteur de fichiers d'Android et renvoie l'image choisie, ou
/// `null` si l'utilisateur annule. Aucune autorisation n'est demandée : c'est
/// le sélecteur du système qui donne accès au fichier choisi.
typedef PhotoPicker = Future<Uint8List?> Function();

const maxPhotoBytes = 25 * 1024 * 1024;

Future<Uint8List?> pickPhotoBytes() async {
  final file = await FilePicker.pickFile(
    type: FileType.image,
    dialogTitle: 'Choisir une photo',
  );
  if (file == null) return null;
  if (await file.length() > maxPhotoBytes) {
    throw const AppException('Cette image est trop lourde (25 Mo au plus).');
  }
  return file.readAsBytes();
}

/// Remplaçable dans les tests.
final photoPickerProvider = Provider<PhotoPicker>((ref) => pickPhotoBytes);
