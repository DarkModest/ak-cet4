import '../model/models.dart';

final class ActiveSessionSnapshot {
  const ActiveSessionSnapshot({
    required this.paperId,
    required this.mode,
    required this.currentSection,
    this.activeQuestion,
    this.activeReadingSubType = ReadingSubType.cloze,
    this.activeCarefulPassage = 0,
    required this.sectionOrder,
    required this.sectionElapsed,
    required this.sectionSubmitted,
    required this.writingDraft,
    required this.translationDraft,
    required this.listeningAnswers,
    required this.readingAnswers,
    this.eliminations = const <QuestionNum, Set<String>>{},
    this.flaggedQuestions = const <QuestionNum>{},
    this.revealedQuestions = const <QuestionNum>{},
    required this.savedAt,
  });

  final PaperId paperId;
  final SessionMode mode;
  final SectionKind currentSection;
  final QuestionNum? activeQuestion;
  final ReadingSubType activeReadingSubType;
  final int activeCarefulPassage;
  final List<SectionKind> sectionOrder;
  final Map<SectionKind, Millis> sectionElapsed;
  final Map<SectionKind, bool> sectionSubmitted;
  final String writingDraft;
  final String translationDraft;
  final Map<QuestionNum, String> listeningAnswers;
  final Map<QuestionNum, String> readingAnswers;
  final Map<QuestionNum, Set<String>> eliminations;
  final Set<QuestionNum> flaggedQuestions;
  final Set<QuestionNum> revealedQuestions;
  final DateTime savedAt;
}

final class AttemptRecord {
  const AttemptRecord({
    required this.id,
    required this.paperId,
    required this.paperTitle,
    required this.submittedAt,
    required this.mode,
    required this.result,
    required this.totalElapsed,
    this.sectionElapsed = const <SectionKind, Millis>{},
    required this.writingDraft,
    required this.translationDraft,
    required this.listeningAnswers,
    required this.readingAnswers,
    this.aiGrade,
    this.aiReply,
  });

  final String id;
  final PaperId paperId;
  final String paperTitle;
  final DateTime submittedAt;
  final SessionMode mode;

  /// The objective grade, frozen at submit.
  final GradingResult result;
  final Millis totalElapsed;

  /// Per-section time on task. Empty on attempts saved before it was recorded.
  final Map<SectionKind, Millis> sectionElapsed;

  final String writingDraft;
  final String translationDraft;
  final Map<QuestionNum, String> listeningAnswers;
  final Map<QuestionNum, String> readingAnswers;

  /// The writing and translation grade the AI returned, once it was pasted back.
  final AiGrade? aiGrade;

  /// The raw AI reply [aiGrade] was parsed from.
  final String? aiReply;

  /// The same attempt with the AI's grade attached.
  AttemptRecord withAiGrade({
    required AiGrade grade,
    required String reply,
  }) {
    return AttemptRecord(
      id: id,
      paperId: paperId,
      paperTitle: paperTitle,
      submittedAt: submittedAt,
      mode: mode,
      result: result,
      totalElapsed: totalElapsed,
      sectionElapsed: sectionElapsed,
      writingDraft: writingDraft,
      translationDraft: translationDraft,
      listeningAnswers: listeningAnswers,
      readingAnswers: readingAnswers,
      aiGrade: grade,
      aiReply: reply,
    );
  }
}

final class MistakeEntry {
  const MistakeEntry({
    required this.id,
    required this.paperId,
    required this.section,
    required this.questionNum,
    required this.userAnswer,
    required this.correctAnswer,
    required this.recordedAt,
    this.wrongCount = 1,
    this.mastered = false,
  });

  final String id;
  final PaperId paperId;
  final SectionKind section;
  final QuestionNum questionNum;
  final String userAnswer;
  final String correctAnswer;
  final DateTime recordedAt;
  final int wrongCount;
  final bool mastered;
}

enum AppLanguage {
  en('en'),
  zh('zh');

  const AppLanguage(this.code);

  final String code;

  static AppLanguage fromCode(String? raw) {
    final String? normalized = raw?.trim().toLowerCase();
    return switch (normalized) {
      'zh' || 'zh-cn' || 'zh_cn' => AppLanguage.zh,
      _ => AppLanguage.en,
    };
  }
}

final class UserPreferences {
  const UserPreferences({
    this.darkMode = false,
    this.fontScale = 1.0,
    this.defaultPlaybackSpeed = 1.0,
    this.showTimerInPractice = true,
    this.instantRevealInPractice = false,
    this.language = AppLanguage.en,
  });

  final bool darkMode;
  final double fontScale;
  final double defaultPlaybackSpeed;
  final bool showTimerInPractice;
  final bool instantRevealInPractice;
  final AppLanguage language;

  UserPreferences copyWith({
    bool? darkMode,
    double? fontScale,
    double? defaultPlaybackSpeed,
    bool? showTimerInPractice,
    bool? instantRevealInPractice,
    AppLanguage? language,
  }) {
    return UserPreferences(
      darkMode: darkMode ?? this.darkMode,
      fontScale: fontScale ?? this.fontScale,
      defaultPlaybackSpeed: defaultPlaybackSpeed ?? this.defaultPlaybackSpeed,
      showTimerInPractice: showTimerInPractice ?? this.showTimerInPractice,
      instantRevealInPractice:
          instantRevealInPractice ?? this.instantRevealInPractice,
      language: language ?? this.language,
    );
  }
}

sealed class AudioFetchEvent {
  const AudioFetchEvent();
}

final class AudioFetchProgress extends AudioFetchEvent {
  const AudioFetchProgress({
    required this.receivedBytes,
    this.totalBytes,
  });

  final int receivedBytes;
  final int? totalBytes;

  double? get fraction {
    final int? total = totalBytes;
    if (total == null || total <= 0) {
      return null;
    }
    return receivedBytes / total;
  }
}

final class AudioFetchCompleted extends AudioFetchEvent {
  const AudioFetchCompleted({
    required this.localPath,
  });

  final String localPath;
}

final class AudioFetchFailed extends AudioFetchEvent {
  const AudioFetchFailed({
    required this.message,
  });

  final String message;
}

enum AudioPlaybackStatus { idle, loading, playing, paused, completed, error }

final class AudioPlaybackState {
  const AudioPlaybackState({
    required this.status,
    this.position = const Millis(0),
    this.duration = const Millis(0),
    this.speed = 1.0,
    this.sourcePath,
    this.errorMessage,
  });

  final AudioPlaybackStatus status;
  final Millis position;
  final Millis duration;
  final double speed;
  final String? sourcePath;
  final String? errorMessage;
}

sealed class ExportOutcome {
  const ExportOutcome();
}

final class ExportSaved extends ExportOutcome {
  const ExportSaved({
    required this.location,
  });

  final String location;
}

final class ExportCancelled extends ExportOutcome {
  const ExportCancelled();
}

final class ExportFailed extends ExportOutcome {
  const ExportFailed({
    required this.message,
  });

  final String message;
}
