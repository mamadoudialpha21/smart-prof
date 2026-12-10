import 'package:flutter/material.dart';

import '../../core/utilities/app_exception.dart';
import 'dialogs.dart';

/// Exécute une action et affiche le résultat.
///
/// Les erreurs prévues ([AppException]) montrent leur message ; les autres
/// sont signalées puis remplacées par un message général. Renvoie `true` si
/// l'action a réussi.
Future<bool> guarded(
  ScaffoldMessengerState messenger,
  Future<void> Function() action, {
  String? success,
  String failure = 'L’opération a échoué. Rien n’a été modifié. Réessayez.',
}) async {
  try {
    await action();
    if (success != null) showMessage(messenger, success);
    return true;
  } on AppException catch (error) {
    showMessage(messenger, error.message);
  } catch (error, stack) {
    FlutterError.reportError(
      FlutterErrorDetails(exception: error, stack: stack),
    );
    showMessage(messenger, failure);
  }
  return false;
}
