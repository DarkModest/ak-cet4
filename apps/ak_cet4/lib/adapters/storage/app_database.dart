import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

part 'app_database.g.dart';

class ActiveSessions extends Table {
  TextColumn get paperId => text()();

  TextColumn get modeJson => text()();

  TextColumn get currentSection => text()();

  IntColumn get activeQuestion => integer().nullable()();

  TextColumn get activeReadingSubType => text()();

  IntColumn get activeCarefulPassage => integer()();

  TextColumn get sectionOrderJson => text()();

  TextColumn get sectionElapsedJson => text()();

  TextColumn get sectionSubmittedJson => text()();

  TextColumn get writingDraft => text()();

  TextColumn get translationDraft => text()();

  TextColumn get listeningAnswersJson => text()();

  TextColumn get readingAnswersJson => text()();

  TextColumn get eliminationsJson => text()();

  TextColumn get flaggedQuestionsJson => text()();

  TextColumn get revealedQuestionsJson => text()();

  IntColumn get savedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{paperId};
}

class Attempts extends Table {
  TextColumn get id => text()();

  TextColumn get paperId => text()();

  TextColumn get paperTitle => text()();

  IntColumn get submittedAt => integer()();

  TextColumn get modeJson => text()();

  TextColumn get resultJson => text()();

  IntColumn get totalElapsedMs => integer()();

  TextColumn get sectionElapsedJson =>
      text().withDefault(const Constant<String>(''))();

  TextColumn get writingDraft => text()();

  TextColumn get translationDraft => text()();

  TextColumn get listeningAnswersJson => text()();

  TextColumn get readingAnswersJson => text()();

  /// The AI grade the student pasted back, and the raw reply it came from.
  /// Both stay null until the paste-back step.
  TextColumn get aiGradeJson => text().nullable()();

  TextColumn get aiReply => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

class Mistakes extends Table {
  TextColumn get id => text()();

  TextColumn get paperId => text()();

  TextColumn get section => text()();

  IntColumn get questionNum => integer()();

  TextColumn get userAnswer => text().nullable()();

  TextColumn get correctAnswer => text()();

  IntColumn get recordedAt => integer()();

  IntColumn get wrongCount => integer()();

  BoolColumn get mastered => boolean()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

class UserKeys extends Table {
  TextColumn get paperId => text()();

  IntColumn get questionNum => integer()();

  TextColumn get answerKey => text()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{
    paperId,
    questionNum,
  };
}

class Preferences extends Table {
  IntColumn get id => integer()();

  BoolColumn get darkMode => boolean()();

  RealColumn get fontScale => real()();

  RealColumn get defaultPlaybackSpeed => real()();

  BoolColumn get showTimerInPractice => boolean()();

  BoolColumn get instantRevealInPractice => boolean()();

  TextColumn get language =>
      text().withDefault(const Constant<String>('en'))();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

class AudioCache extends Table {
  TextColumn get cacheKey => text()();

  TextColumn get bvid => text()();

  IntColumn get page => integer()();

  TextColumn get localPath => text()();

  IntColumn get byteLength => integer()();

  TextColumn get tierUsed => text()();

  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{cacheKey};
}

@DriftDatabase(
  tables: <Type>[
    ActiveSessions,
    Attempts,
    Mistakes,
    UserKeys,
    Preferences,
    AudioCache,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  static Future<AppDatabase> openDefault() async {
    final Directory dir = await getApplicationSupportDirectory();
    final File file = File(p.join(dir.path, 'ak_cet4.sqlite'));
    return AppDatabase(NativeDatabase.createInBackground(file));
  }

  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) => m.createAll(),
        onUpgrade: (Migrator m, int from, int to) async {
          if (from < 2) {
            await m.addColumn(preferences, preferences.language);
          }
          if (from < 3) {
            await m.addColumn(attempts, attempts.sectionElapsedJson);
          }
          if (from < 4) {
            await m.addColumn(attempts, attempts.aiGradeJson);
            await m.addColumn(attempts, attempts.aiReply);
          }
        },
      );
}
