import 'dart:convert';

import 'package:ak_cet4/adapters/assets/flutter_paper_asset_source.dart';
import 'package:ak_cet4/adapters/memory/in_memory_ports.dart';
import 'package:ak_cet4/app/ak_cet4_app.dart';
import 'package:ak_cet4/app/ak_cet4_controller.dart';
import 'package:cet4_core/cet4_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const String _legacyPaperText = '''
=== META ===
id: legacy_2014_06_1
title: 2014 Legacy No Listening Paper
session: 2014.06
set: 1
format: legacy
source_mode: synthetic
listening_mode: none
answer_source: synthetic fixture

=== WRITING ===
Write about a healthy campus routine.

=== READING:Cloze ===
Legacy students [36] the plan and [37] the result.

=== READING:ClozeBank ===
A) absorb
B) balance
C) collect

=== READING:Match:Passages ===
A) Legacy paragraph one explains planning.

=== READING:Match:Statements ===
46. The legacy paragraph mentions planning.

=== READING:Careful:Passage 1 ===
Legacy careful passage about planning a healthy week.

56. What is the legacy passage about?
A) Planning a healthy week
B) Buying a new phone
C) Watching a film
D) Cooking dinner

=== TRANSLATION ===
传统的校园生活需要计划。

=== KEYS:Reading ===
36: A
46: B
56: A
''';

const String _modernPaperText = '''
=== META ===
id: modern_2024_06_1
title: 2024 Modern Flow Paper
session: 2024.06
set: 1
format: modern
source_mode: synthetic
listening_mode: standard
bili_page: 12
answer_source: synthetic fixture
warnings: []

=== WRITING ===
Write a short essay about keeping a balanced campus life. Mention study, exercise and rest.

=== LISTENING:Section A ===
1. What does the speaker suggest for a balanced week?
A) Alpha plan
B) Beta plan
C) Gamma plan
D) Delta plan
2. Why is the reading room quiet?
A) It is closed today.
B) It has quiet rules.
C) It is newly built.
D) It is very small.

=== READING:Cloze ===
Students should [26] the weekly plan and [27] the final result carefully.

=== READING:ClozeBank ===
A) absorb
B) balance
C) collect
D) deliver

=== READING:Match:Passages ===
A) The first paragraph explains how balance supports steady progress.
B) The second paragraph explains why rest protects concentration.

=== READING:Match:Statements ===
36. The first paragraph connects balance with steady progress.

=== READING:Careful:Passage 1 ===
A balanced campus life combines regular study, exercise and rest. Students who plan their week can protect both energy and focus.

46. What does the passage focus on?
A) A balanced routine
B) A faster routine
C) A costly routine
D) A lonely routine

=== TRANSLATION ===
平衡的校园生活需要合理的计划。

=== KEYS:Listening ===
1: A
2: B

=== KEYS:Reading ===
26: A
36: B
46: A

=== REFERENCE:Writing ===
A balanced campus life combines study, exercise and rest. Students should plan the week carefully and keep enough time for sleep.
''';

const String _noListeningPaperText = '''
=== META ===
id: no_listen_2022_12_1
title: 2022 No Listening Paper
session: 2022.12
set: 1
format: modern
source_mode: synthetic
listening_mode: none
answer_source: synthetic fixture

=== WRITING ===
Write about planning quiet study time.

=== READING:Cloze ===
Students [26] a quiet hour and [27] the result.

=== READING:ClozeBank ===
A) reserve
B) collect
C) deliver
D) ignore

=== READING:Match:Passages ===
A) Quiet study supports focus.

=== READING:Match:Statements ===
36. Quiet study supports focus.

=== READING:Careful:Passage 1 ===
Quiet study time helps students focus and rest.

46. What helps students focus?
A) Quiet study time
B) Loud music
C) Late nights
D) Fast food

=== TRANSLATION ===
安静的学习时间有助于集中注意力。

=== KEYS:Reading ===
26: A
27: B
36: A
46: A
''';

final class _TestAssetBundle extends CachingAssetBundle {
  _TestAssetBundle(this._files);

  final Map<String, String> _files;

  @override
  Future<ByteData> load(String key) async {
    final String? content = _files[key];
    if (content == null) {
      throw StateError('Missing test asset: $key');
    }
    return ByteData.sublistView(Uint8List.fromList(utf8.encode(content)));
  }
}

final class _RecordingBiliAudioFetcher implements BiliAudioFetcherPort {
  final InMemoryBiliAudioFetcherPort _delegate = InMemoryBiliAudioFetcherPort();
  final List<(String bvid, int page)> cachedLookups = <(String, int)>[];
  final List<(String bvid, int page)> fetchedTracks = <(String, int)>[];

  @override
  Future<String?> cachedAudioPath(String bvid, int page) {
    cachedLookups.add((bvid, page));
    return _delegate.cachedAudioPath(bvid, page);
  }

  @override
  Stream<AudioFetchEvent> fetchAudio(
    String bvid,
    int page, {
    String? sessData,
  }) {
    fetchedTracks.add((bvid, page));
    return _delegate.fetchAudio(bvid, page, sessData: sessData);
  }
}

final class _FlowHarness {
  const _FlowHarness({
    required this.controller,
    required this.storage,
    required this.exporter,
    required this.audioEngine,
  });

  final AkCet4Controller controller;
  final InMemoryAppStoragePort storage;
  final InMemoryExportPort exporter;
  final InMemoryAudioEnginePort audioEngine;
}

String _buildIndexJson() {
  return jsonEncode(<Map<String, Object?>>[
    <String, Object?>{
      'id': 'legacy_2014_06_1',
      'title': '2014 Legacy No Listening Paper',
      'session': '2014.06',
      'set': 1,
      'format': 'legacy',
      'source_mode': 'synthetic',
      'listening_mode': 'none',
      'shared_reading_from': null,
      'bili_page': 'none',
      'answer_source': 'synthetic fixture',
      'has_listening_keys': false,
      'has_reading_keys': true,
      'has_ref_writing': false,
      'has_ref_translation': false,
      'path': 'legacy_2014_06_1.txt',
      'warnings': <String>[],
    },
    <String, Object?>{
      'id': 'modern_2024_06_1',
      'title': '2024 Modern Flow Paper',
      'session': '2024.06',
      'set': 1,
      'format': 'modern',
      'source_mode': 'synthetic',
      'listening_mode': 'standard',
      'shared_reading_from': null,
      'bili_page': '12',
      'answer_source': 'synthetic fixture',
      'has_listening_keys': true,
      'has_reading_keys': true,
      'has_ref_writing': true,
      'has_ref_translation': false,
      'path': 'modern_2024_06_1.txt',
      'warnings': <String>[],
    },
    <String, Object?>{
      'id': 'no_listen_2022_12_1',
      'title': '2022 No Listening Paper',
      'session': '2022.12',
      'set': 1,
      'format': 'modern',
      'source_mode': 'synthetic',
      'listening_mode': 'none',
      'shared_reading_from': null,
      'bili_page': 'none',
      'answer_source': 'synthetic fixture',
      'has_listening_keys': false,
      'has_reading_keys': true,
      'has_ref_writing': false,
      'has_ref_translation': false,
      'path': 'no_listen_2022_12_1.txt',
      'warnings': <String>[],
    },
  ]);
}

_TestAssetBundle _buildAssetBundle() {
  return _TestAssetBundle(<String, String>{
    'assets/papers/papers_index.json': _buildIndexJson(),
    'assets/papers/legacy_2014_06_1.txt': _legacyPaperText,
    'assets/papers/modern_2024_06_1.txt': _modernPaperText,
    'assets/papers/no_listen_2022_12_1.txt': _noListeningPaperText,
  });
}

_FlowHarness _createHarness() {
  final InMemoryAppStoragePort storage = InMemoryAppStoragePort();
  final InMemoryExportPort exporter = InMemoryExportPort();
  final InMemoryAudioEnginePort audioEngine = InMemoryAudioEnginePort();
  final FlutterPaperAssetSource source = FlutterPaperAssetSource(
    bundle: _buildAssetBundle(),
  );
  final AkCet4Controller controller = AkCet4Controller(
    source,
    storage,
    InMemoryBiliAudioFetcherPort(),
    audioEngine,
    exporter,
    enableTicker: false,
  );
  return _FlowHarness(
    controller: controller,
    storage: storage,
    exporter: exporter,
    audioEngine: audioEngine,
  );
}

void _configureDesktopView(WidgetTester tester) {
  tester.view.physicalSize = const Size(1440, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _pumpApp(
  WidgetTester tester,
  AkCet4Controller controller,
) async {
  await tester.pumpWidget(AkCet4App(controller: controller));
  await tester.pumpAndSettle();
}

Future<_FlowHarness> _initializeHarness(WidgetTester tester) async {
  _configureDesktopView(tester);
  final _FlowHarness harness = _createHarness();
  addTearDown(harness.controller.dispose);
  addTearDown(harness.audioEngine.dispose);
  await harness.controller.initialize();
  await _pumpApp(tester, harness.controller);
  return harness;
}

PaperSummary _findSummary(AkCet4Controller controller, String id) {
  return controller.papers.firstWhere(
    (PaperSummary summary) => summary.id.value == id,
  );
}

GradingResult _liveResult(AkCet4Controller controller) =>
    controller.currentReport()!.result;

Future<void> _selectPaperFromDropdowns(
  WidgetTester tester, {
  required String year,
  required String monthLabel,
  required String setLabel,
}) async {
  await tester.tap(find.text('YEAR'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(year).last);
  await tester.pumpAndSettle();

  await tester.tap(find.text('MONTH'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(monthLabel).last);
  await tester.pumpAndSettle();

  await tester.tap(find.text('NO.'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(setLabel).last);
  await tester.pumpAndSettle();
}

const String _perfectWritingDraft =
    'Keeping a balanced campus life matters for every student. Write this '
    'short essay about keeping a balanced campus life with study, exercise and '
    'rest in the same week. Mention study first, because a balanced campus '
    'life starts with a clear plan for every class. Mention exercise as well, '
    'because keeping a strong body helps a student focus on study and rest. '
    'Mention rest at last, because keeping a calm mind about study and '
    'exercise needs enough sleep every night. A short essay about keeping a '
    'balanced campus life should mention study, exercise and rest three times. '
    'Keeping a balanced campus life is about keeping a healthy week for every '
    'student on campus, and about keeping a clear plan for study and exercise '
    'and rest every single day.';

const String _perfectTranslationDraft =
    'A balanced campus life needs a reasonable plan for every week. Students '
    'should keep study, exercise and rest balanced every day. A short plan '
    'helps a student protect both energy and focus.';

void main() {
  group('Library cascading dropdown selector', () {
    testWidgets(
        'default state hides papers, cascading selection reveals inline labels '
        'and options, and Clear resets', (WidgetTester tester) async {
      await _initializeHarness(tester);

      expect(find.text('YEAR'), findsOneWidget);
      expect(find.text('MONTH'), findsOneWidget);
      expect(find.text('NO.'), findsOneWidget);
      expect(find.text('Select year'), findsOneWidget);
      expect(find.text('Month'), findsOneWidget);
      expect(find.text('Set NO.'), findsOneWidget);
      expect(find.text('2014 Legacy No Listening Paper'), findsNothing);
      expect(find.text('2024 Modern Flow Paper'), findsNothing);
      expect(find.text('2022 No Listening Paper'), findsNothing);
      expect(find.text('Start Strict Mock'), findsNothing);
      expect(find.text('Practice Builder'), findsNothing);

      await tester.tap(find.text('MONTH'));
      await tester.pumpAndSettle();
      expect(find.text('06月'), findsNothing);

      await tester.tap(find.text('NO.'));
      await tester.pumpAndSettle();
      expect(find.text('Set 1 (第1套)'), findsNothing);

      await _selectPaperFromDropdowns(
        tester,
        year: '2014',
        monthLabel: '06月',
        setLabel: 'Set 1 (第1套)',
      );

      expect(find.text('2014 Legacy No Listening Paper'), findsOneWidget);
      expect(find.text('2014.06  •  Set 1'), findsOneWidget);
      expect(find.text('legacy'), findsOneWidget);
      expect(find.text('No Listening'), findsOneWidget);
      expect(find.text('Answer Keys'), findsOneWidget);
      expect(find.text('Start Strict Mock'), findsOneWidget);
      expect(find.text('Practice Builder'), findsOneWidget);
      expect(find.text('Start Practice'), findsOneWidget);
      expect(find.text('Pre-fetch Audio'), findsNothing);

      await tester.tap(find.text('YEAR'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('2024').last);
      await tester.pumpAndSettle();

      expect(find.text('2014 Legacy No Listening Paper'), findsNothing);
      expect(find.text('Start Strict Mock'), findsNothing);
      expect(find.text('Month'), findsOneWidget);
      expect(find.text('Set NO.'), findsOneWidget);

      await tester.tap(find.text('MONTH'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('06月').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('NO.'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Set 1 (第1套)').last);
      await tester.pumpAndSettle();

      expect(find.text('2024 Modern Flow Paper'), findsOneWidget);
      expect(find.text('2024.06  •  Set 1'), findsOneWidget);
      expect(find.text('Standard Audio'), findsOneWidget);
      expect(find.text('Answer Keys'), findsOneWidget);
      expect(find.text('Pre-fetch Audio'), findsOneWidget);
      expect(find.text('Start Strict Mock'), findsOneWidget);
      expect(find.text('Practice Builder'), findsOneWidget);

      await tester.tap(find.byTooltip('Clear selection'));
      await tester.pumpAndSettle();

      expect(find.text('2024 Modern Flow Paper'), findsNothing);
      expect(find.text('Start Strict Mock'), findsNothing);
      expect(find.text('Practice Builder'), findsNothing);
      expect(find.text('Select year'), findsOneWidget);
      expect(find.text('Month'), findsOneWidget);
      expect(find.text('Set NO.'), findsOneWidget);
    });

    testWidgets(
        'Start Strict Mock and Start Practice launch directly from the inline '
        'panel', (WidgetTester tester) async {
      final _FlowHarness harness = await _initializeHarness(tester);
      final AkCet4Controller controller = harness.controller;

      await _selectPaperFromDropdowns(
        tester,
        year: '2024',
        monthLabel: '06月',
        setLabel: 'Set 1 (第1套)',
      );

      await tester.tap(find.text('Start Strict Mock'));
      await tester.pumpAndSettle();

      expect(controller.examState, isNotNull);
      expect(controller.examState!.mode, isA<StrictMockMode>());
      expect(controller.examState!.paper!.summary.id.value, 'modern_2024_06_1');
      expect(find.text('Part I · Writing'), findsOneWidget);

      await tester.tap(find.byTooltip('Back to Library'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pumpAndSettle();
      expect(controller.examState, isNull);
      expect(controller.pendingResume, isNotNull);
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();

      await _selectPaperFromDropdowns(
        tester,
        year: '2022',
        monthLabel: '12月',
        setLabel: 'Set 1 (第1套)',
      );
      expect(find.text('2022 No Listening Paper'), findsOneWidget);

      await tester.ensureVisible(find.text('Instant Answer Reveal'));
      await tester.tap(find.text('Instant Answer Reveal'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Start Practice'));
      await tester.tap(find.text('Start Practice'));
      await tester.pumpAndSettle();

      expect(controller.examState, isNotNull);
      expect(controller.examState!.mode, isA<PracticeMode>());
      expect(
        (controller.examState!.mode as PracticeMode).instantReveal,
        isTrue,
      );
      expect(
        controller.examState!.paper!.summary.id.value,
        'no_listen_2022_12_1',
      );
      expect(find.text('Part I · Writing'), findsOneWidget);
    });
  });

  group('Resume banner flow', () {
    testWidgets('Resume restores the active session cleanly',
        (WidgetTester tester) async {
      _configureDesktopView(tester);
      final _FlowHarness harness = _createHarness();
      addTearDown(harness.controller.dispose);
      addTearDown(harness.audioEngine.dispose);

      final ActiveSessionSnapshot snapshot = ActiveSessionSnapshot(
        paperId: const PaperId('modern_2024_06_1'),
        mode: const StrictMockMode(),
        currentSection: SectionKind.writing,
        sectionOrder: const <SectionKind>[
          SectionKind.writing,
          SectionKind.listening,
          SectionKind.reading,
          SectionKind.translation,
        ],
        sectionElapsed: const <SectionKind, Millis>{
          SectionKind.writing: Millis(90000),
        },
        sectionSubmitted: const <SectionKind, bool>{},
        writingDraft: 'Resumed draft text that should survive.',
        translationDraft: '',
        listeningAnswers: const <QuestionNum, String>{},
        readingAnswers: const <QuestionNum, String>{},
        savedAt: DateTime(2024, 6, 1, 9, 30),
      );
      await harness.storage.saveActiveSession(snapshot);
      await harness.controller.initialize();
      await _pumpApp(tester, harness.controller);

      expect(
        find.textContaining('In-progress session: 2024 Modern Flow Paper'),
        findsOneWidget,
      );
      expect(find.text('Resume'), findsOneWidget);
      expect(find.text('Discard'), findsOneWidget);

      await tester.tap(find.text('Resume'));
      await tester.pumpAndSettle();

      final ExamState? state = harness.controller.examState;
      expect(state, isNotNull);
      expect(state!.phase, isA<RunningPhase>());
      expect(
        (state.phase as RunningPhase).section,
        SectionKind.writing,
      );
      expect(state.writingDraft, 'Resumed draft text that should survive.');
      expect(harness.controller.pendingResume, isNull);
      expect(find.text('Part I · Writing'), findsOneWidget);
    });

    testWidgets('Discard clears the pending session from storage',
        (WidgetTester tester) async {
      _configureDesktopView(tester);
      final _FlowHarness harness = _createHarness();
      addTearDown(harness.controller.dispose);
      addTearDown(harness.audioEngine.dispose);

      final ActiveSessionSnapshot snapshot = ActiveSessionSnapshot(
        paperId: const PaperId('no_listen_2022_12_1'),
        mode: const StrictMockMode(),
        currentSection: SectionKind.reading,
        activeQuestion: const QuestionNum(26),
        sectionOrder: const <SectionKind>[
          SectionKind.writing,
          SectionKind.reading,
          SectionKind.translation,
        ],
        sectionElapsed: const <SectionKind, Millis>{
          SectionKind.reading: Millis(60000),
        },
        sectionSubmitted: const <SectionKind, bool>{},
        writingDraft: '',
        translationDraft: '',
        listeningAnswers: const <QuestionNum, String>{},
        readingAnswers: const <QuestionNum, String>{QuestionNum(26): 'A'},
        savedAt: DateTime(2022, 12, 1, 10, 15),
      );
      await harness.storage.saveActiveSession(snapshot);
      await harness.controller.initialize();
      await _pumpApp(tester, harness.controller);

      expect(
        find.textContaining('In-progress session: 2022 No Listening Paper'),
        findsOneWidget,
      );

      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();

      expect(harness.controller.pendingResume, isNull);
      expect(
        find.textContaining('In-progress session: 2022 No Listening Paper'),
        findsNothing,
      );
      expect(
        await harness.storage.loadActiveSession(
          const PaperId('no_listen_2022_12_1'),
        ),
        isNull,
      );
    });
  });

  group('Practice results flow', () {
    testWidgets('instant reveal, grammar errors, key editing, export and tabs',
        (WidgetTester tester) async {
      final _FlowHarness harness = await _initializeHarness(tester);
      final AkCet4Controller controller = harness.controller;
      final PaperSummary summary = _findSummary(
        controller,
        'modern_2024_06_1',
      );

      await controller.startExam(
        summary,
        const PracticeMode(
          sections: <SectionKind>{
            SectionKind.writing,
            SectionKind.listening,
            SectionKind.reading,
          },
          readingSubTypes: <ReadingSubType>{ReadingSubType.cloze},
          instantReveal: true,
        ),
      );
      await tester.pumpAndSettle();

      const String essay =
          'Yesterday i go to university and teh pay attention on this problem. '
          'Protect enviroment because more and more people live in the modern '
          'society. i i forget to write the final sentence without a period';
      await tester.enterText(find.byType(TextField).first, essay);
      await tester.pump();
      expect(controller.examState!.writingDraft, essay);

      controller.dispatch(const SubmitAttempt());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Beta plan'));
      await tester.pump();
      expect(
        controller.examState!.listeningAnswers[const QuestionNum(1)],
        'B',
      );
      expect(find.textContaining('Answer Key: A'), findsOneWidget);

      controller.dispatch(
        const PickOption(num: QuestionNum(2), option: 'B'),
      );
      await tester.pump();
      controller.dispatch(const SubmitAttempt());
      await tester.pumpAndSettle();

      await tester.tap(find.text('balance'));
      await tester.pump();
      expect(
        controller.examState!.readingAnswers[const QuestionNum(26)],
        'B',
      );
      expect(find.textContaining('Answer Key: A'), findsOneWidget);

      await tester.tap(find.text('[27]'));
      await tester.pump();
      await tester.tap(find.text('collect'));
      await tester.pump();
      expect(
        controller.examState!.readingAnswers[const QuestionNum(27)],
        'C',
      );
      expect(
        find.textContaining('No answer key available for Q27'),
        findsOneWidget,
      );

      controller.dispatch(const SubmitAttempt());
      await tester.pumpAndSettle();

      final GradingResult initialResult = _liveResult(controller);
      expect(initialResult.hasAudio, isTrue);
      // A practice run shows its own sections and never a 710 total, a tier,
      // or a pass/fail verdict.
      expect(find.text('Section Results'), findsOneWidget);
      expect(find.text('Score Breakdown'), findsNothing);
      expect(find.text('${initialResult.total710}'), findsNothing);
      expect(find.text('/ 710'), findsNothing);
      expect(find.textContaining('Below 425'), findsNothing);
      expect(find.textContaining('Passing (425+)'), findsNothing);
      expect(find.textContaining('Strong (500+)'), findsNothing);
      expect(
        find.textContaining('no 710 total and no pass/fail verdict'),
        findsOneWidget,
      );
      // Only the practised sections get a tile: writing, listening, reading.
      expect(find.text('Writing'), findsOneWidget);
      expect(find.text('Listening'), findsOneWidget);
      expect(find.text('Reading'), findsOneWidget);
      expect(find.text('Translation'), findsNothing);
      expect(
        find.text('Writing 6-Category Grammar Check'),
        findsOneWidget,
      );
      expect(
        find.textContaining('enviroment'),
        findsOneWidget,
      );
      expect(
        find.textContaining('pay attention on'),
        findsOneWidget,
      );
      expect(find.text('拼写 (spelling): 1'), findsOneWidget);

      expect(
        find.text('Missing Answer Keys (1) — User Key Editor'),
        findsOneWidget,
      );
      final Finder keyField = find.byType(TextField).first;
      await tester.ensureVisible(keyField);
      await tester.pumpAndSettle();
      await tester.enterText(keyField, 'C');
      await tester.pumpAndSettle();

      final GradingResult keyedResult = _liveResult(controller);
      expect(keyedResult.total710, isNot(initialResult.total710));
      await tester.drag(find.byType(ListView).first, const Offset(0, 600));
      await tester.pumpAndSettle();
      // The edited key moves the reading tile, and still no 710 appears.
      expect(find.text('${keyedResult.total710}'), findsNothing);
      expect(find.text('${initialResult.total710}'), findsNothing);
      expect(find.text('/ 710'), findsNothing);
      // The reading tile carries the scoped cloze score, not the full paper's.
      expect(
        find.textContaining('/ 248.5'),
        findsNWidgets(2),
        reason: 'listening and reading each carry their own 248.5 tile',
      );

      final Finder referenceButton = find.text('Show [REFERENCE]');
      await tester.ensureVisible(referenceButton);
      await tester.pumpAndSettle();
      await tester.tap(referenceButton);
      await tester.pumpAndSettle();
      expect(find.text('[REFERENCE]'), findsOneWidget);
      expect(find.text('Hide [REFERENCE]'), findsOneWidget);

      await tester.tap(find.text('Export .md'));
      await tester.pumpAndSettle();
      expect(
        harness.exporter.lastMarkdownFileName,
        'modern_2024_06_1_report.md',
      );
      expect(harness.exporter.lastMarkdownContent, isNotNull);
      expect(
        harness.exporter.lastMarkdownContent,
        contains('2024 Modern Flow Paper'),
      );

      await tester.tap(find.text('Back to Library'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();
      expect(controller.examState, isNull);
      expect(find.text('AK CET-4'), findsOneWidget);

      await tester.tap(find.text('History (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Attempt History'), findsOneWidget);
      expect(find.text('2024 Modern Flow Paper'), findsOneWidget);

      await tester.tap(find.text('Mistakes (2)'));
      await tester.pumpAndSettle();
      expect(find.text('Mistake Notebook'), findsOneWidget);
      expect(find.text('Q1'), findsOneWidget);
      expect(find.text('Q26'), findsOneWidget);

      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();
      expect(
        controller.mistakes.where((MistakeEntry m) => m.mastered).length,
        1,
      );
      final List<MistakeEntry> storedMistakes =
          await harness.storage.listMistakes();
      expect(storedMistakes, hasLength(2));

      await tester.tap(find.widgetWithText(FilterChip, 'Unmastered only'));
      await tester.pumpAndSettle();
      expect(find.text('Mastered'), findsOneWidget);
    });

    testWidgets('a no-listening practice run drops the 461.5 to 710 scale note',
        (WidgetTester tester) async {
      final _FlowHarness harness = await _initializeHarness(tester);
      final AkCet4Controller controller = harness.controller;
      final PaperSummary summary = _findSummary(
        controller,
        'no_listen_2022_12_1',
      );

      await controller.startExam(
        summary,
        const PracticeMode(
          sections: <SectionKind>{SectionKind.reading},
          readingSubTypes: <ReadingSubType>{ReadingSubType.cloze},
          instantReveal: true,
        ),
      );
      await tester.pumpAndSettle();

      controller.dispatch(
        const PickOption(num: QuestionNum(26), option: 'A'),
      );
      controller.dispatch(const SelectClozeBlank(QuestionNum(27)));
      controller.dispatch(
        const PickOption(num: QuestionNum(27), option: 'B'),
      );
      controller.dispatch(const SubmitAttempt());
      await tester.pumpAndSettle();

      final GradingResult result = _liveResult(controller);
      expect(result.hasAudio, isFalse);
      expect(result.total710, lessThan(710));
      // The pro-rating note exists only to explain a 710 total, so a practice
      // run has neither.
      expect(
        find.textContaining('Listening was skipped/inactive'),
        findsNothing,
      );
      expect(find.textContaining('/ 461.5'), findsNothing);
      expect(find.textContaining('pro-rated to'), findsNothing);
      expect(find.textContaining('/ 710'), findsNothing);
      expect(find.text('Skipped (461.5 base)'), findsNothing);
      // Reading was the practised section, so it is the only tile.
      expect(find.textContaining('/ 248.5'), findsOneWidget);
      expect(find.text('Listening'), findsNothing);
      expect(find.text('Writing'), findsNothing);
      expect(find.text('Translation'), findsNothing);
    });

    testWidgets('a no-listening strict mock keeps the 461.5 to 710 scale note',
        (WidgetTester tester) async {
      final _FlowHarness harness = await _initializeHarness(tester);
      final AkCet4Controller controller = harness.controller;
      final PaperSummary summary = _findSummary(
        controller,
        'no_listen_2022_12_1',
      );

      await controller.startExam(summary, const StrictMockMode());
      await tester.pumpAndSettle();

      controller.dispatch(const SubmitAttempt());
      await tester.pump();
      controller.dispatch(
        const PickOption(num: QuestionNum(26), option: 'A'),
      );
      controller.dispatch(const SubmitAttempt());
      await tester.pump();
      controller.dispatch(
        const PickOption(num: QuestionNum(36), option: 'A'),
      );
      controller.dispatch(
        const PickOption(num: QuestionNum(46), option: 'A'),
      );
      controller.dispatch(const SubmitAttempt());
      await tester.pump();
      controller.dispatch(const SubmitAttempt());
      await tester.pumpAndSettle();

      final GradingResult result = _liveResult(controller);
      expect(result.hasAudio, isFalse);
      expect(find.text('Score Breakdown'), findsOneWidget);
      expect(find.text('${result.total710}'), findsOneWidget);
      expect(find.text('/ 710'), findsOneWidget);
      expect(
        find.textContaining('Listening was skipped/inactive'),
        findsOneWidget,
      );
      expect(
        find.textContaining('pro-rated to ${result.total710} / 710'),
        findsOneWidget,
      );
      expect(find.text('Skipped (461.5 base)'), findsOneWidget);
    });

    testWidgets('library hides Shared Audio badge and shows Pre-fetch Audio for 2020_07_1',
        (WidgetTester tester) async {
      _configureDesktopView(tester);
      final String customIndex = jsonEncode(<Map<String, Object?>>[
        <String, Object?>{
          'id': '2020_07_1',
          'title': '2020年7月大学英语四级真题（第1套）',
          'session': '2020.07',
          'set': 1,
          'format': 'modern',
          'source_mode': 'pdf',
          'listening_mode': 'standard',
          'shared_reading_from': null,
          'bili_page': '27',
          'bili_bvid': 'BV1kdz3YkEET',
          'answer_source': 'synthetic fixture',
          'has_listening_keys': true,
          'has_reading_keys': true,
          'has_ref_writing': false,
          'has_ref_translation': false,
          'path': 'modern_2024_06_1.txt',
          'warnings': <String>[],
        },
        <String, Object?>{
          'id': 'modern_2024_06_1',
          'title': '2024 Modern Flow Paper',
          'session': '2024.06',
          'set': 1,
          'format': 'modern',
          'source_mode': 'synthetic',
          'listening_mode': 'standard',
          'shared_reading_from': null,
          'bili_page': '12',
          'answer_source': 'synthetic fixture',
          'has_listening_keys': true,
          'has_reading_keys': true,
          'has_ref_writing': true,
          'has_ref_translation': false,
          'path': 'modern_2024_06_1.txt',
          'warnings': <String>[],
        },
        <String, Object?>{
          'id': 'no_listen_2022_12_1',
          'title': '2022 No Listening Paper',
          'session': '2022.12',
          'set': 1,
          'format': 'modern',
          'source_mode': 'synthetic',
          'listening_mode': 'none',
          'shared_reading_from': null,
          'bili_page': 'none',
          'answer_source': 'synthetic fixture',
          'has_listening_keys': false,
          'has_reading_keys': true,
          'has_ref_writing': false,
          'has_ref_translation': false,
          'path': 'no_listen_2022_12_1.txt',
          'warnings': <String>[],
        },
      ]);
      final _RecordingBiliAudioFetcher fetcher = _RecordingBiliAudioFetcher();
      final InMemoryAudioEnginePort audioEngine = InMemoryAudioEnginePort();
      final AkCet4Controller controller = AkCet4Controller(
        FlutterPaperAssetSource(
          bundle: _TestAssetBundle(<String, String>{
            'assets/papers/papers_index.json': customIndex,
            'assets/papers/modern_2024_06_1.txt': _modernPaperText,
            'assets/papers/no_listen_2022_12_1.txt': _noListeningPaperText,
          }),
        ),
        InMemoryAppStoragePort(),
        fetcher,
        audioEngine,
        InMemoryExportPort(),
        enableTicker: false,
      );
      addTearDown(controller.dispose);
      addTearDown(audioEngine.dispose);

      await controller.initialize();
      await _pumpApp(tester, controller);

      await _selectPaperFromDropdowns(
        tester,
        year: '2022',
        monthLabel: '12月',
        setLabel: 'Set 1 (第1套)',
      );
      expect(find.text('Shared Audio'), findsNothing);
      expect(find.text('No Listening'), findsOneWidget);

      await tester.tap(find.byTooltip('Clear selection'));
      await tester.pumpAndSettle();
      await _selectPaperFromDropdowns(
        tester,
        year: '2020',
        monthLabel: '07月',
        setLabel: 'Set 1 (第1套)',
      );
      expect(find.text('Standard Audio'), findsOneWidget);
      expect(find.text('Shared Audio'), findsNothing);
      expect(find.text('Pre-fetch Audio'), findsOneWidget);
      await tester.tap(find.text('Pre-fetch Audio'));
      await tester.pump();
    });

    test('fetchBiliAudioForPaper passes custom and default biliBvid to fetcher', () async {
      final String customIndex = jsonEncode(<Map<String, Object?>>[
        <String, Object?>{
          'id': '2020_07_1',
          'title': '2020年7月大学英语四级真题（第1套）',
          'session': '2020.07',
          'set': 1,
          'format': 'modern',
          'source_mode': 'pdf',
          'listening_mode': 'standard',
          'shared_reading_from': null,
          'bili_page': '27',
          'bili_bvid': 'BV1kdz3YkEET',
          'answer_source': 'synthetic fixture',
          'has_listening_keys': true,
          'has_reading_keys': true,
          'has_ref_writing': false,
          'has_ref_translation': false,
          'path': 'modern_2024_06_1.txt',
          'warnings': <String>[],
        },
        <String, Object?>{
          'id': 'modern_2024_06_1',
          'title': '2024 Modern Flow Paper',
          'session': '2024.06',
          'set': 1,
          'format': 'modern',
          'source_mode': 'synthetic',
          'listening_mode': 'standard',
          'shared_reading_from': null,
          'bili_page': '12',
          'answer_source': 'synthetic fixture',
          'has_listening_keys': true,
          'has_reading_keys': true,
          'has_ref_writing': true,
          'has_ref_translation': false,
          'path': 'modern_2024_06_1.txt',
          'warnings': <String>[],
        },
      ]);
      final _RecordingBiliAudioFetcher fetcher = _RecordingBiliAudioFetcher();
      final InMemoryAudioEnginePort audioEngine = InMemoryAudioEnginePort();
      final AkCet4Controller controller = AkCet4Controller(
        FlutterPaperAssetSource(
          bundle: _TestAssetBundle(<String, String>{
            'assets/papers/papers_index.json': customIndex,
            'assets/papers/modern_2024_06_1.txt': _modernPaperText,
          }),
        ),
        InMemoryAppStoragePort(),
        fetcher,
        audioEngine,
        InMemoryExportPort(),
        enableTicker: false,
      );
      addTearDown(controller.dispose);
      addTearDown(audioEngine.dispose);

      await controller.initialize();
      await controller.fetchBiliAudioForPaper(
        _findSummary(controller, '2020_07_1'),
      );
      await controller.fetchBiliAudioForPaper(
        _findSummary(controller, 'modern_2024_06_1'),
      );

      expect(fetcher.cachedLookups, <(String, int)>[
        ('BV1kdz3YkEET', 27),
        (StandardListening.defaultBiliBvid, 12),
      ]);
      expect(fetcher.fetchedTracks, <(String, int)>[
        ('BV1kdz3YkEET', 27),
        (StandardListening.defaultBiliBvid, 12),
      ]);
    });
  });

  group('AI prompt copy flow', () {
    testWidgets('library history copy reports the attempt elapsed time',
        (WidgetTester tester) async {
      final _FlowHarness harness = await _initializeHarness(tester);
      final AkCet4Controller controller = harness.controller;
      final PaperSummary summary = _findSummary(
        controller,
        'modern_2024_06_1',
      );

      await controller.startExam(
        summary,
        const PracticeMode(
          sections: <SectionKind>{SectionKind.writing, SectionKind.reading},
          readingSubTypes: <ReadingSubType>{ReadingSubType.cloze},
        ),
      );
      await tester.pumpAndSettle();

      controller.dispatch(const TickElapsed(Millis(90000)));
      await tester.pump();
      controller.dispatch(
        const PickOption(num: QuestionNum(26), option: 'A'),
      );
      controller.dispatch(const SubmitAttempt());
      controller.dispatch(const SubmitAttempt());
      await tester.pumpAndSettle();

      final AttemptRecord record = controller.attempts.single;
      expect(
        record.sectionElapsed[SectionKind.writing],
        const Millis(90000),
      );

      await tester.tap(find.text('Back to Library'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();

      await tester.tap(find.text('History (1)'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Copy MD'));
      await tester.pumpAndSettle();

      final String? copied = harness.exporter.lastCopiedText;
      expect(copied, isNotNull);
      expect(copied, contains('- 各 Section 实际用时: 写作 1 分 30 秒'));
      expect(copied, isNot(contains('写作 0 分 0 秒')));
      expect(copied, contains('## 写作 (Writing)'));
    });

    testWidgets(
        'an answer key edited on the results screen reaches copy and export',
        (WidgetTester tester) async {
      final _FlowHarness harness = await _initializeHarness(tester);
      final AkCet4Controller controller = harness.controller;
      final PaperSummary summary = _findSummary(
        controller,
        'modern_2024_06_1',
      );

      await controller.startExam(summary, const StrictMockMode());
      await tester.pumpAndSettle();

      controller.dispatch(const SubmitAttempt());
      await tester.pump();
      controller.dispatch(const PickOption(num: QuestionNum(1), option: 'A'));
      controller.dispatch(const SubmitAttempt());
      await tester.pump();
      controller.dispatch(
        const PickOption(num: QuestionNum(26), option: 'B'),
      );
      controller.dispatch(
        const PickOption(num: QuestionNum(27), option: 'C'),
      );
      controller.dispatch(
        const PickOption(num: QuestionNum(36), option: 'B'),
      );
      controller.dispatch(
        const PickOption(num: QuestionNum(46), option: 'A'),
      );
      controller.dispatch(const SubmitAttempt());
      await tester.pump();
      controller.dispatch(const SubmitAttempt());
      await tester.pumpAndSettle();

      final int beforeEdit = controller.currentReport()!.result.total710;
      await tester.tap(find.text('Copy AI Prompt'));
      await tester.pumpAndSettle();
      expect(
        harness.exporter.lastCopiedText,
        contains('- 总分: $beforeEdit / 710'),
      );

      final Finder keyField = find.byType(TextField).first;
      await tester.ensureVisible(keyField);
      await tester.pumpAndSettle();
      await tester.enterText(keyField, 'C');
      await tester.pumpAndSettle();

      final int afterEdit = controller.currentReport()!.result.total710;
      expect(afterEdit, isNot(beforeEdit));

      await tester.tap(find.text('Copy AI Prompt'));
      await tester.pumpAndSettle();
      expect(
        harness.exporter.lastCopiedText,
        contains('- 总分: $afterEdit / 710'),
      );
      expect(
        harness.exporter.lastCopiedText,
        isNot(contains('- 总分: $beforeEdit / 710')),
      );

      await tester.tap(find.text('Export .md'));
      await tester.pumpAndSettle();
      expect(
        harness.exporter.lastMarkdownContent,
        contains('- 总分: $afterEdit / 710'),
      );
    });

    testWidgets('strict mock copy and export carry the same full prompt',
        (WidgetTester tester) async {
      final _FlowHarness harness = await _initializeHarness(tester);
      final AkCet4Controller controller = harness.controller;
      final PaperSummary summary = _findSummary(
        controller,
        'no_listen_2022_12_1',
      );

      await controller.startExam(summary, const StrictMockMode());
      await tester.pumpAndSettle();

      controller.dispatch(const SubmitAttempt());
      await tester.pump();
      controller.dispatch(
        const PickOption(num: QuestionNum(26), option: 'A'),
      );
      controller.dispatch(
        const PickOption(num: QuestionNum(27), option: 'B'),
      );
      controller.dispatch(
        const PickOption(num: QuestionNum(36), option: 'A'),
      );
      controller.dispatch(
        const PickOption(num: QuestionNum(46), option: 'A'),
      );
      controller.dispatch(const SubmitAttempt());
      await tester.pump();
      controller.dispatch(const SubmitAttempt());
      await tester.pumpAndSettle();

      final int liveTotal = controller.currentReport()!.result.total710;

      await tester.tap(find.text('Copy AI Prompt'));
      await tester.pumpAndSettle();
      final String? copied = harness.exporter.lastCopiedText;
      expect(copied, isNotNull);
      expect(copied, startsWith('# SYSTEM INSTRUCTION'));
      expect(copied, contains('- 总分: $liveTotal / 710'));
      expect(copied, contains('## 写作 (Writing)'));
      expect(copied, contains('## 翻译 (Translation)'));
      expect(copied, contains('- 各 Section 实际用时: '));
      expect(copied, contains('- 选词填空: '));
      expect(copied, contains('- 段落匹配: '));
      expect(
        copied,
        contains('prompt v${MarkdownReportBuilder.promptVersion}'),
      );

      await tester.tap(find.text('Export .md'));
      await tester.pumpAndSettle();
      expect(harness.exporter.lastMarkdownFileName, 'no_listen_2022_12_1_report.md');
      expect(harness.exporter.lastMarkdownContent, copied);
    });

    testWidgets('practice copy scopes the prompt to the practiced subtype',
        (WidgetTester tester) async {
      final _FlowHarness harness = await _initializeHarness(tester);
      final AkCet4Controller controller = harness.controller;
      final PaperSummary summary = _findSummary(
        controller,
        'modern_2024_06_1',
      );

      await controller.startExam(
        summary,
        const PracticeMode(
          sections: <SectionKind>{SectionKind.reading},
          readingSubTypes: <ReadingSubType>{ReadingSubType.cloze},
        ),
      );
      await tester.pumpAndSettle();

      controller.dispatch(
        const PickOption(num: QuestionNum(26), option: 'B'),
      );
      controller.dispatch(
        const PickOption(num: QuestionNum(27), option: 'C'),
      );
      controller.dispatch(const SubmitAttempt());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Copy AI Prompt'));
      await tester.pumpAndSettle();
      final String? copied = harness.exporter.lastCopiedText;
      expect(copied, isNotNull);
      expect(copied, contains('- 练习范围: 阅读（选词填空）'));
      expect(copied, contains('**选词填空答题卡:**'));
      expect(copied, contains('- 选词填空: '));
      expect(copied, isNot(contains('- 总分:')));
      expect(copied, isNot(contains('## 写作 (Writing)')));
      expect(copied, isNot(contains('### 段落匹配')));
      expect(copied, isNot(contains('### 仔细阅读')));
    });
  });

  group('Strict mock results screen', () {
    testWidgets('an untouched strict mock still shows the 710 total and tier',
        (WidgetTester tester) async {
      final _FlowHarness harness = await _initializeHarness(tester);
      final AkCet4Controller controller = harness.controller;
      final PaperSummary summary = _findSummary(
        controller,
        'no_listen_2022_12_1',
      );

      await controller.startExam(summary, const StrictMockMode());
      await tester.pumpAndSettle();

      // Submit every section without answering anything.
      controller.dispatch(const SubmitAttempt());
      await tester.pump();
      controller.dispatch(const SubmitAttempt());
      await tester.pump();
      controller.dispatch(const SubmitAttempt());
      await tester.pump();
      controller.dispatch(const SubmitAttempt());
      await tester.pumpAndSettle();

      final GradingResult result = _liveResult(controller);
      expect(controller.examState!.phase, isA<GradedPhase>());
      expect(find.text('Score Breakdown'), findsOneWidget);
      expect(find.text('${result.total710}'), findsOneWidget);
      expect(find.text('/ 710'), findsOneWidget);
      // The tier badge and its pass/fail colour are still rendered.
      expect(find.textContaining('425'), findsWidgets);
      expect(find.text('Section Results'), findsNothing);
      // Every section gets a tile, including the untouched ones.
      expect(find.text('Writing'), findsOneWidget);
      expect(find.text('Reading'), findsOneWidget);
      expect(find.text('Translation'), findsOneWidget);
      expect(find.text('Listening'), findsOneWidget);
    });
  });

  group('History list and live score agreement', () {
    testWidgets('a history row shows the same regraded score as its prompt',
        (WidgetTester tester) async {
      final _FlowHarness harness = await _initializeHarness(tester);
      final AkCet4Controller controller = harness.controller;
      final PaperSummary summary = _findSummary(
        controller,
        'no_listen_2022_12_1',
      );

      await controller.startExam(summary, const StrictMockMode());
      await tester.pumpAndSettle();

      controller.dispatch(const SubmitAttempt());
      await tester.pump();
      // Answer the whole reading section before submitting it.
      controller.dispatch(
        const PickOption(num: QuestionNum(26), option: 'A'),
      );
      controller.dispatch(
        const PickOption(num: QuestionNum(36), option: 'A'),
      );
      // The paper's own key for Q46 is A, so answering B grades as wrong.
      controller.dispatch(
        const PickOption(num: QuestionNum(46), option: 'B'),
      );
      controller.dispatch(const SubmitAttempt());
      await tester.pump();
      controller.dispatch(const SubmitAttempt());
      await tester.pumpAndSettle();

      // The grade frozen at submit, before any answer key is edited.
      final int frozenTotal = controller.attempts.single.result.total710;
      final int liveTotal = controller.currentReport()!.result.total710;
      expect(liveTotal, frozenTotal);

      // Correct a key the paper got wrong, so a regrade moves the score.
      await controller.saveUserKey(const QuestionNum(46), 'B');
      final int regradedTotal = controller.currentReport()!.result.total710;
      expect(regradedTotal, isNot(frozenTotal));

      // The stored attempt keeps its frozen grade; only a regrade knows better.
      expect(controller.attempts.single.result.total710, frozenTotal);

      await tester.tap(find.text('Back to Library'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('History'));
      await tester.pumpAndSettle();

      // The row must show the regraded total, not the frozen one.
      expect(find.text('$regradedTotal / 710'), findsOneWidget);
      expect(find.text('$frozenTotal / 710'), findsNothing);

      // And the prompt the same row copies must carry that same total.
      await tester.tap(find.text('Copy MD'));
      await tester.pumpAndSettle();
      expect(
        harness.exporter.lastCopiedText,
        contains('- 总分: $regradedTotal / 710'),
      );
      expect(
        harness.exporter.lastCopiedText,
        isNot(contains('- 总分: $frozenTotal / 710')),
      );
    });

    testWidgets('a practice history row shows its sections and no 710',
        (WidgetTester tester) async {
      final _FlowHarness harness = await _initializeHarness(tester);
      final AkCet4Controller controller = harness.controller;
      final PaperSummary summary = _findSummary(
        controller,
        'modern_2024_06_1',
      );

      await controller.startExam(
        summary,
        const PracticeMode(
          sections: <SectionKind>{SectionKind.reading},
          readingSubTypes: <ReadingSubType>{ReadingSubType.cloze},
        ),
      );
      await tester.pumpAndSettle();

      controller.dispatch(
        const PickOption(num: QuestionNum(26), option: 'B'),
      );
      controller.dispatch(const SubmitAttempt());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Back to Library'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('History'));
      await tester.pumpAndSettle();

      expect(find.textContaining('/ 710'), findsNothing);
      expect(find.textContaining('Reading '), findsOneWidget);

      await tester.tap(find.text('Copy MD'));
      await tester.pumpAndSettle();
      final String? copied = harness.exporter.lastCopiedText;
      expect(copied, contains('## 分项得分'));
      expect(copied, isNot(contains('- 总分:')));
      expect(copied, isNot(contains('## 得分总览')));
    });
  });

  group('Score display', () {
    testWidgets(
        'a perfect mock shows 106.5 / 106.5 and keeps its total at 710',
        (WidgetTester tester) async {
      final _FlowHarness harness = await _initializeHarness(tester);
      final AkCet4Controller controller = harness.controller;
      final PaperSummary summary = _findSummary(
        controller,
        'modern_2024_06_1',
      );

      await controller.startExam(summary, const StrictMockMode());
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextField).first,
        _perfectWritingDraft,
      );
      await tester.pump();
      controller.dispatch(const SubmitAttempt());
      await tester.pump();

      controller.dispatch(const PickOption(num: QuestionNum(1), option: 'A'));
      controller.dispatch(const PickOption(num: QuestionNum(2), option: 'B'));
      controller.dispatch(const SubmitAttempt());
      await tester.pump();

      controller.dispatch(const PickOption(num: QuestionNum(26), option: 'A'));
      controller.dispatch(const PickOption(num: QuestionNum(36), option: 'B'));
      controller.dispatch(const PickOption(num: QuestionNum(46), option: 'A'));
      controller.dispatch(const SubmitAttempt());
      await tester.pump();

      await tester.enterText(
        find.byType(TextField).first,
        _perfectTranslationDraft,
      );
      await tester.pump();
      controller.dispatch(const SubmitAttempt());
      await tester.pumpAndSettle();

      // The grade itself still rounds each fractional maximum up; the score
      // tiles are what has to stay inside them.
      final GradingResult result = _liveResult(controller);
      expect(result.writing15, 15);
      expect(result.translation15, 15);
      expect(result.total710, greaterThan(710));

      expect(find.text('106.5 / 106.5'), findsNWidgets(2));
      expect(find.text('248.5 / 248.5'), findsNWidgets(2));
      expect(find.text('107 / 106.5'), findsNothing);
      expect(find.text('710'), findsOneWidget);
      expect(find.text('${result.total710}'), findsNothing);

      await tester.tap(find.text('Copy AI Prompt'));
      await tester.pumpAndSettle();
      final String? copied = harness.exporter.lastCopiedText;
      expect(copied, contains('- 写作: 106.5 / 106.5'));
      expect(copied, contains('- 翻译: 106.5 / 106.5'));
      expect(copied, contains('- 总分: 710 / 710'));

      await tester.tap(find.text('Back to Library'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('History'));
      await tester.pumpAndSettle();

      expect(find.text('710 / 710'), findsOneWidget);
      expect(find.text('${result.total710} / 710'), findsNothing);
    });

    testWidgets(
        'a perfect practice row reads 106.5 / 106.5 around its slash',
        (WidgetTester tester) async {
      final _FlowHarness harness = await _initializeHarness(tester);
      final AkCet4Controller controller = harness.controller;
      final PaperSummary summary = _findSummary(
        controller,
        'modern_2024_06_1',
      );

      await controller.startExam(
        summary,
        const PracticeMode(
          sections: <SectionKind>{
            SectionKind.writing,
            SectionKind.translation,
          },
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextField).first,
        _perfectWritingDraft,
      );
      await tester.pump();
      controller.dispatch(const SubmitAttempt());
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextField).first,
        _perfectTranslationDraft,
      );
      await tester.pump();
      controller.dispatch(const SubmitAttempt());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Back to Library'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('History'));
      await tester.pumpAndSettle();

      expect(find.textContaining('/ 710'), findsNothing);
      expect(
        find.text('Writing 106.5 / 106.5 · Translation 106.5 / 106.5'),
        findsOneWidget,
      );
    });
  });
}
