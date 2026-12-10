import 'dart:math' as math;

import '../model/grading.dart';
import '../model/paper.dart';
import '../model/primitives.dart';
import 'grammar_checker.dart';

abstract final class ExamGrader {
  static GradingResult grade({
    required ExamPaper paper,
    required String writingDraft,
    required String translationDraft,
    required Map<QuestionNum, String> listeningAnswers,
    required Map<QuestionNum, String> readingAnswers,
    required bool hasAudio,
    Map<QuestionNum, String> userListeningKeys = const <QuestionNum, String>{},
    Map<QuestionNum, String> userReadingKeys = const <QuestionNum, String>{},
  }) {
    final Map<QuestionNum, String> effectiveListeningKeys =
        <QuestionNum, String>{
      ...paper.listeningKeys,
      ...userListeningKeys,
    };
    final Map<QuestionNum, String> effectiveReadingKeys = <QuestionNum, String>{
      ...paper.readingKeys,
      ...userReadingKeys,
    };

    final bool hasListeningKey = effectiveListeningKeys.isNotEmpty;
    final bool hasReadingKey = effectiveReadingKeys.isNotEmpty;
    final bool hasKey = hasListeningKey || hasReadingKey;

    final List<GrammarError> wErrors = GrammarChecker.detectErrors(writingDraft);
    final int wContentScore =
        GrammarChecker.estimateContentScore(writingDraft, paper.writingPrompt);
    final int wLangScore = math.max(0, 8 - math.min(8, wErrors.length));
    final int writing15 = math.min(15, wContentScore + wLangScore);

    final List<GrammarError> tErrors =
        GrammarChecker.detectErrors(translationDraft);
    final int tContentScore = GrammarChecker.estimateContentScore(
      translationDraft,
      paper.translationZh,
      isTranslation: true,
    );
    final int tLangScore = math.max(0, 8 - math.min(8, tErrors.length));
    final int translation15 = math.min(15, tContentScore + tLangScore);

    int lCorrect = 0;
    int lTotal = 0;
    final List<QuestionGradeDetail> lDetails = <QuestionGradeDetail>[];
    if (hasListeningKey) {
      for (final MapEntry<QuestionNum, String> entry
          in _sortedEntries(effectiveListeningKeys)) {
        lTotal++;
        final String user =
            (listeningAnswers[entry.key] ?? '').trim().toUpperCase();
        final String correct = entry.value;
        final bool ok = user == correct.trim().toUpperCase();
        if (ok) {
          lCorrect++;
        }
        lDetails.add(
          QuestionGradeDetail(
            num: entry.key,
            userAnswer: user,
            correctAnswer: correct,
            isCorrect: ok,
          ),
        );
      }
    } else {
      lTotal = listeningAnswers.length;
      for (final MapEntry<QuestionNum, String> entry
          in _sortedEntries(listeningAnswers)) {
        lDetails.add(
          QuestionGradeDetail(
            num: entry.key,
            userAnswer: entry.value.trim().toUpperCase(),
            correctAnswer: '',
          ),
        );
      }
    }

    final Map<String, String> wordToLetter = <String, String>{};
    final ClozeSection? cloze = paper.cloze;
    if (cloze != null) {
      for (final ClozeWordItem item in cloze.wordBank) {
        wordToLetter[item.word.trim().toUpperCase()] =
            item.letter.trim().toUpperCase();
      }
    }

    int rCorrect = 0;
    int rTotal = 0;
    final List<QuestionGradeDetail> rDetails = <QuestionGradeDetail>[];
    if (hasReadingKey) {
      for (final MapEntry<QuestionNum, String> entry
          in _sortedEntries(effectiveReadingKeys)) {
        rTotal++;
        String user = (readingAnswers[entry.key] ?? '').trim().toUpperCase();
        final String? mapped = wordToLetter[user];
        if (mapped != null) {
          user = mapped;
        }
        final String correct = entry.value;
        final bool ok = user == correct.trim().toUpperCase();
        if (ok) {
          rCorrect++;
        }
        rDetails.add(
          QuestionGradeDetail(
            num: entry.key,
            userAnswer: user,
            correctAnswer: correct,
            isCorrect: ok,
          ),
        );
      }
    } else {
      rTotal = readingAnswers.length;
      for (final MapEntry<QuestionNum, String> entry
          in _sortedEntries(readingAnswers)) {
        final String display = entry.value.trim().toUpperCase();
        final String? mapped = wordToLetter[display];
        rDetails.add(
          QuestionGradeDetail(
            num: entry.key,
            userAnswer: mapped ?? display,
            correctAnswer: '',
          ),
        );
      }
    }

    final int w710 = (writing15 / 15 * 106.5).round();
    final int l710 = lTotal > 0 ? ((lCorrect / lTotal) * 248.5).round() : 0;
    final int r710 = rTotal > 0 ? ((rCorrect / rTotal) * 248.5).round() : 0;
    final int t710 = (translation15 / 15 * 106.5).round();
    final int rawSubtotal = w710 + (hasAudio ? l710 : 0) + r710 + t710;
    final int total710 = hasAudio
        ? rawSubtotal
        : (rawSubtotal / noListeningMax710 * max710Scale).round();

    return GradingResult(
      total710: total710,
      rawSubtotal: rawSubtotal,
      w710: w710,
      l710: l710,
      r710: r710,
      t710: t710,
      writing15: writing15,
      translation15: translation15,
      wErrors: wErrors,
      tErrors: tErrors,
      lDetails: lDetails,
      rDetails: rDetails,
      lCorrect: lCorrect,
      lTotal: lTotal,
      rCorrect: rCorrect,
      rTotal: rTotal,
      hasKey: hasKey,
      hasListeningKey: hasListeningKey,
      hasReadingKey: hasReadingKey,
      hasAudio: hasAudio,
    );
  }

  static List<MapEntry<QuestionNum, String>> _sortedEntries(
    Map<QuestionNum, String> source,
  ) {
    final List<MapEntry<QuestionNum, String>> entries = source.entries.toList()
      ..sort(
        (MapEntry<QuestionNum, String> a, MapEntry<QuestionNum, String> b) =>
            a.key.value.compareTo(b.key.value),
      );
    return entries;
  }
}
