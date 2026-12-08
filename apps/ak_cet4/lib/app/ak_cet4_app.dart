import 'package:cet4_core/cet4_core.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_strings.dart';
import '../theme/ak_cet4_theme.dart';
import '../ui/exam/exam_screen.dart';
import '../ui/keyboard/exam_shortcuts.dart';
import '../ui/library/library_screen.dart';
import '../ui/results/results_screen.dart';
import 'ak_cet4_controller.dart';

class AkCet4App extends StatelessWidget {
  const AkCet4App({
    super.key,
    required this.controller,
  });

  final AkCet4Controller controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (BuildContext context, Widget? child) {
        final AppStrings strings = controller.strings;
        return AppStringsScope(
          strings: strings,
          child: MaterialApp(
            title: strings.appTitle,
            debugShowCheckedModeBanner: false,
            locale: Locale(controller.language.code),
            supportedLocales: const <Locale>[Locale('en'), Locale('zh')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            theme: AkCet4Theme.light(),
            darkTheme: AkCet4Theme.dark(),
            themeMode: controller.isDarkMode ? ThemeMode.dark : ThemeMode.light,
            home: _buildHome(),
          ),
        );
      },
    );
  }

  Widget _buildHome() {
    if (controller.isLoading && controller.papers.isEmpty) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    final ExamState? state = controller.examState;
    if (state == null || state.phase is LibraryPhase) {
      return LibraryScreen(controller: controller);
    }

    if (state.phase is GradedPhase) {
      return ResultsScreen(controller: controller);
    }

    return ExamShortcuts(
      controller: controller,
      child: ExamScreen(controller: controller),
    );
  }
}
