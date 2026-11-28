import 'dart:io';

import 'package:cet4_core/cet4_core.dart';
import 'package:test/test.dart';

const String _writingEssay =
    'Yesterday he go to university and pay attention on this problem. '
    'Protect enviroment because more and more people live in the modern society.';

const String _translationDraft =
    'Teachers are highly respected in Chinese culture because they pass on '
    'knowledge to young students today.';

Directory _locatePapersDir() {
  final Directory fromPackage = Directory('../../papers');
  if (fromPackage.existsSync()) {
    return fromPackage;
  }
  final Directory fromRoot = Directory('papers');
  if (fromRoot.existsSync()) {
    return fromRoot;
  }
  throw StateError(
    'Unable to locate papers directory from ${Directory.current.path}',
  );
}

Map<PaperId, String> _loadRawById(Directory papersDir) {
  final RegExp idRe = RegExp(r'^id:[ \t]*(\S+)[ \t]*$', multiLine: true);
  final Map<PaperId, String> rawById = <PaperId, String>{};
  for (final FileSystemEntity entity
      in papersDir.listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.txt')) {
      continue;
    }
    final String raw = entity.readAsStringSync();
    final RegExpMatch? match = idRe.firstMatch(raw);
    if (match == null) {
      throw StateError('Missing META id in ${entity.path}');
    }
    rawById[PaperId(match.group(1)!)] = raw;
  }
  return rawById;
}

ExamPaper _resolve(PaperId id, Map<PaperId, String> rawById) =>
    PaperCorpusParser.resolvePaper(id: id, rawById: rawById);

void main() {
  final Directory papersDir = _locatePapersDir();
  final String indexJson =
      File('${papersDir.path}/papers_index.json').readAsStringSync();
  final List<PaperSummary> indexEntries =
      PaperCorpusParser.parseIndex(indexJson);
  final Map<PaperId, String> rawById = _loadRawById(papersDir);

  group('real corpus golden e2e', () {
    test('every index entry has raw text available', () {
      expect(indexEntries, isNotEmpty);
      expect(
        rawById.keys,
        containsAll(
          indexEntries.map((PaperSummary entry) => entry.id),
        ),
      );
    });

    test('2020_07_1 uses standard listening without bilibili page', () {
      final PaperSummary indexed = indexEntries.firstWhere(
        (PaperSummary entry) => entry.id == const PaperId('2020_07_1'),
      );
      expect(indexed.listeningSource, isA<StandardListening>());
      expect(
        (indexed.listeningSource as StandardListening).biliPage,
        isNull,
      );

      final ExamPaper paper =
          _resolve(const PaperId('2020_07_1'), rawById);
      expect(paper.summary.listeningSource, isA<StandardListening>());
      expect(
        (paper.summary.listeningSource as StandardListening).biliPage,
        isNull,
      );
      expect(paper.hasListening, isTrue);
      expect(paper.listeningQuestions, hasLength(25));
    });

    test('2026_06_1 strict mock end-to-end grading is golden', () {
      final ExamPaper paper =
          _resolve(const PaperId('2026_06_1'), rawById);
      final ExamController controller = ExamController(
        initialState: ExamReducer.initialState(paper: paper),
      );

      controller.dispatch(
        const UpdateDraftText(
          section: SectionKind.writing,
          text: _writingEssay,
        ),
      );
      controller.dispatch(const SubmitAttempt());
      expect((controller.phase as RunningPhase).section, SectionKind.listening);

      final List<QuestionNum> listeningNums = <QuestionNum>[
        for (final McqQuestion question in paper.listeningQuestions)
          question.num,
      ];
      expect(listeningNums, hasLength(25));
      for (int i = 0; i < listeningNums.length; i++) {
        final QuestionNum num = listeningNums[i];
        final String key = paper.listeningKeys[num]!;
        final String answer = i < 15 ? key : (key == 'D' ? 'A' : 'D');
        controller.dispatch(PickOption(num: num, option: answer));
      }
      controller.dispatch(const SubmitAttempt());
      expect((controller.phase as RunningPhase).section, SectionKind.reading);

      const QuestionNum clozeQ26 = QuestionNum(26);
      final String clozeLetter = paper.readingKeys[clozeQ26]!;
      final String clozeWord = paper.cloze!.wordBank
          .firstWhere((ClozeWordItem item) => item.letter == clozeLetter)
          .word;
      controller.dispatch(PickOption(num: clozeQ26, option: clozeWord));
      for (int q = 27; q <= 32; q++) {
        final QuestionNum num = QuestionNum(q);
        controller.dispatch(
          PickOption(num: num, option: paper.readingKeys[num]!),
        );
      }
      for (int q = 33; q <= 55; q++) {
        final QuestionNum num = QuestionNum(q);
        final String key = paper.readingKeys[num]!;
        controller.dispatch(PickOption(num: num, option: key == 'D' ? 'A' : 'D'));
      }
      controller.dispatch(const SubmitAttempt());
      expect(
        (controller.phase as RunningPhase).section,
        SectionKind.translation,
      );

      controller.dispatch(
        const UpdateDraftText(
          section: SectionKind.translation,
          text: _translationDraft,
        ),
      );
      controller.dispatch(const SubmitAttempt());

      expect(controller.phase, isA<GradedPhase>());
      final GradingResult result = (controller.phase as GradedPhase).result;
      expect(result.w710, 7);
      expect(result.l710, 149);
      expect(result.r710, 58);
      expect(result.t710, 71);
      expect(result.rawSubtotal, 285);
      expect(result.total710, 285);
      expect(result.translation15, 10);

      final GradingResult noAudio = ExamGrader.grade(
        paper: paper,
        writingDraft: _writingEssay,
        translationDraft: _translationDraft,
        listeningAnswers: controller.state.listeningAnswers,
        readingAnswers: controller.state.readingAnswers,
        hasAudio: false,
      );
      expect(noAudio.rawSubtotal, 136);
      expect(noAudio.total710, 209);
      expect(result.wErrors, hasLength(7));
      expect(result.lCorrect, 15);
      expect(result.lTotal, 25);
      expect(result.rCorrect, 7);
      expect(result.rTotal, 30);
      expect(
        result.lDetails.where((QuestionGradeDetail d) => d.isCorrect == false),
        hasLength(10),
      );
      expect(
        result.rDetails.where((QuestionGradeDetail d) => d.isCorrect == false),
        hasLength(23),
      );
      expect(controller.state.sectionSubmitted.values.every((bool? v) => v == true), isTrue);

      final String markdown = MarkdownReportBuilder.build(
        paper: paper,
        state: controller.state,
        result: result,
      );
      expect(markdown, contains('# SYSTEM INSTRUCTION'));
      expect(markdown, contains('2026年6月大学英语四级真题（第1套）'));
      controller.dispose();
    });

    test('out-of-order translation submit wraps instead of grading', () {
      final ExamPaper paper =
          _resolve(const PaperId('2026_06_1'), rawById);
      final ExamController controller = ExamController(
        initialState: ExamReducer.initialState(paper: paper),
      );

      controller.dispatch(const JumpToSection(SectionKind.translation));
      expect(
        (controller.phase as RunningPhase).section,
        SectionKind.translation,
      );

      controller.dispatch(const SubmitAttempt());
      expect(controller.phase, isA<RunningPhase>());
      final RunningPhase wrapped = controller.phase as RunningPhase;
      expect(wrapped.section, SectionKind.writing);
      expect(wrapped.activeQuestion, isNull);
      expect(
        controller.state.sectionSubmitted[SectionKind.translation],
        isTrue,
      );
      expect(controller.state.sectionSubmitted[SectionKind.writing], isNull);
      expect(controller.phase, isNot(isA<GradedPhase>()));
      controller.dispose();
    });
  });
}