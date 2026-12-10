import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../character/character_provider.dart';
import '../lesson/replay_storage_service.dart';
import '../lesson/word_speaker.dart';

/// Local-only follow-read replay page mounted under "我的".
/// Strictly local: NO upload, NO share, NO cloud links.
class ReplayListPage extends ConsumerWidget {
  const ReplayListPage({super.key});

  String _formatDuration(int ms) {
    final sec = (ms / 1000).clamp(0.2, 60.0);
    return '${sec.toStringAsFixed(1)} 秒';
  }

  String _formatTime(String raw) {
    final dt = DateTime.tryParse(raw);
    if (dt == null) {
      return raw;
    }
    final local = dt.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '${local.month}月${local.day}日 $hh:$mm';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clips = ref.watch(replayListProvider);
    final activeChar = ref.watch(characterProvider);

    // Group clips by lessonId preserving order.
    final grouped = <String, List<LocalReplayClip>>{};
    for (final clip in clips) {
      grouped.putIfAbsent(clip.lessonId, () => []).add(clip);
    }

    return Scaffold(
      backgroundColor: const Color(0xFFFFF8E8),
      appBar: AppBar(
        backgroundColor: const Color(0xFFFFF8E8),
        elevation: 0,
        title: const Text(
          '我的跟读回放',
          style: TextStyle(
            color: Color(0xFF3E2723),
            fontSize: 22,
            fontWeight: FontWeight.w800,
          ),
        ),
        iconTheme: const IconThemeData(color: Color(0xFF3E2723)),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFE3F2FD),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFF90CAF9), width: 2),
                ),
                child: const Text(
                  '🔒 仅保存在本机，供孩子重听练习，支持随时删除',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0D47A1),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: clips.isEmpty
                    ? Center(
                        child: Container(
                          padding: const EdgeInsets.all(28),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: const Color(0xFFFFCC80),
                              width: 2,
                            ),
                          ),
                          child: const Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('🎙️', style: TextStyle(fontSize: 52)),
                              SizedBox(height: 10),
                              Text(
                                '还没有本地跟读回放哦',
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF4E342E),
                                ),
                              ),
                              SizedBox(height: 6),
                              Text(
                                '去课程里按住麦克风跟读，就会自动保存啦！',
                                style: TextStyle(
                                  fontSize: 18,
                                  color: Color(0xFF6D4C41),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView(
                        children: grouped.entries.map((entry) {
                          final lessonClips = entry.value;
                          final lessonTitle = lessonClips.first.lessonTitle;
                          return Container(
                            margin: const EdgeInsets.only(bottom: 16),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: const Color(0xFFFFB74D),
                                width: 2,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '📘 $lessonTitle',
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w900,
                                    color: Color(0xFF3E2723),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                ...lessonClips.map((clip) {
                                  return Container(
                                    key: Key('replay_clip_${clip.id}'),
                                    margin: const EdgeInsets.only(bottom: 10),
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFFF8E1),
                                      borderRadius: BorderRadius.circular(18),
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                '${clip.stepTitle} · "${clip.targetText}"',
                                                style: const TextStyle(
                                                  fontSize: 18,
                                                  fontWeight: FontWeight.w800,
                                                  color: Color(0xFF4E342E),
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                '时长 ${_formatDuration(clip.durationMs)} · ${clip.score}分（Mock演示分） · ${_formatTime(clip.createdAt)}',
                                                style: const TextStyle(
                                                  fontSize: 16,
                                                  color: Color(0xFF795548),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        ElevatedButton.icon(
                                          onPressed: () => WordSpeaker.speak(
                                            clip.targetText,
                                            characterId: activeChar.idString,
                                          ),
                                          icon: const Icon(Icons.play_arrow),
                                          label: const Text(
                                            '播放',
                                            style: TextStyle(fontSize: 16),
                                          ),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor:
                                                const Color(0xFF29B6F6),
                                            foregroundColor: Colors.white,
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        IconButton(
                                          key: Key('delete_replay_${clip.id}'),
                                          tooltip: '删除',
                                          icon: const Icon(
                                            Icons.delete_outline,
                                            color: Color(0xFFE53935),
                                            size: 28,
                                          ),
                                          onPressed: () {
                                            ref
                                                .read(
                                                  replayListProvider.notifier,
                                                )
                                                .deleteClip(clip.id);
                                          },
                                        ),
                                      ],
                                    ),
                                  );
                                }),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
