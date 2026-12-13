import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_settings_service.dart';

class PrivacyPolicyPage extends StatelessWidget {
  const PrivacyPolicyPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6FBFF),
      appBar: AppBar(
        backgroundColor: const Color(0xFF81D4FA),
        elevation: 0,
        title: const Text(
          '🔒 儿童隐私保护与家长授权说明',
          style: TextStyle(
            color: Color(0xFF1A237E),
            fontSize: 22,
            fontWeight: FontWeight.w900,
          ),
        ),
        iconTheme: const IconThemeData(color: Color(0xFF1A237E)),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: const [
            _PolicyCard(
              title: '1. 语音最小化原则',
              body: '孩子跟读语音优先在本地处理；未获得家长明确授权时，应用进入试用模式，不会采集或上传任何录音数据。',
            ),
            SizedBox(height: 14),
            _PolicyCard(
              title: '2. 录像默认不上传',
              body: '课堂跟读回放片段仅保存在本机设备中，绝不上传至任何服务器，也不提供对外分享或公开展示。',
            ),
            SizedBox(height: 14),
            _PolicyCard(
              title: '3. 脱敏与加密传输',
              body: '埋点统计与对话审计仅记录脱敏摘要，不包含孩子语音原文、姓名、手机号或家庭住址；网络传输全程采用 HTTPS。',
            ),
            SizedBox(height: 14),
            _PolicyCard(
              title: '4. 家长一键删除权',
              body: '家长可在「家长报告」中随时一键删除儿童全部学习进度、收藏、回放与云端同步记录，后端将执行真实删除并留存审计日志。',
            ),
          ],
        ),
      ),
    );
  }
}

class _PolicyCard extends StatelessWidget {
  const _PolicyCard({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFB3E5FC), width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: Color(0xFF1A237E),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            body,
            style: const TextStyle(
              fontSize: 17,
              height: 1.5,
              color: Color(0xFF37474F),
            ),
          ),
        ],
      ),
    );
  }
}

/// First-launch Parent Privacy Consent Modal (refusing puts app into trial mode without mic recording).
Future<void> showParentConsentDialog(BuildContext context, WidgetRef ref) async {
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: const Text(
        '🔒 家长隐私授权提示',
        style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
      ),
      content: const SizedBox(
        width: 440,
        child: Text(
          '为保护儿童隐私：\n'
          '• 跟读录音仅用于发音练习评分，录像仅存本地不上传；\n'
          '• 绝不收集儿童真实姓名、住址或聊天原文；\n'
          '• 您可随时在「家长报告」一键删除全部儿童数据。\n\n'
          '若选择“暂不授权（试用）”，孩子仍可看课和做游戏，但无法使用麦克风录音功能。',
          style: TextStyle(fontSize: 17, height: 1.5),
        ),
      ),
      actions: [
        TextButton(
          key: const Key('consent_decline_btn'),
          onPressed: () async {
            await ref
                .read(appSettingsProvider.notifier)
                .setPrivacyConsent(granted: false);
            if (ctx.mounted) Navigator.of(ctx).pop();
          },
          child: const Text('暂不授权（试用）', style: TextStyle(fontSize: 17)),
        ),
        ElevatedButton(
          key: const Key('consent_agree_btn'),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF4CAF50),
            foregroundColor: Colors.white,
            minimumSize: const Size(140, 56),
          ),
          onPressed: () async {
            await ref
                .read(appSettingsProvider.notifier)
                .setPrivacyConsent(granted: true);
            if (ctx.mounted) Navigator.of(ctx).pop();
          },
          child: const Text('家长同意并继续', style: TextStyle(fontSize: 18)),
        ),
      ],
    ),
  );
}

/// Age Group Selection Modal (6-8 cute vs 9-12 cool), switchable anytime in Parent Report without losing progress.
Future<void> showAgeGroupSelectionDialog(
  BuildContext context,
  WidgetRef ref,
) async {
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: const Text(
        '👶 请选择孩子年龄段',
        style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
      ),
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              '不同年龄段会匹配专属界面风格与题目难度，之后可在「家长报告」随时切换，学习进度不会丢失。',
              style: TextStyle(fontSize: 16, color: Color(0xFF5D4037)),
            ),
            const SizedBox(height: 16),
            _AgeOptionTile(
              key: const Key('age_option_6_8'),
              title: '6–8 岁 · 萌系启蒙版',
              subtitle: '大图标少文字 · 语音引导全覆盖 · 超大按钮 ≥64dp',
              color: const Color(0xFFFFB74D),
              onTap: () async {
                await ref
                    .read(appSettingsProvider.notifier)
                    .setAgeGroup('6-8');
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
            ),
            const SizedBox(height: 12),
            _AgeOptionTile(
              key: const Key('age_option_9_12'),
              title: '9–12 岁 · 酷系进阶版',
              subtitle: '加文字说明 · 挑战拼写题 · 个人历史对比榜',
              color: const Color(0xFF42A5F5),
              onTap: () async {
                await ref
                    .read(appSettingsProvider.notifier)
                    .setAgeGroup('9-12');
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
            ),
          ],
        ),
      ),
    ),
  );
}

class _AgeOptionTile extends StatelessWidget {
  const _AgeOptionTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: 72),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color, width: 2.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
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
              style: const TextStyle(fontSize: 15, color: Color(0xFF4E342E)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Parent arithmetic verification dialog (3 + 5 = ?) to block accidental child entry.
Future<bool> showParentArithmeticGate(BuildContext context) async {
  var answerText = '';
  var errorText = '';
  final passed = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: const Text(
            '🛡️ 家长验证',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
          ),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '请家长输入答案以进入家长端：3 + 5 = ?',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 76,
                  child: TextField(
                    key: const Key('parent_gate_input'),
                    onChanged: (v) => answerText = v,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      hintText: '输入数字答案',
                      errorText: errorText.isEmpty ? null : errorText,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('取消', style: TextStyle(fontSize: 17)),
            ),
            ElevatedButton(
              key: const Key('parent_gate_confirm'),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(110, 56),
              ),
              onPressed: () {
                if (answerText.trim() == '8') {
                  Navigator.of(ctx).pop(true);
                } else {
                  setState(() => errorText = '答案不对哦，请家长再算一次');
                }
              },
              child: const Text('确认进入', style: TextStyle(fontSize: 17)),
            ),
          ],
        ),
      );
    },
  );
  return passed == true;
}
