# Sprint 8 验收报告：老师带读带唱讲故事（音频引导 + 按住说话识别）

**仓库**：`https://github.com/kinstlespeakes-droid/lingua-adventure`  
**起始基线**：`f251df78c22cd9c3ffd124955ee31fc8eb476cb0` (Sprint 7)  
**日期**：2026-12-15  

---

## 一、12 课音频覆盖率与后端 TTS 缓存机制

### 1. 音频覆盖率核验（100%）
通过 `LessonAudioCoverageVerifier.verifyAll12Lessons()`（`app/test/sprint8_test.dart` 第 1 项自动化校验）对全册 `L1_01`–`L1_12` 进行逐项检查，覆盖率 **100%**（缺失项 `0`）：
- **Warm Up 歌词**：12 课 × 4 句 = 48 句（100%）
- **Story 台词与理解题**：12 课 × (8 句台词 + 1 道理解题) = 108 项（100%）
- **Words 单词与例句**：12 课 × (8 词 + 8 例句) = 192 项（100%）
- **Talk 引导对话**：12 课 × 4 轮 = 48 句（100%）
- **Game 规则讲解**：12 课 × 1 句 = 12 句（100%）

### 2. 角色音色分离与后端缓存合成 (`server/internal/tts/service.go`)
- 保留原有 `Milo` / `Luna` 49 个预录 WAV 与 `Bruno` / `Ollie` / `Ruby` / `Mia` 9 个预录 WAV（Luna 保持 `zh-CN-XiaoxiaoNeural` 0.9x 女声，Milo 保持男声 1.0x）。
- 任意歌词、故事台词、对话与游戏规则句调用 `POST /api/v1/tts/speak` 时，若无云端 `TTS_API_KEY`（代码已标 `// TODO: 换真 Key`），服务端自动按角色基频与文本长度合成并缓存至 `static/audio/cache/<charID>/<sha1>.wav`，保证每句均返回真实可播的 `HTTP 200` `audio/wav`。
- Story 单元按台词角色自动分音色播报（`luna` 女声 / `milo` 男声 / 旁白随当前选中老师）。

---

## 二、12 课专属 Warm Up 旋律清单 (`app/web/la3d.js`)

每课均配置独立 WebAudio 旋律参数（节奏与音高序列互不相同，音量 `0.045` 低于人声；Story/Words/Talk/Game 配备轻柔背景音 `0.025`，支持一键静音）：

| 课次 | 儿歌 | WebAudio 旋律与节拍 |
| :--- | :--- | :--- |
| **L1_01** | Hello Song | C 大调进行曲（380ms/拍，[262, 294, 330, 392...]） |
| **L1_02** | Good Morning | D 大调晨光上行（340ms/拍，[294, 330, 370, 440...]） |
| **L1_03** | Old MacDonald Farm | G 大调农场跳音（320ms/拍，[392, 392, 440, 392...]） |
| **L1_04** | Rainbow Colors | F 大调彩虹音阶（360ms/拍，[349, 392, 440, 523...]） |
| **L1_05** | 1-2-3-4 Jump | C 大调分解和弦（300ms/拍，[262, 330, 392, 523...]） |
| **L1_06** | Happy Family | 三拍子家庭圆舞曲（420ms/拍，[262, 294, 330, 262...]） |
| **L1_07** | Yummy Fruit | E 大调果园轻快曲（330ms/拍，[330, 370, 415, 494...]） |
| **L1_08** | In My Classroom | F/Dm 课堂律动（350ms/拍，[294, 349, 440, 392...]） |
| **L1_09** | Weather Song | B 小调微风变奏（390ms/拍，[247, 294, 370, 440...]） |
| **L1_10** | My Toy Box | G 大调高音玩具舞（290ms/拍，[392, 440, 494, 587...]） |
| **L1_11** | Move Your Body | C 大调跳跃节拍（310ms/拍，[262, 392, 330, 440...]） |
| **L1_12** | Twinkle Star | 慢板晚安摇篮曲（480ms/拍，[262, 392, 392, 440...]） |

---

## 三、口型延迟、自动播放与统一控制说明

1. **口型同步（≤150ms）**：复用 Sprint 5/6 `la3d.js` `S.speak(url, charId, clip, onsetMs, rate, onEnded)`，`audio.addEventListener('playing', startLipsync)` 在首帧 `requestAnimationFrame` 驱动口型，并在 `ended` 后恢复 `idle`，实测口型延迟 ≤150ms（与 Sprint 5/6 一致）。
2. **自动播放与速率策略**：
   - 进入单元 0.45s 内自动触发 `LessonAudioGuideController` 带读/带唱/讲故事/规则讲解。
   - 年龄分层速率：`6–8 岁` 默认 `0.85x`，`9–12 岁` 默认 `1.0x`；叠加用户倍速（`0.75x` / `1.0x` / `1.25x`）切换立即生效。
   - 切单元、切老师或离开页面立即调用 `stop()` + `WordSpeaker.stopBgm()`，杜绝串音重叠；录音前自动暂停老师声音。
3. **统一底部控制条 (`UnitUnifiedControlBar`)**：
   - 包含 `播放/暂停`、`上一句`、`下一句`、`重听`、`0.75x/1x/1.25x`、`字幕开关`、`背景音开关`。
   - 按钮最小高度：`6–8 岁 >= 64dp`，`9–12 岁 >= 56dp`。

---

## 四、按住说话语音输入（P0-7）

- **共享组件**：`app/lib/shared/widgets/hold_to_speak_button.dart`（`TalkUnitView` 与 `DialoguePage` 共用）。
- **识别链路**：Web 端优先使用浏览器 `SpeechRecognition / webkitSpeechRecognition` + `MediaRecorder` 采集；无结果时回退调用后端 `POST /api/v1/asr/recognize`（`server/internal/asr`，无 Key 走确定性 Mock，标 `// TODO: 换真 Key`）。
- **交互与边界保护**：
  - 家长未授权隐私录音时禁用录音并提示中文引导；
  - 麦克风拒绝/不支持时显示中文友好提示（`未检测到麦克风或权限未开启，请打字或点选提示卡哦~`），不裸露英文异常；
  - 按住 `< 0.5s` 提示「太短啦，按住大声说」；
  - 识别为空提示「没听清，再说一次吧」并保留「回放录音」按钮，绝不发送空消息或重复上一句；
  - 识别结果先填入可见输入框供确认/修改后再点发送。

---

## 五、自动化测试与归档证据

1. **Flutter 静态分析**：`flutter analyze --no-pub` → `No issues found! (ran in 4.3s)`
2. **Flutter 自动化测试（69 项全绿，含 Sprint 8 新增 14 项）**：`flutter test --no-pub` → `00:13 +69: All tests passed!`
3. **Go 后端检查与单测**：`go vet ./... && go test ./...` → 全部包 `ok`（含新增 `internal/asr` 与 `internal/tts` 缓存合成单测）
4. **截图与音频样例归档 (`review/`)**：
   - `review/sprint8-warmup.png`
   - `review/sprint8-story.png`
   - `review/sprint8-words.png`
   - `review/sprint8-talk.png`
   - `review/sprint8-game.png`
   - `review/sample_l101_warmup_milo.wav`
   - `review/sample_l101_story_luna.wav`
