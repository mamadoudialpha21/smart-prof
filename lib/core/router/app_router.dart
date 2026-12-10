import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/utilities/dates.dart';
import '../../features/attendance/screens/attendance_history_screen.dart';
import '../../features/attendance/screens/attendance_report_screen.dart';
import '../../features/attendance/screens/call_screen.dart';
import '../../features/attendance/screens/tracking_screen.dart';
import '../../features/classrooms/screens/classroom_detail_screen.dart';
import '../../features/classrooms/screens/classroom_form_screen.dart';
import '../../features/classrooms/screens/classrooms_screen.dart';
import '../../features/dashboard/screens/dashboard_screen.dart';
import '../../features/settings/screens/about_screen.dart';
import '../../features/settings/screens/more_screen.dart';
import '../../features/settings/screens/settings_screen.dart';
import '../../features/students/screens/student_detail_screen.dart';
import '../../features/students/screens/student_form_screen.dart';
import '../../features/students/screens/students_screen.dart';
import 'app_shell.dart';
import 'routes.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final router = createRouter();
  ref.onDispose(router.dispose);
  return router;
});

GoRouter createRouter() {
  StatefulShellBranch branch(String path, GoRouterWidgetBuilder builder) =>
      StatefulShellBranch(
        routes: [GoRoute(path: path, builder: builder)],
      );

  int idFrom(GoRouterState state) =>
      int.tryParse(state.pathParameters['id'] ?? '') ?? -1;

  int? queryInt(GoRouterState state, String name) =>
      int.tryParse(state.uri.queryParameters[name] ?? '');

  return GoRouter(
    initialLocation: Routes.home,
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(shell: shell),
        branches: [
          branch(Routes.home, (context, state) => const DashboardScreen()),
          branch(
            Routes.classrooms,
            (context, state) => const ClassroomsScreen(),
          ),
          branch(Routes.students, (context, state) => const StudentsScreen()),
          branch(Routes.tracking, (context, state) => const TrackingScreen()),
          branch(Routes.more, (context, state) => const MoreScreen()),
        ],
      ),
      GoRoute(
        path: Routes.newClassroom,
        builder: (context, state) => const ClassroomFormScreen(),
      ),
      GoRoute(
        path: Routes.classroomPattern,
        builder: (context, state) =>
            ClassroomDetailScreen(classroomId: idFrom(state)),
      ),
      GoRoute(
        path: Routes.editClassroomPattern,
        builder: (context, state) =>
            ClassroomFormScreen(classroomId: idFrom(state)),
      ),
      GoRoute(
        path: Routes.classStudentsPattern,
        builder: (context, state) => StudentsScreen(classroomId: idFrom(state)),
      ),
      GoRoute(
        path: Routes.newStudent,
        builder: (context, state) =>
            StudentFormScreen(classroomId: queryInt(state, 'classe')),
      ),
      GoRoute(
        path: Routes.studentPattern,
        builder: (context, state) =>
            StudentDetailScreen(studentId: idFrom(state)),
      ),
      GoRoute(
        path: Routes.editStudentPattern,
        builder: (context, state) =>
            StudentFormScreen(studentId: idFrom(state)),
      ),
      GoRoute(
        path: Routes.call,
        builder: (context, state) => CallScreen(
          classroomId: queryInt(state, 'classe'),
          date: tryParseIsoDate(state.uri.queryParameters['date']),
          session: queryInt(state, 'seance'),
        ),
      ),
      GoRoute(
        path: Routes.attendanceHistory,
        builder: (context, state) => AttendanceHistoryScreen(
          classroomId: queryInt(state, 'classe'),
          studentId: queryInt(state, 'eleve'),
        ),
      ),
      GoRoute(
        path: Routes.attendanceReport,
        builder: (context, state) =>
            AttendanceReportScreen(classroomId: queryInt(state, 'classe')),
      ),
      GoRoute(
        path: Routes.settings,
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: Routes.about,
        builder: (context, state) => const AboutScreen(),
      ),
    ],
  );
}
