import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'core/config/app_settings_service.dart';
import 'core/router/app_router.dart';
import 'core/storage/homework_storage_service.dart';
import 'core/storage/progress_storage_service.dart';
import 'core/storage/star_ledger_service.dart';
import 'features/album/word_album_service.dart';
import 'features/character/character_provider.dart';
import 'features/dialogue/dialogue_storage_service.dart';
import 'features/lesson/replay_storage_service.dart';
import 'features/quests/daily_quests_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Landscape tablet first orientation lock.
  // TODO(sprint2): support adaptive orientation configuration per device form factor.
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);

  await Hive.initFlutter();
  await Hive.openBox<String>(lessonProgressBoxName);
  await Hive.openBox<String>(homeworkBoxName);
  await Hive.openBox<String>(characterPrefsBoxName);
  await Hive.openBox<String>(dialogueHistoryBoxName);
  await Hive.openBox<String>(replayBoxName);
  await Hive.openBox<String>(starLedgerBoxName);
  await Hive.openBox<String>(wordAlbumBoxName);
  await Hive.openBox<String>(dailyQuestsBoxName);
  await Hive.openBox<dynamic>(AppSettingsNotifier.boxName);
  await Hive.openBox<dynamic>(AppSettingsNotifier.analyticsBoxName);

  runApp(
    const ProviderScope(
      child: LinguaAdventureApp(),
    ),
  );
}

class LinguaAdventureApp extends ConsumerWidget {
  const LinguaAdventureApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: 'Lingua Adventure',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: const ColorScheme.light(
          primary: Colors.black87,
          surface: Colors.white,
        ),
      ),
      routerConfig: router,
    );
  }
}
