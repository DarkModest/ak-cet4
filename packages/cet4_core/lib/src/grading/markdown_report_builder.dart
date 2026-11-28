import '../model/grading.dart';
import '../model/paper.dart';
import '../model/primitives.dart';
import '../model/session.dart';
import 'grammar_checker.dart';

enum _QuestionKind { listening, cloze, match, careful }

final class _QuestionInfo {
  const _QuestionInfo({
    required this.stem,
    required this.options,
    required this.type,
  });

  final String stem;
  final List<String> options;
  final _QuestionKind type;
}

abstract final class MarkdownReportBuilder {
  static String build({
    required ExamPaper paper,
    required ExamState state,
    required GradingResult result,
    DateTime? reportDate,
  }) {
    final bool isLegacy = paper.isLegacy;
    final String clozeNumPat = isLegacy ? '(3[6-9]|4[0-5])' : '(2[6-9]|3[0-5])';
    final Map<QuestionNum, _QuestionInfo> qMap = <QuestionNum, _QuestionInfo>{};

    for (final ListeningSection ls in paper.listeningSections) {
      for (final McqQuestion q in ls.questions) {
        qMap[q.num] = _QuestionInfo(
          stem: q.stem,
          options: q.options,
          type: _QuestionKind.listening,
        );
      }
    }

    final ClozeSection? cloze = paper.cloze;
    if (cloze != null) {
      final Map<QuestionNum, String> clozeCtx =
          _buildClozeContext(cloze.passage, clozeNumPat);
      for (final QuestionNum num in cloze.blankNums) {
        qMap[num] = _QuestionInfo(
          stem: clozeCtx[num] ?? '第 ${num.value} 空',
          options: const <String>[],
          type: _QuestionKind.cloze,
        );
      }
    }

    final MatchSection? match = paper.match;
    if (match != null) {
      for (final MatchStatement st in match.statements) {
        qMap[st.num] = _QuestionInfo(
          stem: st.stem,
          options: const <String>[],
          type: _QuestionKind.match,
        );
      }
    }

    final CarefulSection? careful = paper.careful;
    if (careful != null) {
      for (final CarefulPassage passage in careful.passages) {
        for (final McqQuestion q in passage.questions) {
          qMap[q.num] = _QuestionInfo(
            stem: q.stem,
            options: q.options,
            type: _QuestionKind.careful,
          );
        }
      }
    }

    String fmtQ(QuestionGradeDetail d) {
      final _QuestionInfo? qi = qMap[d.num];
      final List<String> lines = <String>[];
      if (qi != null && qi.stem.isNotEmpty && qi.type == _QuestionKind.cloze) {
        final RegExp blankRe = RegExp(
          '(?<!\\d)(?:\\[${d.num.value}\\]|\\(${d.num.value}\\)|${d.num.value})(?!\\d)',
        );
        final String ctx = qi.stem.replaceAll(blankRe, '___');
        lines.add('Q${d.num.value}. $ctx');
      } else if (qi != null && qi.stem.isNotEmpty) {
        lines.add('Q${d.num.value}. ${qi.stem}');
      } else {
        lines.add('Q${d.num.value}.');
      }
      if (qi != null && qi.options.isNotEmpty) {
        final String opts = <String>[
          for (int i = 0; i < qi.options.length; i++)
            '${String.fromCharCode(65 + i)}) ${qi.options[i]}',
        ].join('  ');
        lines.add('    $opts');
      }
      final String status = d.isCorrect == true
          ? '✓'
          : d.isCorrect == false
              ? '✗'
              : '?';
      final String userStr = d.userAnswer.isNotEmpty ? d.userAnswer : '(空)';
      final String correctStr =
          d.correctAnswer.isNotEmpty ? d.correctAnswer : '无';
      lines.add('    学生: $userStr | 正确: $correctStr | $status');
      return lines.join('\n');
    }

    final StringBuffer readSecBuf = StringBuffer();
    if (cloze != null) {
      readSecBuf
        ..write('\n### 选词填空 (Section A)\n')
        ..write('\n**原文（含空）:**\n${cloze.passage}\n');
      if (cloze.wordBank.isNotEmpty) {
        final String bankText = cloze.wordBank
            .map((ClozeWordItem b) => '${b.letter}) ${b.word}')
            .join('  ');
        readSecBuf.write('\n**备选词（15选10）:** $bankText\n');
      }
    }
    if (match != null) {
      final String parasText = match.paragraphs
          .map((MatchParagraph p) => '${p.letter}) ${p.text}')
          .join('\n');
      final String stmtsText = match.statements
          .map((MatchStatement q) => 'Q${q.num.value}. ${q.stem}')
          .join('\n');
      readSecBuf
        ..write('\n### 段落匹配 (Section B)\n')
        ..write('\n**段落:**\n$parasText\n')
        ..write('\n**题干:**\n$stmtsText\n');
    }
    if (careful != null) {
      final String passageText = careful.passages
          .map((CarefulPassage p) => p.prose)
          .where((String s) => s.isNotEmpty)
          .join('\n\n');
      readSecBuf
        ..write('\n### 仔细阅读 (Section C)\n')
        ..write('\n**原文:**\n$passageText\n');
    }
    final String readSecMD = readSecBuf.toString();

    final StringBuffer readDetailBuf = StringBuffer();
    if (result.hasReadingKey && result.rDetails.isNotEmpty) {
      readDetailBuf.write('\n### 答题详情\n');
      final List<QuestionGradeDetail> clozeQs = result.rDetails
          .where((QuestionGradeDetail d) =>
              qMap[d.num]?.type == _QuestionKind.cloze)
          .toList();
      final List<QuestionGradeDetail> matchQs = result.rDetails
          .where((QuestionGradeDetail d) =>
              qMap[d.num]?.type == _QuestionKind.match)
          .toList();
      final List<QuestionGradeDetail> carefulQs = result.rDetails
          .where((QuestionGradeDetail d) =>
              qMap[d.num]?.type == _QuestionKind.careful)
          .toList();
      final List<QuestionGradeDetail> otherQs = result.rDetails
          .where((QuestionGradeDetail d) => !qMap.containsKey(d.num))
          .toList();
      if (clozeQs.isNotEmpty) {
        readDetailBuf.write('\n**选词填空答题卡:**\n${clozeQs.map(fmtQ).join('\n')}\n');
      }
      if (matchQs.isNotEmpty) {
        readDetailBuf.write('\n**段落匹配答题卡:**\n${matchQs.map(fmtQ).join('\n')}\n');
      }
      if (carefulQs.isNotEmpty) {
        readDetailBuf
            .write('\n**仔细阅读答题卡:**\n${carefulQs.map(fmtQ).join('\n')}\n');
      }
      if (otherQs.isNotEmpty) {
        readDetailBuf.write('\n**其他:**\n${otherQs.map(fmtQ).join('\n')}\n');
      }
      final String rPct = result.rTotal > 0
          ? '${(result.rCorrect / result.rTotal * 100).round()}%'
          : '-';
      readDetailBuf.write(
        '\n### 阅读统计\n- 正确: ${result.rCorrect} / ${result.rTotal}\n- 正确率: $rPct\n',
      );
    } else if (result.rDetails.isNotEmpty) {
      readDetailBuf.write(
        '\n### 答题详情（无标准答案，仅记录你的作答）\n${result.rDetails.map(fmtQ).join('\n')}\n',
      );
    }
    final String readDetailMD = readDetailBuf.toString();

    final StringBuffer listenRawBuf = StringBuffer();
    if (result.hasAudio && paper.listeningSections.isNotEmpty) {
      listenRawBuf.write(
        '\n### 听力题目原文\n（注：以下为试卷上的听力题目文字，非音频逐字稿。实际听力音频的逐字稿不包含在 PDF 中。）\n',
      );
      for (final ListeningSection ls in paper.listeningSections) {
        listenRawBuf.write('\n**${ls.name}**\n${ls.rawText}\n');
      }
    }
    final String listenRawMD = listenRawBuf.toString();

    final StringBuffer listenBuf = StringBuffer();
    if (result.hasAudio && result.hasListeningKey) {
      final String lPct = result.lTotal > 0
          ? '${(result.lCorrect / result.lTotal * 100).round()}%'
          : '-';
      listenBuf.write(
        '\n### 答题详情\n${result.lDetails.map(fmtQ).join('\n')}\n\n### 听力统计\n- 正确: ${result.lCorrect} / ${result.lTotal}\n- 正确率: $lPct\n',
      );
    } else if (result.hasAudio) {
      listenBuf.write(
        '\n### 答题详情（无标准答案，仅记录你的作答）\n${result.lDetails.map(fmtQ).join('\n')}\n',
      );
    }
    final String listenMD = listenBuf.toString();

    final String wErrDetail = _buildWritingErrorDetail(result.wErrors);
    final String tErrDetail = _buildErrorTable(result.tErrors);

    final String wFence = _mdFence(state.writingDraft);
    final String tFence = _mdFence(state.translationDraft);

    final DateTime d = reportDate ?? DateTime.now();
    final String dateStr = '${d.year}/${d.month}/${d.day}';
    final String paperName = paper.summary.title.isNotEmpty
        ? _escapeMdCell(paper.summary.title)
        : 'PDF 导入';

    final int wSec = _elapsedSec(state, SectionKind.writing);
    final int lSec = _elapsedSec(state, SectionKind.listening);
    final int rSec = _elapsedSec(state, SectionKind.reading);
    final int tSec = _elapsedSec(state, SectionKind.translation);
    final String lElapsedStr =
        result.hasAudio ? '${lSec ~/ 60} 分 ${lSec % 60} 秒' : '跳过';

    final StringBuffer out = StringBuffer()
      ..write(_systemInstruction)
      ..write('# 学生考试数据\n\n')
      ..write('## 基本概况\n')
      ..write('- 考试日期: $dateStr\n')
      ..write('- 试卷来源: $paperName\n')
      ..write(
        '- 是否提供标准答案: ${result.hasKey ? '是（听力/阅读可自动判分）' : '否（听力/阅读无法自动判分，写作和翻译仅有语法检测参考分）'}\n',
      )
      ..write('- 是否包含听力: ${result.hasAudio ? '是' : '否（跳过）'}\n')
      ..write(
        '- 各 Section 实际用时: 写作 ${wSec ~/ 60} 分 ${wSec % 60} 秒 / 听力 $lElapsedStr / 阅读 ${rSec ~/ 60} 分 ${rSec % 60} 秒 / 翻译 ${tSec ~/ 60} 分 ${tSec % 60} 秒\n',
      );

    if (result.hasKey) {
      final String tier = result.total710 >= 500
          ? '良好'
          : result.total710 >= 425
              ? '通过'
              : '未通过';
      final String noAudioNote =
          result.hasAudio ? '' : '（无听力实得 ${result.rawSubtotal} / 461.5）';
      final String listenScoreStr = result.hasAudio
          ? '${result.l710} / 248.5 (正确 ${result.lCorrect} / ${result.lTotal})'
          : '跳过';
      out
        ..write('\n## 得分总览\n')
        ..write('- 总分: ${result.total710} / 710 ($tier，及格线 425)$noAudioNote\n')
        ..write('- 写作: ${result.w710} / 106.5 (15 分制: ${result.writing15} / 15)\n')
        ..write('- 听力: $listenScoreStr\n')
        ..write(
          '- 阅读: ${result.r710} / 248.5 (正确 ${result.rCorrect} / ${result.rTotal})\n',
        )
        ..write(
          '- 翻译: ${result.t710} / 106.5 (15 分制: ${result.translation15} / 15)\n\n',
        );
    } else {
      out
        ..write('\n## 得分说明\n')
        ..write('未提供标准答案，听力/阅读无法自动判分。以下仅展示写作和翻译的语法检测参考分数。\n')
        ..write('- 写作参考分 (15 分制): ${result.writing15} / 15\n')
        ..write('- 翻译参考分 (15 分制): ${result.translation15} / 15\n\n');
    }

    final String promptText = paper.writingPrompt.isNotEmpty
        ? paper.writingPrompt
        : '(未识别到写作题目)';
    final String writingBody =
        state.writingDraft.isNotEmpty ? state.writingDraft : '(未作答)';
    final String translationPrompt =
        paper.translationZh.isNotEmpty ? paper.translationZh : '(未识别到翻译原文)';
    final String translationBody =
        state.translationDraft.isNotEmpty ? state.translationDraft : '(未作答)';

    out
      ..write('## 写作 (Writing)\n\n')
      ..write('### 题目原文\n$promptText\n\n')
      ..write('### 学生作文全文\n$wFence\n$writingBody\n$wFence\n\n')
      ..write(
        '字数: ${GrammarChecker.countWords(state.writingDraft)} 词（要求 120-180 词）\n\n',
      )
      ..write('### 语法检测结果 (共 ${result.wErrors.length} 处)\n$wErrDetail\n\n')
      ..write('## 听力 (Listening)\n')
      ..write(
        result.hasAudio
            ? '$listenRawMD\n$listenMD\n'
            : '听力部分已跳过（未上传音频文件）。\n',
      )
      ..write('\n## 阅读 (Reading)\n$readSecMD\n$readDetailMD\n\n')
      ..write('## 翻译 (Translation)\n\n')
      ..write('### 中文原文\n$translationPrompt\n\n')
      ..write('### 学生译文全文\n$tFence\n$translationBody\n$tFence\n\n')
      ..write('字数: ${GrammarChecker.countWords(state.translationDraft)} 词\n\n')
      ..write('### 语法检测结果 (共 ${result.tErrors.length} 处)\n$tErrDetail\n\n')
      ..write('---\n\n')
      ..write(
        '> 以上数据由 CET-4 全真模拟考试平台 (v1.3.1) 自动生成。请你根据 SYSTEM INSTRUCTION 中的要求，为学生输出一份完整的成绩分析报告。\n',
      );

    return out.toString();
  }

  static Map<QuestionNum, String> _buildClozeContext(
    String passage,
    String clozeNumPat,
  ) {
    final Map<QuestionNum, String> ctx = <QuestionNum, String>{};
    if (passage.isEmpty) {
      return ctx;
    }
    final List<String> sents = passage.split(RegExp(r'(?<=[.!?])\s+'));
    final RegExp delimitedRe = RegExp(
      '(?<!\\d)(?:\\[$clozeNumPat\\]|\\($clozeNumPat\\))(?!\\d)',
    );
    for (final String s in sents) {
      for (final RegExpMatch m in delimitedRe.allMatches(s)) {
        final String? numStr = m.group(1) ?? m.group(2);
        final int? n = numStr == null ? null : int.tryParse(numStr);
        if (n != null) {
          ctx.putIfAbsent(QuestionNum(n), s.trim);
        }
      }
    }
    final RegExp bareRe = RegExp(
      '(^|[^\\d])$clozeNumPat(?!\\d|(?:st|nd|rd|th|s)\\b)',
      caseSensitive: false,
    );
    for (final String s in sents) {
      for (final RegExpMatch m in bareRe.allMatches(s)) {
        final int? n = int.tryParse(m.group(2)!);
        if (n != null) {
          ctx.putIfAbsent(QuestionNum(n), s.trim);
        }
      }
    }
    return ctx;
  }

  static String _buildWritingErrorDetail(List<GrammarError> errors) {
    if (errors.isEmpty) {
      return '未检测到明显语法错误。';
    }
    final StringBuffer buf = StringBuffer(_buildErrorTable(errors));
    final Map<String, int> counts = <String, int>{};
    for (final GrammarError e in errors) {
      counts[e.type.key] = (counts[e.type.key] ?? 0) + 1;
    }
    buf.write('\n\n**错误类型分布:**\n');
    for (final MapEntry<String, int> entry in counts.entries) {
      buf.write('- ${entry.key}: ${entry.value} 处\n');
    }
    return buf.toString();
  }

  static String _buildErrorTable(List<GrammarError> errors) {
    if (errors.isEmpty) {
      return '未检测到明显语法错误。';
    }
    final List<String> rows = <String>[
      '| 序号 | 类型 | 说明 |',
      '|------|------|------|',
      for (int i = 0; i < errors.length; i++)
        '| ${i + 1} | ${_escapeMdCell(errors[i].type.key)} | ${_escapeMdCell(errors[i].message)} |',
    ];
    return rows.join('\n');
  }

  static int _elapsedSec(ExamState state, SectionKind kind) =>
      (state.sectionElapsed[kind]?.value ?? 0) ~/ 1000;

  static String _mdFence(String text) {
    String fence = '```';
    while (text.contains(fence)) {
      fence += '`';
    }
    return fence;
  }

  static String _escapeMdCell(String s) =>
      s.replaceAll('|', r'\|').replaceAll(RegExp(r'\r?\n'), ' ');

  static const String _systemInstruction = '''# SYSTEM INSTRUCTION — 请先阅读

## 你的身份

你是一位经验丰富的中国大学英语四级（CET-4）备考辅导专家，已经辅导过上百名学生通过四级。你熟悉四级的评分标准、各题型的命题规律，以及中国学生在英语学习中常见的薄弱环节。

## 你的任务

请基于下方的学生考试数据，生成一份非常详细的成绩分析报告。报告需包含以下五个部分：

### 1. 总览分析
- 根据总分（710分制）判断学生当前水平：425分以下 = 需要重点突破，425-500分 = 有通过基础但需巩固，500分以上 = 争取高分
- 指出得分率最高和最低的题型，分析整体强项和短板
- 关注各 Section 的实际用时，判断是否存在时间分配不合理的问题

### 2. 逐题型深度分析

**写作（Writing）：**
- 对照题目，评价文章是否切题、结构是否完整（开头-主体-结尾）
- 指出最严重的 3-5 个语法或表达问题，按严重程度排列
- 评估词汇和句式多样性：是否过度使用简单句和基础词汇

**翻译（Translation）：**
- 对照中文原文，检查是否漏译、错译关键信息点
- 指出最明显的 3-5 处英文表达问题
- 评估是否恰当处理了中文特有的表达方式（如四字格、无主语句等）

**阅读（Reading）：**
- 选词填空：分析错误是否集中在特定词性（动词/名词/形容词/副词），判断是词汇量问题还是语法分析能力不足。题干中已经给出了每个空所在的句子上下文
- 段落匹配：统计错误率，分析错误是否因为对段落主旨理解有偏差，或是被干扰信息误导
- 仔细阅读：逐题分析错因——是没看懂原文关键句？看懂了但选项理解有偏差？还是纯词汇障碍？对每道错题，具体指出是哪个词、哪个句子没理解对

**听力（Listening）（如有）：**
- 分析错误是否集中在某个 Section（新闻/长对话/短文）
- 判断主要障碍是语音辨识、词汇量、还是信息加工速度

### 3. 语法错误分类讲解
- 将写作和翻译中的语法错误归类统计（冠词 / 主谓一致 / 时态 / 搭配 / 拼写 / Chinglish）
- 每种错误类型至少举 1 个具体例句，格式：**学生原文** → **正确写法**，并简要说明原因
- 某类错误出现 3 次以上，标注为"高频错误"

### 4. 备考建议
- 精确到题型和方法的建议，不要泛泛而谈。范例：
  - 不要说"多背单词"，要说"针对选词填空高频出错的动词，整理常见动词+介词搭配表，每天背 10 组"
  - 不要说"多练听力"，要说"每天做 1 篇 Section C 短文听写：逐句暂停写出内容，再对照原文纠错"
- 按优先级排列，最多 5 条。每条标注每天预估时间和预计见效周期

### 5. 提分预测
- 如果学生严格按照你的建议复习 1 周（每天 2-3 小时），预测各题型能提多少分
- 给出 1 周后的预期总分范围，以及通过四级的概率

## 输出格式要求
- 全部用中文输出，关键术语保留英文（如 S-V agreement、Chinglish 等）
- 先总览后分题型，使用清晰的标题层级
- 每个语法错误纠正格式：学生原文 → 正确写法 + 详细的原因
- 建议按优先级从高到低排列
- 语气：直接、专业、像老师对学生的谈话。不要虚假鼓励，不要回避问题

## 禁止事项
- 不要编造数据中没有的信息
- 不要给出"多听多读多写"这类无法执行的空话
- 不要只批评不给方案——每条批评后面必须跟具体的改进方法
- 不要在分析错题时说"可能是粗心"——永远假设是能力不足导致的错误
- 不要说"你可以的""加油"等没有信息量的鼓励
- 说的语言可以不委婉，但必须专业且有建设性

---

''';
}
