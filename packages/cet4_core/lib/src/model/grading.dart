import 'primitives.dart';

enum GrammarErrorType {
  empty('empty', '未作答'),
  article('article', '冠词'),
  sv('sv', '主谓一致'),
  collocation('collocation', '搭配'),
  spelling('spelling', '拼写'),
  chinglish('chinglish', '中式英语'),
  tense('tense', '时态');

  const GrammarErrorType(this.key, this.label);

  final String key;
  final String label;
}

final class GrammarError {
  const GrammarError({
    required this.type,
    required this.message,
    this.context = '',
  });

  final GrammarErrorType type;
  final String message;
  final String context;
}

final class QuestionGradeDetail {
  const QuestionGradeDetail({
    required this.num,
    required this.userAnswer,
    required this.correctAnswer,
    this.isCorrect,
  });

  final QuestionNum num;
  final String userAnswer;
  final String correctAnswer;
  final bool? isCorrect;
}

/// The 710 scale's own maximum.
const double max710Scale = 710;

/// What a run without listening can earn: writing, reading, and translation.
const double noListeningMax710 = 461.5;

/// A score as displayed against the maximum it is shown against.
///
/// The scale's maxima are fractional (106.5, 248.5, 461.5), and each section's
/// points are whole numbers rounded from a fraction, so a perfect section lands
/// a half point above its own maximum: 15/15 is 106.5, and 106.5 rounds to 107.
/// A displayed score never passes its maximum. It reads the maximum instead, at
/// the maximum's own precision, so a perfect translation reads 106.5 / 106.5
/// rather than 107 / 106.5.
String displayScore(int points, double max) {
  if (points <= max) {
    return '$points';
  }
  return max == max.roundToDouble()
      ? '${max.round()}'
      : max.toStringAsFixed(1);
}

final class GradingResult {
  const GradingResult({
    required this.total710,
    required this.rawSubtotal,
    required this.w710,
    required this.l710,
    required this.r710,
    required this.t710,
    required this.writing15,
    required this.translation15,
    required this.wErrors,
    required this.tErrors,
    required this.lDetails,
    required this.rDetails,
    required this.lCorrect,
    required this.lTotal,
    required this.rCorrect,
    required this.rTotal,
    required this.hasKey,
    required this.hasListeningKey,
    required this.hasReadingKey,
    required this.hasAudio,
  });

  final int total710;
  final int rawSubtotal;
  final int w710;
  final int l710;
  final int r710;
  final int t710;
  final int writing15;
  final int translation15;
  final List<GrammarError> wErrors;
  final List<GrammarError> tErrors;
  final List<QuestionGradeDetail> lDetails;
  final List<QuestionGradeDetail> rDetails;
  final int lCorrect;
  final int lTotal;
  final int rCorrect;
  final int rTotal;
  final bool hasKey;
  final bool hasListeningKey;
  final bool hasReadingKey;
  final bool hasAudio;

  /// [total710] as displayed, never above the scale's own 710.
  ///
  /// The four perfect sections round their fractional maxima up and sum to 712.
  /// The displayed total is the maximum the exam actually offers.
  String get total710Text => displayScore(total710, max710Scale);

  /// [rawSubtotal] as displayed, never above [noListeningMax710].
  String get rawSubtotalText => displayScore(rawSubtotal, noListeningMax710);
}
