import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/storage/homework_storage_service.dart';
import '../../core/storage/star_ledger_service.dart';
import '../character/character_3d_view.dart';
import '../character/character_avatar.dart';
import '../character/character_provider.dart';
import 'star_zone_catalog.dart';

/// Star Zone hub: balance bar, today's ledger summary, 4-teacher unlock,
/// sticker & skin shelf, and 3 creative play modes + Word Album.
class StarZonePage extends ConsumerWidget {
  const StarZonePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balance = ref.watch(homeworkStateProvider).totalStars;
    final ledger = ref.watch(starLedgerProvider);
    final activeChar = ref.watch(characterProvider);
    final testUnlockAll = ref.watch(parentTestUnlockAllProvider);

    final unlockableChars = characterRoster.values
        .where((m) => m.unlockStars > 0)
        .toList();

    final ownedShelf = starZoneShelfItems
        .where((item) => ledger.unlockedItems.contains(item.id))
        .toList();

    return Scaffold(
      backgroundColor: const Color(0xFFFFF8E8),
      appBar: AppBar(
        backgroundColor: const Color(0xFFFFE082),
        elevation: 0,
        title: const Text(
          '⭐ 我的星星专区',
          style: TextStyle(
            color: Color(0xFF2D2318),
            fontSize: 24,
            fontWeight: FontWeight.w900,
          ),
        ),
        iconTheme: const IconThemeData(color: Color(0xFF2D2318)),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            // Fixed Top Balance & Today's Ledger Summary
            Container(
              key: const Key('star_zone_balance_bar'),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFFFB74D), Color(0xFFFF7043)],
                ),
                borderRadius: BorderRadius.circular(26),
              ),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 16,
                runSpacing: 12,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '当前余额：⭐ $balance 颗星星',
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '今日账本：赚 +${ledger.todayEarned} 颗 · 花 -${ledger.todaySpent} 颗',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFFE65100),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                    onPressed: () => context.push('/album'),
                    icon: const Icon(Icons.collections_bookmark),
                    label: const Text(
                      '📖 单词收藏册',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),

            // Playgrounds: Drawing, Pet, Castle
            const Text(
              '🎮 星星游乐园',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: Color(0xFF2D2318),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 14,
              runSpacing: 14,
              children: [
                _PlayEntryCard(
                  cardKey: const Key('entry_drawing'),
                  emoji: '🎨',
                  title: '自由画画',
                  subtitle: '贴上贴纸和单词卡，老师来点评',
                  color: const Color(0xFFFFF3E0),
                  borderColor: const Color(0xFFFF9800),
                  onTap: () => context.push('/drawing'),
                ),
                _PlayEntryCard(
                  cardKey: const Key('entry_pet'),
                  emoji: '🐾',
                  title: '英语小宠物',
                  subtitle: '读对单词喂食物，装扮小窝',
                  color: const Color(0xFFE8F5E9),
                  borderColor: const Color(0xFF66BB6A),
                  onTap: () => context.push('/pet'),
                ),
                _PlayEntryCard(
                  cardKey: const Key('entry_castle'),
                  emoji: '🏰',
                  title: '搭建小城堡',
                  subtitle: '用解锁的积木和贴纸盖城堡',
                  color: const Color(0xFFE3F2FD),
                  borderColor: const Color(0xFF29B6F6),
                  onTap: () => context.push('/castle'),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Character Unlocks
            const Text(
              '🎭 解锁新老师（一次性扣星，永久可用）',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: Color(0xFF2D2318),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 14,
              runSpacing: 14,
              children: unlockableChars.map((meta) {
                final bought = ledger.unlockedItems.contains(meta.idString);
                final unlocked = isTeacherUsable(
                  meta,
                  ledger.unlockedItems,
                  testUnlockAll: testUnlockAll,
                );
                final isCurrent = activeChar.selected == meta.id;
                final diff = (meta.unlockStars - balance).clamp(0, 999);

                return Container(
                  key: Key('unlock_char_${meta.idString}'),
                  width: 260,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: unlocked
                          ? meta.accentColor
                          : const Color(0xFFBDBDBD),
                      width: 2.5,
                    ),
                  ),
                  child: Column(
                    children: [
                      Stack(
                        alignment: Alignment.topRight,
                        children: [
                          Character3DView(character: meta.id, size: 72),
                          if (!unlocked)
                            Container(
                              padding: const EdgeInsets.all(4),
                              decoration: const BoxDecoration(
                                color: Color(0xFF424242),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.lock,
                                color: Colors.white,
                                size: 18,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '${meta.name} ${meta.animalZh}',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF2D2318),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${meta.personalityZh} · ${meta.voiceDesc}',
                        style: const TextStyle(
                          fontSize: 15,
                          color: Color(0xFF5D4037),
                        ),
                      ),
                      TeacherPreviewButton(meta: meta),
                      if (unlocked && !bought)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 6),
                          child: Text(
                            '🧪 家长测试开关临时解锁（未扣星）',
                            style: TextStyle(
                              fontSize: 14,
                              color: Color(0xFF8E24AA),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      const SizedBox(height: 4),
                      if (unlocked)
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isCurrent
                                ? const Color(0xFF66BB6A)
                                : meta.accentColor,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          onPressed: () {
                            ref
                                .read(characterProvider.notifier)
                                .selectCharacter(meta.id);
                          },
                          child: Text(
                            isCurrent ? '✅ 当前老师' : '切换为 ${meta.name}',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        )
                      else
                        ElevatedButton(
                          key: Key('buy_char_${meta.idString}'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: diff == 0
                                ? const Color(0xFFFF7043)
                                : const Color(0xFFBDBDBD),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          onPressed: () async {
                            if (diff > 0) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    '还差 $diff 颗星就能解锁 ${meta.name} 啦！继续上课或做任务赚星星吧！',
                                    style: const TextStyle(fontSize: 16),
                                  ),
                                ),
                              );
                              return;
                            }
                            final confirmed = await showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                                title: const Text('⭐ 确认使用星星解锁？', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                                content: Text('确定花费 ${meta.unlockStars} 颗星星解锁 ${meta.name} ${meta.animalZh} 吗？', style: const TextStyle(fontSize: 17)),
                                actions: [
                                  TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('再想想', style: TextStyle(fontSize: 17))),
                                  ElevatedButton(
                                    key: const Key('confirm_spend_stars_btn'),
                                    style: ElevatedButton.styleFrom(minimumSize: const Size(110, 56)),
                                    onPressed: () => Navigator.of(ctx).pop(true),
                                    child: const Text('确认解锁', style: TextStyle(fontSize: 17)),
                                  ),
                                ],
                              ),
                            );
                            if (confirmed != true || !context.mounted) return;
                            final ok = await ref
                                .read(starLedgerProvider.notifier)
                                .spendStars(
                                  source: '解锁老师 ${meta.name} ${meta.animalZh}',
                                  amount: meta.unlockStars,
                                  unlockItemId: meta.idString,
                                );
                            if (ok && context.mounted) {
                              await ref
                                  .read(characterProvider.notifier)
                                  .selectCharacter(meta.id);
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    '🎉 成功解锁 ${meta.name} ${meta.animalZh}！',
                                    style: const TextStyle(fontSize: 16),
                                  ),
                                ),
                              );
                            }
                          },
                          child: Text(
                            diff == 0
                                ? '⭐ ${meta.unlockStars} 颗解锁'
                                : '🔒 ${meta.unlockStars} 颗（还差 $diff 颗）',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 24),

            // Stickers & Skins Shelf
            const Text(
              '🛍️ 贴纸与皮肤货架',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: Color(0xFF2D2318),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 14,
              runSpacing: 14,
              children: starZoneShelfItems.map((item) {
                final owned = ledger.unlockedItems.contains(item.id);
                return Container(
                  key: Key('shelf_${item.id}'),
                  width: 240,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: item.color,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: owned
                          ? const Color(0xFF66BB6A)
                          : const Color(0xFFFFB74D),
                      width: 2,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(item.emoji, style: const TextStyle(fontSize: 34)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              item.name,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF2D2318),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        item.description,
                        style: const TextStyle(
                          fontSize: 15,
                          color: Color(0xFF5D4037),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          key: Key('buy_item_${item.id}'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: owned
                                ? const Color(0xFF66BB6A)
                                : const Color(0xFFFF9800),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: owned
                              ? null
                              : () async {
                                  final confirmed = await showDialog<bool>(
                                    context: context,
                                    builder: (ctx) => AlertDialog(
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                                      title: const Text('⭐ 确认兑换物品？', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                                      content: Text('确定花费 ${item.price} 颗星星兑换「${item.name}」吗？', style: const TextStyle(fontSize: 17)),
                                      actions: [
                                        TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('取消', style: TextStyle(fontSize: 17))),
                                        ElevatedButton(
                                          key: const Key('confirm_spend_stars_btn'),
                                          style: ElevatedButton.styleFrom(minimumSize: const Size(110, 56)),
                                          onPressed: () => Navigator.of(ctx).pop(true),
                                          child: const Text('确认兑换', style: TextStyle(fontSize: 17)),
                                        ),
                                      ],
                                    ),
                                  );
                                  if (confirmed != true || !context.mounted) return;
                                  final ok = await ref
                                      .read(starLedgerProvider.notifier)
                                      .spendStars(
                                        source: '兑换${item.category == 'skin' ? '皮肤' : '贴纸'}：${item.name}',
                                        amount: item.price,
                                        unlockItemId: item.id,
                                      );
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        ok
                                            ? '🎉 已兑换「${item.name}」，已放入我的物品！'
                                            : '星星不够哦，还差 ${item.price - balance} 颗星~',
                                        style: const TextStyle(fontSize: 16),
                                      ),
                                    ),
                                  );
                                },
                          child: Text(
                            owned ? '✅ 已拥有（可反复使用）' : '⭐ ${item.price} 颗兑换',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
            if (ownedShelf.isNotEmpty) ...[
              const SizedBox(height: 22),
              Container(
                key: const Key('my_owned_items_box'),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: const Color(0xFF81C784), width: 2),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '🎒 我的物品（可在画画、宠物、城堡反复使用）',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF2E7D32),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: ownedShelf
                          .map(
                            (e) => Chip(
                              label: Text(
                                '${e.emoji} ${e.name}',
                                style: const TextStyle(fontSize: 16),
                              ),
                              backgroundColor: e.color,
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PlayEntryCard extends StatelessWidget {
  const _PlayEntryCard({
    required this.cardKey,
    required this.emoji,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.borderColor,
    required this.onTap,
  });

  final Key cardKey;
  final String emoji;
  final String title;
  final String subtitle;
  final Color color;
  final Color borderColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: cardKey,
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Container(
        width: 260,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: borderColor, width: 2.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 40)),
            const SizedBox(height: 8),
            Text(
              title,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: Color(0xFF2D2318),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 15,
                color: Color(0xFF5D4037),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
