# AK-CET4

AK-CET4 已从单文件网页工具重构为基于 Dart 与 Flutter 的跨平台原生大学英语四级模拟考试应用。当前工程覆盖 Windows、macOS、Linux、Android、iOS 与 iPadOS。仓库同时原样保留 v1.3.1 单文件网页版 `ak-cet4.html` 与原始可搜索真题集 `cet4-papers/`。

## 项目概览

工程采用领域核心与多端壳层分离的结构。

- `packages/cet4_core` 为纯 Dart 领域核心，不依赖 Flutter 与平台接口。内部包含题库解析、考试状态机 `ExamReducer`、710 分制评分器 `ExamGrader`、6 类语法检测器 `GrammarChecker` 与 Markdown 报告生成器 `MarkdownReportBuilder`。
- `apps/ak_cet4` 为 Flutter 原生应用。应用集成了 `material_ui` 界面组件、Drift SQLite 本地持久化、B 站音频流拉取器 `BiliAudioFetcher`、`media_kit` 音频播放器与原生文件导出适配层。
- `papers/` 保存 70 份经过严格格式校验的规范 `.txt` 真题文本及索引 `papers/papers_index.json`。同步脚本会将其镜像至 `apps/ak_cet4/assets/papers/` 并打入安装包。
- `ak-cet4.html` 为 v1.3.1 单文件纯前端基线版本，保留在仓库根目录供离线浏览器直接使用。
- `cet4-papers/` 收录 92 份可搜索真题 PDF，仅供个人本地导入 `ak-cet4.html` 或核对原文，不打入 Flutter 安装包。

## 题库与模式

应用内置 `2016.06` 至 `2026.06` 共 24 个考次、70 份规范 `.txt` 真题。当前语料均已通过严格模式检验且保持 0 错误，zip 压缩后体积为 610,373 bytes（0.582 MB，见 [proofread_report.md](papers/proofread_report.md)）。`2014` 至 `2015` 早期旧题型考次尚未纳入当前内置语料，原始 PDF 仍保留在 `cet4-papers/` 中。

应用提供全真模考与自由练习两种作答模式，并配套本地存储、评分分析与音频能力。

- **全真模考（`StrictMockMode`）**。按真实考场顺序推进写作、听力、阅读与翻译四节。各节严格倒计时，写作 30 分钟、听力 25 分钟、阅读 40 分钟、翻译 30 分钟。单节超时自动提交并切入下一节，已提交章节不可回退修改。
- **自由练习（`PracticeMode`）**。支持自选作答科目与阅读子题型（选词填空 `Cloze`、段落匹配 `Match`、仔细阅读 `Careful`），可切换正计时或倒计时，并可开启即时核对答案。
- **断点续考与错题本**。通过 Drift SQLite 持久化当前作答快照、历史成绩与错题记录。应用意外退出后重新打开试卷库时，顶部会提示一键恢复未完成场次；错题按题目去重沉淀至错题本并支持标记已掌握。
- **710 评分、语法检测与报告导出**。交卷后按 710 分制自动核算总分与各单项分，客观题逐题对照答案，写作与翻译自动运行 6 类基础语法规则检测（冠词、主谓一致、固定搭配、常见拼写、中式英语、时态，并在内容为空或词数过少时给出空卷提示）。成绩页支持导出 `.md` 文件或一键复制含 AI 复盘提示词的 Markdown 报告。
- **听力音频**。支持通过 `file_selector` 选择本地 `.mp3`、`.m4a`、`.aac`、`.wav`、`.ogg`、`.flac` 音频，也支持从内置 B 站分 P 映射自动拉取音频。`BiliAudioFetcher` 采用 `tier1_playinfo`、`tier2_desktop_html`、`tier3_mobile_html` 三级解析并自动回退 `backupUrl`，配合 `.part` 临时文件与 HTTP Range 断点续传缓存至本地，交由 `media_kit` 播放与倍速控制。

## 响应式断点与主题

应用内置日光纸面（`AkCet4Tokens.light`，页面底色 `#F4F6F9`）与夜间护眼（`AkCet4Tokens.dark`，页面底色 `#0F172A`）两套主题，正文采用 `Newsreader` 字体，界面采用 `PlusJakartaSans` 字体，并支持 `A-` / `A+` 字号缩放。界面布局根据视口宽度自动切换桌面、平板与手机形态。

| 界面区域 | 宽度断点 | 布局行为 |
|---|---|---|
| 试卷库网格 | `>= 1040 dp` / `>= 620 dp` / `< 620 dp` | 分别以 3 列、2 列、1 列展示试卷卡片，顶栏在 `>= 780 dp` 时单行排列 |
| 写作与翻译区 | `>= 900 dp` / `< 900 dp` | 宽屏采用左题右写双栏，窄屏切换为上下分栏 |
| 阅读工作区 | `>= 1024 dp` / `768` 至 `1023 dp` / `< 768 dp` | 分别采用 `58:42` 桌面双栏、`52:48` 平板双栏与手机端上下分栏 |
| 段落匹配吸顶条 | `<= 900 dp` | 在段落原文区上方固定显示当前选中的题干摘要与前后切题按钮 |
| 考试顶部栏 | `<= 900 dp` | 从单行宽栏切换为双行紧凑栏 |
| 考试底部栏 | `>= 720 dp` / `< 720 dp` | 宽屏展示内联题号条，窄屏收起为弹窗跳题并保持 44 dp 最小触控高度 |

## 键盘快捷键速查表

在考试作答界面（[exam_shortcuts.dart](apps/ak_cet4/lib/ui/keyboard/exam_shortcuts.dart)），键盘快捷键可加速客观题作答与切题操作。

| 按键 | 适用范围 | 触发动作 |
|---|---|---|
| `A` 至 `O`、`Q` | 听力与阅读作答 | 选中对应选项或段落字母；听力和仔细阅读仅 `A` 至 `D` 有效，选词与匹配按当卷选项范围生效 |
| `1` 至 `4` | 听力与阅读作答 | 等同于选中选项 `A` 至 `D` |
| `M` | 听力与阅读作答 | 当前题型存在选项 `M` 时选中 `M`，否则切换当前题星标 |
| `P` | 作答中或暂停遮罩 | 在阅读段落匹配且存在 `P` 段时选中 `P`，其余情况切换暂停遮罩 |
| `Shift+P` | 作答中或暂停遮罩 | 强制切换暂停遮罩，在有 `P` 段的匹配题中也不触发选 `P` |
| `Shift+A` 至 `Shift+D` | 听力与阅读作答 | 切换当前题对应选项 `A` 至 `D` 的排除划线状态 |
| `Shift+1` 至 `Shift+4` | 听力与阅读作答 | 同 `Shift+A` 至 `Shift+D`，切换选项 `A` 至 `D` 的排除状态 |
| `Shift+F` | 听力与阅读作答 | 切换当前题目星标 |
| `Backspace` / `Delete` | 听力与阅读作答 | 清除当前题目已选答案 |
| `ArrowLeft` / `ArrowUp` | 听力与阅读作答 | 跳转至上一题 |
| `ArrowRight` / `ArrowDown` / `Enter` | 听力与阅读作答 | 跳转至下一题（含小键盘 `Enter`） |
| `Ctrl+1` 至 `Ctrl+4` | 任意作答阶段 | 切换至写作（1）、听力（2）、阅读（3）、翻译（4） |
| `Ctrl+Enter` | 任意作答阶段 | 提交当前作答或当前科目 |

当写作输入框、翻译输入框或本地路径输入框等可编辑文本控件处于获焦状态时，所有单键选项、排除、清除、切题与 `P` / `Shift+P` / `Shift+F` 快捷键均会自动屏蔽，避免打字时误触。`Ctrl+1` 至 `Ctrl+4` 与 `Ctrl+Enter` 仍可在作答态使用。

## 本地开发与验证命令

以下所有命令均在仓库根目录或对应子包目录执行。中国大陆网络环境可在运行 Dart 或 Flutter 命令前设置环境变量 `FLUTTER_STORAGE_BASE_URL=https://mirrors.cloud.tencent.com/flutter` 与 `PUB_HOSTED_URL=https://mirrors.tuna.tsinghua.edu.cn/dart-pub`。

### 语料校验与资产同步

```bash
python tools/paper-pipeline/validate_corpus.py --strict
python tools/sync_assets.py --check
```

若修改了 `papers/` 下的真题文本或索引，可执行不带 `--check` 的 `python tools/sync_assets.py` 将改动同步至 `apps/ak_cet4/assets/papers/`。macOS 与 Linux 默认若无 `python` 别名可改用 `python3`。

### Dart 核心包与 Flutter 应用测试

```bash
cd packages/cet4_core
dart analyze
dart test
```

```bash
cd apps/ak_cet4
flutter pub get
flutter analyze
flutter test
```

### B 站音频拉取与播放验证

```bash
cd apps/ak_cet4
flutter test tool/verify_bili_playback.dart
```

该测试会在线解析默认测试分 P（可通过环境变量 `BILI_BVID`、`BILI_PAGE`、`LIBMPV_PATH`、`KEEP_AUDIO=1` 覆盖；Windows 无原生构建目录时需通过 `LIBMPV_PATH` 指向 `libmpv-2.dll`），校验下载文件头并验证 `media_kit` 的跳转与倍速播放。

### TLC 状态机形式化验证

`ExamReducer` 状态机的 TLA+ 规格位于 [.agents/skills/verify-exam-engine/model/ExamReducer.tla](.agents/skills/verify-exam-engine/model/ExamReducer.tla) 与 [ExamReducer.cfg](.agents/skills/verify-exam-engine/model/ExamReducer.cfg)。在受限配置下，TLC 已穷举校验 100,447 个生成状态与 20,700 个去重状态（搜索深度 11），8 项状态不变量全部通过，完整输出收据保存在 [tlc.out](.agents/skills/verify-exam-engine/receipts/tlc.out)。本地需安装 Java 11 及以上版本与 `tla2tools.jar`。

```bash
java -XX:+UseParallelGC -cp <path-to-tla2tools.jar> tlc2.TLC -config .agents/skills/verify-exam-engine/model/ExamReducer.cfg .agents/skills/verify-exam-engine/model/ExamReducer.tla
cd packages/cet4_core
dart test test/engine_test.dart
```

### 五端本地构建与 TestFlight CI 说明

在 `apps/ak_cet4` 目录下，可针对五端目标执行对应构建命令。

```bash
cd apps/ak_cet4
flutter build windows
flutter build macos
flutter build linux
flutter build apk
flutter build ipa
```

Android 如需发布包可将 `flutter build apk` 替换为 `flutter build appbundle`。

iOS 与 iPadOS 发布了自动化工作流 [.github/workflows/ios-testflight.yml](.github/workflows/ios-testflight.yml)。该工作流在推送 `v*` 标签或手动触发 `workflow_dispatch` 时运行于 `macos-latest`，先校验语料与执行核心包及应用测试，再打包 Release IPA 并上传至 TestFlight（Bundle ID 为 `io.github.darkmodest.akCet4`）。触发前需在仓库配置以下 GitHub Secrets。

| Secret 名称 | 是否必填 | 说明 |
|---|---|---|
| `IOS_BUILD_CERTIFICATE_BASE64` | 必填 | Base64 编码的 Apple Distribution `.p12` 证书 |
| `IOS_P12_PASSWORD` | 必填 | `.p12` 证书保护密码 |
| `IOS_PROVISIONING_PROFILE_BASE64` | 必填 | Base64 编码的 App Store `.mobileprovision` 描述文件 |
| `KEYCHAIN_PASSWORD` | 必填 | macOS 临时构建钥匙串密码 |
| `IOS_TEAM_ID` | 必填 | Apple Developer 10 位 Team ID |
| `APP_STORE_CONNECT_API_KEY_ID` | 必填 | App Store Connect API Key ID |
| `APP_STORE_CONNECT_API_ISSUER_ID` | 必填 | App Store Connect API Issuer ID |
| `APP_STORE_CONNECT_API_KEY_P8` | 必填 | App Store Connect API `.p8` 私钥 PEM 原文或 Base64 |
| `IOS_PROVISIONING_PROFILE_SPECIFIER` | 可选 | 描述文件名称或 UUID，缺省时从 `.mobileprovision` 的 `Name` 字段提取 |

## 参考基线与许可协议

### 单文件 HTML 版与原始 PDF 题库

- **单文件网页版。** 在线地址为 <https://darkmodest.github.io/ak-cet4/ak-cet4.html>，也可下载 [`ak-cet4.html`](ak-cet4.html) 后用现代浏览器本地打开。该文件已内联 PDF.js、docx、worker 与中文字体 CMap，本地 PDF 解析离线可用，仅使用 B 站在线听力时需要联网。
- **可搜索真题 PDF。** [`cet4-papers/`](cet4-papers/) 收录了整理自 `CET46-Resources` 的 92 份可搜索四级真题 PDF。处理清单见 [`cet4-papers/manifest.json`](cet4-papers/manifest.json)，说明见 [`cet4-papers/README.md`](cet4-papers/README.md)，校验结果见 [`cet4-papers/VALIDATION.md`](cet4-papers/VALIDATION.md)。该目录不参与 Flutter 安装包构建。

### 版权与许可协议

代码部分以 [MIT](LICENSE) 协议开源。`cet4-papers/` 与 `papers/` 中的真题试卷内容版权归原出版方所有，仅供个人学习与备考使用，不属于本项目的 MIT 授权范围。
