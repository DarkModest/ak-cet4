import 'dart:async';

import 'package:cet4_core/cet4_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/ak_cet4_controller.dart';
import '../../l10n/app_strings.dart';
import '../../theme/ak_cet4_theme.dart';
import '../exam/option_badge.dart';

enum _ReviewFilter { all, wrongOnly, flaggedOnly }

class ResultsScreen extends StatefulWidget {
  const ResultsScreen({
    super.key,
    required this.controller,
  });

  final AkCet4Controller controller;

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> {
  static const List<GrammarErrorType> _sixCategories = <GrammarErrorType>[
    GrammarErrorType.article,
    GrammarErrorType.sv,
    GrammarErrorType.collocation,
    GrammarErrorType.spelling,
    GrammarErrorType.chinglish,
    GrammarErrorType.tense,
  ];

  final Map<int, TextEditingController> _keyControllers =
      <int, TextEditingController>{};
  final Set<int> _expandedQuestions = <int>{};
  _ReviewFilter _reviewFilter = _ReviewFilter.all;
  bool? _showUserKeysOverride;
  bool _showWritingRef = false;
  bool _showTranslationRef = false;

  @override
  void dispose() {
    for (final TextEditingController c in _keyControllers.values) {
      c.dispose();
    }
    _keyControllers.clear();
    super.dispose();
  }

  TextEditingController _controllerForKey(QuestionNum num, String initialText) {
    final TextEditingController? existing = _keyControllers[num.value];
    if (existing != null) {
      return existing;
    }
    final TextEditingController created =
        TextEditingController(text: initialText);
    _keyControllers[num.value] = created;
    return created;
  }

  @override
  Widget build(BuildContext context) {
    final AkCet4Tokens tokens = AkCet4Tokens.of(context);
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (BuildContext context, Widget? _) {
        final AkCet4Controller controller = widget.controller;
        final AppStrings s = AppStrings.of(context);
        final ExamState? state = controller.examState;
        final ExamPaper? paper = controller.currentPaper;
        final ExamPhase? phase = state?.phase;

        if (state == null || paper == null || phase is! GradedPhase) {
          return Scaffold(
            backgroundColor: tokens.bgPage,
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      s.noGradedResults,
                      style: TextStyle(
                        fontSize: 16,
                        color: tokens.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => unawaited(controller.exitToLibrary()),
                      child: Text(s.backToLibraryLabel),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final GradingResult result = _computeLiveResult(
          controller: controller,
          paper: paper,
          state: state,
          phaseResult: phase.result,
        );

        final List<_EditableKeyTarget> missingKeyTargets =
            _collectMissingKeyTargets(paper, result.hasAudio, s);
        final bool showUserKeys =
            _showUserKeysOverride ?? missingKeyTargets.isNotEmpty;

        return Scaffold(
          backgroundColor: tokens.bgPage,
          body: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _buildTopBar(context, tokens, controller, paper, s),
                Expanded(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1120),
                      child: ListView(
                        padding: const EdgeInsets.all(16),
                        children: <Widget>[
                          _buildScoreBreakdownCard(
                            tokens,
                            state,
                            result,
                            s,
                          ),
                          const SizedBox(height: 16),
                          _buildUserKeysCard(
                            tokens,
                            controller,
                            paper,
                            missingKeyTargets,
                            showUserKeys,
                            s,
                          ),
                          const SizedBox(height: 16),
                          _buildWritingGrammarCard(
                            tokens,
                            paper,
                            state,
                            s,
                          ),
                          const SizedBox(height: 16),
                          _buildObjectiveReviewSection(
                            tokens,
                            paper,
                            state,
                            result,
                            s,
                          ),
                          const SizedBox(height: 16),
                          _buildTranslationGrammarCard(
                            tokens,
                            paper,
                            state,
                            s,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  GradingResult _computeLiveResult({
    required AkCet4Controller controller,
    required ExamPaper paper,
    required ExamState state,
    required GradingResult phaseResult,
  }) {
    final Set<QuestionNum> listeningNums = <QuestionNum>{
      for (final McqQuestion q in paper.listeningQuestions) q.num,
    };
    final Map<QuestionNum, String> userListeningKeys = <QuestionNum, String>{};
    final Map<QuestionNum, String> userReadingKeys = <QuestionNum, String>{};

    for (final MapEntry<QuestionNum, String> entry
        in controller.activeUserKeys.entries) {
      if (listeningNums.contains(entry.key)) {
        userListeningKeys[entry.key] = entry.value;
      } else if (paper.readingQuestionSubType(entry.key) != null) {
        userReadingKeys[entry.key] = entry.value;
      }
    }

    return ExamGrader.grade(
      paper: paper,
      writingDraft: state.writingDraft,
      translationDraft: state.translationDraft,
      listeningAnswers: state.listeningAnswers,
      readingAnswers: state.readingAnswers,
      hasAudio: phaseResult.hasAudio,
      userListeningKeys: userListeningKeys,
      userReadingKeys: userReadingKeys,
    );
  }

  Widget _buildTopBar(
    BuildContext context,
    AkCet4Tokens tokens,
    AkCet4Controller controller,
    ExamPaper paper,
    AppStrings s,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        border: Border(bottom: BorderSide(color: tokens.borderHairline)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              OutlinedButton.icon(
                onPressed: () => unawaited(controller.exitToLibrary()),
                icon: const Icon(Icons.arrow_back_rounded, size: 16),
                label: Text(s.backToLibraryLabel),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 340),
                child: Text(
                  paper.summary.title,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              OutlinedButton.icon(
                onPressed: () =>
                    unawaited(_handleExport(context, controller, s)),
                icon: const Icon(Icons.download_rounded, size: 16),
                label: Text(s.exportMdLabel),
              ),
              FilledButton.icon(
                onPressed: () =>
                    unawaited(_handleCopyPrompt(context, controller, s)),
                icon: const Icon(Icons.copy_rounded, size: 16),
                label: Text(s.copyAiPromptLabel),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _handleExport(
    BuildContext context,
    AkCet4Controller controller,
    AppStrings s,
  ) async {
    final ExportOutcome outcome = await controller.exportCurrentReport();
    if (!context.mounted) {
      return;
    }
    final String message = switch (outcome) {
      ExportSaved(:final String location) => s.reportExported(location),
      ExportCancelled() => s.exportCancelled,
      ExportFailed(:final String message) => s.exportFailed(message),
    };
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _handleCopyPrompt(
    BuildContext context,
    AkCet4Controller controller,
    AppStrings s,
  ) async {
    await controller.copyCurrentReport();
    if (!context.mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(s.aiPromptCopied),
      ),
    );
  }

  Widget _buildScoreBreakdownCard(
    AkCet4Tokens tokens,
    ExamState state,
    GradingResult result,
    AppStrings s,
  ) {
    final int totalHits =
        (result.hasAudio ? result.lCorrect : 0) + result.rCorrect;
    final int totalObj =
        (result.hasAudio ? result.lTotal : 0) + result.rTotal;
    final String accuracyStr =
        totalObj > 0 ? '${(totalHits / totalObj * 100).round()}%' : '—';
    final int totalMs = state.sectionElapsed.values.fold<int>(
      0,
      (int acc, Millis m) => acc + m.value,
    );
    final Color totalColor =
        result.total710 >= 425 ? tokens.statusPass : tokens.statusError;
    final String tierLabel = result.total710 >= 500
        ? s.tierStrong
        : result.total710 >= 425
            ? s.tierPassing
            : s.tierBelow;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tokens.borderHairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Wrap(
            spacing: 16,
            runSpacing: 12,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    s.scoreBreakdownTitle,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: tokens.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Text(
                        '${result.total710}',
                        style: AkCet4Theme.tabularStyle(
                          TextStyle(
                            fontSize: 36,
                            fontWeight: FontWeight.w800,
                            color: totalColor,
                          ),
                        ),
                      ),
                      Text(
                        '/ 710',
                        style: AkCet4Theme.tabularStyle(
                          TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: tokens.textMuted,
                          ),
                        ),
                      ),
                      _buildTag(
                        label: tierLabel,
                        fg: totalColor,
                        bg: result.total710 >= 425
                            ? tokens.statusPassBg
                            : tokens.statusErrorBg,
                      ),
                    ],
                  ),
                ],
              ),
              Wrap(
                spacing: 16,
                runSpacing: 8,
                children: <Widget>[
                  _buildMetricPill(
                    tokens,
                    label: s.objectiveHitsLabel,
                    value: '$totalHits / $totalObj',
                  ),
                  _buildMetricPill(
                    tokens,
                    label: s.accuracyLabel,
                    value: accuracyStr,
                  ),
                  _buildMetricPill(
                    tokens,
                    label: s.totalTimeLabel,
                    value: _formatDuration(Millis(totalMs)),
                  ),
                ],
              ),
            ],
          ),
          if (!result.hasAudio) ...<Widget>[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: tokens.statusFlagBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                s.noAudioScaleNote(result.rawSubtotal, result.total710),
                style: AkCet4Theme.tabularStyle(
                  TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: tokens.statusFlag,
                  ),
                ),
              ),
            ),
          ],
          if (!result.hasKey) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: tokens.statusErrorBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                s.noObjectiveKeysWarning,
                style: TextStyle(
                  fontSize: 12,
                  color: tokens.statusError,
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              const double spacing = 10;
              final double width = constraints.maxWidth;
              final int cols = width >= 720
                  ? 4
                  : width >= 420
                      ? 2
                      : 1;
              final double itemWidth = (width - spacing * (cols - 1)) / cols;
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: <Widget>[
                  SizedBox(
                    width: itemWidth,
                    child: _buildSubScoreTile(
                      tokens,
                      title: s.sectionName(SectionKind.writing),
                      score: '${result.w710}',
                      maxScore: '106.5',
                      detail: s.est15Detail(result.writing15),
                    ),
                  ),
                  SizedBox(
                    width: itemWidth,
                    child: _buildSubScoreTile(
                      tokens,
                      title: s.sectionName(SectionKind.listening),
                      score: result.hasAudio ? '${result.l710}' : '—',
                      maxScore: '248.5',
                      detail: result.hasAudio
                          ? s.correctCountDetail(result.lCorrect, result.lTotal)
                          : s.skippedListeningDetail,
                    ),
                  ),
                  SizedBox(
                    width: itemWidth,
                    child: _buildSubScoreTile(
                      tokens,
                      title: s.sectionName(SectionKind.reading),
                      score: '${result.r710}',
                      maxScore: '248.5',
                      detail:
                          s.correctCountDetail(result.rCorrect, result.rTotal),
                    ),
                  ),
                  SizedBox(
                    width: itemWidth,
                    child: _buildSubScoreTile(
                      tokens,
                      title: s.sectionName(SectionKind.translation),
                      score: '${result.t710}',
                      maxScore: '106.5',
                      detail: s.est15Detail(result.translation15),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildMetricPill(
    AkCet4Tokens tokens, {
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: tokens.bgPage,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: tokens.borderHairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: TextStyle(fontSize: 11, color: tokens.textMuted),
          ),
          Text(
            value,
            style: AkCet4Theme.tabularStyle(
              TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: tokens.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubScoreTile(
    AkCet4Tokens tokens, {
    required String title,
    required String score,
    required String maxScore,
    required String detail,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tokens.bgPage,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: tokens.borderHairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: tokens.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '$score / $maxScore',
            style: AkCet4Theme.tabularStyle(
              TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: tokens.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            detail,
            style: AkCet4Theme.tabularStyle(
              TextStyle(fontSize: 11, color: tokens.textMuted),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUserKeysCard(
    AkCet4Tokens tokens,
    AkCet4Controller controller,
    ExamPaper paper,
    List<_EditableKeyTarget> missingTargets,
    bool expanded,
    AppStrings s,
  ) {
    final List<_EditableKeyTarget> allTargets = _collectAllKeyTargets(paper, s);
    final List<_EditableKeyTarget> displayTargets =
        missingTargets.isNotEmpty ? missingTargets : allTargets;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tokens.borderHairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap: () => setState(() => _showUserKeysOverride = !expanded),
            child: Row(
              children: <Widget>[
                Icon(Icons.vpn_key_outlined, size: 18, color: tokens.accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    missingTargets.isNotEmpty
                        ? s.missingAnswerKeysHeader(missingTargets.length)
                        : s.userKeyOverridesHeader(
                            controller.activeUserKeys.length,
                          ),
                    style: AkCet4Theme.tabularStyle(
                      TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: tokens.textPrimary,
                      ),
                    ),
                  ),
                ),
                Icon(
                  expanded
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  color: tokens.textSecondary,
                ),
              ],
            ),
          ),
          if (expanded) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              s.userKeysHelperText,
              style: TextStyle(fontSize: 12, color: tokens.textSecondary),
            ),
            const SizedBox(height: 12),
            if (displayTargets.isEmpty)
              Text(
                s.noObjectiveQuestionsInPaper,
                style: TextStyle(fontSize: 13, color: tokens.textMuted),
              )
            else
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: <Widget>[
                  for (final _EditableKeyTarget target in displayTargets)
                    _buildSingleKeyEditor(tokens, controller, target),
                ],
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildSingleKeyEditor(
    AkCet4Tokens tokens,
    AkCet4Controller controller,
    _EditableKeyTarget target,
  ) {
    final String currentVal =
        controller.activeUserKeys[target.num] ?? target.builtInKey;
    final TextEditingController textController =
        _controllerForKey(target.num, currentVal);

    return Container(
      width: 136,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: tokens.bgPage,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: tokens.borderHairline),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Q${target.num.value}',
                  style: AkCet4Theme.tabularStyle(
                    TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: tokens.textPrimary,
                    ),
                  ),
                ),
                Text(
                  target.sectionLabel,
                  style: TextStyle(fontSize: 10, color: tokens.textMuted),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 48,
            child: TextField(
              controller: textController,
              textAlign: TextAlign.center,
              maxLength: 1,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                counterText: '',
                hintText: '?',
                isDense: true,
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 6,
                ),
              ),
              onChanged: (String value) {
                unawaited(controller.saveUserKey(target.num, value));
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWritingGrammarCard(
    AkCet4Tokens tokens,
    ExamPaper paper,
    ExamState state,
    AppStrings s,
  ) {
    return _buildSubjectiveGrammarCard(
      tokens: tokens,
      s: s,
      title: s.writingGrammarTitle,
      draft: state.writingDraft,
      wordCount: GrammarChecker.countWords(state.writingDraft),
      errors: GrammarChecker.detectErrors(state.writingDraft),
      referenceText: paper.references.writing,
      showReference: _showWritingRef,
      onToggleReference: () =>
          setState(() => _showWritingRef = !_showWritingRef),
    );
  }

  Widget _buildTranslationGrammarCard(
    AkCet4Tokens tokens,
    ExamPaper paper,
    ExamState state,
    AppStrings s,
  ) {
    return _buildSubjectiveGrammarCard(
      tokens: tokens,
      s: s,
      title: s.translationGrammarTitle,
      draft: state.translationDraft,
      wordCount: GrammarChecker.countWords(state.translationDraft),
      errors: GrammarChecker.detectErrors(state.translationDraft),
      referenceText: paper.references.translation,
      showReference: _showTranslationRef,
      onToggleReference: () =>
          setState(() => _showTranslationRef = !_showTranslationRef),
    );
  }

  Widget _buildSubjectiveGrammarCard({
    required AkCet4Tokens tokens,
    required AppStrings s,
    required String title,
    required String draft,
    required int wordCount,
    required List<GrammarError> errors,
    required String? referenceText,
    required bool showReference,
    required VoidCallback onToggleReference,
  }) {
    final Map<GrammarErrorType, List<GrammarError>> grouped =
        <GrammarErrorType, List<GrammarError>>{};
    for (final GrammarError err in errors) {
      grouped.putIfAbsent(err.type, () => <GrammarError>[]).add(err);
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tokens.borderHairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Wrap(
            spacing: 10,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text(
                title,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: tokens.textPrimary,
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  _buildTag(
                    label: s.wordCountLabel(wordCount),
                    fg: tokens.textSecondary,
                    bg: tokens.bgSubtle,
                  ),
                  const SizedBox(width: 8),
                  if (referenceText != null && referenceText.trim().isNotEmpty)
                    OutlinedButton.icon(
                      onPressed: onToggleReference,
                      icon: Icon(
                        showReference
                            ? Icons.visibility_off_outlined
                            : Icons.compare_arrows_rounded,
                        size: 16,
                      ),
                      label: Text(
                        showReference
                            ? s.hideReferenceLabel
                            : s.showReferenceLabel,
                      ),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final GrammarErrorType cat in _sixCategories)
                _buildCategoryCountChip(
                  tokens,
                  cat,
                  grouped[cat]?.length ?? 0,
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (errors.isEmpty)
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: tokens.statusPassBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                s.noGrammarIssues,
                style: TextStyle(
                  fontSize: 13,
                  color: tokens.statusPass,
                ),
              ),
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (final GrammarError err in errors)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: tokens.bgPage,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: tokens.borderHairline),
                      ),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          _buildTag(
                            label: '${err.type.label} (${err.type.key})',
                            fg: err.type == GrammarErrorType.empty
                                ? tokens.statusError
                                : tokens.statusFlag,
                            bg: err.type == GrammarErrorType.empty
                                ? tokens.statusErrorBg
                                : tokens.statusFlagBg,
                          ),
                          Text(
                            err.message,
                            style: TextStyle(
                              fontSize: 13,
                              color: tokens.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          if (showReference &&
              referenceText != null &&
              referenceText.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            const Divider(),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final bool sideBySide = constraints.maxWidth >= 740;
                final Widget draftBox = _buildComparisonPane(
                  tokens,
                  label: s.yourResponseLabel,
                  text: draft.trim().isEmpty
                      ? s.noResponsePlaceholder
                      : draft,
                );
                final Widget refBox = _buildComparisonPane(
                  tokens,
                  label: s.referenceBadge,
                  text: referenceText,
                  highlightAccent: true,
                );
                if (sideBySide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(child: draftBox),
                      const SizedBox(width: 12),
                      Expanded(child: refBox),
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    draftBox,
                    const SizedBox(height: 10),
                    refBox,
                  ],
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCategoryCountChip(
    AkCet4Tokens tokens,
    GrammarErrorType type,
    int count,
  ) {
    final bool hasHits = count > 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: hasHits ? tokens.statusFlagBg : tokens.bgPage,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: hasHits ? tokens.statusFlag : tokens.borderHairline,
        ),
      ),
      child: Text(
        '${type.label} (${type.key}): $count',
        style: AkCet4Theme.tabularStyle(
          TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: hasHits ? tokens.statusFlag : tokens.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildComparisonPane(
    AkCet4Tokens tokens, {
    required String label,
    required String text,
    bool highlightAccent = false,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: highlightAccent ? tokens.accentTint : tokens.bgPage,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: highlightAccent ? tokens.accent : tokens.borderHairline,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: highlightAccent ? tokens.accent : tokens.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          SelectableText(
            text,
            style: AkCet4Theme.passageStyle(tokens, scale: 0.9),
          ),
        ],
      ),
    );
  }

  Widget _buildObjectiveReviewSection(
    AkCet4Tokens tokens,
    ExamPaper paper,
    ExamState state,
    GradingResult result,
    AppStrings s,
  ) {
    final List<QuestionGradeDetail> clozeDetails = <QuestionGradeDetail>[];
    final List<QuestionGradeDetail> matchDetails = <QuestionGradeDetail>[];
    final List<QuestionGradeDetail> carefulDetails = <QuestionGradeDetail>[];
    final List<QuestionGradeDetail> otherReading = <QuestionGradeDetail>[];

    for (final QuestionGradeDetail detail in result.rDetails) {
      switch (paper.readingQuestionSubType(detail.num)) {
        case ReadingSubType.cloze:
          clozeDetails.add(detail);
        case ReadingSubType.match:
          matchDetails.add(detail);
        case ReadingSubType.careful:
          carefulDetails.add(detail);
        case null:
          otherReading.add(detail);
      }
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tokens.borderHairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Wrap(
            spacing: 12,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text(
                s.objectiveReviewTitle,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: tokens.textPrimary,
                ),
              ),
              Wrap(
                spacing: 6,
                children: <Widget>[
                  FilterChip(
                    label: Text(s.filterAll),
                    selected: _reviewFilter == _ReviewFilter.all,
                    onSelected: (bool _) =>
                        setState(() => _reviewFilter = _ReviewFilter.all),
                  ),
                  FilterChip(
                    label: Text(s.wrongOnlyFilter),
                    selected: _reviewFilter == _ReviewFilter.wrongOnly,
                    onSelected: (bool _) =>
                        setState(() => _reviewFilter = _ReviewFilter.wrongOnly),
                  ),
                  FilterChip(
                    label: Text(s.flaggedOnlyFilter),
                    selected: _reviewFilter == _ReviewFilter.flaggedOnly,
                    onSelected: (bool _) => setState(
                      () => _reviewFilter = _ReviewFilter.flaggedOnly,
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (result.hasAudio && result.lDetails.isNotEmpty) ...<Widget>[
            const SizedBox(height: 16),
            _buildReviewGroup(
              tokens: tokens,
              paper: paper,
              state: state,
              groupTitle: s.sectionName(SectionKind.listening),
              details: result.lDetails,
              isListening: true,
              s: s,
            ),
          ],
          if (clozeDetails.isNotEmpty) ...<Widget>[
            const SizedBox(height: 16),
            _buildReviewGroup(
              tokens: tokens,
              paper: paper,
              state: state,
              groupTitle: s.readingClozeGroup,
              details: clozeDetails,
              isListening: false,
              s: s,
            ),
          ],
          if (matchDetails.isNotEmpty) ...<Widget>[
            const SizedBox(height: 16),
            _buildReviewGroup(
              tokens: tokens,
              paper: paper,
              state: state,
              groupTitle: s.readingMatchGroup,
              details: matchDetails,
              isListening: false,
              s: s,
            ),
          ],
          if (carefulDetails.isNotEmpty) ...<Widget>[
            const SizedBox(height: 16),
            _buildReviewGroup(
              tokens: tokens,
              paper: paper,
              state: state,
              groupTitle: s.readingCarefulGroup,
              details: carefulDetails,
              isListening: false,
              s: s,
            ),
          ],
          if (otherReading.isNotEmpty) ...<Widget>[
            const SizedBox(height: 16),
            _buildReviewGroup(
              tokens: tokens,
              paper: paper,
              state: state,
              groupTitle: s.readingOtherGroup,
              details: otherReading,
              isListening: false,
              s: s,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildReviewGroup({
    required AkCet4Tokens tokens,
    required ExamPaper paper,
    required ExamState state,
    required String groupTitle,
    required List<QuestionGradeDetail> details,
    required bool isListening,
    required AppStrings s,
  }) {
    final List<QuestionGradeDetail> filtered = details.where((
      QuestionGradeDetail d,
    ) {
      return switch (_reviewFilter) {
        _ReviewFilter.all => true,
        _ReviewFilter.wrongOnly => d.isCorrect == false,
        _ReviewFilter.flaggedOnly => state.flaggedQuestions.contains(d.num),
      };
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          groupTitle,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: tokens.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        if (filtered.isEmpty)
          Text(
            s.noQuestionsMatchFilter,
            style: TextStyle(fontSize: 12, color: tokens.textMuted),
          )
        else
          for (final QuestionGradeDetail d in filtered)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _buildQuestionReviewTile(
                tokens,
                paper: paper,
                state: state,
                detail: d,
                isListening: isListening,
                s: s,
              ),
            ),
      ],
    );
  }

  Widget _buildQuestionReviewTile(
    AkCet4Tokens tokens, {
    required ExamPaper paper,
    required ExamState state,
    required QuestionGradeDetail detail,
    required bool isListening,
    required AppStrings s,
  }) {
    final bool flagged = state.flaggedQuestions.contains(detail.num);
    final bool expanded = _expandedQuestions.contains(detail.num.value);
    final Color statusFg = detail.isCorrect == true
        ? tokens.statusPass
        : detail.isCorrect == false
            ? tokens.statusError
            : tokens.textSecondary;
    final Color statusBg = detail.isCorrect == true
        ? tokens.statusPassBg
        : detail.isCorrect == false
            ? tokens.statusErrorBg
            : tokens.bgSubtle;
    final String statusText = detail.isCorrect == true
        ? s.statusCorrect
        : detail.isCorrect == false
            ? s.statusWrong
            : s.statusNoKey;
    final String userStr = detail.userAnswer.isEmpty ? '—' : detail.userAnswer;
    final String keyStr =
        detail.correctAnswer.isEmpty ? '?' : detail.correctAnswer;

    return Container(
      decoration: BoxDecoration(
        color: tokens.bgPage,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: detail.isCorrect == false
              ? tokens.statusError
              : tokens.borderHairline,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () {
              setState(() {
                if (!_expandedQuestions.remove(detail.num.value)) {
                  _expandedQuestions.add(detail.num.value);
                }
              });
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Wrap(
                spacing: 10,
                runSpacing: 6,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Text(
                        'Q${detail.num.value}',
                        style: AkCet4Theme.tabularStyle(
                          TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: tokens.textPrimary,
                          ),
                        ),
                      ),
                      _buildTag(label: statusText, fg: statusFg, bg: statusBg),
                      if (flagged)
                        _buildTag(
                          label: s.flaggedLabel,
                          fg: tokens.statusFlag,
                          bg: tokens.statusFlagBg,
                        ),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        s.youLabel(userStr),
                        style: AkCet4Theme.tabularStyle(
                          TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: statusFg,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        s.keyLabel(keyStr),
                        style: AkCet4Theme.tabularStyle(
                          TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: tokens.statusPass,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        expanded
                            ? Icons.expand_less_rounded
                            : Icons.expand_more_rounded,
                        size: 18,
                        color: tokens.textSecondary,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (expanded) ...<Widget>[
            const Divider(),
            Padding(
              padding: const EdgeInsets.all(12),
              child: _buildQuestionStemPreview(
                tokens: tokens,
                paper: paper,
                detail: detail,
                isListening: isListening,
                s: s,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildQuestionStemPreview({
    required AkCet4Tokens tokens,
    required ExamPaper paper,
    required QuestionGradeDetail detail,
    required bool isListening,
    required AppStrings s,
  }) {
    if (isListening) {
      final McqQuestion? q = _findListeningQuestion(paper, detail.num);
      if (q == null) {
        return Text(
          s.listeningStemUnavailable(detail.num.value),
          style: TextStyle(fontSize: 13, color: tokens.textSecondary),
        );
      }
      return _buildMcqPreview(tokens, q);
    }

    final ReadingSubType? subType = paper.readingQuestionSubType(detail.num);
    switch (subType) {
      case ReadingSubType.careful:
        final McqQuestion? q = paper.findCarefulQuestion(detail.num);
        return q != null
            ? _buildMcqPreview(tokens, q)
            : Text(
                s.carefulQuestionUnavailable,
                style: TextStyle(fontSize: 13, color: tokens.textSecondary),
              );
      case ReadingSubType.match:
        final MatchStatement? stmt = _findMatchStatement(paper, detail.num);
        return Text(
          stmt != null && stmt.stem.isNotEmpty
              ? stmt.stem
              : s.matchingStatementUnavailable,
          style: TextStyle(fontSize: 13, height: 1.5, color: tokens.textPrimary),
        );
      case ReadingSubType.cloze:
        final ClozeSection? cloze = paper.cloze;
        if (cloze == null) {
          return Text(
            s.clozeDataUnavailable,
            style: TextStyle(fontSize: 13, color: tokens.textSecondary),
          );
        }
        final String keyWord = _lookupClozeWord(cloze, detail.correctAnswer);
        final String userWord = _lookupClozeWord(cloze, detail.userAnswer);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (userWord.isNotEmpty || keyWord.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  s.clozeWordComparison(
                    userWord.isEmpty ? '—' : userWord,
                    keyWord.isEmpty ? '?' : keyWord,
                  ),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
            Text(
              s.clozeBlankLabel(detail.num.value),
              style: TextStyle(fontSize: 12, color: tokens.textSecondary),
            ),
          ],
        );
      case null:
        return Text(
          s.questionDetailsUnavailable,
          style: TextStyle(fontSize: 13, color: tokens.textSecondary),
        );
    }
  }

  Widget _buildMcqPreview(AkCet4Tokens tokens, McqQuestion q) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (q.stem.isNotEmpty) ...<Widget>[
          Text(
            q.stem,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              height: 1.5,
              color: tokens.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
        ],
        for (int i = 0; i < q.options.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                OptionLetterBadge(
                  letter: String.fromCharCode(65 + i),
                  isSelected: false,
                  isEliminated: false,
                  tokens: tokens,
                  size: 20,
                  fontSize: 11,
                  idleBackgroundColor: tokens.bgSubtle,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    q.options[i],
                    style: TextStyle(
                      fontSize: 12,
                      color: tokens.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildTag({
    required String label,
    required Color fg,
    required Color bg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: fg,
        ),
      ),
    );
  }

  List<_EditableKeyTarget> _collectMissingKeyTargets(
    ExamPaper paper,
    bool hasAudio,
    AppStrings s,
  ) {
    return _collectAllKeyTargets(paper, s, includeListening: hasAudio)
        .where((_EditableKeyTarget t) => t.builtInKey.trim().isEmpty)
        .toList();
  }

  List<_EditableKeyTarget> _collectAllKeyTargets(
    ExamPaper paper,
    AppStrings s, {
    bool includeListening = true,
  }) {
    final List<_EditableKeyTarget> targets = <_EditableKeyTarget>[];
    if (includeListening) {
      for (final McqQuestion q in paper.listeningQuestions) {
        targets.add(
          _EditableKeyTarget(
            num: q.num,
            sectionLabel: s.sectionName(SectionKind.listening),
            builtInKey: paper.listeningKeys[q.num] ?? '',
          ),
        );
      }
    }
    final ClozeSection? cloze = paper.cloze;
    if (cloze != null) {
      for (final QuestionNum q in cloze.blankNums) {
        targets.add(
          _EditableKeyTarget(
            num: q,
            sectionLabel: s.readingSubTypeName(ReadingSubType.cloze),
            builtInKey: paper.readingKeys[q] ?? '',
          ),
        );
      }
    }
    final MatchSection? match = paper.match;
    if (match != null) {
      for (final MatchStatement st in match.statements) {
        targets.add(
          _EditableKeyTarget(
            num: st.num,
            sectionLabel: s.readingSubTypeName(ReadingSubType.match),
            builtInKey: paper.readingKeys[st.num] ?? '',
          ),
        );
      }
    }
    final CarefulSection? careful = paper.careful;
    if (careful != null) {
      for (final CarefulPassage p in careful.passages) {
        for (final McqQuestion q in p.questions) {
          targets.add(
            _EditableKeyTarget(
              num: q.num,
              sectionLabel: s.readingSubTypeName(ReadingSubType.careful),
              builtInKey: paper.readingKeys[q.num] ?? '',
            ),
          );
        }
      }
    }
    targets.sort(
      (_EditableKeyTarget a, _EditableKeyTarget b) =>
          a.num.value.compareTo(b.num.value),
    );
    return targets;
  }

  static McqQuestion? _findListeningQuestion(ExamPaper paper, QuestionNum num) {
    for (final McqQuestion q in paper.listeningQuestions) {
      if (q.num == num) {
        return q;
      }
    }
    return null;
  }

  static MatchStatement? _findMatchStatement(ExamPaper paper, QuestionNum num) {
    final MatchSection? match = paper.match;
    if (match == null) {
      return null;
    }
    for (final MatchStatement s in match.statements) {
      if (s.num == num) {
        return s;
      }
    }
    return null;
  }

  static String _lookupClozeWord(ClozeSection cloze, String letter) {
    final String upper = letter.trim().toUpperCase();
    if (upper.isEmpty) {
      return '';
    }
    for (final ClozeWordItem item in cloze.wordBank) {
      if (item.letter.trim().toUpperCase() == upper) {
        return '${item.letter} ${item.word}';
      }
    }
    return '';
  }

  static String _formatDuration(Millis ms) {
    final int totalSec = ms.value ~/ 1000;
    final int mins = totalSec ~/ 60;
    final int secs = totalSec % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }
}

final class _EditableKeyTarget {
  const _EditableKeyTarget({
    required this.num,
    required this.sectionLabel,
    required this.builtInKey,
  });

  final QuestionNum num;
  final String sectionLabel;
  final String builtInKey;
}
