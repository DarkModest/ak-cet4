import '../model/grading.dart';
import '../model/paper.dart';
import '../model/primitives.dart';
import '../model/report_scope.dart';
import '../model/session.dart';

/// What one in-scope section's own result is.
///
/// The four states are mutually exclusive on purpose: a blank draft, a section
/// that could not be sat, and a section with no answer key each earn nothing,
/// and none of them is a zero score.
enum SectionScoreState {
  /// The section was attempted and has points.
  scored,

  /// The section was in scope but the student left it blank.
  blank,

  /// The section could not be sat at all, as listening without audio.
  skipped,

  /// The section was attempted but the paper has no answer key for it.
  noKey,
}

/// One in-scope section's own result, with no 710 total attached.
final class SectionScore {
  const SectionScore({
    required this.section,
    required this.state,
    required this.max710,
    this.points710,
    this.score15,
    this.correct = 0,
    this.graded = 0,
  });

  final SectionKind section;
  final SectionScoreState state;

  /// The section's share of the 710 scale: 106.5 or 248.5.
  final double max710;

  /// Points on the 710 scale, or null when the section earned none.
  final int? points710;

  /// The 15-point grammar-check estimate, for writing and translation.
  final int? score15;

  final int correct;
  final int graded;

  bool get attempted => state == SectionScoreState.scored;

  /// The section's own maximum as displayed, for example `106.5`.
  String get max710Text => max710.toStringAsFixed(1);

  /// The section's points against its own maximum, as displayed, for example
  /// `106.5 / 106.5`.
  ///
  /// A perfect section's points round a half point above [max710], so the
  /// pair takes the maximum instead. Only a scored section has one; every other
  /// state reads its own label.
  String? get points710Ratio {
    final int? points = points710;
    if (points == null) {
      return null;
    }
    return '${displayScore(points, max710)} / $max710Text';
  }
}

/// The in-scope sections' own results for one attempt.
///
/// This is the single place that turns a grade into per-section numbers, so the
/// AI prompt, the results screen, and the library history row cannot disagree.
final class SectionScorecard {
  const SectionScorecard(this.scores);

  factory SectionScorecard.of({
    required ExamPaper paper,
    required ExamState state,
    required GradingResult result,
    required ReportScope scope,
  }) {
    final List<QuestionGradeDetail> reading = inScopeReading(
      paper: paper,
      result: result,
      scope: scope,
    );
    int readingGraded = 0;
    int readingCorrect = 0;
    for (final QuestionGradeDetail detail in reading) {
      if (detail.isCorrect == null) {
        continue;
      }
      readingGraded++;
      if (detail.isCorrect!) {
        readingCorrect++;
      }
    }

    // A strict mock reports every section, blank or not, because its 710 total
    // already counts the grammar-check estimate for an empty draft. Reporting
    // 未作答 there would leave the total and its own section line disagreeing.
    // A practice run has no total, so a blank section reads as unattempted.
    final bool reportsBlankAsUnattempted = !scope.isStrictMock;
    final bool hasWritingDraft = state.writingDraft.trim().isNotEmpty;
    final bool hasTranslationDraft = state.translationDraft.trim().isNotEmpty;

    SectionScore grammarScored({
      required SectionKind section,
      required bool hasDraft,
      required int points710,
      required int score15,
    }) {
      final bool blank = reportsBlankAsUnattempted && !hasDraft;
      return SectionScore(
        section: section,
        state: blank ? SectionScoreState.blank : SectionScoreState.scored,
        max710: 106.5,
        points710: blank ? null : points710,
        score15: blank ? null : score15,
      );
    }

    return SectionScorecard(<SectionScore>[
      if (scope.hasWriting)
        grammarScored(
          section: SectionKind.writing,
          hasDraft: hasWritingDraft,
          points710: result.w710,
          score15: result.writing15,
        ),
      if (scope.hasListening)
        SectionScore(
          section: SectionKind.listening,
          state: result.hasAudio
              ? SectionScoreState.scored
              : SectionScoreState.skipped,
          max710: 248.5,
          points710: result.hasAudio ? result.l710 : null,
          correct: result.hasAudio ? result.lCorrect : 0,
          graded: result.hasAudio ? result.lTotal : 0,
        ),
      if (scope.hasReading)
        SectionScore(
          section: SectionKind.reading,
          state: !result.hasReadingKey
              ? SectionScoreState.noKey
              : readingGraded > 0
                  ? SectionScoreState.scored
                  : SectionScoreState.blank,
          max710: 248.5,
          points710: result.hasReadingKey && readingGraded > 0
              ? ((readingCorrect / readingGraded) * 248.5).round()
              : null,
          correct: readingCorrect,
          graded: readingGraded,
        ),
      if (scope.hasTranslation)
        grammarScored(
          section: SectionKind.translation,
          hasDraft: hasTranslationDraft,
          points710: result.t710,
          score15: result.translation15,
        ),
    ]);
  }

  final List<SectionScore> scores;

  /// Reading answer details that carry a standard answer and are in scope.
  static List<QuestionGradeDetail> inScopeReading({
    required ExamPaper paper,
    required GradingResult result,
    required ReportScope scope,
  }) {
    if (scope.includesAllReading) {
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

  SectionScore? forSection(SectionKind section) {
    for (final SectionScore score in scores) {
      if (score.section == section) {
        return score;
      }
    }
    return null;
  }

  /// Objective hits across the in-scope sections only.
  int get objectiveCorrect => scores.fold<int>(
        0,
        (int sum, SectionScore s) => sum + s.correct,
      );

  /// Objective questions graded across the in-scope sections only.
  int get objectiveGraded => scores.fold<int>(
        0,
        (int sum, SectionScore s) => sum + s.graded,
      );
}
