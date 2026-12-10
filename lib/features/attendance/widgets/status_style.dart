import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../models/attendance.dart';

/// Couleur et icône de chaque statut : la couleur n'est jamais seule, le
/// libellé et l'icône accompagnent toujours l'information.
extension AttendanceStatusStyle on AttendanceStatus {
  Color get color => switch (this) {
    AttendanceStatus.present => AppColors.green,
    AttendanceStatus.absent => AppColors.red,
    AttendanceStatus.late => const Color(0xFFD97706),
    AttendanceStatus.excused => AppColors.blue,
  };

  IconData get icon => switch (this) {
    AttendanceStatus.present => Icons.check_circle_outline,
    AttendanceStatus.absent => Icons.cancel_outlined,
    AttendanceStatus.late => Icons.schedule,
    AttendanceStatus.excused => Icons.assignment_turned_in_outlined,
  };
}
