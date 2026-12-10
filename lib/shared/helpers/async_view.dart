import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../widgets/error_view.dart';

/// Affichage standard d'une lecture asynchrone.
///
/// Pendant un rechargement, les données précédentes restent affichées : la
/// liste ne clignote pas après chaque modification.
extension AsyncValueView<T> on AsyncValue<T> {
  Widget view({
    required Widget Function(T data) data,
    required VoidCallback onRetry,
  }) {
    return when(
      skipLoadingOnReload: true,
      skipLoadingOnRefresh: true,
      data: data,
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stack) => ErrorView(onRetry: onRetry),
    );
  }
}
