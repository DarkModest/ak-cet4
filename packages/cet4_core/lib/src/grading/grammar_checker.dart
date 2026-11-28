import 'dart:math' as math;

import '../model/grading.dart';

abstract final class GrammarChecker {
  static final RegExp _wordSplitRe = RegExp(r'[\s\n]+');
  static final RegExp _tokenSplitRe = RegExp(r'[\s.,;:!?()"]+');

  static final RegExp _articleRe = RegExp(
    r'\b(is|are|was|were|become|as|like|with|for|by|in|on|to|of|from)\s+([a-z]+)\b',
    caseSensitive: false,
  );
  static final RegExp _nounSuffixRe = RegExp(
    r'(tion|ment|ness|ity|ence|ance|ture|sion|or|ist)$',
    caseSensitive: false,
  );
  static final RegExp _toVerbAllowRe = RegExp(
    r'^(?:mention|monitor|tutor|factor|honor|favor|labor|tailor|sensor)$',
  );

  static const Set<String> _fixedPhrases = <String>{
    'in conclusion',
    'in summary',
    'in addition',
    'in fact',
    'in general',
    'in society',
    'in nature',
    'in life',
    'in school',
    'at school',
    'at home',
    'at work',
    'by bus',
    'by car',
    'in reality',
    'in essence',
    'in silence',
    'in confidence',
    'with patience',
    'with confidence',
    'for convenience',
    'for entertainment',
    'for instance',
    'for example',
    'of importance',
    'of significance',
    'to society',
    'to education',
    'to nature',
    'to reality',
  };

  static const Set<String> _skipWords = <String>{
    'important',
    'different',
    'necessary',
    'possible',
    'difficult',
    'essential',
    'significant',
    'valuable',
    'useful',
    'helpful',
    'careful',
    'successful',
    'traditional',
    'modern',
    'recent',
    'special',
    'available',
    'suitable',
    'comfortable',
    'reasonable',
    'responsible',
    'convenient',
    'efficient',
    'sufficient',
    'independent',
    'confident',
    'intelligent',
    'excellent',
    'flexibility',
    'ability',
    'knowledge',
    'information',
    'advice',
    'progress',
    'research',
    'evidence',
    'education',
    'society',
    'technology',
    'pollution',
    'entertainment',
    'convenience',
    'patience',
    'confidence',
    'importance',
    'significance',
    'existence',
    'resistance',
    'assistance',
    'independence',
    'development',
    'government',
    'environment',
    'management',
    'employment',
    'equipment',
    'nutrition',
    'competition',
    'communication',
    'transportation',
    'population',
    'production',
    'consumption',
    'enter',
    'consider',
    'remember',
    'offer',
    'cover',
    'matter',
    'mention',
    'prevent',
    'present',
    'represent',
    'better',
    'faster',
    'higher',
    'greater',
    'harder',
    'easier',
    'closer',
    'other',
    'another',
    'major',
    'minor',
  };

  static final RegExp _svRe = RegExp(
    r'\b(he|she|it)\s+(have|do|go|make|get|take|come|know|see|think|want|need|try)\b',
    caseSensitive: false,
  );
  static final RegExp _svLookbehindRe = RegExp(
    r'\b(?:let|make|made|help|helped|watch|watched|saw|see|hear|heard|did|does|do|will|would|can|could|should|may|might|must)\s+$',
  );
  static final RegExp _esEndingRe = RegExp(r'(?:o|s|sh|ch|x|z)$');

  static const List<(String, String)> _wrongCollocations = <(String, String)>[
    ('pay attention on', 'pay attention to'),
    ('attach importance in', 'attach importance to'),
    ('result to', 'result in'),
    ('depend in', 'depend on'),
    ('lead in', 'lead to'),
    ('focus in', 'focus on'),
    ('insist in', 'insist on'),
    ('succeed to', 'succeed in'),
    ('participate into', 'participate in'),
  ];

  static const Set<String> _commonWords = <String>{
    'environment',
    'government',
    'education',
    'technology',
    'development',
    'university',
    'society',
    'culture',
    'tradition',
    'experience',
    'knowledge',
    'important',
    'different',
    'because',
    'believe',
    'receive',
    'achieve',
    'success',
    'necessary',
    'possible',
    'people',
    'country',
    'through',
    'although',
    'however',
    'therefore',
    'modern',
    'economy',
    'science',
    'language',
    'student',
    'teacher',
    'practice',
    'exercise',
  };

  static const Set<String> _validNeighbors = <String>{
    'though',
    'except',
    'expect',
    'modest',
    'silence',
    'county',
    'practise',
    'modern',
    'peoples',
  };

  static const List<(String, String)> _chinglishPhrases = <(String, String)>[
    ('study until you die', 'live and learn / lifelong learning'),
    ('life learning', 'lifelong learning'),
    ('more and more people', 'an increasing number of people'),
    ('let more people know', 'raise public awareness of'),
    ('in the modern society', 'in modern society'),
    (
      'every coin has two sides',
      'there are both advantages and disadvantages',
    ),
    ('last but not least', 'lastly / finally'),
  ];

  static final RegExp _pastCueRe = RegExp(
    r'\b(yesterday|last\s+(?:year|month|week|night|century)|years?\s+ago)\b',
    caseSensitive: false,
  );
  static final RegExp _pastVerbRe = RegExp(
    r'\b(was|were|did|had|went|came|made|took|saw|found|became|began|[a-z]+ed)\b',
    caseSensitive: false,
  );
  static final RegExp _perfectCueRe = RegExp(
    r'\b(since\s+\d{4}|for\s+\d+\s+years)\b',
    caseSensitive: false,
  );
  static final RegExp _perfectVerbRe = RegExp(
    r'\b(have|has)(?:\s+[a-z]+){0,2}\s+(?:[a-z]+(?:ed|en|t|d)|done|been|gone|seen|made|had|begun|become|come|run|known|written|taken|given|shown|spoken)\b',
    caseSensitive: false,
  );

  static final RegExp _zhCharRe = RegExp(r'[\u4e00-\u9fff]');
  static final RegExp _enLongWordRe = RegExp(r'[A-Za-z]{5,}');
  static final RegExp _sentencePunctRe = RegExp(r'[.!?]');

  static int countWords(String text) {
    if (text.isEmpty) {
      return 0;
    }
    return text.split(_wordSplitRe).where((String w) => w.isNotEmpty).length;
  }

  static List<GrammarError> detectErrors(String text) {
    if (text.trim().isEmpty) {
      return const <GrammarError>[
        GrammarError(
          type: GrammarErrorType.empty,
          message: '未作答 — 提交内容为空，无法评分',
        ),
      ];
    }
    final int wc = countWords(text);
    if (wc < 8) {
      return <GrammarError>[
        GrammarError(
          type: GrammarErrorType.empty,
          message: '内容过短 (仅$wc词)，无法有效评分',
        ),
      ];
    }

    final List<GrammarError> errors = <GrammarError>[];

    for (final RegExpMatch am in _articleRe.allMatches(text)) {
      final String prep = am.group(1)!.toLowerCase();
      final String rawWord = am.group(2)!;
      final String word = rawWord.toLowerCase();
      final String phrase = '$prep $word';
      if (_fixedPhrases.contains(phrase) || _skipWords.contains(word)) {
        continue;
      }
      if (prep == 'to' && _toVerbAllowRe.hasMatch(word)) {
        continue;
      }
      if (_nounSuffixRe.hasMatch(word) && word.length > 5) {
        final String full = am.group(0)!;
        errors.add(
          GrammarError(
            type: GrammarErrorType.article,
            message: '"$full" → "$rawWord" 前可能缺少冠词 a/an/the',
            context: full,
          ),
        );
      }
    }

    for (final RegExpMatch svm in _svRe.allMatches(text)) {
      final int start = math.max(0, svm.start - 24);
      final String before = text.substring(start, svm.start).toLowerCase();
      if (_svLookbehindRe.hasMatch(before)) {
        continue;
      }
      final String full = svm.group(0)!;
      final String subj = svm.group(1)!;
      final String verb = svm.group(2)!;
      final String fixedVerb = verb == 'have'
          ? 'has'
          : '$verb${_esEndingRe.hasMatch(verb) ? 'es' : verb.endsWith('y') ? 'ies' : 's'}';
      errors.add(
        GrammarError(
          type: GrammarErrorType.sv,
          message: '"$full" → 应为 "$subj $fixedVerb"（第三人称单数）',
          context: full,
        ),
      );
    }

    final String textLower = text.toLowerCase();
    for (final (String wrong, String right) in _wrongCollocations) {
      if (textLower.contains(wrong)) {
        errors.add(
          GrammarError(
            type: GrammarErrorType.collocation,
            message: '"$wrong" → 应为 "$right"',
            context: wrong,
          ),
        );
      }
    }

    final Iterable<String> textWords = textLower
        .split(_tokenSplitRe)
        .where((String w) => w.length >= 5);
    final Set<String> seen = <String>{};
    for (final String w in textWords) {
      if (!seen.add(w) || _validNeighbors.contains(w)) {
        continue;
      }
      for (final String correct in _commonWords) {
        if ((w.length - correct.length).abs() <= 2 && w != correct) {
          if (w == '${correct}s' ||
              w == '${correct}es' ||
              w == '${correct}d' ||
              w == '${correct}ed' ||
              w == '${correct}ing') {
            continue;
          }
          if (correct.endsWith('y') &&
              (w == '${correct.substring(0, correct.length - 1)}ies' ||
                  w == '${correct.substring(0, correct.length - 1)}ied')) {
            continue;
          }
          if (correct.endsWith('e') &&
              w == '${correct.substring(0, correct.length - 1)}ing') {
            continue;
          }
          String wBase = w;
          if (wBase.endsWith('ies') && wBase.length > 4) {
            wBase = '${wBase.substring(0, wBase.length - 3)}y';
          } else if (wBase.endsWith('es') && wBase.length > 3) {
            wBase = wBase.substring(0, wBase.length - 2);
          } else if (wBase.endsWith('s') &&
              !wBase.endsWith('ss') &&
              wBase.length > 3) {
            wBase = wBase.substring(0, wBase.length - 1);
          } else if (wBase.endsWith('ed') && wBase.length > 4) {
            wBase = wBase.substring(0, wBase.length - 2);
          } else if (wBase.endsWith('ing') && wBase.length > 5) {
            wBase = wBase.substring(0, wBase.length - 3);
          }
          if (wBase == correct || _commonWords.contains(wBase)) {
            continue;
          }
          if (levenshtein(w, correct) <= 1) {
            errors.add(
              GrammarError(
                type: GrammarErrorType.spelling,
                message: '"$w" → 正确拼写为 "$correct"?',
                context: w,
              ),
            );
            break;
          }
        }
      }
    }

    for (final (String wrong, String right) in _chinglishPhrases) {
      if (textLower.contains(wrong)) {
        errors.add(
          GrammarError(
            type: GrammarErrorType.chinglish,
            message: '"$wrong" → 建议 "$right"（避免中式英语）',
            context: wrong,
          ),
        );
      }
    }

    final List<(RegExp, RegExp, String)> tenseChecks = <(RegExp, RegExp, String)>[
      (_pastCueRe, _pastVerbRe, '过去时'),
      (_perfectCueRe, _perfectVerbRe, '现在完成时'),
    ];
    for (final (RegExp cueRe, RegExp expectedRe, String label) in tenseChecks) {
      final RegExpMatch? hit = cueRe.firstMatch(text);
      if (hit != null && !expectedRe.hasMatch(text)) {
        final String matched = hit.group(0)!;
        errors.add(
          GrammarError(
            type: GrammarErrorType.tense,
            message: '出现 "$matched"，提示可能需要$label，但未检测到相应动词形式',
            context: matched,
          ),
        );
      }
    }

    return errors;
  }

  static int estimateContentScore(
    String text,
    String prompt, {
    bool isTranslation = false,
  }) {
    final String trimmed = text.trim();
    if (trimmed.isEmpty) {
      return 0;
    }
    if (trimmed.length < 20) {
      return 1;
    }
    final int len = countWords(text);

    if (isTranslation ||
        (prompt.isNotEmpty &&
            _zhCharRe.hasMatch(prompt) &&
            !_enLongWordRe.hasMatch(prompt))) {
      final int zhChars = _zhCharRe.allMatches(prompt).length;
      final int targetWords =
          zhChars > 0 ? math.max(25, (zhChars * 0.72).round()) : 100;
      final double ratio = math.min(1.2, len / targetWords);
      final bool hasSentences = _sentencePunctRe.hasMatch(text);
      final int score = (math.min(1.0, ratio) * 6).round() +
          (hasSentences && len >= 15 ? 1 : 0);
      return math.min(7, math.max(1, score));
    }

    final int promptLen = prompt.isNotEmpty ? countWords(prompt) : 0;

    int coverage = 0;
    if (promptLen > 0) {
      final List<String> promptWords = prompt
          .toLowerCase()
          .split(_tokenSplitRe)
          .where((String w) => w.length > 4)
          .toList();
      final String textLower = text.toLowerCase();
      int matched = 0;
      for (final String w in promptWords) {
        if (textLower.contains(w)) {
          matched++;
        }
      }
      coverage = math.min(
        7,
        (matched / math.max(1, promptWords.length) * 7).round(),
      );
    } else {
      coverage = math.min(7, len ~/ 20);
    }

    if (len < 120) {
      coverage = (coverage * math.max(0.3, len / 120)).round();
    }
    return coverage;
  }

  static int levenshtein(String a, String b) {
    final int m = a.length;
    final int n = b.length;
    final List<List<int>> dp = List<List<int>>.generate(
      m + 1,
      (int i) => List<int>.generate(
        n + 1,
        (int j) => i == 0 ? j : (j == 0 ? i : 0),
      ),
    );
    for (int i = 1; i <= m; i++) {
      for (int j = 1; j <= n; j++) {
        final int cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
        dp[i][j] = math.min(
          dp[i - 1][j] + 1,
          math.min(dp[i][j - 1] + 1, dp[i - 1][j - 1] + cost),
        );
      }
    }
    return dp[m][n];
  }
}
