import 'package:material_ui/material_ui.dart';

import 'l1_curriculum_data.dart';

enum LessonGameKind {
  listenPick, // 听音选图找朋友
  dragOrder, // 顺序拖拽时间轴
  wordMatch, // 本课专属消消乐
  spotDiff, // 找不同
  spellPuzzle, // 拼图拼词
  petFeed, // 喂宠物选词
}

class WarmUpLyricLine {
  const WarmUpLyricLine({
    required this.en,
    required this.zh,
    required this.cueEmoji,
  });
  final String en;
  final String zh;
  final String cueEmoji;
}

class StorySceneLine {
  const StorySceneLine({
    required this.sceneName,
    required this.backdropColor,
    required this.sceneEmoji,
    required this.speaker,
    required this.en,
    required this.zh,
    required this.highlightWord,
  });
  final String sceneName;
  final Color backdropColor;
  final String sceneEmoji;
  final String speaker; // 'milo' | 'luna'
  final String en;
  final String zh;
  final String highlightWord;
}

class StoryQuizChoice {
  const StoryQuizChoice({
    required this.id,
    required this.emoji,
    required this.zh,
    required this.isCorrect,
  });
  final String id;
  final String emoji;
  final String zh;
  final bool isCorrect;
}

class StoryQuiz {
  const StoryQuiz({
    required this.promptZh,
    required this.audioWord,
    required this.choices,
  });
  final String promptZh;
  final String audioWord;
  final List<StoryQuizChoice> choices;
}

class WordTeachingMeta {
  const WordTeachingMeta({
    required this.phonetic,
    required this.exampleEn,
    required this.exampleZh,
  });
  final String phonetic;
  final String exampleEn;
  final String exampleZh;
}

class TalkGuideTurn {
  const TalkGuideTurn({
    required this.teacherEn,
    required this.teacherZh,
    required this.targetReply,
    required this.hintZh,
    required this.choices,
  });
  final String teacherEn;
  final String teacherZh;
  final String targetReply;
  final String hintZh;
  final List<({String label, String emoji, bool isCorrect})> choices;
}

class LessonUnitBundle {
  const LessonUnitBundle({
    required this.lessonId,
    required this.displayTitle,
    required this.unitDurationsSec,
    required this.songTitle,
    required this.lyrics,
    required this.storyTitle,
    required this.storyScenes,
    required this.storyQuiz,
    required this.wordMeta,
    required this.talkTurns,
    required this.gameKind,
    required this.gameTitle,
    required this.gameRuleZh,
    required this.gameOrderedTokens,
  });

  final String lessonId;
  final String displayTitle;
  final List<int> unitDurationsSec; // length 5
  final String songTitle;
  final List<WarmUpLyricLine> lyrics;
  final String storyTitle;
  final List<StorySceneLine> storyScenes; // 8 lines across 4 scenes
  final StoryQuiz storyQuiz;
  final Map<String, WordTeachingMeta> wordMeta;
  final List<TalkGuideTurn> talkTurns; // 4 guided turns
  final LessonGameKind gameKind;
  final String gameTitle;
  final String gameRuleZh;
  final List<({String token, String zh, String emoji})> gameOrderedTokens;
}

class LessonUnitCatalog {
  LessonUnitCatalog._();

  static const Map<String, WordTeachingMeta> _allWordMeta = {
    // L1_01
    'hello': WordTeachingMeta(phonetic: '/həˈləʊ/', exampleEn: 'Hello, I am Milo!', exampleZh: '你好，我是米洛！'),
    'sun': WordTeachingMeta(phonetic: '/sʌn/', exampleEn: 'The sun is bright!', exampleZh: '太阳真明亮！'),
    'morning': WordTeachingMeta(phonetic: '/ˈmɔːnɪŋ/', exampleEn: 'Good morning, friend!', exampleZh: '早上好，朋友！'),
    'milk': WordTeachingMeta(phonetic: '/mɪlk/', exampleEn: 'I drink warm milk.', exampleZh: '我喝温牛奶。'),
    'bird': WordTeachingMeta(phonetic: '/bɜːd/', exampleEn: 'A little bird sings.', exampleZh: '一只小鸟在唱歌。'),
    'fish': WordTeachingMeta(phonetic: '/fɪʃ/', exampleEn: 'Look at the fish!', exampleZh: '看那条小鱼！'),
    'wave': WordTeachingMeta(phonetic: '/weɪv/', exampleEn: 'Wave your hand!', exampleZh: '挥挥你的手！'),
    'smile': WordTeachingMeta(phonetic: '/smaɪl/', exampleEn: 'Give a big smile!', exampleZh: '露出大大的微笑！'),
    // L1_02
    'brush': WordTeachingMeta(phonetic: '/brʌʃ/', exampleEn: 'I brush my teeth.', exampleZh: '我刷我的牙齿。'),
    'bread': WordTeachingMeta(phonetic: '/bred/', exampleEn: 'I eat sweet bread.', exampleZh: '我吃香甜的面包。'),
    'egg': WordTeachingMeta(phonetic: '/eɡ/', exampleEn: 'An egg for breakfast!', exampleZh: '早餐吃一个鸡蛋！'),
    'wash': WordTeachingMeta(phonetic: '/wɒʃ/', exampleEn: 'Wash my face cleanly.', exampleZh: '把脸洗干净。'),
    'clock': WordTeachingMeta(phonetic: '/klɒk/', exampleEn: 'The clock says seven!', exampleZh: '闹钟指向七点啦！'),
    // L1_03
    'cow': WordTeachingMeta(phonetic: '/kaʊ/', exampleEn: 'It is a big cow.', exampleZh: '它是一头大奶牛。'),
    'pig': WordTeachingMeta(phonetic: '/pɪɡ/', exampleEn: 'I see a pink pig.', exampleZh: '我看见一只粉小猪。'),
    'duck': WordTeachingMeta(phonetic: '/dʌk/', exampleEn: 'The duck can swim.', exampleZh: '小鸭子会游泳。'),
    'sheep': WordTeachingMeta(phonetic: '/ʃiːp/', exampleEn: 'A soft white sheep!', exampleZh: '一只软软的白绵羊！'),
    'horse': WordTeachingMeta(phonetic: '/hɔːs/', exampleEn: 'The horse runs fast.', exampleZh: '小马跑得真快。'),
    'hen': WordTeachingMeta(phonetic: '/hen/', exampleEn: 'A hen lays an egg.', exampleZh: '母鸡下了一个蛋。'),
    'goat': WordTeachingMeta(phonetic: '/ɡəʊt/', exampleEn: 'The goat eats grass.', exampleZh: '山羊在吃青草。'),
    'farm': WordTeachingMeta(phonetic: '/fɑːm/', exampleEn: 'Welcome to the farm!', exampleZh: '欢迎来到农场！'),
    // L1_04
    'red': WordTeachingMeta(phonetic: '/red/', exampleEn: 'It is a red apple.', exampleZh: '它是一个红苹果。'),
    'blue': WordTeachingMeta(phonetic: '/bluː/', exampleEn: 'I see blue sky.', exampleZh: '我看见蓝色的天空。'),
    'yellow': WordTeachingMeta(phonetic: '/ˈjeləʊ/', exampleEn: 'A yellow sun shines.', exampleZh: '黄色的太阳在发光。'),
    'green': WordTeachingMeta(phonetic: '/ɡriːn/', exampleEn: 'The grass is green.', exampleZh: '草地是绿色的。'),
    'pink': WordTeachingMeta(phonetic: '/pɪŋk/', exampleEn: 'A cute pink flower.', exampleZh: '一朵可爱的粉花。'),
    'purple': WordTeachingMeta(phonetic: '/ˈpɜːpl/', exampleEn: 'Luna likes purple.', exampleZh: '露娜喜欢紫色。'),
    'white': WordTeachingMeta(phonetic: '/waɪt/', exampleEn: 'White clouds float.', exampleZh: '白色的云朵在飘。'),
    'black': WordTeachingMeta(phonetic: '/blæk/', exampleEn: 'A little black hat.', exampleZh: '一顶黑色小帽子。'),
    // L1_05
    'one': WordTeachingMeta(phonetic: '/wʌn/', exampleEn: 'I have one nose.', exampleZh: '我有一个鼻子。'),
    'two': WordTeachingMeta(phonetic: '/tuː/', exampleEn: 'I have two eyes.', exampleZh: '我有两只眼睛。'),
    'three': WordTeachingMeta(phonetic: '/θriː/', exampleEn: 'Three little birds!', exampleZh: '三只小鸟！'),
    'four': WordTeachingMeta(phonetic: '/fɔː/', exampleEn: 'Four wheels on a car.', exampleZh: '小汽车有四个轮子。'),
    'five': WordTeachingMeta(phonetic: '/faɪv/', exampleEn: 'High five with Milo!', exampleZh: '和米洛击掌！'),
    'six': WordTeachingMeta(phonetic: '/sɪks/', exampleEn: 'Six stars in the sky.', exampleZh: '天空有六颗星星。'),
    'seven': WordTeachingMeta(phonetic: '/ˈsevn/', exampleEn: 'Seven colors in rainbow.', exampleZh: '彩虹有七种颜色。'),
    'eight': WordTeachingMeta(phonetic: '/eɪt/', exampleEn: 'Eight legs on octopus.', exampleZh: '章鱼有八条腿。'),
    // L1_06
    'mom': WordTeachingMeta(phonetic: '/mɒm/', exampleEn: 'This is my mom.', exampleZh: '这是我的妈妈。'),
    'dad': WordTeachingMeta(phonetic: '/dæd/', exampleEn: 'This is my dad.', exampleZh: '这是我的爸爸。'),
    'sister': WordTeachingMeta(phonetic: '/ˈsɪstə/', exampleEn: 'I love my sister.', exampleZh: '我爱我的姐姐。'),
    'brother': WordTeachingMeta(phonetic: '/ˈbrʌðə/', exampleEn: 'My brother plays ball.', exampleZh: '我哥哥在玩球。'),
    'grandma': WordTeachingMeta(phonetic: '/ˈɡrænmɑː/', exampleEn: 'Grandma smiles warmly.', exampleZh: '奶奶温暖地笑着。'),
    'grandpa': WordTeachingMeta(phonetic: '/ˈɡrænpɑː/', exampleEn: 'Grandpa tells stories.', exampleZh: '爷爷讲好听的故事。'),
    'baby': WordTeachingMeta(phonetic: '/ˈbeɪbi/', exampleEn: 'A cute little baby.', exampleZh: '一个可爱的小宝宝。'),
    'family': WordTeachingMeta(phonetic: '/ˈfæməli/', exampleEn: 'I have a happy family.', exampleZh: '我有一个快乐的家。'),
    // L1_07
    'apple': WordTeachingMeta(phonetic: '/ˈæpl/', exampleEn: 'I like red apples.', exampleZh: '我喜欢红苹果。'),
    'banana': WordTeachingMeta(phonetic: '/bəˈnɑːnə/', exampleEn: 'I want a banana.', exampleZh: '我想要一根香蕉。'),
    'grape': WordTeachingMeta(phonetic: '/ɡreɪp/', exampleEn: 'Sweet purple grapes!', exampleZh: '香甜的紫葡萄！'),
    'orange': WordTeachingMeta(phonetic: '/ˈɒrɪndʒ/', exampleEn: 'An orange is juicy.', exampleZh: '橙子好多汁。'),
    'pear': WordTeachingMeta(phonetic: '/peə/', exampleEn: 'A yellow sweet pear.', exampleZh: '一个黄黄的甜梨。'),
    'peach': WordTeachingMeta(phonetic: '/piːtʃ/', exampleEn: 'I like soft peaches.', exampleZh: '我喜欢软软的桃子。'),
    'melon': WordTeachingMeta(phonetic: '/ˈmelən/', exampleEn: 'A big green melon.', exampleZh: '一个大绿甜瓜。'),
    'berry': WordTeachingMeta(phonetic: '/ˈberi/', exampleEn: 'Little blue berries!', exampleZh: '小小蓝莓果！'),
    // L1_08
    'book': WordTeachingMeta(phonetic: '/bʊk/', exampleEn: 'I have an English book.', exampleZh: '我有一本英语书。'),
    'pen': WordTeachingMeta(phonetic: '/pen/', exampleEn: 'I want a blue pen.', exampleZh: '我想要一支蓝钢笔。'),
    'desk': WordTeachingMeta(phonetic: '/desk/', exampleEn: 'Put it on the desk.', exampleZh: '把它放在课桌上。'),
    'bag': WordTeachingMeta(phonetic: '/bæɡ/', exampleEn: 'My school bag is cool.', exampleZh: '我的书包真酷。'),
    'ruler': WordTeachingMeta(phonetic: '/ˈruːlə/', exampleEn: 'A long yellow ruler.', exampleZh: '一把长长的黄尺子。'),
    'eraser': WordTeachingMeta(phonetic: '/ɪˈreɪzə/', exampleEn: 'Use an eraser gently.', exampleZh: '轻轻使用橡皮擦。'),
    'pencil': WordTeachingMeta(phonetic: '/ˈpensl/', exampleEn: 'Draw with a pencil.', exampleZh: '用铅笔来画画。'),
    'chair': WordTeachingMeta(phonetic: '/tʃeə/', exampleEn: 'Sit on your chair.', exampleZh: '坐在你的椅子上。'),
    // L1_09
    'sunny': WordTeachingMeta(phonetic: '/ˈsʌni/', exampleEn: 'It is sunny today!', exampleZh: '今天是晴天！'),
    'rainy': WordTeachingMeta(phonetic: '/ˈreɪni/', exampleEn: 'On rainy days use umbrella.', exampleZh: '下雨天要打雨伞。'),
    'windy': WordTeachingMeta(phonetic: '/ˈwɪndi/', exampleEn: 'It is windy outside.', exampleZh: '外面在刮风。'),
    'cloudy': WordTeachingMeta(phonetic: '/ˈklaʊdi/', exampleEn: 'Look, a cloudy sky.', exampleZh: '看，多云的天空。'),
    'snowy': WordTeachingMeta(phonetic: '/ˈsnəʊi/', exampleEn: 'White snowy winter!', exampleZh: '白雪皑皑的冬天！'),
    'warm': WordTeachingMeta(phonetic: '/wɔːm/', exampleEn: 'The sun feels warm.', exampleZh: '太阳感觉暖暖的。'),
    'cool': WordTeachingMeta(phonetic: '/kuːl/', exampleEn: 'A cool autumn breeze.', exampleZh: '凉爽的秋风。'),
    'rainbow': WordTeachingMeta(phonetic: '/ˈreɪnbəʊ/', exampleEn: 'Look at the rainbow!', exampleZh: '快看那道彩虹！'),
    // L1_10
    'ball': WordTeachingMeta(phonetic: '/bɔːl/', exampleEn: "Let's play with a ball!", exampleZh: '我们一起玩球吧！'),
    'car': WordTeachingMeta(phonetic: '/kɑː/', exampleEn: 'It is a fast toy car.', exampleZh: '它是一辆快车玩具。'),
    'doll': WordTeachingMeta(phonetic: '/dɒl/', exampleEn: 'Luna hugs her doll.', exampleZh: '露娜抱着洋娃娃。'),
    'kite': WordTeachingMeta(phonetic: '/kaɪt/', exampleEn: 'Fly a kite high!', exampleZh: '把风筝放得高高的！'),
    'bike': WordTeachingMeta(phonetic: '/baɪk/', exampleEn: 'Ride a little bike.', exampleZh: '骑一辆小自行车。'),
    'train': WordTeachingMeta(phonetic: '/treɪn/', exampleEn: 'Choo-choo toy train!', exampleZh: '呜呜呜玩具小火车！'),
    'robot': WordTeachingMeta(phonetic: '/ˈrəʊbɒt/', exampleEn: 'A clever toy robot.', exampleZh: '一个聪明的玩具机器人。'),
    'blocks': WordTeachingMeta(phonetic: '/blɒks/', exampleEn: 'Build a castle with blocks.', exampleZh: '用积木搭城堡。'),
    // L1_11
    'eye': WordTeachingMeta(phonetic: '/aɪ/', exampleEn: 'I can wink my eye!', exampleZh: '我会眨眨眼睛！'),
    'ear': WordTeachingMeta(phonetic: '/ɪə/', exampleEn: 'Listen with your ear.', exampleZh: '用你的耳朵听。'),
    'nose': WordTeachingMeta(phonetic: '/nəʊz/', exampleEn: 'Touch your little nose.', exampleZh: '摸摸你的小鼻子。'),
    'hand': WordTeachingMeta(phonetic: '/hænd/', exampleEn: 'Clap your hands!', exampleZh: '拍拍你的小手！'),
    'mouth': WordTeachingMeta(phonetic: '/maʊθ/', exampleEn: 'Open your mouth wide.', exampleZh: '张大你的嘴巴。'),
    'foot': WordTeachingMeta(phonetic: '/fʊt/', exampleEn: 'Tap your foot lightly.', exampleZh: '轻轻跺跺脚。'),
    'arm': WordTeachingMeta(phonetic: '/ɑːm/', exampleEn: 'Stretch your arms up!', exampleZh: '把手臂向上伸展！'),
    'head': WordTeachingMeta(phonetic: '/hed/', exampleEn: 'Nod your head yes!', exampleZh: '点点头说 Yes！'),
    // L1_12
    'moon': WordTeachingMeta(phonetic: '/muːn/', exampleEn: 'Good night, bright moon!', exampleZh: '晚安，明亮的月亮！'),
    'star': WordTeachingMeta(phonetic: '/stɑː/', exampleEn: 'Twinkle, little star!', exampleZh: '一闪一闪小星星！'),
    'bed': WordTeachingMeta(phonetic: '/bed/', exampleEn: 'Time to go to bed.', exampleZh: '该上床睡觉啦。'),
    'sleep': WordTeachingMeta(phonetic: '/sliːp/', exampleEn: 'I can sleep well.', exampleZh: '我能睡个好觉。'),
    'dream': WordTeachingMeta(phonetic: '/driːm/', exampleEn: 'Have a sweet dream!', exampleZh: '做个甜甜的美梦！'),
    'lamp': WordTeachingMeta(phonetic: '/læmp/', exampleEn: 'Turn off the lamp.', exampleZh: '关掉小台灯。'),
    'pillow': WordTeachingMeta(phonetic: '/ˈpɪləʊ/', exampleEn: 'A soft fluffy pillow.', exampleZh: '一个软软的枕头。'),
    'night': WordTeachingMeta(phonetic: '/naɪt/', exampleEn: 'Good night, Milo!', exampleZh: '晚安，米洛！'),
  };

  static LessonUnitBundle forLesson(String lessonId) {
    final c = L1Curriculum.forLesson(lessonId);
    switch (lessonId) {
      case 'L1_01':
        return _buildL101(c);
      case 'L1_02':
        return _buildL102(c);
      default:
        return _buildThemedLesson(c);
    }
  }

  static LessonUnitBundle _buildL101(L1LessonCurriculum c) {
    return LessonUnitBundle(
      lessonId: c.lessonId,
      displayTitle: 'Hello Milo',
      unitDurationsSec: const [90, 140, 210, 150, 150],
      songTitle: '🎵 Hello Song（你好歌）',
      lyrics: const [
        WarmUpLyricLine(en: 'Hello, hello, I am Milo!', zh: '你好，你好，我是米洛！', cueEmoji: '🦁'),
        WarmUpLyricLine(en: 'Hello, hello, nice to meet you!', zh: '你好，你好，很高兴认识你！', cueEmoji: '🤝'),
        WarmUpLyricLine(en: 'Wave your hand and say hello!', zh: '挥挥小手，说声你好！', cueEmoji: '👋'),
        WarmUpLyricLine(en: 'Smile at the sun this morning!', zh: '今天早上对着太阳笑一笑！', cueEmoji: '☀️'),
      ],
      storyTitle: '📖 Milo 第一天上学',
      storyScenes: const [
        StorySceneLine(sceneName: '场景1 · 家门口', backdropColor: Color(0xFFFFF3E0), sceneEmoji: '🏡', speaker: 'milo', en: 'Good morning! Time for school!', zh: '早上好！该去上学啦！', highlightWord: 'morning'),
        StorySceneLine(sceneName: '场景1 · 家门口', backdropColor: Color(0xFFFFF3E0), sceneEmoji: '🥛', speaker: 'milo', en: 'I drink warm milk first.', zh: '我先喝一杯温牛奶。', highlightWord: 'milk'),
        StorySceneLine(sceneName: '场景2 · 校门口', backdropColor: Color(0xFFE1F5FE), sceneEmoji: '🏫', speaker: 'milo', en: 'Hello! What is this? This is Luna!', zh: '你好！这是谁？这是露娜！', highlightWord: 'Hello'),
        StorySceneLine(sceneName: '场景2 · 校门口', backdropColor: Color(0xFFE1F5FE), sceneEmoji: '🐱', speaker: 'luna', en: 'Hello! My name is Luna.', zh: '你好！我的名字叫露娜。', highlightWord: 'Hello'),
        StorySceneLine(sceneName: '场景3 · 草地小路', backdropColor: Color(0xFFE8F5E9), sceneEmoji: '🌿', speaker: 'milo', en: 'Look! What is that? A bird sings!', zh: '快看！那是什么？小鸟在唱歌！', highlightWord: 'bird'),
        StorySceneLine(sceneName: '场景3 · 草地小路', backdropColor: Color(0xFFE8F5E9), sceneEmoji: '☀️', speaker: 'luna', en: 'The sun shines on the grass!', zh: '太阳照耀在草地上！', highlightWord: 'sun'),
        StorySceneLine(sceneName: '场景4 · 教室里', backdropColor: Color(0xFFF3E5F5), sceneEmoji: '🎒', speaker: 'milo', en: 'Wave and smile! Hello, friends!', zh: '挥手微笑！大家好！', highlightWord: 'smile'),
        StorySceneLine(sceneName: '场景4 · 教室里', backdropColor: Color(0xFFF3E5F5), sceneEmoji: '🌟', speaker: 'luna', en: 'Hello! Let us learn together!', zh: '你好！我们一起学习吧！', highlightWord: 'Hello'),
      ],
      storyQuiz: const StoryQuiz(
        promptZh: '故事理解题：听一听，米洛早上出发前喝了什么？',
        audioWord: 'milk',
        choices: [
          StoryQuizChoice(id: 'milk', emoji: '🥛', zh: '牛奶', isCorrect: true),
          StoryQuizChoice(id: 'sun', emoji: '☀️', zh: '太阳', isCorrect: false),
          StoryQuizChoice(id: 'bird', emoji: '🐦', zh: '小鸟', isCorrect: false),
        ],
      ),
      wordMeta: _allWordMeta,
      talkTurns: const [
        TalkGuideTurn(
          teacherEn: 'Hello! I am Milo. What is this?',
          teacherZh: '你好！我是米洛。请用 Hello 向我打招呼吧！',
          targetReply: 'Hello, Milo!',
          hintZh: '点选或大声读出 Hello, Milo!',
          choices: [
            (label: 'Hello, Milo!', emoji: '👋', isCorrect: true),
            (label: 'Good night!', emoji: '🌙', isCorrect: false),
          ],
        ),
        TalkGuideTurn(
          teacherEn: 'Nice to meet you! Look at the sky, what is it?',
          teacherZh: '很高兴认识你！看天空，亮晶晶的是什么？',
          targetReply: 'This is the sun.',
          hintZh: '太阳是 sun 哦，再试一次！',
          choices: [
            (label: 'This is the sun.', emoji: '☀️', isCorrect: true),
            (label: 'This is milk.', emoji: '🥛', isCorrect: false),
          ],
        ),
        TalkGuideTurn(
          teacherEn: 'Great! Say Good morning to Luna!',
          teacherZh: '太棒了！向露娜说一声早上好吧！',
          targetReply: 'Good morning, Luna!',
          hintZh: '早上好是 Good morning!',
          choices: [
            (label: 'Good morning, Luna!', emoji: '🌅', isCorrect: true),
            (label: 'Bye bye!', emoji: '🚪', isCorrect: false),
          ],
        ),
        TalkGuideTurn(
          teacherEn: 'Now wave your hand and smile!',
          teacherZh: '现在挥挥手，大声说出 Hello, friends!',
          targetReply: 'Hello, friends!',
          hintZh: '试着大声念 Hello, friends!',
          choices: [
            (label: 'Hello, friends!', emoji: '😊', isCorrect: true),
            (label: 'No!', emoji: '🙅', isCorrect: false),
          ],
        ),
      ],
      gameKind: LessonGameKind.listenPick,
      gameTitle: '🎯 听音选图找朋友',
      gameRuleZh: '听一听老师读的单词，点出对应的图卡，连对 3 题触发 Combo！',
      gameOrderedTokens: [
        for (final w in c.words) (token: w.word, zh: w.zh, emoji: w.emoji),
      ],
    );
  }

  static LessonUnitBundle _buildL102(L1LessonCurriculum c) {
    return LessonUnitBundle(
      lessonId: c.lessonId,
      displayTitle: "Milo's Morning",
      unitDurationsSec: const [95, 145, 210, 150, 150],
      songTitle: '🎵 Good Morning Song（早安歌）',
      lyrics: const [
        WarmUpLyricLine(en: 'The sun comes up, good morning!', zh: '太阳升起来啦，早上好！', cueEmoji: '☀️'),
        WarmUpLyricLine(en: 'Brush my teeth and wash my face!', zh: '刷刷牙，洗洗脸！', cueEmoji: '🪥'),
        WarmUpLyricLine(en: 'Drink warm milk and eat some bread!', zh: '喝温牛奶，吃点面包！', cueEmoji: '🥛'),
        WarmUpLyricLine(en: 'Look at the clock, let us smile!', zh: '看看闹钟，开心笑一笑！', cueEmoji: '⏰'),
      ],
      storyTitle: '📖 米洛的清晨大冒险',
      storyScenes: const [
        StorySceneLine(sceneName: '场景1 · 卧室起床', backdropColor: Color(0xFFFFF8E1), sceneEmoji: '⏰', speaker: 'milo', en: 'Ring! The clock rings! Good morning, sun!', zh: '叮铃铃！闹钟响啦！早上好，太阳！', highlightWord: 'morning'),
        StorySceneLine(sceneName: '场景1 · 卧室起床', backdropColor: Color(0xFFFFF8E1), sceneEmoji: '☀️', speaker: 'milo', en: 'The warm sun shines in my room.', zh: '温暖的太阳照进我的房间。', highlightWord: 'sun'),
        StorySceneLine(sceneName: '场景2 · 洗漱间', backdropColor: Color(0xFFE0F7FA), sceneEmoji: '🪥', speaker: 'milo', en: 'I brush my teeth up and down!', zh: '我上上下下刷牙齿！', highlightWord: 'brush'),
        StorySceneLine(sceneName: '场景2 · 洗漱间', backdropColor: Color(0xFFE0F7FA), sceneEmoji: '🫧', speaker: 'luna', en: 'Wash your face too, Milo!', zh: '米洛，也要洗洗脸哦！', highlightWord: 'wash'),
        StorySceneLine(sceneName: '场景3 · 餐桌旁', backdropColor: Color(0xFFE8F5E9), sceneEmoji: '🥛', speaker: 'milo', en: 'This is milk! I drink milk every morning.', zh: '这是牛奶！我每天早上都喝牛奶。', highlightWord: 'milk'),
        StorySceneLine(sceneName: '场景3 · 餐桌旁', backdropColor: Color(0xFFE8F5E9), sceneEmoji: '🍞', speaker: 'luna', en: 'Yummy bread and an egg for breakfast!', zh: '早餐有美味的面包和鸡蛋！', highlightWord: 'bread'),
        StorySceneLine(sceneName: '场景4 · 去上学', backdropColor: Color(0xFFF3E5F5), sceneEmoji: '🎒', speaker: 'milo', en: 'Brush done, milk done! Good morning, world!', zh: '刷完牙、喝完奶！早安，世界！', highlightWord: 'brush'),
        StorySceneLine(sceneName: '场景4 · 去上学', backdropColor: Color(0xFFF3E5F5), sceneEmoji: '🌞', speaker: 'luna', en: 'What is that? A bright morning sun!', zh: '那是什么？明亮的清晨太阳！', highlightWord: 'sun'),
      ],
      storyQuiz: const StoryQuiz(
        promptZh: '故事理解题：听一听，米洛在洗漱间做了什么？',
        audioWord: 'brush',
        choices: [
          StoryQuizChoice(id: 'brush', emoji: '🪥', zh: '刷牙', isCorrect: true),
          StoryQuizChoice(id: 'milk', emoji: '🥛', zh: '喝牛奶', isCorrect: false),
          StoryQuizChoice(id: 'clock', emoji: '⏰', zh: '看闹钟', isCorrect: false),
        ],
      ),
      wordMeta: _allWordMeta,
      talkTurns: const [
        TalkGuideTurn(
          teacherEn: 'Good morning! Did you brush your teeth?',
          teacherZh: '早上好！你今天刷牙了吗？',
          targetReply: 'Yes, I brush my teeth!',
          hintZh: '选择或跟读 Yes, I brush my teeth!',
          choices: [
            (label: 'Yes, I brush my teeth!', emoji: '🪥', isCorrect: true),
            (label: 'I sleep now!', emoji: '😴', isCorrect: false),
          ],
        ),
        TalkGuideTurn(
          teacherEn: 'What is in your cup this morning?',
          teacherZh: '今天早上杯子里是什么呀？',
          targetReply: 'This is milk!',
          hintZh: '牛奶是 milk 哦！',
          choices: [
            (label: 'This is milk!', emoji: '🥛', isCorrect: true),
            (label: 'This is a clock!', emoji: '⏰', isCorrect: false),
          ],
        ),
        TalkGuideTurn(
          teacherEn: 'Look outside! What shines in the sky?',
          teacherZh: '看看窗外！天上什么在发光？',
          targetReply: 'This is the sun!',
          hintZh: '太阳是 sun！',
          choices: [
            (label: 'This is the sun!', emoji: '☀️', isCorrect: true),
            (label: 'This is bread!', emoji: '🍞', isCorrect: false),
          ],
        ),
        TalkGuideTurn(
          teacherEn: 'Ready for school? Say Good morning!',
          teacherZh: '准备好上学了吗？大声说 Good morning!',
          targetReply: 'Good morning!',
          hintZh: '跟我读 Good morning!',
          choices: [
            (label: 'Good morning!', emoji: '🌅', isCorrect: true),
            (label: 'Good night!', emoji: '🌙', isCorrect: false),
          ],
        ),
      ],
      gameKind: LessonGameKind.dragOrder,
      gameTitle: '🧩 晨间顺序排一排',
      gameRuleZh: '按早晨起床顺序依次点击/排列：太阳升起 → 早上好 → 刷牙 → 喝牛奶！',
      gameOrderedTokens: [
        for (final w in c.words) (token: w.word, zh: w.zh, emoji: w.emoji),
      ],
    );
  }

  static LessonUnitBundle _buildThemedLesson(L1LessonCurriculum c) {
    final idx = int.tryParse(c.lessonId.split('_').last) ?? 3;
    const games = LessonGameKind.values;
    final gameKind = games[(idx - 1) % games.length];
    final gameTitles = {
      LessonGameKind.listenPick: '🎯 听音选图挑战',
      LessonGameKind.dragOrder: '🧩 故事顺序排一排',
      LessonGameKind.wordMatch: '🃏 本课单词消消乐',
      LessonGameKind.spotDiff: '🔍 火眼金睛找不同',
      LessonGameKind.spellPuzzle: '🔤 拼图拼词工坊',
      LessonGameKind.petFeed: '🐶 读词喂养小宠物',
    };
    final gameRules = {
      LessonGameKind.listenPick: '听单词发音，点击对应图片卡片，连对 3 题触发 Combo！',
      LessonGameKind.dragOrder: '按顺序点击排列本课 4 个核心词，完成时间轴通关！',
      LessonGameKind.wordMatch: '听单词发音匹配本课中文词卡，3 连对拿满星！',
      LessonGameKind.spotDiff: '找出与老师播报单词不同的图卡并点选，考验反应力！',
      LessonGameKind.spellPuzzle: '补全本课核心单词拼图，答对点亮宝箱！',
      LessonGameKind.petFeed: '选出老师想吃的本课单词喂给波比，让它开心转圈！',
    };

    final w0 = c.words[0];
    final w1 = c.words[1];
    final w2 = c.words[2];
    final w3 = c.words[3];
    final p0 = c.patterns[0];
    final p1 = c.patterns[1];

    return LessonUnitBundle(
      lessonId: c.lessonId,
      displayTitle: c.zhTitle,
      unitDurationsSec: [80 + idx * 3, 130 + idx * 4, 200, 140, 150],
      songTitle: '🎵 ${c.zhTitle}主题儿歌',
      lyrics: [
        WarmUpLyricLine(en: 'Sing with me: ${w0.word} and ${w1.word}!', zh: '跟我一起唱：${w0.zh}和${w1.zh}！', cueEmoji: w0.emoji),
        WarmUpLyricLine(en: '$p0 ${w0.word}! Look and clap!', zh: '看一看拍拍手：${w0.zh}！', cueEmoji: w1.emoji),
        WarmUpLyricLine(en: '$p1 ${w2.word} and ${w3.word}!', zh: '还有${w2.zh}和${w3.zh}！', cueEmoji: w2.emoji),
        WarmUpLyricLine(en: 'Happy ${c.zhTitle}, sing together!', zh: '快乐的${c.zhTitle}，大家一起唱！', cueEmoji: w3.emoji),
      ],
      storyTitle: '📖 ${c.zhTitle}奇遇故事',
      storyScenes: [
        StorySceneLine(sceneName: '场景1 · 集合出发', backdropColor: w0.color, sceneEmoji: w0.emoji, speaker: 'milo', en: 'Let us explore! $p0 ${w0.word}!', zh: '我们去探险吧！这是${w0.zh}！', highlightWord: w0.word),
        StorySceneLine(sceneName: '场景1 · 集合出发', backdropColor: w0.color, sceneEmoji: w1.emoji, speaker: 'luna', en: 'Look! $p1 ${w1.word} over there!', zh: '快看！那边有${w1.zh}！', highlightWord: w1.word),
        StorySceneLine(sceneName: '场景2 · 发现惊喜', backdropColor: w1.color, sceneEmoji: w1.emoji, speaker: 'milo', en: 'Wow, ${w1.word} is so cool!', zh: '哇，${w1.zh}真酷！', highlightWord: w1.word),
        StorySceneLine(sceneName: '场景2 · 发现惊喜', backdropColor: w1.color, sceneEmoji: w2.emoji, speaker: 'luna', en: 'And $p0 ${w2.word}!', zh: '而且还有${w2.zh}！', highlightWord: w2.word),
        StorySceneLine(sceneName: '场景3 · 互动时刻', backdropColor: w2.color, sceneEmoji: w2.emoji, speaker: 'milo', en: 'Can you say ${w2.word} loudly?', zh: '你能大声说出${w2.zh}吗？', highlightWord: w2.word),
        StorySceneLine(sceneName: '场景3 · 互动时刻', backdropColor: w2.color, sceneEmoji: w3.emoji, speaker: 'luna', en: 'Look! $p1 ${w3.word} too!', zh: '看！我也发现了${w3.zh}！', highlightWord: w3.word),
        StorySceneLine(sceneName: '场景4 · 满载而归', backdropColor: w3.color, sceneEmoji: w3.emoji, speaker: 'milo', en: '${w0.word}, ${w1.word}, ${w2.word}, ${w3.word}!', zh: '今天学会了四个好朋友词！', highlightWord: w3.word),
        StorySceneLine(sceneName: '场景4 · 满载而归', backdropColor: w3.color, sceneEmoji: '🌟', speaker: 'luna', en: 'Awesome job! Let us practice more!', zh: '太棒啦！继续去练习吧！', highlightWord: w0.word),
      ],
      storyQuiz: StoryQuiz(
        promptZh: '故事理解题：听一听，故事里先遇到了哪个词？',
        audioWord: w0.word,
        choices: [
          StoryQuizChoice(id: w0.word, emoji: w0.emoji, zh: w0.zh, isCorrect: true),
          StoryQuizChoice(id: w1.word, emoji: w1.emoji, zh: w1.zh, isCorrect: false),
          StoryQuizChoice(id: w2.word, emoji: w2.emoji, zh: w2.zh, isCorrect: false),
        ],
      ),
      wordMeta: _allWordMeta,
      talkTurns: [
        TalkGuideTurn(
          teacherEn: 'Look at this picture! What is it?',
          teacherZh: '看这张图，它是${w0.zh}，用英语怎么说？',
          targetReply: '${p0.replaceAll('...', '')} ${w0.word}.',
          hintZh: '提示：选择包含 ${w0.zh} 的句子！',
          choices: [
            (label: '${p0.replaceAll('...', '')} ${w0.word}.', emoji: w0.emoji, isCorrect: true),
            (label: '${p0.replaceAll('...', '')} ${w3.word}.', emoji: w3.emoji, isCorrect: false),
          ],
        ),
        TalkGuideTurn(
          teacherEn: 'Awesome! Now tell me about ${w1.zh}.',
          teacherZh: '太棒了！那${w1.zh}呢？',
          targetReply: '${p1.replaceAll('...', '')} ${w1.word}.',
          hintZh: '提示：${w1.zh} 是 ${w1.word} 哦！',
          choices: [
            (label: '${p1.replaceAll('...', '')} ${w1.word}.', emoji: w1.emoji, isCorrect: true),
            (label: 'Good night!', emoji: '🌙', isCorrect: false),
          ],
        ),
        TalkGuideTurn(
          teacherEn: 'Can you point to ${w2.zh}?',
          teacherZh: '你能指出哪个是${w2.zh}吗？',
          targetReply: w2.word,
          hintZh: '选出 ${w2.emoji} 对应的英语！',
          choices: [
            (label: w2.word, emoji: w2.emoji, isCorrect: true),
            (label: w0.word, emoji: w0.emoji, isCorrect: false),
          ],
        ),
        TalkGuideTurn(
          teacherEn: 'Last one! Say ${w3.zh} proudly!',
          teacherZh: '最后一个！自信说出${w3.zh}吧！',
          targetReply: w3.word,
          hintZh: '大声读出 ${w3.word}！',
          choices: [
            (label: w3.word, emoji: w3.emoji, isCorrect: true),
            (label: w1.word, emoji: w1.emoji, isCorrect: false),
          ],
        ),
      ],
      gameKind: gameKind,
      gameTitle: gameTitles[gameKind]!,
      gameRuleZh: gameRules[gameKind]!,
      gameOrderedTokens: [
        for (final w in c.words) (token: w.word, zh: w.zh, emoji: w.emoji),
      ],
    );
  }
}
