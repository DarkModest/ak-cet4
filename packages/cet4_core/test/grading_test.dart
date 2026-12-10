import 'dart:convert';
import 'dart:io';

import 'package:cet4_core/src/grading/grading.dart';
import 'package:cet4_core/src/model/models.dart';
import 'package:test/test.dart';

Map<String, dynamic> _loadBaselineResults() {
  final File fromPackage = File('test/baseline_results.json');
  if (fromPackage.existsSync()) {
    return jsonDecode(fromPackage.readAsStringSync()) as Map<String, dynamic>;
  }
  final File fromRoot = File('packages/cet4_core/test/baseline_results.json');
  if (fromRoot.existsSync()) {
    return jsonDecode(fromRoot.readAsStringSync()) as Map<String, dynamic>;
  }
  throw StateError(
    'Unable to locate baseline_results.json from ${Directory.current.path}',
  );
}

ExamPaper _buildFixturePaper() {
  final List<McqQuestion> listeningQuestions = <McqQuestion>[
    for (int i = 1; i <= 25; i++)
      McqQuestion(
        num: QuestionNum(i),
        stem: 'Listening question $i?',
        options: const <String>['Opt A', 'Opt B', 'Opt C', 'Opt D'],
      ),
  ];

  final Map<QuestionNum, String> listeningKeys = <QuestionNum, String>{
    for (int i = 1; i <= 25; i++) QuestionNum(i): 'A',
  };

  final Map<QuestionNum, String> readingKeys = <QuestionNum, String>{
    for (int i = 26; i <= 55; i++) QuestionNum(i): i == 26 ? 'B' : 'A',
  };

  return ExamPaper(
    summary: const PaperSummary(
      id: PaperId('cet4_2026_06_1'),
      title: '2026年6月四级真题第1套',
      session: '2026.06',
      setNumber: 1,
      format: PaperFormat.modern,
      sourceMode: 'parsed',
      listeningSource: StandardListening(2),
      answerSource: 'synthetic',
      hasListeningKeys: true,
      hasReadingKeys: true,
      hasRefWriting: false,
      hasRefTranslation: false,
      path: 'papers/cet4_2026_06_1.txt',
    ),
    writingPrompt:
        'Suppose the university newspaper is inviting submissions from the students for its coming edition on future applications of artificial intelligence.',
    listeningSections: <ListeningSection>[
      ListeningSection(
        name: 'Section A',
        questions: listeningQuestions.sublist(0, 7),
        rawText: 'News Report 1-7 raw text',
      ),
      ListeningSection(
        name: 'Section B',
        questions: listeningQuestions.sublist(7, 15),
        rawText: 'Long Conversation 8-15 raw text',
      ),
      ListeningSection(
        name: 'Section C',
        questions: listeningQuestions.sublist(15, 25),
        rawText: 'Passages 16-25 raw text',
      ),
    ],
    cloze: const ClozeSection(
      passage:
          'First sentence here. Students should 26 their goals with effort and 27 every challenge.',
      blankNums: <QuestionNum>[
        QuestionNum(26),
        QuestionNum(27),
        QuestionNum(28),
        QuestionNum(29),
        QuestionNum(30),
        QuestionNum(31),
        QuestionNum(32),
        QuestionNum(33),
        QuestionNum(34),
        QuestionNum(35),
      ],
      wordBank: <ClozeWordItem>[
        ClozeWordItem(letter: 'A', word: 'abandon'),
        ClozeWordItem(letter: 'B', word: 'achieve'),
        ClozeWordItem(letter: 'C', word: 'embrace'),
      ],
      minNum: 26,
      maxNum: 35,
    ),
    match: MatchSection(
      paragraphs: const <MatchParagraph>[
        MatchParagraph(letter: 'A', text: 'Paragraph A text.'),
        MatchParagraph(letter: 'B', text: 'Paragraph B text.'),
      ],
      statements: <MatchStatement>[
        for (int i = 36; i <= 45; i++)
          MatchStatement(num: QuestionNum(i), stem: 'Statement $i text.'),
      ],
      minNum: 36,
      maxNum: 45,
    ),
    careful: CarefulSection(
      passages: <CarefulPassage>[
        CarefulPassage(
          index: 0,
          title: 'Passage One',
          prose: 'Careful reading passage one prose.',
          questions: <McqQuestion>[
            for (int i = 46; i <= 50; i++)
              McqQuestion(
                num: QuestionNum(i),
                stem: 'Careful question $i?',
                options: const <String>['One', 'Two', 'Three', 'Four'],
              ),
          ],
        ),
        CarefulPassage(
          index: 1,
          title: 'Passage Two',
          prose: 'Careful reading passage two prose.',
          questions: <McqQuestion>[
            for (int i = 51; i <= 55; i++)
              McqQuestion(
                num: QuestionNum(i),
                stem: 'Careful question $i?',
                options: const <String>['One', 'Two', 'Three', 'Four'],
              ),
          ],
        ),
      ],
      minNum: 46,
      maxNum: 55,
    ),
    translationZh:
        '中国有句老话：“一日为师，终身为父”。在中国人的观念里，老师不仅传授知识，更教给学生做人的道理。在古代，学生初次见老师时要举行隆重的仪式，足见老师地位之高。如今社会重视尊师重教，教师在培养人才方面发挥着重要作用，深受全社会尊重。',
    listeningKeys: listeningKeys,
    readingKeys: readingKeys,
    references: const PaperReferences(),
  );
}

const String _fixtureWritingDraft =
    'Yesterday he go to university and pay attention on this problem. '
    'Protect enviroment because more and more people live in the modern society.';
const String _fixtureTranslationDraft =
    'Teachers are highly respected in Chinese culture because they pass on knowledge '
    'to young students today.';

/// A writing draft that earns the 15-point ceiling on [_buildFixturePaper]'s
/// prompt: every prompt word appears and the draft clears the length floor, so
/// the content estimate and the language estimate both score full marks.
const String _perfectWritingDraft =
    'Suppose the university newspaper is inviting submissions '
    'from the students for its coming edition about future applications of '
    'artificial intelligence. The university newspaper invites a clear essay '
    'from the students, and the coming edition about applications of '
    'artificial intelligence is a good place to start. Future applications of '
    'artificial intelligence can help every student on a campus learn faster. '
    'A student who reads the university newspaper can learn about future '
    'applications of artificial intelligence and about the coming edition. '
    'The students write a clear plan about future applications, and the '
    'university newspaper invites every student to share a plan. Submissions '
    'from the students stay short, and the coming edition about artificial '
    'intelligence invites a clear plan from every student.';

/// A translation draft that earns the 15-point ceiling on the fixture
/// passage: long enough for the content estimate and free of every grammar
/// heuristic's error.
const String _perfectTranslationDraft =
    'Teachers are respected by the whole society. '
    'An old saying says that a teacher for one day is a father for life. '
    'In the old days students held a big ceremony to meet their teacher for '
    'the first time, so people knew how high the place of a teacher was. '
    'Today the society respects teachers and values education. '
    'A teacher passes knowledge to young people and shows them how to live. '
    'A teacher also trains talent and helps the whole society move forward. '
    'Students and families trust teachers because teaching is a great job.';

const Map<QuestionNum, String> _fixtureListeningAnswers = <QuestionNum, String>{
  QuestionNum(1): 'A',
};
const Map<QuestionNum, String> _fixtureReadingAnswers = <QuestionNum, String>{};

GradingResult _gradeFixturePaper(
  ExamPaper paper, {
  Map<QuestionNum, String> readingAnswers = _fixtureReadingAnswers,
}) =>
    ExamGrader.grade(
      paper: paper,
      writingDraft: _fixtureWritingDraft,
      translationDraft: _fixtureTranslationDraft,
      listeningAnswers: _fixtureListeningAnswers,
      readingAnswers: readingAnswers,
      hasAudio: true,
    );

String _fixturePrompt(
  ExamPaper paper,
  SessionMode mode, {
  Map<QuestionNum, String> readingAnswers = _fixtureReadingAnswers,
}) =>
    MarkdownReportBuilder.build(
      paper: paper,
      state: ExamState(
        paper: paper,
        mode: mode,
        writingDraft: _fixtureWritingDraft,
        translationDraft: _fixtureTranslationDraft,
        listeningAnswers: _fixtureListeningAnswers,
        readingAnswers: readingAnswers,
        sectionElapsed: const <SectionKind, Millis>{
          SectionKind.writing: Millis(125000),
          SectionKind.listening: Millis(600000),
          SectionKind.reading: Millis(1805000),
          SectionKind.translation: Millis(900000),
        },
      ),
      result: _gradeFixturePaper(paper, readingAnswers: readingAnswers),
      reportDate: DateTime(2026, 11, 28),
    );

/// A perfect paper: every listening and reading answer matches its key, and
/// both grammar-check drafts hit the 15-point ceiling.
GradingResult _gradePerfectPaper(ExamPaper paper) => ExamGrader.grade(
      paper: paper,
      writingDraft: _perfectWritingDraft,
      translationDraft: _perfectTranslationDraft,
      listeningAnswers: <QuestionNum, String>{
        for (final MapEntry<QuestionNum, String> entry
            in paper.listeningKeys.entries)
          entry.key: entry.value,
      },
      readingAnswers: <QuestionNum, String>{
        for (final MapEntry<QuestionNum, String> entry
            in paper.readingKeys.entries)
          entry.key: entry.value,
      },
      hasAudio: true,
    );

/// One `- <label>: correct / graded (percent)` reading stat line, derived from
/// the graded details so the fixture can change without score literals here.
String _readingStatLine(
  ExamPaper paper,
  GradingResult result,
  ReadingSubType subType,
  String label,
) {
  final List<QuestionGradeDetail> details = result.rDetails
      .where((QuestionGradeDetail d) =>
          d.isCorrect != null && paper.readingQuestionSubType(d.num) == subType)
      .toList();
  final int correct =
      details.where((QuestionGradeDetail d) => d.isCorrect!).length;
  final int percent = (correct / details.length * 100).round();
  return '- $label: $correct / ${details.length} ($percent%)';
}

void main() {
  final Map<String, dynamic> baseline = _loadBaselineResults();
  final Map<String, dynamic> fixture =
      baseline['gradingFixture'] as Map<String, dynamic>;
  final Map<String, dynamic> noAudioScaling =
      baseline['noAudioScaling'] as Map<String, dynamic>;

  group('GrammarChecker', () {
    test('countWords and levenshtein', () {
      expect(GrammarChecker.countWords(''), 0);
      expect(GrammarChecker.countWords('   \n\t  '), 0);
      expect(GrammarChecker.countWords('hello   world\nfrom  dart'), 4);
      expect(GrammarChecker.levenshtein('environment', 'environment'), 0);
      expect(GrammarChecker.levenshtein('enviroment', 'environment'), 1);
      expect(GrammarChecker.levenshtein('', 'abc'), 3);
    });

    test('detectErrors returns empty/short warnings verbatim', () {
      final List<GrammarError> emptyErrs = GrammarChecker.detectErrors('   ');
      expect(emptyErrs, hasLength(1));
      expect(emptyErrs.first.type, GrammarErrorType.empty);
      expect(emptyErrs.first.message, '未作答 — 提交内容为空，无法评分');

      final List<GrammarError> shortErrs =
          GrammarChecker.detectErrors('One two three four five.');
      expect(shortErrs, hasLength(1));
      expect(shortErrs.first.type, GrammarErrorType.empty);
      expect(shortErrs.first.message, '内容过短 (仅5词)，无法有效评分');
    });

    test(
        'detectErrors matches baseline_results.json wErrors across all 6 types',
        () {
      const String sampleEssay =
          'Yesterday he go to university and pay attention on this problem. '
          'Protect enviroment because more and more people live in the modern society.';

      final List<GrammarError> errors =
          GrammarChecker.detectErrors(sampleEssay);
      final List<dynamic> expectedWErrors = fixture['wErrors'] as List<dynamic>;

      expect(
        errors
            .map((GrammarError e) => (e.type.key, e.message, e.context))
            .toList(),
        expectedWErrors.map((dynamic entry) {
          final Map<String, dynamic> item = entry as Map<String, dynamic>;
          return (
            item['type'] as String,
            item['msg'] as String,
            item['context'] as String,
          );
        }).toList(),
      );
    });

    test(
        'detectErrors respects allowlists, lookbehind, inflections, and tense verbs',
        () {
      const String cleanEssay =
          'In conclusion, it is important to mention that he can go to education '
          'and universities have modern environments. Though modest, people practise '
          'yesterday and went home. Since 2020, they have worked hard for five years.';

      expect(GrammarChecker.detectErrors(cleanEssay), isEmpty);

      const String missingPerfect =
          'Since 2020, people live in the city and study hard every single day here.';
      final List<GrammarError> perfectErrs =
          GrammarChecker.detectErrors(missingPerfect);
      expect(perfectErrs, hasLength(1));
      expect(perfectErrs.first.type, GrammarErrorType.tense);
      expect(perfectErrs.first.context, 'Since 2020');
    });
  });

  group('ExamGrader', () {
    test('matches baseline_results.json scores with and without audio', () {
      final ExamPaper paper = _buildFixturePaper();
      const String writingDraft =
          'Yesterday he go to university and pay attention on this problem. '
          'Protect enviroment because more and more people live in the modern society.';
      const String translationDraft =
          'Teachers are highly respected in Chinese culture because they pass on knowledge '
          'to young students today.';

      final Map<QuestionNum, String> listeningAnswers = <QuestionNum, String>{
        for (int i = 1; i <= 15; i++) QuestionNum(i): 'a',
        for (int i = 16; i <= 25; i++) QuestionNum(i): 'C',
      };
      final Map<QuestionNum, String> readingAnswers = <QuestionNum, String>{
        const QuestionNum(26): 'achieve',
        for (int i = 27; i <= 32; i++) QuestionNum(i): 'A',
        for (int i = 33; i <= 55; i++) QuestionNum(i): 'D',
      };

      final GradingResult withAudio = ExamGrader.grade(
        paper: paper,
        writingDraft: writingDraft,
        translationDraft: translationDraft,
        listeningAnswers: listeningAnswers,
        readingAnswers: readingAnswers,
        hasAudio: fixture['hasAudio'] as bool,
      );
      final List<dynamic> expectedWErrors = fixture['wErrors'] as List<dynamic>;
      final List<dynamic> expectedTErrors = fixture['tErrors'] as List<dynamic>;

      expect(withAudio.writing15, fixture['writing15']);
      expect(withAudio.translation15, fixture['translation15']);
      expect(withAudio.w710, fixture['w710']);
      expect(withAudio.l710, fixture['l710']);
      expect(withAudio.r710, fixture['r710']);
      expect(withAudio.t710, fixture['t710']);
      expect(withAudio.rawSubtotal, fixture['rawSubtotal']);
      expect(withAudio.total710, fixture['total710']);
      expect(withAudio.lCorrect, fixture['lCorrect']);
      expect(withAudio.lTotal, fixture['lTotal']);
      expect(withAudio.rCorrect, fixture['rCorrect']);
      expect(withAudio.rTotal, fixture['rTotal']);
      expect(withAudio.tErrors, hasLength(expectedTErrors.length));
      expect(withAudio.wErrors, hasLength(expectedWErrors.length));

      final GradingResult noAudio = ExamGrader.grade(
        paper: paper,
        writingDraft: writingDraft,
        translationDraft: translationDraft,
        listeningAnswers: listeningAnswers,
        readingAnswers: readingAnswers,
        hasAudio: false,
      );

      expect(noAudio.rawSubtotal, noAudioScaling['rawSubtotal']);
      expect(noAudio.total710, noAudioScaling['total710']);
      expect(noAudio.hasAudio, isFalse);
    });

    test('normalizes cloze words and letters and applies user key overrides',
        () {
      final ExamPaper paper = _buildFixturePaper();

      final GradingResult result = ExamGrader.grade(
        paper: paper,
        writingDraft: '',
        translationDraft: '',
        listeningAnswers: const <QuestionNum, String>{
          QuestionNum(1): 'D',
        },
        readingAnswers: const <QuestionNum, String>{
          QuestionNum(26): 'achieve',
          QuestionNum(27): 'c',
        },
        hasAudio: true,
        userListeningKeys: const <QuestionNum, String>{
          QuestionNum(1): 'D',
        },
        userReadingKeys: const <QuestionNum, String>{
          QuestionNum(27): 'C',
        },
      );

      final QuestionGradeDetail l1 = result.lDetails
          .firstWhere((QuestionGradeDetail d) => d.num == const QuestionNum(1));
      expect(l1.isCorrect, isTrue);
      expect(l1.correctAnswer, 'D');

      final QuestionGradeDetail q26 = result.rDetails.firstWhere(
          (QuestionGradeDetail d) => d.num == const QuestionNum(26));
      expect(q26.userAnswer, 'B');
      expect(q26.isCorrect, isTrue);

      final QuestionGradeDetail q27 = result.rDetails.firstWhere(
          (QuestionGradeDetail d) => d.num == const QuestionNum(27));
      expect(q27.userAnswer, 'C');
      expect(q27.isCorrect, isTrue);
    });

    test('handles papers with no keys by recording answers without grading',
        () {
      final ExamPaper base = _buildFixturePaper();
      final ExamPaper keylessPaper = ExamPaper(
        summary: base.summary,
        writingPrompt: base.writingPrompt,
        listeningSections: base.listeningSections,
        cloze: base.cloze,
        match: base.match,
        careful: base.careful,
        translationZh: base.translationZh,
        listeningKeys: const <QuestionNum, String>{},
        readingKeys: const <QuestionNum, String>{},
        references: base.references,
      );

      final GradingResult result = ExamGrader.grade(
        paper: keylessPaper,
        writingDraft: '',
        translationDraft: '',
        listeningAnswers: const <QuestionNum, String>{QuestionNum(1): 'B'},
        readingAnswers: const <QuestionNum, String>{
          QuestionNum(26): 'achieve',
        },
        hasAudio: true,
      );

      expect(result.hasKey, isFalse);
      expect(result.hasListeningKey, isFalse);
      expect(result.hasReadingKey, isFalse);
      expect(result.lDetails.single.isCorrect, isNull);
      expect(result.rDetails.single.isCorrect, isNull);
      expect(result.rDetails.single.userAnswer, 'B');
    });

    test(
        'trims and uppercases listening and reading answers in keyed and keyless modes',
        () {
      final ExamPaper base = _buildFixturePaper();
      final GradingResult keyed = ExamGrader.grade(
        paper: base,
        writingDraft: '',
        translationDraft: '',
        listeningAnswers: const <QuestionNum, String>{
          QuestionNum(1): ' a ',
        },
        readingAnswers: const <QuestionNum, String>{
          QuestionNum(26): '  achieve  ',
          QuestionNum(27): ' a ',
        },
        hasAudio: true,
      );
      expect(keyed.lDetails.first.userAnswer, 'A');
      expect(keyed.lDetails.first.isCorrect, isTrue);
      expect(
        keyed.rDetails
            .firstWhere(
                (QuestionGradeDetail d) => d.num == const QuestionNum(26))
            .isCorrect,
        isTrue,
      );
      expect(
        keyed.rDetails
            .firstWhere(
                (QuestionGradeDetail d) => d.num == const QuestionNum(27))
            .isCorrect,
        isTrue,
      );

      final ExamPaper keylessPaper = ExamPaper(
        summary: base.summary,
        writingPrompt: base.writingPrompt,
        listeningSections: base.listeningSections,
        cloze: base.cloze,
        match: base.match,
        careful: base.careful,
        translationZh: base.translationZh,
        listeningKeys: const <QuestionNum, String>{},
        readingKeys: const <QuestionNum, String>{},
        references: base.references,
      );
      final GradingResult keyless = ExamGrader.grade(
        paper: keylessPaper,
        writingDraft: '',
        translationDraft: '',
        listeningAnswers: const <QuestionNum, String>{
          QuestionNum(1): '  c ',
        },
        readingAnswers: const <QuestionNum, String>{
          QuestionNum(26): '  achieve ',
          QuestionNum(36): ' b ',
        },
        hasAudio: true,
      );
      expect(keyless.lDetails.single.userAnswer, 'C');
      expect(keyless.rDetails[0].userAnswer, 'B');
      expect(keyless.rDetails[1].userAnswer, 'B');
    });
  });

  group('MarkdownReportBuilder', () {
    test(
        'builds complete report with system instruction, cloze context, and grammar tables',
        () {
      final ExamPaper paper = _buildFixturePaper();
      const String writingDraft =
          'Yesterday he go to university and pay attention on this problem. '
          'Protect enviroment because more and more people live in the modern society.\n```nested```';
      const String translationDraft =
          'Teachers are highly respected in Chinese culture because they pass on knowledge '
          'to young students today.';

      final Map<QuestionNum, String> listeningAnswers = <QuestionNum, String>{
        for (int i = 1; i <= 15; i++) QuestionNum(i): 'A',
      };
      final Map<QuestionNum, String> readingAnswers = <QuestionNum, String>{
        const QuestionNum(26): 'achieve',
      };

      final GradingResult result = ExamGrader.grade(
        paper: paper,
        writingDraft: writingDraft,
        translationDraft: translationDraft,
        listeningAnswers: listeningAnswers,
        readingAnswers: readingAnswers,
        hasAudio: true,
      );

      final ExamState state = ExamState(
        paper: paper,
        writingDraft: writingDraft,
        translationDraft: translationDraft,
        listeningAnswers: listeningAnswers,
        readingAnswers: readingAnswers,
        sectionElapsed: const <SectionKind, Millis>{
          SectionKind.writing: Millis(125000),
          SectionKind.listening: Millis(600000),
          SectionKind.reading: Millis(1805000),
          SectionKind.translation: Millis(900000),
        },
      );

      final String md = MarkdownReportBuilder.build(
        paper: paper,
        state: state,
        result: result,
        reportDate: DateTime(2026, 11, 28),
      );

      expect(md, startsWith('# SYSTEM INSTRUCTION — 请先阅读'));
      expect(md, contains('### 1. 总览分析'));
      expect(md, contains('### 5. 提分预测'));
      expect(md, contains('- 考试日期: 2026/11/28'));
      expect(md, contains('- 试卷来源: 2026年6月四级真题第1套'));
      expect(
        md,
        contains(
          '- 各 Section 实际用时: 写作 2 分 5 秒 / 听力 10 分 0 秒 / 阅读 30 分 5 秒 / 翻译 15 分 0 秒',
        ),
      );
      expect(md, contains('| 序号 | 类型 | 说明 |'));
      expect(md, contains('| 1 | article | "to university"'));
      expect(md, contains('**错误类型分布:**'));
      expect(md, contains('### 语法检测结果 (共 ${result.wErrors.length} 处)'));
      expect(md, contains('- chinglish: 2 处'));
      expect(
        md,
        contains(
            'Q26. Students should ___ their goals with effort and 27 every challenge.'),
      );
      expect(md, contains('````\n$writingDraft\n````'));
      expect(
        md,
        contains(
          'CET-4 全真模拟考试平台 (v1.3.1 · prompt v${MarkdownReportBuilder.promptVersion})',
        ),
      );
    });

    test('keeps five report parts and lists Translation last everywhere', () {
      final ExamPaper paper = _buildFixturePaper();
      const String cleanDraft =
          'Artificial intelligence helps students learn faster and better every day.';
      final GradingResult result = ExamGrader.grade(
        paper: paper,
        writingDraft: cleanDraft,
        translationDraft: cleanDraft,
        listeningAnswers: <QuestionNum, String>{
          for (int i = 1; i <= 15; i++) QuestionNum(i): 'A',
        },
        readingAnswers: const <QuestionNum, String>{QuestionNum(26): 'B'},
        hasAudio: true,
      );
      final String md = MarkdownReportBuilder.build(
        paper: paper,
        state: ExamState(
          paper: paper,
          writingDraft: cleanDraft,
          translationDraft: cleanDraft,
        ),
        result: result,
        reportDate: DateTime(2026, 11, 28),
      );

      void expectInOrder(String surface, List<String> markers) {
        int previous = -1;
        for (final String marker in markers) {
          final int at = md.indexOf(marker);
          expect(
            at,
            greaterThan(previous),
            reason: '$surface: "$marker" is missing or out of order',
          );
          previous = at;
        }
      }

      expectInOrder('per-type requirements', <String>[
        '**写作（Writing）：**',
        '**听力（Listening）（如有）：**',
        '**阅读（Reading）：**',
        '**翻译（Translation）：**',
      ]);
      expectInOrder('report sections', <String>[
        '## 写作 (Writing)',
        '## 听力 (Listening)',
        '## 阅读 (Reading)',
        '## 翻译 (Translation)',
      ]);
      expectInOrder('report parts', <String>[
        '### 1. 总览分析',
        '### 2. 逐题型深度分析',
        '### 3. 语法错误分类讲解',
        '### 4. 备考建议',
        '### 5. 提分预测',
      ]);
    });

    test('strict mock prompt marks the grammar table as machine heuristics',
        () {
      final String md =
          _fixturePrompt(_buildFixturePaper(), const StrictMockMode());

      const String candidatesBullet =
          '- 下面的语法检测表格由程序按固定规则匹配生成，只是候选项：逐条复核，明显不成立的直接删掉，不要当成既成事实写进报告';
      const String emptyBullet =
          '- 表格里的"未作答"（empty）只说明该篇没有可检测的内容，不是语法错误，不要计入错误分类、不要作为例句';
      const String classifyBullet = '- 将写作和翻译中的语法错误归类统计';

      expect(md, contains(candidatesBullet));
      expect(md, contains(emptyBullet));
      expect(
          md.indexOf(candidatesBullet), lessThan(md.indexOf(classifyBullet)));
      expect(md.indexOf(emptyBullet), lessThan(md.indexOf(classifyBullet)));
    });

    test('an empty draft says no check ran and hides the empty row', () {
      final ExamPaper paper = _buildFixturePaper();
      final GradingResult result = ExamGrader.grade(
        paper: paper,
        writingDraft: '',
        translationDraft: '',
        listeningAnswers: const <QuestionNum, String>{},
        readingAnswers: const <QuestionNum, String>{},
        hasAudio: false,
      );
      expect(result.wErrors.single.type, GrammarErrorType.empty);
      expect(result.tErrors.single.type, GrammarErrorType.empty);

      final String md = MarkdownReportBuilder.build(
        paper: paper,
        state: ExamState(paper: paper),
        result: result,
        reportDate: DateTime(2026, 11, 28),
      );

      expect(md, contains('未作答：提交内容为空或过短，未进行语法检测。'));
      expect(md, isNot(contains('未作答 — 提交内容为空')));
      expect(md, isNot(contains('| empty |')));
      expect(md, isNot(contains('- empty:')));
      expect(md, isNot(contains('### 语法检测结果 (共')));
      expect(md, contains('### 语法检测结果\n未作答：'));
    });

    test('renders no-audio and no-key branches accurately', () {
      final ExamPaper base = _buildFixturePaper();
      final ExamPaper keylessPaper = ExamPaper(
        summary: base.summary,
        writingPrompt: '',
        listeningSections: base.listeningSections,
        translationZh: '',
        listeningKeys: const <QuestionNum, String>{},
        readingKeys: const <QuestionNum, String>{},
        references: base.references,
      );

      const String cleanDraft =
          'Artificial intelligence helps students learn faster and better every day.';
      final GradingResult result = ExamGrader.grade(
        paper: keylessPaper,
        writingDraft: cleanDraft,
        translationDraft: cleanDraft,
        listeningAnswers: const <QuestionNum, String>{},
        readingAnswers: const <QuestionNum, String>{},
        hasAudio: false,
      );

      final String md = MarkdownReportBuilder.build(
        paper: keylessPaper,
        state: ExamState(
          paper: keylessPaper,
          writingDraft: cleanDraft,
          translationDraft: cleanDraft,
        ),
        result: result,
        reportDate: DateTime(2026, 11, 28),
      );

      expect(md, contains('## 得分说明'));
      expect(md, contains('听力部分已跳过（未上传音频文件）。'));
      expect(md, contains('(未识别到写作题目)'));
      expect(md, contains('(未识别到翻译原文)'));
      expect(md, contains('未检测到明显语法错误。'));
    });

    test(
        'renders delimited cloze blanks as ___ and prioritizes delimited context over bare numbers',
        () {
      final ExamPaper base = _buildFixturePaper();
      final ExamPaper paper = ExamPaper(
        summary: base.summary,
        writingPrompt: base.writingPrompt,
        listeningSections: base.listeningSections,
        cloze: const ClozeSection(
          passage:
              'About 26 percent of adults read daily. Researchers [26] the trend closely. Next (27) follows 28.',
          blankNums: <QuestionNum>[
            QuestionNum(26),
            QuestionNum(27),
            QuestionNum(28),
          ],
          wordBank: <ClozeWordItem>[
            ClozeWordItem(letter: 'A', word: 'abandon'),
            ClozeWordItem(letter: 'B', word: 'achieve'),
          ],
          minNum: 26,
          maxNum: 35,
        ),
        match: base.match,
        careful: base.careful,
        translationZh: base.translationZh,
        listeningKeys: base.listeningKeys,
        readingKeys: const <QuestionNum, String>{
          QuestionNum(26): 'B',
          QuestionNum(27): 'A',
          QuestionNum(28): 'A',
        },
        references: base.references,
      );
      final GradingResult result = ExamGrader.grade(
        paper: paper,
        writingDraft: '',
        translationDraft: '',
        listeningAnswers: const <QuestionNum, String>{},
        readingAnswers: const <QuestionNum, String>{
          QuestionNum(26): 'B',
          QuestionNum(27): 'A',
          QuestionNum(28): 'A',
        },
        hasAudio: false,
      );
      final String md = MarkdownReportBuilder.build(
        paper: paper,
        state: ExamState(paper: paper),
        result: result,
        reportDate: DateTime(2026, 11, 28),
      );

      expect(md, contains('Q26. Researchers ___ the trend closely.'));
      expect(md, isNot(contains('[___]')));
      expect(md, contains('Q27. Next ___ follows 28.'));
      expect(md, contains('Q28. Next (27) follows ___.'));
    });

    test('StrictMockMode keeps every section and requirement in the prompt',
        () {
      final String md =
          _fixturePrompt(_buildFixturePaper(), const StrictMockMode());

      expect(md, contains('报告需包含以下五个部分：'));
      expect(md, isNot(contains('练习范围')));
      expect(md, contains('- 总分:'));
      for (final String expected in <String>[
        '## 写作 (Writing)',
        '## 听力 (Listening)',
        '## 阅读 (Reading)',
        '## 翻译 (Translation)',
        '**写作（Writing）：**',
        '**翻译（Translation）：**',
        '**阅读（Reading）：**',
        '**听力（Listening）（如有）：**',
        '- 选词填空：',
        '- 段落匹配：',
        '- 仔细阅读：',
        '- 是否提供标准答案: 是（听力/阅读可自动判分）',
        '- 各 Section 实际用时: 写作 2 分 5 秒 / 听力 10 分 0 秒 / 阅读 30 分 5 秒 / 翻译 15 分 0 秒',
      ]) {
        expect(md, contains(expected), reason: expected);
      }
    });

    test('reports missing section timing instead of listing zeros', () {
      final ExamPaper paper = _buildFixturePaper();
      final GradingResult result = _gradeFixturePaper(paper);

      String promptFor(SessionMode mode, Map<SectionKind, Millis> elapsed) =>
          MarkdownReportBuilder.build(
            paper: paper,
            state: ExamState(
              paper: paper,
              mode: mode,
              writingDraft: _fixtureWritingDraft,
              translationDraft: _fixtureTranslationDraft,
              sectionElapsed: elapsed,
            ),
            result: result,
            reportDate: DateTime(2026, 11, 28),
          );

      final String unrecorded =
          promptFor(const StrictMockMode(), const <SectionKind, Millis>{});
      expect(unrecorded, contains('- 各 Section 实际用时: 未记录各 Section 用时'));
      expect(unrecorded, isNot(contains('0 分 0 秒')));

      // An entry for a section outside the practice scope is still no record.
      final String outOfScope = promptFor(
        const PracticeMode(sections: <SectionKind>{SectionKind.reading}),
        const <SectionKind, Millis>{SectionKind.writing: Millis(125000)},
      );
      expect(
        outOfScope,
        contains('- 各 Section 实际用时: 未记录各 Section 用时'),
      );
    });

    test('PracticeMode covering everything still never shows a 710 total', () {
      final ExamPaper paper = _buildFixturePaper();
      final String md = _fixturePrompt(
        paper,
        const PracticeMode(sections: <SectionKind>{
          SectionKind.writing,
          SectionKind.listening,
          SectionKind.reading,
          SectionKind.translation,
        }),
      );

      // Picking every section makes it a full-coverage practice run, not a
      // mock: it reports each section and earns no 710 total or pass verdict.
      expect(md, isNot(contains('## 得分总览')));
      expect(md, contains('## 分项得分'));
      for (final String absent in <String>[
        '- 总分:',
        '/ 710',
        '及格线 425',
        '未通过',
        '通过四级的概率',
      ]) {
        expect(md, isNot(contains(absent)), reason: absent);
      }
      for (final String present in <String>[
        '## 写作 (Writing)',
        '## 听力 (Listening)',
        '## 阅读 (Reading)',
        '## 翻译 (Translation)',
      ]) {
        expect(md, contains(present), reason: present);
      }
    });

    test('a partial strict mock keeps the total and marks the blanks', () {
      final ExamPaper paper = _buildFixturePaper();
      // A strict mock that submitted without answering anything: the total is
      // still a mock total, so it stays, and the blanks read as their real
      // state rather than disappearing.
      final GradingResult result = ExamGrader.grade(
        paper: paper,
        writingDraft: '',
        translationDraft: '',
        listeningAnswers: const <QuestionNum, String>{},
        readingAnswers: const <QuestionNum, String>{},
        hasAudio: true,
      );
      final String md = MarkdownReportBuilder.build(
        paper: paper,
        state: ExamState(paper: paper),
        result: result,
        reportDate: DateTime(2026, 11, 28),
      );

      expect(md, contains('## 得分总览'));
      expect(md, contains('- 总分: ${result.total710} / 710 ('));
      // The strict mock's own grammar estimate counts toward that total, so its
      // section line must keep the same number.
      expect(md, contains('- 写作: ${result.w710} / 106.5'));
      expect(md, contains('- 翻译: ${result.t710} / 106.5'));
      expect(md, contains('- 阅读: 0 / 248.5 (正确 0 / 30)'));
      // The score block never turns a blank draft into 未作答 for a mock, since
      // its own total counts the grammar estimate for that same draft.
      final String scoreBlock =
          md.substring(md.indexOf('## 得分总览'), md.indexOf('## 写作 (Writing)'));
      expect(scoreBlock, isNot(contains('未作答')));
    });

    test('a score is displayed against its maximum, never above it', () {
      // 15/15 on the 15-point estimate is 106.5 on the 710 scale, and the
      // grader's integer points round that half point up to 107.
      const SectionScore perfectTranslation = SectionScore(
        section: SectionKind.translation,
        state: SectionScoreState.scored,
        max710: 106.5,
        points710: 107,
        score15: 15,
      );
      const SectionScore perfectReading = SectionScore(
        section: SectionKind.reading,
        state: SectionScoreState.scored,
        max710: 248.5,
        points710: 249,
        correct: 30,
        graded: 30,
      );
      const SectionScore normalTranslation = SectionScore(
        section: SectionKind.translation,
        state: SectionScoreState.scored,
        max710: 106.5,
        points710: 89,
        score15: 12,
      );

      expect(perfectTranslation.points710Ratio, '106.5 / 106.5');
      expect(perfectReading.points710Ratio, '248.5 / 248.5');
      expect(normalTranslation.points710Ratio, '89 / 106.5');
      expect(normalTranslation.max710Text, '106.5');
    });

    test('a perfect paper writes every section and the total at its maximum',
        () {
      final ExamPaper paper = _buildFixturePaper();
      final GradingResult perfect = _gradePerfectPaper(paper);

      // The trigger: the rounded sections sum past the scale's 710.
      expect(perfect.writing15, 15);
      expect(perfect.translation15, 15);
      expect(perfect.total710, greaterThan(710));

      final String md = MarkdownReportBuilder.build(
        paper: paper,
        state: ExamState(paper: paper, mode: const StrictMockMode()),
        result: perfect,
        reportDate: DateTime(2026, 11, 28),
      );

      expect(md, contains('- 写作: 106.5 / 106.5 (15 分制: 15 / 15)'));
      expect(md, contains('- 翻译: 106.5 / 106.5 (15 分制: 15 / 15)'));
      expect(md, contains('- 听力: 248.5 / 248.5 (正确 25 / 25)'));
      expect(md, contains('- 阅读: 248.5 / 248.5 (正确 30 / 30)'));
      expect(md, contains('- 总分: 710 / 710 ('));
    });

    test('a normal paper keeps its own section line and total', () {
      final ExamPaper paper = _buildFixturePaper();
      final GradingResult result = _gradeFixturePaper(paper);
      final String md = _fixturePrompt(paper, const StrictMockMode());

      expect(result.w710, lessThan(106.5));
      expect(md, contains('- 写作: ${result.w710} / 106.5'));
      expect(md, contains('- 总分: ${result.total710} / 710 ('));
    });

    test('a strict mock keeps the 710 total and its pass/fail tier', () {
      final ExamPaper paper = _buildFixturePaper();
      final GradingResult result = _gradeFixturePaper(paper);
      final String md = _fixturePrompt(paper, const StrictMockMode());

      expect(md, contains('## 得分总览'));
      expect(md, contains('- 总分: ${result.total710} / 710 ('));
      expect(md, contains('及格线 425'));
      expect(md, isNot(contains('## 分项得分')));
    });

    test('practice prompt reports only the sections it practised', () {
      final ExamPaper paper = _buildFixturePaper();
      final GradingResult result = _gradeFixturePaper(paper);
      final String md = _fixturePrompt(
        paper,
        const PracticeMode(sections: <SectionKind>{
          SectionKind.listening,
          SectionKind.reading,
        }),
      );

      expect(md, contains('## 分项得分'));
      expect(md, contains('- 听力: ${result.l710} / 248.5'));
      expect(md, contains('- 阅读: '));
      expect(md, isNot(contains('- 写作: ')));
      expect(md, isNot(contains('- 翻译: ')));
      // The instruction still names the 710 scale only to forbid it.
      expect(md, isNot(contains('- 总分:')));
      expect(md, isNot(contains('## 得分总览')));
    });

    test('an unattempted practice draft reads 未作答 instead of a score', () {
      final ExamPaper paper = _buildFixturePaper();
      final GradingResult result = ExamGrader.grade(
        paper: paper,
        writingDraft: '',
        translationDraft: '',
        listeningAnswers: _fixtureListeningAnswers,
        readingAnswers: _fixtureReadingAnswers,
        hasAudio: true,
      );
      final String md = MarkdownReportBuilder.build(
        paper: paper,
        state: ExamState(
          paper: paper,
          mode: const PracticeMode(sections: <SectionKind>{
            SectionKind.writing,
            SectionKind.translation,
          }),
          listeningAnswers: _fixtureListeningAnswers,
          readingAnswers: _fixtureReadingAnswers,
        ),
        result: result,
        reportDate: DateTime(2026, 11, 28),
      );

      expect(md, contains('- 写作: 未作答'));
      expect(md, contains('- 翻译: 未作答'));
      // The grammar checker still estimates a content score for a blank draft,
      // and that estimate must not reach the prompt as a section score.
      expect(md, isNot(contains('- 写作: ${result.w710}')));
      expect(md, isNot(contains('- 翻译: ${result.t710}')));
    });

    test('writing-only practice drops the other sections and requirements', () {
      final String md = _fixturePrompt(
        _buildFixturePaper(),
        const PracticeMode(sections: <SectionKind>{SectionKind.writing}),
      );

      expect(md, contains('## 写作 (Writing)'));
      expect(md, contains('- 练习范围: 写作'));
      expect(md, contains('**写作（Writing）：**'));
      expect(md, contains('- 是否提供标准答案: 是（本次练习只有写作的语法检测参考分）'));
      expect(md, contains('- 各 Section 实际用时: 写作 2 分 5 秒'));
      expect(
        md,
        contains(
          'CET-4 全真模拟考试平台 (v1.3.1 · prompt v${MarkdownReportBuilder.promptVersion})',
        ),
      );
      expect(md, isNot(contains('- 总分:')));
      for (final String absent in <String>[
        '## 听力 (Listening)',
        '## 阅读 (Reading)',
        '## 翻译 (Translation)',
        '**听力（Listening）',
        '**阅读（Reading）',
        '**翻译（Translation）',
        '- 选词填空：',
        '- 段落匹配：',
        '- 仔细阅读：',
        '选词填空 (Section A)',
      ]) {
        expect(md, isNot(contains(absent)), reason: absent);
      }
    });

    test('cloze-only practice keeps only the cloze part of reading', () {
      final ExamPaper paper = _buildFixturePaper();
      final int clozeTotal = paper.cloze!.blankNums.length;
      final String md = _fixturePrompt(
        paper,
        const PracticeMode(
          sections: <SectionKind>{SectionKind.reading},
          readingSubTypes: <ReadingSubType>{ReadingSubType.cloze},
        ),
      );

      expect(md, contains('- 练习范围: 阅读（选词填空）'));
      expect(md, contains('### 选词填空 (Section A)'));
      expect(md, contains('**选词填空答题卡:**'));
      expect(md, contains('- 选词填空：'));
      expect(md, contains('(正确 0 / $clozeTotal)'));
      expect(md, contains('- 正确: 0 / $clozeTotal'));
      for (final String absent in <String>[
        '### 段落匹配',
        '### 仔细阅读',
        '段落匹配答题卡',
        '仔细阅读答题卡',
        '- 段落匹配：',
        '- 仔细阅读：',
        '## 写作 (Writing)',
        '## 听力 (Listening)',
        '## 翻译 (Translation)',
        '- 总分:',
      ]) {
        expect(md, isNot(contains(absent)), reason: absent);
      }
    });

    test('reading stats add one line per graded reading subtype', () {
      final ExamPaper paper = _buildFixturePaper();
      final Map<QuestionNum, String> answers = <QuestionNum, String>{
        const QuestionNum(26): 'B',
        for (int i = 27; i <= 29; i++) QuestionNum(i): 'A',
        for (int i = 30; i <= 35; i++) QuestionNum(i): 'B',
        for (int i = 36; i <= 37; i++) QuestionNum(i): 'A',
        for (int i = 38; i <= 45; i++) QuestionNum(i): 'B',
        for (int i = 46; i <= 50; i++) QuestionNum(i): 'A',
        for (int i = 51; i <= 55; i++) QuestionNum(i): 'B',
      };
      final GradingResult result =
          _gradeFixturePaper(paper, readingAnswers: answers);
      final String md = _fixturePrompt(
        paper,
        const StrictMockMode(),
        readingAnswers: answers,
      );

      final String block = <String>[
        '\n### 阅读统计',
        '- 正确: ${result.rCorrect} / ${result.rTotal}',
        '- 正确率: ${(result.rCorrect / result.rTotal * 100).round()}%',
        _readingStatLine(paper, result, ReadingSubType.cloze, '选词填空'),
        _readingStatLine(paper, result, ReadingSubType.match, '段落匹配'),
        _readingStatLine(paper, result, ReadingSubType.careful, '仔细阅读'),
      ].join('\n');

      expect(md, contains(block));
    });

    test('reading stats drop a subtype with nothing graded', () {
      final ExamPaper paper = _buildFixturePaper();
      final Map<QuestionNum, String> answers = <QuestionNum, String>{
        const QuestionNum(36): 'A',
        const QuestionNum(38): 'B',
      };
      final GradingResult result =
          _gradeFixturePaper(paper, readingAnswers: answers);
      final String md = _fixturePrompt(
        paper,
        const PracticeMode(
          sections: <SectionKind>{SectionKind.reading},
          readingSubTypes: <ReadingSubType>{ReadingSubType.match},
        ),
        readingAnswers: answers,
      );

      expect(
        md,
        contains(_readingStatLine(
          paper,
          result,
          ReadingSubType.match,
          '段落匹配',
        )),
      );
      for (final String absent in <String>['- 选词填空: ', '- 仔细阅读: ']) {
        expect(md, isNot(contains(absent)), reason: absent);
      }
    });

    test('match and careful practice keeps exactly those two parts', () {
      final ExamPaper paper = _buildFixturePaper();
      final int scopedTotal = paper.match!.statements.length +
          paper.careful!.passages.fold<int>(
            0,
            (int sum, CarefulPassage p) => sum + p.questions.length,
          );
      final String md = _fixturePrompt(
        paper,
        const PracticeMode(
          sections: <SectionKind>{SectionKind.reading},
          readingSubTypes: <ReadingSubType>{
            ReadingSubType.match,
            ReadingSubType.careful,
          },
        ),
      );

      expect(md, contains('- 练习范围: 阅读（段落匹配、仔细阅读）'));
      expect(md, contains('### 段落匹配 (Section B)'));
      expect(md, contains('### 仔细阅读 (Section C)'));
      expect(md, contains('**段落匹配答题卡:**'));
      expect(md, contains('**仔细阅读答题卡:**'));
      expect(md, contains('- 段落匹配：'));
      expect(md, contains('- 仔细阅读：'));
      expect(md, contains('- 正确: 0 / $scopedTotal'));
      expect(md, contains('报告需包含以下四个部分：'));
      expect(md, isNot(contains('语法错误分类讲解')));
      for (final String absent in <String>[
        '### 选词填空 (Section A)',
        '选词填空答题卡',
        '- 选词填空：',
        '**写作（Writing）：**',
        '**翻译（Translation）：**',
        '**听力（Listening）',
        '## 写作 (Writing)',
        '## 听力 (Listening)',
        '## 翻译 (Translation)',
      ]) {
        expect(md, isNot(contains(absent)), reason: absent);
      }
    });

    test('listening plus translation practice drops writing and reading', () {
      final ExamPaper paper = _buildFixturePaper();
      final GradingResult result = _gradeFixturePaper(paper);
      final String md = _fixturePrompt(
        paper,
        const PracticeMode(
          sections: <SectionKind>{
            SectionKind.listening,
            SectionKind.translation,
          },
        ),
      );

      expect(md, contains('- 练习范围: 听力、翻译'));
      expect(md, contains('## 听力 (Listening)'));
      expect(md, contains('## 翻译 (Translation)'));
      expect(md, contains('- 是否包含听力: 是'));
      expect(md, contains('**听力（Listening）：**'));
      expect(md, contains('- 听力: ${result.l710} / 248.5'));
      expect(md, contains('- 翻译: ${result.t710} / 106.5'));
      expect(md, isNot(contains('**听力（Listening）（如有）：**')));
      expect(md, isNot(contains('- 写作: ')));
      expect(md, isNot(contains('- 阅读: ')));
      expect(md, isNot(contains('## 写作 (Writing)')));
      expect(md, isNot(contains('## 阅读 (Reading)')));
    });

    test('practice prompt without an answer key scopes the score note', () {
      final ExamPaper base = _buildFixturePaper();
      final ExamPaper keylessPaper = ExamPaper(
        summary: base.summary,
        writingPrompt: base.writingPrompt,
        listeningSections: base.listeningSections,
        cloze: base.cloze,
        match: base.match,
        careful: base.careful,
        translationZh: base.translationZh,
        listeningKeys: const <QuestionNum, String>{},
        readingKeys: const <QuestionNum, String>{},
        references: base.references,
      );
      final String md = _fixturePrompt(
        keylessPaper,
        const PracticeMode(
          sections: <SectionKind>{SectionKind.reading},
          readingSubTypes: <ReadingSubType>{ReadingSubType.cloze},
        ),
        readingAnswers: const <QuestionNum, String>{
          QuestionNum(26): 'achieve',
        },
      );

      expect(md, contains('## 得分说明'));
      expect(
        md,
        contains('未提供标准答案，阅读无法自动判分，本次练习的作答仅作记录，没有参考分。'),
      );
      expect(md, contains('### 答题详情（无标准答案，仅记录你的作答）'));
      expect(md, isNot(contains('## 得分总览')));
      expect(md, isNot(contains('- 写作参考分')));
      expect(md, isNot(contains('- 翻译参考分')));
    });
  });
}
