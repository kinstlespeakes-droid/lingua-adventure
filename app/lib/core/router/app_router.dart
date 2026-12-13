import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/album/word_album_page.dart';
import '../../features/auth/auth_provider.dart';
import '../../features/auth/login_page.dart';
import '../../features/dialogue/dialogue_page.dart';
import '../../features/home/home_page.dart';
import '../../features/homework/homework_page.dart';
import '../../features/lesson/lesson_list_page.dart';
import '../../features/lesson/lesson_player_page.dart';
import '../../features/parent/parent_report_page.dart';
import '../../features/privacy/privacy_policy_page.dart';
import '../../features/replay/replay_page.dart';
import '../../features/star_zone/castle_page.dart';
import '../../features/star_zone/drawing_page.dart';
import '../../features/star_zone/my_paradise_page.dart';
import '../../features/star_zone/pet_page.dart';
import '../../features/star_zone/star_zone_page.dart';

/// Application GoRouter with JWT route guard backed by SecureStorage.
final appRouterProvider = Provider<GoRouter>((ref) {
  final authNotifier = ref.watch(authProvider.notifier);

  return GoRouter(
    initialLocation: '/login',
    refreshListenable: authNotifier.routerRefreshNotifier,
    redirect: (context, state) async {
      final isAuthenticated = await authNotifier.ensureInitialized();
      final isLoginRoute = state.matchedLocation == '/login';

      if (isAuthenticated && isLoginRoute) {
        return '/home';
      }
      if (!isAuthenticated && !isLoginRoute) {
        return '/login';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginPage(),
      ),
      GoRoute(
        path: '/home',
        builder: (context, state) => const HomePage(),
      ),
      GoRoute(
        path: '/lessons',
        builder: (context, state) => LessonListPage(
          levelFilter: state.uri.queryParameters['level'],
        ),
      ),
      GoRoute(
        path: '/lessons/:id',
        builder: (context, state) => LessonPlayerPage(
          lessonId: state.pathParameters['id'] ?? '',
        ),
      ),
      GoRoute(
        path: '/homework',
        builder: (context, state) => const HomeworkPage(),
      ),
      GoRoute(
        path: '/dialogue',
        builder: (context, state) => DialoguePage(
          lessonId: state.uri.queryParameters['lesson_id'] ?? 'L1_02',
        ),
      ),
      GoRoute(
        path: '/replays',
        builder: (context, state) => const ReplayListPage(),
      ),
      GoRoute(
        path: '/parent-report',
        builder: (context, state) => const ParentReportPage(),
      ),
      GoRoute(
        path: '/star-zone',
        builder: (context, state) => const StarZonePage(),
      ),
      GoRoute(
        path: '/album',
        builder: (context, state) => const WordAlbumPage(),
      ),
      GoRoute(
        path: '/drawing',
        builder: (context, state) => const DrawingPage(),
      ),
      GoRoute(
        path: '/pet',
        builder: (context, state) => const PetPage(),
      ),
      GoRoute(
        path: '/castle',
        builder: (context, state) => const CastlePage(),
      ),
      GoRoute(
        path: '/paradise',
        builder: (context, state) => const MyParadisePage(),
      ),
      GoRoute(
        path: '/privacy',
        builder: (context, state) => const PrivacyPolicyPage(),
      ),
    ],
  );
});
