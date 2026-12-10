import 'package:material_ui/material_ui.dart';

class L1WordSpec {
  const L1WordSpec({
    required this.word,
    required this.zh,
    required this.emoji,
    required this.color,
  });

  final String word;
  final String zh;
  final String emoji;
  final Color color;
}

class L1LessonCurriculum {
  const L1LessonCurriculum({
    required this.lessonId,
    required this.zhTitle,
    required this.words,
    required this.spellingTemplate,
    required this.spellingMissingLetter,
    required this.spellingChoices,
  });

  final String lessonId;
  final String zhTitle;
  final List<L1WordSpec> words;
  final String spellingTemplate;
  final String spellingMissingLetter;
  final List<String> spellingChoices;
}

/// Shared L1_01 - L1_12 curriculum metadata used by Homework & Word Match Game.
class L1Curriculum {
  static const Map<String, L1LessonCurriculum> byLessonId = {
    'L1_01': L1LessonCurriculum(
      lessonId: 'L1_01',
      zhTitle: '第 1 课 · 你好，米洛',
      words: [
        L1WordSpec(word: 'hello', zh: '你好', emoji: '👋', color: Color(0xFFFFF3E0)),
        L1WordSpec(word: 'sun', zh: '太阳', emoji: '☀️', color: Color(0xFFE1F5FE)),
        L1WordSpec(word: 'morning', zh: '早上', emoji: '🌅', color: Color(0xFFE8F5E9)),
        L1WordSpec(word: 'milk', zh: '牛奶', emoji: '🥛', color: Color(0xFFF3E5F5)),
      ],
      spellingTemplate: 's  _  n',
      spellingMissingLetter: 'u',
      spellingChoices: ['u', 'a', 'o', 'e'],
    ),
    'L1_02': L1LessonCurriculum(
      lessonId: 'L1_02',
      zhTitle: '第 2 课 · 米洛的清晨',
      words: [
        L1WordSpec(word: 'sun', zh: '太阳', emoji: '☀️', color: Color(0xFFFFF3E0)),
        L1WordSpec(word: 'morning', zh: '早上', emoji: '🌅', color: Color(0xFFE1F5FE)),
        L1WordSpec(word: 'milk', zh: '牛奶', emoji: '🥛', color: Color(0xFFE8F5E9)),
        L1WordSpec(word: 'brush', zh: '刷牙', emoji: '🪥', color: Color(0xFFF3E5F5)),
      ],
      spellingTemplate: 's  _  n',
      spellingMissingLetter: 'u',
      spellingChoices: ['u', 'a', 'o', 'e'],
    ),
    'L1_03': L1LessonCurriculum(
      lessonId: 'L1_03',
      zhTitle: '第 3 课 · 农场小动物',
      words: [
        L1WordSpec(word: 'cow', zh: '奶牛', emoji: '🐄', color: Color(0xFFFFF3E0)),
        L1WordSpec(word: 'pig', zh: '小猪', emoji: '🐷', color: Color(0xFFE1F5FE)),
        L1WordSpec(word: 'duck', zh: '小鸭', emoji: '🦆', color: Color(0xFFE8F5E9)),
        L1WordSpec(word: 'sheep', zh: '绵羊', emoji: '🐑', color: Color(0xFFF3E5F5)),
      ],
      spellingTemplate: 'c  _  w',
      spellingMissingLetter: 'o',
      spellingChoices: ['o', 'a', 'u', 'e'],
    ),
    'L1_04': L1LessonCurriculum(
      lessonId: 'L1_04',
      zhTitle: '第 4 课 · 身边的颜色',
      words: [
        L1WordSpec(word: 'red', zh: '红色', emoji: '🔴', color: Color(0xFFFFEBEE)),
        L1WordSpec(word: 'blue', zh: '蓝色', emoji: '🔵', color: Color(0xFFE1F5FE)),
        L1WordSpec(word: 'yellow', zh: '黄色', emoji: '🟡', color: Color(0xFFFFFDE7)),
        L1WordSpec(word: 'green', zh: '绿色', emoji: '🟢', color: Color(0xFFE8F5E9)),
      ],
      spellingTemplate: 'r  _  d',
      spellingMissingLetter: 'e',
      spellingChoices: ['e', 'a', 'i', 'o'],
    ),
    'L1_05': L1LessonCurriculum(
      lessonId: 'L1_05',
      zhTitle: '第 5 课 · 和米洛数数',
      words: [
        L1WordSpec(word: 'one', zh: '一', emoji: '1️⃣', color: Color(0xFFFFF3E0)),
        L1WordSpec(word: 'two', zh: '二', emoji: '2️⃣', color: Color(0xFFE1F5FE)),
        L1WordSpec(word: 'three', zh: '三', emoji: '3️⃣', color: Color(0xFFE8F5E9)),
        L1WordSpec(word: 'four', zh: '四', emoji: '4️⃣', color: Color(0xFFF3E5F5)),
      ],
      spellingTemplate: 'o  n  _',
      spellingMissingLetter: 'e',
      spellingChoices: ['e', 'a', 'o', 'u'],
    ),
    'L1_06': L1LessonCurriculum(
      lessonId: 'L1_06',
      zhTitle: '第 6 课 · 快乐一家人',
      words: [
        L1WordSpec(word: 'mom', zh: '妈妈', emoji: '👩', color: Color(0xFFFFF3E0)),
        L1WordSpec(word: 'dad', zh: '爸爸', emoji: '👨', color: Color(0xFFE1F5FE)),
        L1WordSpec(word: 'sister', zh: '姐姐', emoji: '👧', color: Color(0xFFE8F5E9)),
        L1WordSpec(word: 'brother', zh: '哥哥', emoji: '👦', color: Color(0xFFF3E5F5)),
      ],
      spellingTemplate: 'm  _  m',
      spellingMissingLetter: 'o',
      spellingChoices: ['o', 'a', 'e', 'u'],
    ),
    'L1_07': L1LessonCurriculum(
      lessonId: 'L1_07',
      zhTitle: '第 7 课 · 香甜水果园',
      words: [
        L1WordSpec(word: 'apple', zh: '苹果', emoji: '🍎', color: Color(0xFFFFEBEE)),
        L1WordSpec(word: 'banana', zh: '香蕉', emoji: '🍌', color: Color(0xFFFFFDE7)),
        L1WordSpec(word: 'grape', zh: '葡萄', emoji: '🍇', color: Color(0xFFF3E5F5)),
        L1WordSpec(word: 'orange', zh: '橙子', emoji: '🍊', color: Color(0xFFFFF3E0)),
      ],
      spellingTemplate: 'a  p  p  l  _',
      spellingMissingLetter: 'e',
      spellingChoices: ['e', 'a', 'o', 'i'],
    ),
    'L1_08': L1LessonCurriculum(
      lessonId: 'L1_08',
      zhTitle: '第 8 课 · 我的小教室',
      words: [
        L1WordSpec(word: 'book', zh: '书本', emoji: '📖', color: Color(0xFFFFF3E0)),
        L1WordSpec(word: 'pen', zh: '钢笔', emoji: '🖊️', color: Color(0xFFE1F5FE)),
        L1WordSpec(word: 'desk', zh: '课桌', emoji: '🪑', color: Color(0xFFE8F5E9)),
        L1WordSpec(word: 'bag', zh: '书包', emoji: '🎒', color: Color(0xFFF3E5F5)),
      ],
      spellingTemplate: 'p  _  n',
      spellingMissingLetter: 'e',
      spellingChoices: ['e', 'a', 'i', 'o'],
    ),
    'L1_09': L1LessonCurriculum(
      lessonId: 'L1_09',
      zhTitle: '第 9 课 · 天气变变变',
      words: [
        L1WordSpec(word: 'sunny', zh: '晴天', emoji: '☀️', color: Color(0xFFFFFDE7)),
        L1WordSpec(word: 'rainy', zh: '下雨', emoji: '🌧️', color: Color(0xFFE1F5FE)),
        L1WordSpec(word: 'windy', zh: '刮风', emoji: '🌬️', color: Color(0xFFE8F5E9)),
        L1WordSpec(word: 'cloudy', zh: '多云', emoji: '☁️', color: Color(0xFFF3E5F5)),
      ],
      spellingTemplate: 's  u  n  n  _',
      spellingMissingLetter: 'y',
      spellingChoices: ['y', 'e', 'i', 'o'],
    ),
    'L1_10': L1LessonCurriculum(
      lessonId: 'L1_10',
      zhTitle: '第 10 课 · 玩具总动员',
      words: [
        L1WordSpec(word: 'ball', zh: '球', emoji: '⚽', color: Color(0xFFFFF3E0)),
        L1WordSpec(word: 'car', zh: '小汽车', emoji: '🚗', color: Color(0xFFE1F5FE)),
        L1WordSpec(word: 'doll', zh: '洋娃娃', emoji: '🪆', color: Color(0xFFE8F5E9)),
        L1WordSpec(word: 'kite', zh: '风筝', emoji: '🪁', color: Color(0xFFF3E5F5)),
      ],
      spellingTemplate: 'c  _  r',
      spellingMissingLetter: 'a',
      spellingChoices: ['a', 'e', 'o', 'u'],
    ),
    'L1_11': L1LessonCurriculum(
      lessonId: 'L1_11',
      zhTitle: '第 11 课 · 身体动起来',
      words: [
        L1WordSpec(word: 'eye', zh: '眼睛', emoji: '👀', color: Color(0xFFFFF3E0)),
        L1WordSpec(word: 'ear', zh: '耳朵', emoji: '👂', color: Color(0xFFE1F5FE)),
        L1WordSpec(word: 'nose', zh: '鼻子', emoji: '👃', color: Color(0xFFE8F5E9)),
        L1WordSpec(word: 'hand', zh: '小手', emoji: '✋', color: Color(0xFFF3E5F5)),
      ],
      spellingTemplate: 'e  y  _',
      spellingMissingLetter: 'e',
      spellingChoices: ['e', 'a', 'o', 'i'],
    ),
    'L1_12': L1LessonCurriculum(
      lessonId: 'L1_12',
      zhTitle: '第 12 课 · 晚安小故事',
      words: [
        L1WordSpec(word: 'moon', zh: '月亮', emoji: '🌙', color: Color(0xFFFFFDE7)),
        L1WordSpec(word: 'star', zh: '星星', emoji: '⭐', color: Color(0xFFFFF3E0)),
        L1WordSpec(word: 'bed', zh: '小床', emoji: '🛏️', color: Color(0xFFE1F5FE)),
        L1WordSpec(word: 'sleep', zh: '睡觉', emoji: '😴', color: Color(0xFFF3E5F5)),
      ],
      spellingTemplate: 'b  _  d',
      spellingMissingLetter: 'e',
      spellingChoices: ['e', 'a', 'i', 'o'],
    ),
  };

  static L1LessonCurriculum forLesson(String lessonId) {
    return byLessonId[lessonId] ?? byLessonId['L1_02']!;
  }
}
