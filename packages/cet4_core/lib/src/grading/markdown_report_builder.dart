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

/// The sections and reading subtypes one report covers.
///
/// Strict mock covers the whole paper. Practice mode covers only what the
/// student picked, so an AI prompt never asks for a section that was not
/// attempted. A practice that picks everything grades exactly like a strict
/// mock, mirroring `ExamReducer`'s own fallback for an empty section set.
final class _ReportScope {
  const _ReportScope({
    required this.sections,
    required this.readingSubTypes,
  });

  factory _ReportScope.of(SessionMode mode) {
    final Set<SectionKind> sections = switch (mode) {
      StrictMockMode() => _allSections,
      PracticeMode(:final Set<SectionKind> sections) =>
        sections.isEmpty ? _allSections : sections,
    };
    final Set<ReadingSubType> readingSubTypes = switch (mode) {
      StrictMockMode() => _allReadingSubTypes,
      PracticeMode(:final Set<ReadingSubType> readingSubTypes) =>
        readingSubTypes.isEmpty ? _allReadingSubTypes : readingSubTypes,
    };
    return _ReportScope(sections: sections, readingSubTypes: readingSubTypes);
  }

  static const Set<SectionKind> _allSections = <SectionKind>{
    SectionKind.writing,
    SectionKind.listening,
    SectionKind.reading,
    SectionKind.translation,
  };

  static const Set<ReadingSubType> _allReadingSubTypes = <ReadingSubType>{
    ReadingSubType.cloze,
    ReadingSubType.match,
    ReadingSubType.careful,
  };

  final Set<SectionKind> sections;
  final Set<ReadingSubType> readingSubTypes;

  bool get isFullMock =>
      sections.length == _allSections.length &&
      readingSubTypes.length == _allReadingSubTypes.length;

  bool includes(SectionKind section) => sections.contains(section);

  bool includesReading(ReadingSubType subType) =>
      readingSubTypes.contains(subType);

  bool get hasWriting => includes(SectionKind.writing);

  bool get hasListening => includes(SectionKind.listening);

  bool get hasReading => includes(SectionKind.reading);

  bool get hasTranslation => includes(SectionKind.translation);

  List<SectionKind> get orderedSections => <SectionKind>[
        for (final SectionKind section in SectionKind.values)
          if (includes(section)) section,
      ];

  /// Auto-graded section names in canonical order, for example `听力/阅读`.
  List<String> get autoGradedNames => <String>[
        if (hasListening) '听力',
        if (hasReading) '阅读',
      ];

  /// Sections that only earn a grammar-check reference score.
  List<String> get referenceScoreNames => <String>[
        if (hasWriting) '写作',
        if (hasTranslation) '翻译',
      ];

  /// Practice scope for prose, for example `写作、阅读（选词填空）`.
  String get label => <String>[
        for (final SectionKind section in orderedSections)
          section == SectionKind.reading
              ? '阅读（${_readingSubTypeLabels.join('、')}）'
              : _sectionLabel(section),
      ].join('、');

  List<String> get _readingSubTypeLabels => <String>[
        for (final ReadingSubType subType in ReadingSubType.values)
          if (includesReading(subType)) _readingSubTypeLabel(subType),
      ];
}

String _sectionLabel(SectionKind section) => switch (section) {
      SectionKind.writing => '写作',
      SectionKind.listening => '听力',
      SectionKind.reading => '阅读',
      SectionKind.translation => '翻译',
    };

String _readingSubTypeLabel(ReadingSubType subType) => switch (subType) {
      ReadingSubType.cloze => '选词填空',
      ReadingSubType.match => '段落匹配',
      ReadingSubType.careful => '仔细阅读',
    };

/// Reading answers that carry a standard answer and are in scope.
final class _ReadingTally {
  const _ReadingTally({
    required this.correct,
    required this.graded,
  });

  factory _ReadingTally.of(List<QuestionGradeDetail> details) {
    int correct = 0;
    int graded = 0;
    for (final QuestionGradeDetail detail in details) {
      if (detail.isCorrect == null) {
        continue;
      }
      graded++;
      if (detail.isCorrect!) {
        correct++;
      }
    }
    return _ReadingTally(correct: correct, graded: graded);
  }

  final int correct;
  final int graded;

  int get score710 => graded > 0 ? ((correct / graded) * 248.5).round() : 0;

  String get percentText =>
      graded > 0 ? '${(correct / graded * 100).round()}%' : '-';
}

abstract final class MarkdownReportBuilder {
  /// Bumped whenever the instruction text or the report layout changes, so a
  /// saved prompt names the instruction that produced it. Shown in the footer.
  static const String promptVersion = '1';

  static String build({
    required ExamPaper paper,
    required ExamState state,
    required GradingResult result,
    DateTime? reportDate,
  }) {
    final _ReportScope scope = _ReportScope.of(state.mode);
    final List<QuestionGradeDetail> scopedReading =
        _inScopeReadingDetails(paper, scope, result);
    final _ReadingTally readingTally = _ReadingTally.of(scopedReading);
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
    if (scope.includesReading(ReadingSubType.cloze) && cloze != null) {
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
    if (scope.includesReading(ReadingSubType.match) && match != null) {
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
    if (scope.includesReading(ReadingSubType.careful) && careful != null) {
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
    if (result.hasReadingKey && scopedReading.isNotEmpty) {
      readDetailBuf.write('\n### 答题详情\n');
      final List<QuestionGradeDetail> clozeQs = scopedReading
          .where((QuestionGradeDetail d) =>
              paper.readingQuestionSubType(d.num) == ReadingSubType.cloze)
          .toList();
      final List<QuestionGradeDetail> matchQs = scopedReading
          .where((QuestionGradeDetail d) =>
              paper.readingQuestionSubType(d.num) == ReadingSubType.match)
          .toList();
      final List<QuestionGradeDetail> carefulQs = scopedReading
          .where((QuestionGradeDetail d) =>
              paper.readingQuestionSubType(d.num) == ReadingSubType.careful)
          .toList();
      final List<QuestionGradeDetail> otherQs = scopedReading
          .where((QuestionGradeDetail d) =>
              paper.readingQuestionSubType(d.num) == null)
          .toList();
      if (clozeQs.isNotEmpty) {
        readDetailBuf
            .write('\n**选词填空答题卡:**\n${clozeQs.map(fmtQ).join('\n')}\n');
      }
      if (matchQs.isNotEmpty) {
        readDetailBuf
            .write('\n**段落匹配答题卡:**\n${matchQs.map(fmtQ).join('\n')}\n');
      }
      if (carefulQs.isNotEmpty) {
        readDetailBuf
            .write('\n**仔细阅读答题卡:**\n${carefulQs.map(fmtQ).join('\n')}\n');
      }
      if (otherQs.isNotEmpty) {
        readDetailBuf.write('\n**其他:**\n${otherQs.map(fmtQ).join('\n')}\n');
      }
      readDetailBuf.write(
        '\n### 阅读统计\n- 正确: ${readingTally.correct} / ${readingTally.graded}\n- 正确率: ${readingTally.percentText}\n',
      );
      final Map<ReadingSubType, List<QuestionGradeDetail>> bySubType =
          <ReadingSubType, List<QuestionGradeDetail>>{
        ReadingSubType.cloze: clozeQs,
        ReadingSubType.match: matchQs,
        ReadingSubType.careful: carefulQs,
      };
      for (final ReadingSubType subType in ReadingSubType.values) {
        final _ReadingTally tally = _ReadingTally.of(bySubType[subType]!);
        if (tally.graded == 0) {
          continue;
        }
        readDetailBuf.write(
          '- ${_readingSubTypeLabel(subType)}: ${tally.correct} / ${tally.graded} (${tally.percentText})\n',
        );
      }
    } else if (scopedReading.isNotEmpty) {
      readDetailBuf.write(
        '\n### 答题详情（无标准答案，仅记录你的作答）\n${scopedReading.map(fmtQ).join('\n')}\n',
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

    final String wFence = _mdFence(state.writingDraft);
    final String tFence = _mdFence(state.translationDraft);

    final DateTime d = reportDate ?? DateTime.now();
    final String dateStr = '${d.year}/${d.month}/${d.day}';
    final String paperName = paper.summary.title.isNotEmpty
        ? _escapeMdCell(paper.summary.title)
        : 'PDF 导入';

    final StringBuffer out = StringBuffer()
      ..write(_systemInstruction(scope))
      ..write('# 学生考试数据\n\n')
      ..write('## 基本概况\n')
      ..write(_overviewLines(
        scope: scope,
        result: result,
        state: state,
        dateStr: dateStr,
        paperName: paperName,
      ))
      ..write(result.hasKey
          ? _scoreOverview(scope: scope, result: result, tally: readingTally)
          : _scoreExplanation(scope: scope, result: result));

    if (scope.hasWriting) {
      final String promptText =
          paper.writingPrompt.isNotEmpty ? paper.writingPrompt : '(未识别到写作题目)';
      final String writingBody =
          state.writingDraft.isNotEmpty ? state.writingDraft : '(未作答)';
      out
        ..write('## 写作 (Writing)\n\n')
        ..write('### 题目原文\n$promptText\n\n')
        ..write('### 学生作文全文\n$wFence\n$writingBody\n$wFence\n\n')
        ..write(
          '字数: ${GrammarChecker.countWords(state.writingDraft)} 词（要求 120-180 词）\n\n',
        )
        ..write(_grammarDetectionBlock(result.wErrors, withDistribution: true));
    }

    if (scope.hasListening) {
      out
        ..write('## 听力 (Listening)\n')
        ..write(
          result.hasAudio ? '$listenRawMD\n$listenMD\n' : '听力部分已跳过（未上传音频文件）。\n',
        );
    }

    if (scope.hasReading) {
      out.write('\n## 阅读 (Reading)\n$readSecMD\n$readDetailMD\n\n');
    }

    if (scope.hasTranslation) {
      final String translationPrompt =
          paper.translationZh.isNotEmpty ? paper.translationZh : '(未识别到翻译原文)';
      final String translationBody =
          state.translationDraft.isNotEmpty ? state.translationDraft : '(未作答)';
      out
        ..write('## 翻译 (Translation)\n\n')
        ..write('### 中文原文\n$translationPrompt\n\n')
        ..write('### 学生译文全文\n$tFence\n$translationBody\n$tFence\n\n')
        ..write(
            '字数: ${GrammarChecker.countWords(state.translationDraft)} 词\n\n')
        ..write(_grammarDetectionBlock(result.tErrors));
    }

    out
      ..write('---\n\n')
      ..write(scope.isFullMock
          ? '> 以上数据由 CET-4 全真模拟考试平台 (v1.3.1 · prompt v$promptVersion) 自动生成。请你根据 SYSTEM INSTRUCTION 中的要求，为学生输出一份完整的成绩分析报告。\n'
          : '> 以上数据由 CET-4 全真模拟考试平台 (v1.3.1 · prompt v$promptVersion) 自动生成。请你根据 SYSTEM INSTRUCTION 中的要求，为这次专项练习（${scope.label}）输出一份只覆盖所选题型的分析报告。\n');

    return out.toString();
  }

  static List<QuestionGradeDetail> _inScopeReadingDetails(
    ExamPaper paper,
    _ReportScope scope,
    GradingResult result,
  ) {
    if (scope.isFullMock) {
      return result.rDetails;
    }
    return <QuestionGradeDetail>[
      for (final QuestionGradeDetail detail in result.rDetails)
        if (paper.readingQuestionSubType(detail.num)
            case final ReadingSubType subType
            when scope.includesReading(subType))
          detail,
    ];
  }

  static String _overviewLines({
    required _ReportScope scope,
    required GradingResult result,
    required ExamState state,
    required String dateStr,
    required String paperName,
  }) {
    final List<String> lines = <String>[
      '- 考试日期: $dateStr',
      '- 试卷来源: $paperName',
      if (!scope.isFullMock) '- 练习范围: ${scope.label}',
      '- 是否提供标准答案: ${_keyAvailability(scope, result)}',
      if (scope.hasListening) '- 是否包含听力: ${result.hasAudio ? '是' : '否（跳过）'}',
      '- 各 Section 实际用时: ${_elapsedSummary(scope, state, result)}',
    ];
    return '${lines.join('\n')}\n';
  }

  static String _keyAvailability(_ReportScope scope, GradingResult result) {
    final String autoGraded = scope.autoGradedNames.join('/');
    final String referenceScore = scope.referenceScoreNames.join('和');
    if (result.hasKey) {
      return autoGraded.isEmpty
          ? '是（本次练习只有$referenceScore的语法检测参考分）'
          : '是（$autoGraded可自动判分）';
    }
    return autoGraded.isEmpty
        ? '否（本次练习只有$referenceScore的语法检测参考分）'
        : '否（$autoGraded无法自动判分，写作和翻译仅有语法检测参考分）';
  }

  static String _elapsedSummary(
    _ReportScope scope,
    ExamState state,
    GradingResult result,
  ) {
    final bool anyRecorded = scope.orderedSections.any(
        (SectionKind section) => state.sectionElapsed.containsKey(section));
    if (!anyRecorded) {
      return '未记录各 Section 用时';
    }
    final List<String> parts = <String>[
      if (scope.hasWriting)
        '写作 ${_durationText(_elapsedSec(state, SectionKind.writing))}',
      if (scope.hasListening)
        '听力 ${result.hasAudio ? _durationText(_elapsedSec(state, SectionKind.listening)) : '跳过'}',
      if (scope.hasReading)
        '阅读 ${_durationText(_elapsedSec(state, SectionKind.reading))}',
      if (scope.hasTranslation)
        '翻译 ${_durationText(_elapsedSec(state, SectionKind.translation))}',
    ];
    return parts.join(' / ');
  }

  static String _durationText(int sec) => '${sec ~/ 60} 分 ${sec % 60} 秒';

  static String _scoreOverview({
    required _ReportScope scope,
    required GradingResult result,
    required _ReadingTally tally,
  }) {
    final StringBuffer buf = StringBuffer('\n## 得分总览\n');
    if (scope.isFullMock) {
      final String tier = result.total710 >= 500
          ? '良好'
          : result.total710 >= 425
              ? '通过'
              : '未通过';
      final String noAudioNote =
          result.hasAudio ? '' : '（无听力实得 ${result.rawSubtotal} / 461.5）';
      buf.write(
        '- 总分: ${result.total710} / 710 ($tier，及格线 425)$noAudioNote\n',
      );
    } else {
      buf.write('- 本次为专项练习，不显示 710 总分；以下只列出已练习 Section 的得分\n');
    }
    if (scope.hasWriting) {
      buf.write(
        '- 写作: ${result.w710} / 106.5 (15 分制: ${result.writing15} / 15)\n',
      );
    }
    if (scope.hasListening) {
      buf.write(
        '- 听力: ${result.hasAudio ? '${result.l710} / 248.5 (正确 ${result.lCorrect} / ${result.lTotal})' : '跳过'}\n',
      );
    }
    if (scope.hasReading) {
      buf.write(
        '- 阅读: ${tally.score710} / 248.5 (正确 ${tally.correct} / ${tally.graded})\n',
      );
    }
    if (scope.hasTranslation) {
      buf.write(
        '- 翻译: ${result.t710} / 106.5 (15 分制: ${result.translation15} / 15)\n',
      );
    }
    buf.write('\n');
    return buf.toString();
  }

  static String _scoreExplanation({
    required _ReportScope scope,
    required GradingResult result,
  }) {
    final List<String> autoGraded = scope.autoGradedNames;
    final List<String> referenceScores = scope.referenceScoreNames;
    final StringBuffer buf = StringBuffer('\n## 得分说明\n')..write('未提供标准答案');
    if (autoGraded.isNotEmpty) {
      buf.write('，${autoGraded.join('/')}无法自动判分');
    }
    if (referenceScores.isEmpty) {
      buf.write('，本次练习的作答仅作记录，没有参考分。\n\n');
      return buf.toString();
    }
    buf.write('。以下仅展示${referenceScores.join('和')}的语法检测参考分数。\n');
    if (scope.hasWriting) {
      buf.write('- 写作参考分 (15 分制): ${result.writing15} / 15\n');
    }
    if (scope.hasTranslation) {
      buf.write('- 翻译参考分 (15 分制): ${result.translation15} / 15\n');
    }
    buf.write('\n');
    return buf.toString();
  }

  static String _systemInstruction(_ReportScope scope) {
    final bool hasGrammarPart = scope.hasWriting || scope.hasTranslation;
    int partIndex = 0;
    String heading(String title) => '### ${++partIndex}. $title\n';

    final StringBuffer buf = StringBuffer(_instructionPreamble)
      ..write('${hasGrammarPart ? '五' : '四'}个部分：\n\n')
      ..write(heading('总览分析'))
      ..write(scope.isFullMock
          ? _overviewRequirements
          : _practiceOverviewRequirements(scope))
      ..write(heading('逐题型深度分析'))
      ..write('\n');
    if (scope.hasWriting) {
      buf.write(_writingRequirements);
    }
    if (scope.hasListening) {
      buf
        ..write(scope.isFullMock
            ? '**听力（Listening）（如有）：**\n'
            : '**听力（Listening）：**\n')
        ..write(_listeningRequirements);
    }
    if (scope.hasReading) {
      buf
        ..write('**阅读（Reading）：**\n')
        ..write(scope.includesReading(ReadingSubType.cloze)
            ? _clozeRequirement
            : '')
        ..write(scope.includesReading(ReadingSubType.match)
            ? _matchRequirement
            : '')
        ..write(scope.includesReading(ReadingSubType.careful)
            ? _carefulRequirement
            : '')
        ..write('\n');
    }
    if (scope.hasTranslation) {
      buf.write(_translationRequirements);
    }
    if (hasGrammarPart) {
      buf
        ..write(heading('语法错误分类讲解'))
        ..write(_grammarRequirements(scope));
    }
    buf
      ..write(heading('备考建议'))
      ..write(_adviceRequirements(scope))
      ..write(heading('提分预测'))
      ..write(scope.isFullMock
          ? _forecastRequirements
          : _practiceForecastRequirements)
      ..write('## 输出格式要求\n')
      ..write(_formatRequirements)
      ..write(hasGrammarPart ? _grammarFormatRequirement : '')
      ..write(_formatTailRequirements)
      ..write('## 禁止事项\n')
      ..write(_prohibitionRequirements)
      ..write('\n');
    if (!scope.isFullMock) {
      buf.write('- 本次练习只包含${scope.label}，不要分析、评分或推测未练习的题型\n');
    }
    buf.write('\n---\n\n');
    return buf.toString();
  }

  static String _practiceOverviewRequirements(_ReportScope scope) => '''
- 本次为专项练习，只涉及${scope.label}；不要按 710 总分或 425 及格线评价学生水平，用已练习部分的得分率判断本次练习表现
- 指出已练习题型中得分率最高和最低的项，分析专项强项和短板
- 关注各 Section 的实际用时，判断在所练题型上是否存在时间分配不合理的问题

''';

  static String _grammarRequirements(_ReportScope scope) => '''
- 下面的语法检测表格由程序按固定规则匹配生成，只是候选项：逐条复核，明显不成立的直接删掉，不要当成既成事实写进报告
- 表格里的"未作答"（empty）只说明该篇没有可检测的内容，不是语法错误，不要计入错误分类、不要作为例句
- 将${scope.referenceScoreNames.join('和')}中的语法错误归类统计（冠词 / 主谓一致 / 时态 / 搭配 / 拼写 / Chinglish）
- 每种错误类型至少举 1 个具体例句，格式：**学生原文** → **正确写法**，并简要说明原因
- 某类错误出现 3 次以上，标注为"高频错误"

''';

  static String _adviceRequirements(_ReportScope scope) {
    final List<String> examples = <String>[
      if (scope.hasReading && scope.includesReading(ReadingSubType.cloze))
        _adviceClozeExample,
      if (scope.hasListening) _adviceListeningExample,
    ];
    if (examples.isEmpty) {
      examples.add(_adviceWritingExample);
    }
    return '- 精确到题型和方法的建议，不要泛泛而谈。范例：\n'
        '${examples.join('\n')}\n'
        '- 按优先级排列，最多 5 条。每条标注每天预估时间和预计见效周期\n'
        '\n';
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

  /// One `### 语法检测结果` block for a draft.
  ///
  /// The header counts the rows the checker actually matched. An `empty` row
  /// only says the draft had nothing to check, so it is never counted,
  /// tabulated, or quoted as a grammar error.
  static String _grammarDetectionBlock(
    List<GrammarError> rawErrors, {
    bool withDistribution = false,
  }) {
    final List<GrammarError> errors = <GrammarError>[
      for (final GrammarError error in rawErrors)
        if (error.type != GrammarErrorType.empty) error,
    ];
    final StringBuffer buf = StringBuffer();
    if (errors.isEmpty) {
      buf.write('### 语法检测结果\n');
      buf.write(
          rawErrors.isEmpty ? '未检测到明显语法错误。\n\n' : '未作答：提交内容为空或过短，未进行语法检测。\n\n');
      return buf.toString();
    }
    buf
      ..write('### 语法检测结果 (共 ${errors.length} 处)\n')
      ..write(<String>[
        '| 序号 | 类型 | 说明 |',
        '|------|------|------|',
        for (int i = 0; i < errors.length; i++)
          '| ${i + 1} | ${_escapeMdCell(errors[i].type.key)} | ${_escapeMdCell(errors[i].message)} |',
      ].join('\n'));
    if (withDistribution) {
      final Map<String, int> counts = <String, int>{};
      for (final GrammarError error in errors) {
        counts[error.type.key] = (counts[error.type.key] ?? 0) + 1;
      }
      buf.write('\n\n**错误类型分布:**\n');
      for (final MapEntry<String, int> entry in counts.entries) {
        buf.write('- ${entry.key}: ${entry.value} 处\n');
      }
    }
    buf.write('\n\n');
    return buf.toString();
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

  static const String _instructionPreamble = '''# SYSTEM INSTRUCTION — 请先阅读

## 你的身份

你是一位经验丰富的中国大学英语四级（CET-4）备考辅导专家，已经辅导过上百名学生通过四级。你熟悉四级的评分标准、各题型的命题规律，以及中国学生在英语学习中常见的薄弱环节。

## 你的任务

请基于下方的学生考试数据，生成一份非常详细的成绩分析报告。报告需包含以下''';

  static const String _overviewRequirements = '''
- 根据总分（710分制）判断学生当前水平：425分以下 = 需要重点突破，425-500分 = 有通过基础但需巩固，500分以上 = 争取高分
- 指出得分率最高和最低的题型，分析整体强项和短板
- 关注各 Section 的实际用时，判断是否存在时间分配不合理的问题

''';

  static const String _writingRequirements = '''**写作（Writing）：**
- 对照题目，评价文章是否切题、结构是否完整（开头-主体-结尾）
- 指出最严重的 3-5 个语法或表达问题，按严重程度排列
- 评估词汇和句式多样性：是否过度使用简单句和基础词汇

''';

  static const String _listeningRequirements = '''
- 分析错误是否集中在某个 Section（新闻/长对话/短文）
- 判断主要障碍是语音辨识、词汇量、还是信息加工速度

''';

  static const String _clozeRequirement =
      '- 选词填空：分析错误是否集中在特定词性（动词/名词/形容词/副词），判断是词汇量问题还是语法分析能力不足。题干中已经给出了每个空所在的句子上下文\n';

  static const String _matchRequirement =
      '- 段落匹配：统计错误率，分析错误是否因为对段落主旨理解有偏差，或是被干扰信息误导\n';

  static const String _carefulRequirement =
      '- 仔细阅读：逐题分析错因——是没看懂原文关键句？看懂了但选项理解有偏差？还是纯词汇障碍？对每道错题，具体指出是哪个词、哪个句子没理解对\n';

  static const String _translationRequirements = '''**翻译（Translation）：**
- 对照中文原文，检查是否漏译、错译关键信息点
- 指出最明显的 3-5 处英文表达问题
- 评估是否恰当处理了中文特有的表达方式（如四字格、无主语句等）

''';

  static const String _adviceClozeExample =
      '  - 不要说"多背单词"，要说"针对选词填空高频出错的动词，整理常见动词+介词搭配表，每天背 10 组"';

  static const String _adviceListeningExample =
      '  - 不要说"多练听力"，要说"每天做 1 篇 Section C 短文听写：逐句暂停写出内容，再对照原文纠错"';

  static const String _adviceWritingExample =
      '  - 不要说"多写多练"，要说"每篇作文或译文交稿后挑出 3 处最严重的语法错误，改写一遍并对照原句说明错因"';

  static const String _forecastRequirements = '''
- 如果学生严格按照你的建议复习 1 周（每天 2-3 小时），预测各题型能提多少分
- 给出 1 周后的预期总分范围，以及通过四级的概率

''';

  static const String _practiceForecastRequirements = '''
- 如果学生严格按照你的建议复习 1 周（每天 2-3 小时），预测本次练习涉及的题型能提多少分
- 给出 1 周后这些题型的预期得分区间；本次是专项练习，不预测 710 总分，也不预测通过概率

''';

  static const String _formatRequirements = '''
- 全部用中文输出，关键术语保留英文（如 S-V agreement、Chinglish 等）
- 先总览后分题型，使用清晰的标题层级
''';

  static const String _grammarFormatRequirement =
      '- 每个语法错误纠正格式：学生原文 → 正确写法 + 详细的原因\n';

  static const String _formatTailRequirements = '''
- 建议按优先级从高到低排列
- 语气：直接、专业、像老师对学生的谈话。不要虚假鼓励，不要回避问题

''';

  static const String _prohibitionRequirements = '''
- 不要编造数据中没有的信息
- 不要给出"多听多读多写"这类无法执行的空话
- 不要只批评不给方案——每条批评后面必须跟具体的改进方法
- 不要在分析错题时说"可能是粗心"——永远假设是能力不足导致的错误
- 不要说"你可以的""加油"等没有信息量的鼓励
- 说的语言可以不委婉，但必须专业且有建设性''';
}
