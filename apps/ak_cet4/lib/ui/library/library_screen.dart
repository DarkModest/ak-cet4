import 'dart:async';

import 'package:cet4_core/cet4_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/ak_cet4_controller.dart';
import '../../theme/ak_cet4_theme.dart';

enum _LibraryTab { papers, mistakes, history }

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({
    super.key,
    required this.controller,
  });

  final AkCet4Controller controller;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final TextEditingController _searchController = TextEditingController();
  _LibraryTab _activeTab = _LibraryTab.papers;
  String _searchQuery = '';
  String? _selectedYear;
  bool _legacyOnly = false;
  bool _unmasteredOnly = true;
  PaperId? _selectedPaperId;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AkCet4Tokens tokens = AkCet4Tokens.of(context);
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (BuildContext context, Widget? _) {
        final AkCet4Controller controller = widget.controller;
        return Scaffold(
          backgroundColor: tokens.bgPage,
          body: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _buildHeader(context, tokens, controller),
                if (controller.errorMessage != null)
                  _buildErrorBanner(tokens, controller.errorMessage!),
                if (controller.pendingResume != null)
                  _buildResumeBanner(
                    context,
                    tokens,
                    controller,
                    controller.pendingResume!,
                  ),
                if (controller.isLoading)
                  LinearProgressIndicator(
                    minHeight: 2,
                    color: tokens.accent,
                    backgroundColor: tokens.bgSubtle,
                  ),
                Expanded(
                  child: switch (_activeTab) {
                    _LibraryTab.papers =>
                      _buildPapersTab(context, tokens, controller),
                    _LibraryTab.mistakes =>
                      _buildMistakesTab(context, tokens, controller),
                    _LibraryTab.history =>
                      _buildHistoryTab(context, tokens, controller),
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(
    BuildContext context,
    AkCet4Tokens tokens,
    AkCet4Controller controller,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        border: Border(bottom: BorderSide(color: tokens.borderHairline)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final bool wide = constraints.maxWidth >= 780;
          final Widget title = Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(Icons.menu_book_rounded, color: tokens.accent, size: 22),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'AK CET-4',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: tokens.textPrimary,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
            ],
          );

          final Widget controls = _buildHeaderControls(tokens, controller);
          final Widget tabs = _buildTabSwitcher(tokens, controller);

          if (wide) {
            return Row(
              children: <Widget>[
                title,
                const SizedBox(width: 20),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: tabs,
                  ),
                ),
                const SizedBox(width: 12),
                controls,
              ],
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(child: title),
                  controls,
                ],
              ),
              const SizedBox(height: 10),
              tabs,
            ],
          );
        },
      ),
    );
  }

  Widget _buildHeaderControls(
    AkCet4Tokens tokens,
    AkCet4Controller controller,
  ) {
    final int scalePct = (controller.fontScale * 100).round();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          decoration: BoxDecoration(
            color: tokens.bgPage,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: tokens.borderHairline),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              InkWell(
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(7),
                ),
                onTap: controller.fontScale <= 0.76
                    ? null
                    : () => unawaited(
                          controller.setFontScale(controller.fontScale - 0.1),
                        ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  child: Text(
                    'A-',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: controller.fontScale <= 0.76
                          ? tokens.textMuted
                          : tokens.textPrimary,
                    ),
                  ),
                ),
              ),
              Container(
                width: 1,
                height: 18,
                color: tokens.borderHairline,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  '$scalePct%',
                  style: AkCet4Theme.tabularStyle(
                    TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: tokens.textSecondary,
                    ),
                  ),
                ),
              ),
              Container(
                width: 1,
                height: 18,
                color: tokens.borderHairline,
              ),
              InkWell(
                borderRadius: const BorderRadius.horizontal(
                  right: Radius.circular(7),
                ),
                onTap: controller.fontScale >= 1.99
                    ? null
                    : () => unawaited(
                          controller.setFontScale(controller.fontScale + 0.1),
                        ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  child: Text(
                    'A+',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: controller.fontScale >= 1.99
                          ? tokens.textMuted
                          : tokens.textPrimary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        IconButton(
          tooltip: controller.isDarkMode ? 'Light mode' : 'Dark mode',
          onPressed: () => unawaited(controller.toggleDarkMode()),
          style: IconButton.styleFrom(
            backgroundColor: tokens.bgPage,
            side: BorderSide(color: tokens.borderHairline),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            padding: const EdgeInsets.all(8),
            minimumSize: const Size(34, 34),
          ),
          icon: Icon(
            controller.isDarkMode
                ? Icons.light_mode_outlined
                : Icons.dark_mode_outlined,
            size: 18,
            color: tokens.textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _buildTabSwitcher(
    AkCet4Tokens tokens,
    AkCet4Controller controller,
  ) {
    final int unmasteredCount = controller.mistakes
        .where((MistakeEntry m) => !m.mastered)
        .length;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: tokens.bgPage,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: tokens.borderHairline),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            _buildTabButton(
              tokens: tokens,
              tab: _LibraryTab.papers,
              label: 'Papers (${controller.papers.length})',
              icon: Icons.description_outlined,
            ),
            _buildTabButton(
              tokens: tokens,
              tab: _LibraryTab.mistakes,
              label: 'Mistakes ($unmasteredCount)',
              icon: Icons.bookmark_border_rounded,
            ),
            _buildTabButton(
              tokens: tokens,
              tab: _LibraryTab.history,
              label: 'History (${controller.attempts.length})',
              icon: Icons.history_rounded,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabButton({
    required AkCet4Tokens tokens,
    required _LibraryTab tab,
    required String label,
    required IconData icon,
  }) {
    final bool active = _activeTab == tab;
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: () => setState(() => _activeTab = tab),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: active ? tokens.bgSurface : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          border: active ? Border.all(color: tokens.borderHairline) : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              icon,
              size: 15,
              color: active ? tokens.accent : tokens.textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: AkCet4Theme.tabularStyle(
                TextStyle(
                  fontSize: 13,
                  fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                  color: active ? tokens.textPrimary : tokens.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorBanner(AkCet4Tokens tokens, String message) {
    return Container(
      color: tokens.statusErrorBg,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: <Widget>[
          Icon(Icons.error_outline, size: 18, color: tokens.statusError),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(fontSize: 13, color: tokens.statusError),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResumeBanner(
    BuildContext context,
    AkCet4Tokens tokens,
    AkCet4Controller controller,
    ActiveSessionSnapshot snap,
  ) {
    final PaperSummary? matchedPaper = _findPaper(controller, snap.paperId);
    final String paperTitle = matchedPaper?.title ?? snap.paperId.value;
    final String savedLabel = _formatTimestamp(snap.savedAt);
    final String sectionLabel = _sectionLabel(snap.currentSection);

    return Container(
      decoration: BoxDecoration(
        color: tokens.accentTint,
        border: Border(bottom: BorderSide(color: tokens.borderHairline)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Wrap(
        spacing: 12,
        runSpacing: 10,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(Icons.play_circle_outline, color: tokens.accent, size: 22),
                const SizedBox(width: 10),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'In-progress session: $paperTitle',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: tokens.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Section: $sectionLabel  •  Saved $savedLabel',
                        style: AkCet4Theme.tabularStyle(
                          TextStyle(
                            fontSize: 12,
                            color: tokens.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              OutlinedButton(
                onPressed: () => unawaited(controller.discardPendingSession()),
                child: const Text('Discard'),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: () => unawaited(controller.resumePendingSession()),
                child: const Text('Resume'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPapersTab(
    BuildContext context,
    AkCet4Tokens tokens,
    AkCet4Controller controller,
  ) {
    final List<String> years = _distinctYears(controller.papers);
    final List<PaperSummary> filtered = _filterPapers(controller.papers);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1280),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            _buildPaperFilterBar(tokens, years),
            const SizedBox(height: 16),
            if (filtered.isEmpty)
              _buildEmptyState(
                tokens,
                icon: Icons.search_off_rounded,
                title: controller.papers.isEmpty
                    ? 'No papers loaded'
                    : 'No matching papers',
                subtitle: controller.papers.isEmpty
                    ? 'Check asset index configuration.'
                    : 'Try clearing the search query or year filter.',
              )
            else
              LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  const double spacing = 12;
                  final double width = constraints.maxWidth;
                  final int columns = width >= 1040
                      ? 3
                      : width >= 620
                          ? 2
                          : 1;
                  final double cardWidth =
                      (width - spacing * (columns - 1)) / columns;

                  return Wrap(
                    spacing: spacing,
                    runSpacing: spacing,
                    children: <Widget>[
                      for (final PaperSummary summary in filtered)
                        SizedBox(
                          width: cardWidth,
                          child: _buildPaperCard(
                            context,
                            tokens,
                            controller,
                            summary,
                          ),
                        ),
                    ],
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildPaperFilterBar(AkCet4Tokens tokens, List<String> years) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        TextField(
          controller: _searchController,
          onChanged: (String value) => setState(() => _searchQuery = value),
          decoration: InputDecoration(
            hintText: 'Search by title, session (e.g. 2024_06), or paper id...',
            prefixIcon: Icon(Icons.search, size: 20, color: tokens.textMuted),
            suffixIcon: _searchQuery.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear search',
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _searchQuery = '');
                    },
                    icon: Icon(Icons.close, size: 18, color: tokens.textMuted),
                  ),
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
          ),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: <Widget>[
              FilterChip(
                label: const Text('All'),
                selected: _selectedYear == null && !_legacyOnly,
                onSelected: (bool _) {
                  setState(() {
                    _selectedYear = null;
                    _legacyOnly = false;
                  });
                },
              ),
              const SizedBox(width: 8),
              FilterChip(
                label: const Text('Legacy'),
                selected: _legacyOnly,
                onSelected: (bool value) {
                  setState(() => _legacyOnly = value);
                },
              ),
              for (final String year in years) ...<Widget>[
                const SizedBox(width: 8),
                FilterChip(
                  label: Text(
                    year,
                    style: AkCet4Theme.tabularStyle(const TextStyle()),
                  ),
                  selected: _selectedYear == year,
                  onSelected: (bool value) {
                    setState(() => _selectedYear = value ? year : null);
                  },
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPaperCard(
    BuildContext context,
    AkCet4Tokens tokens,
    AkCet4Controller controller,
    PaperSummary summary,
  ) {
    final bool isSelected = _selectedPaperId == summary.id;
    final bool noListening = summary.listeningSource is NoListening;
    final bool sharedAudio = summary.listeningSource is SharedListening;
    final bool isLegacy = summary.format == PaperFormat.legacy;

    return Material(
      color: isSelected ? tokens.accentTint : tokens.bgSurface,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () {
          setState(() => _selectedPaperId = summary.id);
          unawaited(_openSessionLauncher(context, controller, summary));
        },
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected ? tokens.accent : tokens.borderHairline,
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Text(
                      summary.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: tokens.textPrimary,
                      ),
                    ),
                  ),
                  if (summary.warnings.isNotEmpty) ...<Widget>[
                    const SizedBox(width: 6),
                    Tooltip(
                      message: summary.warnings.join('\n'),
                      child: Icon(
                        Icons.warning_amber_rounded,
                        size: 18,
                        color: tokens.statusFlag,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '${summary.session}  •  Set ${summary.setNumber}',
                style: AkCet4Theme.tabularStyle(
                  TextStyle(
                    fontSize: 12,
                    color: tokens.textSecondary,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  if (isLegacy)
                    _buildMetaBadge(
                      label: 'legacy',
                      fg: tokens.statusFlag,
                      bg: tokens.statusFlagBg,
                    ),
                  if (noListening)
                    _buildMetaBadge(
                      label: 'No Listening',
                      fg: tokens.textSecondary,
                      bg: tokens.bgSubtle,
                    ),
                  if (sharedAudio)
                    _buildMetaBadge(
                      label: 'Shared Audio',
                      fg: tokens.accent,
                      bg: tokens.accentTint,
                    ),
                  if (!summary.hasListeningKeys && !summary.hasReadingKeys)
                    _buildMetaBadge(
                      label: 'No Keys',
                      fg: tokens.statusError,
                      bg: tokens.statusErrorBg,
                    ),
                  if (summary.warnings.isNotEmpty)
                    _buildMetaBadge(
                      label: '${summary.warnings.length} warning',
                      fg: tokens.statusFlag,
                      bg: tokens.statusFlagBg,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMetaBadge({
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

  Future<void> _openSessionLauncher(
    BuildContext context,
    AkCet4Controller controller,
    PaperSummary summary,
  ) {
    return showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return _SessionLauncherDialog(
          controller: controller,
          summary: summary,
        );
      },
    );
  }

  Widget _buildMistakesTab(
    BuildContext context,
    AkCet4Tokens tokens,
    AkCet4Controller controller,
  ) {
    final List<MistakeEntry> items = _unmasteredOnly
        ? controller.mistakes
            .where((MistakeEntry m) => !m.mastered)
            .toList()
        : controller.mistakes;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(
                  'Mistake Notebook',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: tokens.textPrimary,
                  ),
                ),
                FilterChip(
                  label: const Text('Unmastered only'),
                  selected: _unmasteredOnly,
                  onSelected: (bool value) =>
                      setState(() => _unmasteredOnly = value),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (items.isEmpty)
              _buildEmptyState(
                tokens,
                icon: Icons.check_circle_outline,
                title: _unmasteredOnly
                    ? 'No unmastered mistakes'
                    : 'No mistakes recorded yet',
                subtitle: 'Mistakes from graded exams and instant-reveal '
                    'practice sessions appear here.',
              )
            else
              for (final MistakeEntry entry in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _buildMistakeCard(tokens, controller, entry),
                ),
          ],
        ),
      ),
    );
  }

  Widget _buildMistakeCard(
    AkCet4Tokens tokens,
    AkCet4Controller controller,
    MistakeEntry entry,
  ) {
    final PaperSummary? paper = _findPaper(controller, entry.paperId);
    final String paperLabel = paper?.title ?? entry.paperId.value;
    final String userStr = entry.userAnswer.isEmpty ? '—' : entry.userAnswer;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tokens.borderHairline),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Text(
                      'Q${entry.questionNum.value}',
                      style: AkCet4Theme.tabularStyle(
                        TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: tokens.textPrimary,
                        ),
                      ),
                    ),
                    _buildMetaBadge(
                      label: _sectionLabel(entry.section),
                      fg: tokens.accent,
                      bg: tokens.accentTint,
                    ),
                    _buildMetaBadge(
                      label: '×${entry.wrongCount}',
                      fg: tokens.statusError,
                      bg: tokens.statusErrorBg,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  paperLabel,
                  style: TextStyle(
                    fontSize: 13,
                    color: tokens.textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  children: <Widget>[
                    Text(
                      'Your answer: $userStr',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: tokens.statusError,
                      ),
                    ),
                    Text(
                      'Correct: ${entry.correctAnswer}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: tokens.statusPass,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Switch(
                value: entry.mastered,
                onChanged: (bool value) => unawaited(
                  controller.toggleMistakeMastered(entry.id, value),
                ),
              ),
              Text(
                entry.mastered ? 'Mastered' : 'Active',
                style: TextStyle(
                  fontSize: 11,
                  color: entry.mastered
                      ? tokens.statusPass
                      : tokens.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryTab(
    BuildContext context,
    AkCet4Tokens tokens,
    AkCet4Controller controller,
  ) {
    final List<AttemptRecord> attempts = controller.attempts;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            Text(
              'Attempt History',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: tokens.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            if (attempts.isEmpty)
              _buildEmptyState(
                tokens,
                icon: Icons.history_toggle_off_rounded,
                title: 'No completed attempts yet',
                subtitle: 'Submitted mock and practice attempts appear here.',
              )
            else
              for (final AttemptRecord record in attempts)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _buildAttemptCard(context, tokens, controller, record),
                ),
          ],
        ),
      ),
    );
  }

  Widget _buildAttemptCard(
    BuildContext context,
    AkCet4Tokens tokens,
    AkCet4Controller controller,
    AttemptRecord record,
  ) {
    final String modeLabel =
        record.mode is StrictMockMode ? 'Strict Mock' : 'Practice';
    final String dateLabel = _formatTimestamp(record.submittedAt);
    final String durationLabel = _formatDuration(record.totalElapsed);
    final int score = record.result.total710;
    final Color scoreColor =
        score >= 425 ? tokens.statusPass : tokens.statusError;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tokens.borderHairline),
      ),
      child: Wrap(
        spacing: 16,
        runSpacing: 10,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  record.paperTitle,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: tokens.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    _buildMetaBadge(
                      label: modeLabel,
                      fg: tokens.accent,
                      bg: tokens.accentTint,
                    ),
                    Text(
                      '$dateLabel  •  $durationLabel',
                      style: AkCet4Theme.tabularStyle(
                        TextStyle(
                          fontSize: 12,
                          color: tokens.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Text(
                    '$score / 710',
                    style: AkCet4Theme.tabularStyle(
                      TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: scoreColor,
                      ),
                    ),
                  ),
                  if (!record.result.hasAudio)
                    Text(
                      'No audio (raw ${record.result.rawSubtotal})',
                      style: AkCet4Theme.tabularStyle(
                        TextStyle(
                          fontSize: 11,
                          color: tokens.textMuted,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                onPressed: () =>
                    unawaited(_copyAttemptMarkdown(context, controller, record)),
                icon: const Icon(Icons.copy_rounded, size: 15),
                label: const Text('Copy MD'),
              ),
              const SizedBox(width: 6),
              IconButton(
                tooltip: 'View Markdown Report',
                onPressed: () => unawaited(
                  _viewAttemptMarkdown(context, controller, record),
                ),
                icon: Icon(
                  Icons.article_outlined,
                  size: 18,
                  color: tokens.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<String> _buildAttemptMarkdown(
    AkCet4Controller controller,
    AttemptRecord record,
  ) async {
    final ExamPaper paper =
        await controller.assetSource.resolveFullPaper(record.paperId);
    final ExamState state = ExamState(
      paper: paper,
      mode: record.mode,
      phase: GradedPhase(result: record.result),
      writingDraft: record.writingDraft,
      translationDraft: record.translationDraft,
      listeningAnswers: record.listeningAnswers,
      readingAnswers: record.readingAnswers,
    );
    return MarkdownReportBuilder.build(
      paper: paper,
      state: state,
      result: record.result,
      reportDate: record.submittedAt,
    );
  }

  Future<void> _copyAttemptMarkdown(
    BuildContext context,
    AkCet4Controller controller,
    AttemptRecord record,
  ) async {
    try {
      final String markdown = await _buildAttemptMarkdown(controller, record);
      await controller.exporter.copyToClipboard(markdown);
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Markdown report copied to clipboard.')),
      );
    } catch (error) {
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to build report: $error')),
      );
    }
  }

  Future<void> _viewAttemptMarkdown(
    BuildContext context,
    AkCet4Controller controller,
    AttemptRecord record,
  ) async {
    try {
      final String markdown = await _buildAttemptMarkdown(controller, record);
      if (!context.mounted) {
        return;
      }
      final AkCet4Tokens tokens = AkCet4Tokens.of(context);
      await showDialog<void>(
        context: context,
        builder: (BuildContext dialogContext) {
          return Dialog(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720, maxHeight: 620),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            record.paperTitle,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: tokens.textPrimary,
                            ),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () {
                            unawaited(
                              controller.exporter.copyToClipboard(markdown),
                            );
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Copied to clipboard.'),
                              ),
                            );
                          },
                          icon: const Icon(Icons.copy_rounded, size: 16),
                          label: const Text('Copy'),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(dialogContext).pop(),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    const Divider(),
                    const SizedBox(height: 8),
                    Expanded(
                      child: SingleChildScrollView(
                        child: SelectableText(
                          markdown,
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.5,
                            color: tokens.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    } catch (error) {
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load report: $error')),
      );
    }
  }

  Widget _buildEmptyState(
    AkCet4Tokens tokens, {
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tokens.borderHairline),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 32, color: tokens.textMuted),
          const SizedBox(height: 10),
          Text(
            title,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: tokens.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: tokens.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  List<String> _distinctYears(List<PaperSummary> papers) {
    final Set<String> years = <String>{};
    for (final PaperSummary summary in papers) {
      final RegExpMatch? match = RegExp(r'\b(20\d{2})\b').firstMatch(
        summary.session,
      );
      if (match != null) {
        years.add(match.group(1)!);
      } else if (summary.session.trim().isNotEmpty) {
        years.add(summary.session.trim());
      }
    }
    final List<String> sorted = years.toList()
      ..sort((String a, String b) => b.compareTo(a));
    return sorted;
  }

  List<PaperSummary> _filterPapers(List<PaperSummary> papers) {
    final String query = _searchQuery.trim().toLowerCase();
    return papers.where((PaperSummary summary) {
      if (_legacyOnly && summary.format != PaperFormat.legacy) {
        return false;
      }
      if (_selectedYear != null && !summary.session.contains(_selectedYear!)) {
        return false;
      }
      if (query.isEmpty) {
        return true;
      }
      return summary.title.toLowerCase().contains(query) ||
          summary.session.toLowerCase().contains(query) ||
          summary.id.value.toLowerCase().contains(query);
    }).toList();
  }

  PaperSummary? _findPaper(AkCet4Controller controller, PaperId id) {
    for (final PaperSummary summary in controller.papers) {
      if (summary.id == id) {
        return summary;
      }
    }
    return null;
  }

  static String _sectionLabel(SectionKind section) {
    return switch (section) {
      SectionKind.writing => 'Writing',
      SectionKind.listening => 'Listening',
      SectionKind.reading => 'Reading',
      SectionKind.translation => 'Translation',
    };
  }

  static String _formatTimestamp(DateTime dt) {
    final String y = dt.year.toString().padLeft(4, '0');
    final String m = dt.month.toString().padLeft(2, '0');
    final String d = dt.day.toString().padLeft(2, '0');
    final String hh = dt.hour.toString().padLeft(2, '0');
    final String mm = dt.minute.toString().padLeft(2, '0');
    return '$y-$m-$d $hh:$mm';
  }

  static String _formatDuration(Millis ms) {
    final int totalSec = ms.value ~/ 1000;
    final int mins = totalSec ~/ 60;
    final int secs = totalSec % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }
}

class _SessionLauncherDialog extends StatefulWidget {
  const _SessionLauncherDialog({
    required this.controller,
    required this.summary,
  });

  final AkCet4Controller controller;
  final PaperSummary summary;

  @override
  State<_SessionLauncherDialog> createState() => _SessionLauncherDialogState();
}

class _SessionLauncherDialogState extends State<_SessionLauncherDialog> {
  late final Set<SectionKind> _sections;
  final Set<ReadingSubType> _readingSubTypes = <ReadingSubType>{
    ReadingSubType.cloze,
    ReadingSubType.match,
    ReadingSubType.careful,
  };
  bool _countUpTimer = true;
  bool _instantReveal = false;

  bool get _hasListening => widget.summary.listeningSource is! NoListening;

  @override
  void initState() {
    super.initState();
    _sections = <SectionKind>{
      SectionKind.writing,
      if (_hasListening) SectionKind.listening,
      SectionKind.reading,
      SectionKind.translation,
    };
    _countUpTimer = widget.controller.prefs.showTimerInPractice;
    _instantReveal = widget.controller.prefs.instantRevealInPractice;
  }

  @override
  Widget build(BuildContext context) {
    final AkCet4Tokens tokens = AkCet4Tokens.of(context);
    final PaperSummary summary = widget.summary;

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540),
        child: ListenableBuilder(
          listenable: widget.controller,
          builder: (BuildContext context, Widget? _) {
            final bool canStartPractice = _sections.isNotEmpty &&
                (!_sections.contains(SectionKind.reading) ||
                    _readingSubTypes.isNotEmpty);

            return SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              summary.title,
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: tokens.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${summary.session}  •  Set ${summary.setNumber}'
                              '${summary.format == PaperFormat.legacy ? '  •  Legacy' : ''}',
                              style: AkCet4Theme.tabularStyle(
                                TextStyle(
                                  fontSize: 13,
                                  color: tokens.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  if (summary.warnings.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: tokens.statusFlagBg,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          for (final String w in summary.warnings)
                            Text(
                              '• $w',
                              style: TextStyle(
                                fontSize: 12,
                                color: tokens.statusFlag,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () {
                      Navigator.of(context).pop();
                      unawaited(
                        widget.controller.startExam(
                          summary,
                          const StrictMockMode(),
                          withAudio: _hasListening,
                        ),
                      );
                    },
                    icon: const Icon(Icons.timer_outlined, size: 18),
                    label: const Text('Start Strict Mock'),
                  ),
                  if (_hasListening) ...<Widget>[
                    const SizedBox(height: 10),
                    _buildAudioPrefetchRow(tokens, summary),
                  ],
                  const SizedBox(height: 16),
                  const Divider(),
                  const SizedBox(height: 12),
                  Text(
                    'Practice Builder',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: tokens.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: <Widget>[
                      _buildSectionCheckbox(
                        tokens,
                        SectionKind.writing,
                        'Writing',
                      ),
                      _buildSectionCheckbox(
                        tokens,
                        SectionKind.listening,
                        'Listening',
                        disabled: !_hasListening,
                      ),
                      _buildSectionCheckbox(
                        tokens,
                        SectionKind.reading,
                        'Reading',
                      ),
                      _buildSectionCheckbox(
                        tokens,
                        SectionKind.translation,
                        'Translation',
                      ),
                    ],
                  ),
                  if (_sections.contains(SectionKind.reading)) ...<Widget>[
                    const SizedBox(height: 8),
                    Text(
                      'Reading Parts',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: tokens.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: <Widget>[
                        _buildReadingSubCheckbox(
                          tokens,
                          ReadingSubType.cloze,
                          'Cloze',
                        ),
                        _buildReadingSubCheckbox(
                          tokens,
                          ReadingSubType.match,
                          'Match',
                        ),
                        _buildReadingSubCheckbox(
                          tokens,
                          ReadingSubType.careful,
                          'Careful',
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 8),
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Count-up Timer'),
                    value: _countUpTimer,
                    onChanged: (bool value) =>
                        setState(() => _countUpTimer = value),
                  ),
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Instant Answer Reveal'),
                    value: _instantReveal,
                    onChanged: (bool value) =>
                        setState(() => _instantReveal = value),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: canStartPractice
                        ? () {
                            Navigator.of(context).pop();
                            unawaited(
                              widget.controller.startExam(
                                summary,
                                PracticeMode(
                                  sections: Set<SectionKind>.of(_sections),
                                  readingSubTypes: Set<ReadingSubType>.of(
                                    _readingSubTypes,
                                  ),
                                  countUpTimer: _countUpTimer,
                                  instantReveal: _instantReveal,
                                ),
                                withAudio:
                                    _sections.contains(SectionKind.listening) &&
                                        _hasListening,
                              ),
                            );
                          }
                        : null,
                    icon: const Icon(Icons.tune_rounded, size: 18),
                    label: const Text('Start Practice'),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildAudioPrefetchRow(AkCet4Tokens tokens, PaperSummary summary) {
    final AudioFetchEvent? event = widget.controller.audioFetchEvent;
    String statusText = 'Pre-fetch listening audio for offline playback';
    bool isFetching = false;
    if (event is AudioFetchProgress) {
      isFetching = true;
      final double? pct = event.fraction;
      statusText = pct != null
          ? 'Downloading audio ${(pct * 100).round()}%'
          : 'Downloading audio...';
    } else if (event is AudioFetchCompleted) {
      statusText = 'Audio ready locally';
    } else if (event is AudioFetchFailed) {
      statusText = 'Audio fetch failed: ${event.message}';
    }

    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            statusText,
            style: TextStyle(
              fontSize: 12,
              color: event is AudioFetchFailed
                  ? tokens.statusError
                  : tokens.textSecondary,
            ),
          ),
        ),
        const SizedBox(width: 8),
        TextButton.icon(
          onPressed: isFetching
              ? null
              : () => unawaited(
                    widget.controller.fetchBiliAudioForPaper(summary),
                  ),
          icon: const Icon(Icons.download_rounded, size: 16),
          label: const Text('Pre-fetch Audio'),
        ),
      ],
    );
  }

  Widget _buildSectionCheckbox(
    AkCet4Tokens tokens,
    SectionKind section,
    String label, {
    bool disabled = false,
  }) {
    final bool checked = !disabled && _sections.contains(section);
    void toggle(bool? selected) {
      if (disabled || selected == null) {
        return;
      }
      setState(() {
        if (selected) {
          _sections.add(section);
        } else {
          _sections.remove(section);
        }
      });
    }

    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: disabled ? null : () => toggle(!checked),
      child: Container(
        padding: const EdgeInsets.only(right: 10),
        decoration: BoxDecoration(
          color: tokens.bgPage,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: checked ? tokens.accent : tokens.borderHairline,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Checkbox(
              value: checked,
              onChanged: disabled ? null : toggle,
              visualDensity: VisualDensity.compact,
            ),
            Text(
              disabled ? '$label (N/A)' : label,
              style: TextStyle(
                fontSize: 13,
                color: disabled ? tokens.textMuted : tokens.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReadingSubCheckbox(
    AkCet4Tokens tokens,
    ReadingSubType subType,
    String label,
  ) {
    final bool checked = _readingSubTypes.contains(subType);
    void toggle(bool? selected) {
      if (selected == null) {
        return;
      }
      setState(() {
        if (selected) {
          _readingSubTypes.add(subType);
        } else {
          _readingSubTypes.remove(subType);
        }
      });
    }

    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => toggle(!checked),
      child: Container(
        padding: const EdgeInsets.only(right: 10),
        decoration: BoxDecoration(
          color: tokens.bgPage,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: checked ? tokens.accent : tokens.borderHairline,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Checkbox(
              value: checked,
              onChanged: toggle,
              visualDensity: VisualDensity.compact,
            ),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: tokens.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
