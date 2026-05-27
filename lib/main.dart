import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'src/backup_models.dart';
import 'src/backup_service.dart';
import 'src/attachment_format_support.dart';
import 'src/demo_backup.dart';
import 'src/help_search_service.dart';
import 'src/native_secret_store.dart';
import 'src/notebook_search_service.dart';
import 'src/path_policy.dart';
import 'src/preflight_models.dart';
import 'src/sanger_trace_preview.dart';
import 'src/search_models.dart';
import 'src/setup_models.dart';

const _nihBlue = Color(0xff005ea2);
const _nihBlueDark = Color(0xff162e51);
const _nihBlueLightest = Color(0xffe5faff);
const _nihGold = Color(0xffface00);
const _nihGoldLight = Color(0xfffff5c2);
const _nihCoolAccent = Color(0xff1dc2ae);
const _nihSurface = Color(0xfffbfcfd);
const _nihPanel = Color(0xffffffff);
const _nihMist = Color(0xffeef6f8);
const _nihBorder = Color(0xffd5dee3);
const _nihSuccess = Color(0xff0f6460);
const _nihWarning = Color(0xff8a5a00);
const _benchVaultInk = Color(0xff182230);
const _benchVaultMutedInk = Color(0xff4d5b68);
const _benchVaultShell = Color(0xfff4f8fa);
const _benchVaultFontFamily = 'Avenir Next';
const _benchVaultFontFallback = <String>[
  'Segoe UI',
  'Roboto',
  'Arial',
  'sans-serif',
];
const _panelRadius = 8.0;
const _nativeFolderPickerChannel = MethodChannel(
  'benchvault/native_folder_picker',
);
const _nativeMenuChannel = MethodChannel('benchvault/native_menu');
const _openAiDisclosureCopy =
    'When enabled, BenchVault uses selected backed-up excerpts and links answers back to the local backup pages. Check the source pages before relying on an answer.';

enum _HomeMenuAction { setup, schedule, aiSearch, certify, refresh }

void main() {
  runApp(const BenchVaultApp());
}

class BenchVaultApp extends StatelessWidget {
  const BenchVaultApp({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: _nihBlue,
          brightness: Brightness.light,
        ).copyWith(
          primary: _nihBlue,
          onPrimary: Colors.white,
          primaryContainer: _nihBlueLightest,
          onPrimaryContainer: _nihBlueDark,
          secondary: _nihGold,
          onSecondary: const Color(0xff1c1d1f),
          secondaryContainer: _nihGoldLight,
          onSecondaryContainer: _nihBlueDark,
          tertiary: _nihCoolAccent,
          surface: _nihSurface,
          surfaceContainer: _nihPanel,
          surfaceContainerHighest: _nihMist,
          outlineVariant: _nihBorder,
          onSurface: _benchVaultInk,
          onSurfaceVariant: _benchVaultMutedInk,
        );
    final baseTheme = ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      fontFamily: _benchVaultFontFamily,
      fontFamilyFallback: _benchVaultFontFallback,
    );
    final textTheme = _benchVaultTextTheme(baseTheme.textTheme);
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'BenchVault',
      theme: baseTheme.copyWith(
        textTheme: textTheme,
        primaryTextTheme: _benchVaultTextTheme(baseTheme.primaryTextTheme),
        visualDensity: VisualDensity.compact,
        scaffoldBackgroundColor: _benchVaultShell,
        appBarTheme: const AppBarTheme(
          backgroundColor: _nihBlueDark,
          foregroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          toolbarHeight: 64,
          titleSpacing: 16,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: _nihBlue,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(_panelRadius),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            textStyle: textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(_panelRadius),
            ),
            side: BorderSide(color: scheme.outlineVariant),
            foregroundColor: _nihBlue,
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
            textStyle: textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: _nihBlue,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(_panelRadius),
            ),
            textStyle: textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        iconButtonTheme: IconButtonThemeData(
          style: IconButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(_panelRadius),
            ),
          ),
        ),
        chipTheme: baseTheme.chipTheme.copyWith(
          backgroundColor: _nihMist.withValues(alpha: 0.52),
          selectedColor: _nihBlueLightest.withValues(alpha: 0.72),
          labelStyle: textTheme.labelMedium?.copyWith(
            color: _benchVaultInk,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(_panelRadius),
          ),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        dividerTheme: const DividerThemeData(
          color: _nihBorder,
          thickness: 1,
          space: 1,
        ),
        listTileTheme: ListTileThemeData(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(_panelRadius),
          ),
          selectedColor: _nihBlueDark,
          iconColor: _nihBlue,
          selectedTileColor: _nihBlueLightest.withValues(alpha: 0.68),
        ),
        tabBarTheme: TabBarThemeData(
          dividerColor: scheme.outlineVariant,
          indicatorColor: scheme.primary,
          labelColor: scheme.primary,
          unselectedLabelColor: scheme.onSurfaceVariant,
        ),
        snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(_panelRadius),
          ),
        ),
        dialogTheme: DialogThemeData(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(_panelRadius),
          ),
          backgroundColor: scheme.surface,
        ),
        popupMenuTheme: PopupMenuThemeData(
          color: scheme.surface,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(_panelRadius),
            side: BorderSide(color: scheme.outlineVariant),
          ),
        ),
        segmentedButtonTheme: SegmentedButtonThemeData(
          style: ButtonStyle(
            visualDensity: VisualDensity.compact,
            shape: WidgetStatePropertyAll(
              RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(_panelRadius),
              ),
            ),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white.withValues(alpha: 0.92),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(_panelRadius),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(_panelRadius),
            borderSide: BorderSide(color: scheme.outlineVariant),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(_panelRadius),
            borderSide: BorderSide(color: scheme.primary, width: 2),
          ),
          labelStyle: textTheme.labelLarge?.copyWith(
            color: _benchVaultMutedInk,
          ),
          helperStyle: textTheme.bodySmall?.copyWith(
            color: _benchVaultMutedInk,
          ),
        ),
      ),
      home: const BenchVaultHome(),
    );
  }
}

TextTheme _benchVaultTextTheme(TextTheme textTheme) {
  final clean = _zeroLetterSpacing(
    textTheme,
  ).apply(bodyColor: _benchVaultInk, displayColor: _nihBlueDark);
  return clean.copyWith(
    displayLarge: clean.displayLarge?.copyWith(
      fontWeight: FontWeight.w800,
      height: 1.08,
    ),
    displayMedium: clean.displayMedium?.copyWith(
      fontWeight: FontWeight.w800,
      height: 1.10,
    ),
    displaySmall: clean.displaySmall?.copyWith(
      fontWeight: FontWeight.w800,
      height: 1.12,
    ),
    headlineLarge: clean.headlineLarge?.copyWith(
      fontWeight: FontWeight.w800,
      height: 1.12,
    ),
    headlineMedium: clean.headlineMedium?.copyWith(
      fontWeight: FontWeight.w800,
      height: 1.14,
    ),
    headlineSmall: clean.headlineSmall?.copyWith(
      fontWeight: FontWeight.w700,
      height: 1.16,
    ),
    titleLarge: clean.titleLarge?.copyWith(
      fontWeight: FontWeight.w800,
      height: 1.18,
    ),
    titleMedium: clean.titleMedium?.copyWith(
      fontWeight: FontWeight.w700,
      height: 1.22,
    ),
    titleSmall: clean.titleSmall?.copyWith(
      fontWeight: FontWeight.w700,
      height: 1.24,
    ),
    bodyLarge: clean.bodyLarge?.copyWith(height: 1.48),
    bodyMedium: clean.bodyMedium?.copyWith(height: 1.44),
    bodySmall: clean.bodySmall?.copyWith(
      color: _benchVaultMutedInk,
      height: 1.36,
    ),
    labelLarge: clean.labelLarge?.copyWith(
      fontWeight: FontWeight.w700,
      height: 1.16,
    ),
    labelMedium: clean.labelMedium?.copyWith(
      fontWeight: FontWeight.w700,
      height: 1.14,
    ),
    labelSmall: clean.labelSmall?.copyWith(
      fontWeight: FontWeight.w700,
      height: 1.12,
    ),
  );
}

TextTheme _zeroLetterSpacing(TextTheme textTheme) {
  TextStyle? clean(TextStyle? style) => style?.copyWith(letterSpacing: 0);
  return textTheme.copyWith(
    displayLarge: clean(textTheme.displayLarge),
    displayMedium: clean(textTheme.displayMedium),
    displaySmall: clean(textTheme.displaySmall),
    headlineLarge: clean(textTheme.headlineLarge),
    headlineMedium: clean(textTheme.headlineMedium),
    headlineSmall: clean(textTheme.headlineSmall),
    titleLarge: clean(textTheme.titleLarge),
    titleMedium: clean(textTheme.titleMedium),
    titleSmall: clean(textTheme.titleSmall),
    bodyLarge: clean(textTheme.bodyLarge),
    bodyMedium: clean(textTheme.bodyMedium),
    bodySmall: clean(textTheme.bodySmall),
    labelLarge: clean(textTheme.labelLarge),
    labelMedium: clean(textTheme.labelMedium),
    labelSmall: clean(textTheme.labelSmall),
  );
}

List<BoxShadow> _surfaceShadow({double alpha = 0.07, double dy = 8}) {
  return [
    BoxShadow(
      color: _nihBlueDark.withValues(alpha: alpha),
      blurRadius: 22,
      offset: Offset(0, dy),
    ),
  ];
}

class _WorkbenchBackground extends StatelessWidget {
  const _WorkbenchBackground({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_benchVaultShell, _nihSurface],
        ),
      ),
      child: child,
    );
  }
}

class _AppBarBackdrop extends StatelessWidget {
  const _AppBarBackdrop();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xff0f223e), _nihBlueDark, Color(0xff1b3b66)],
        ),
      ),
    );
  }
}

class BenchVaultMark extends StatelessWidget {
  const BenchVaultMark({
    super.key,
    this.size = 36,
    this.backgroundColor = _nihBlueDark,
    this.foregroundColor = Colors.white,
    this.accentColor = _nihCoolAccent,
    this.borderColor,
  });

  final double size;
  final Color backgroundColor;
  final Color foregroundColor;
  final Color accentColor;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _BenchVaultMarkPainter(
          backgroundColor: backgroundColor,
          foregroundColor: foregroundColor,
          accentColor: accentColor,
          borderColor: borderColor,
        ),
      ),
    );
  }
}

class _BenchVaultMarkPainter extends CustomPainter {
  const _BenchVaultMarkPainter({
    required this.backgroundColor,
    required this.foregroundColor,
    required this.accentColor,
    required this.borderColor,
  });

  final Color backgroundColor;
  final Color foregroundColor;
  final Color accentColor;
  final Color? borderColor;

  @override
  void paint(Canvas canvas, Size size) {
    final shortest = size.shortestSide;
    final rect = Offset.zero & size;
    final radius = Radius.circular(shortest * 0.22);
    final backgroundPaint = Paint()
      ..color = backgroundColor
      ..style = PaintingStyle.fill;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.deflate(shortest * 0.02), radius),
      backgroundPaint,
    );
    final border = borderColor;
    if (border != null) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect.deflate(shortest * 0.02), radius),
        Paint()
          ..color = border
          ..style = PaintingStyle.stroke
          ..strokeWidth = shortest * 0.035,
      );
    }

    final linePaint = Paint()
      ..color = foregroundColor
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = shortest * 0.07
      ..style = PaintingStyle.stroke;
    final accentFill = Paint()
      ..color = accentColor
      ..style = PaintingStyle.fill;
    final checkPaint = Paint()
      ..color = backgroundColor
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = shortest * 0.055
      ..style = PaintingStyle.stroke;

    final notebookRect = Rect.fromLTWH(
      shortest * 0.24,
      shortest * 0.20,
      shortest * 0.46,
      shortest * 0.58,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(notebookRect, Radius.circular(shortest * 0.06)),
      linePaint,
    );
    canvas.drawLine(
      Offset(shortest * 0.34, shortest * 0.34),
      Offset(shortest * 0.62, shortest * 0.34),
      linePaint,
    );
    canvas.drawLine(
      Offset(shortest * 0.34, shortest * 0.46),
      Offset(shortest * 0.62, shortest * 0.46),
      linePaint,
    );
    canvas.drawLine(
      Offset(shortest * 0.34, shortest * 0.58),
      Offset(shortest * 0.52, shortest * 0.58),
      linePaint,
    );

    final shield = Path()
      ..moveTo(shortest * 0.67, shortest * 0.56)
      ..quadraticBezierTo(
        shortest * 0.75,
        shortest * 0.60,
        shortest * 0.84,
        shortest * 0.56,
      )
      ..lineTo(shortest * 0.84, shortest * 0.70)
      ..quadraticBezierTo(
        shortest * 0.84,
        shortest * 0.83,
        shortest * 0.755,
        shortest * 0.90,
      )
      ..quadraticBezierTo(
        shortest * 0.67,
        shortest * 0.83,
        shortest * 0.67,
        shortest * 0.70,
      )
      ..close();
    canvas.drawPath(shield, accentFill);
    canvas.drawLine(
      Offset(shortest * 0.715, shortest * 0.72),
      Offset(shortest * 0.75, shortest * 0.76),
      checkPaint,
    );
    canvas.drawLine(
      Offset(shortest * 0.75, shortest * 0.76),
      Offset(shortest * 0.815, shortest * 0.66),
      checkPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _BenchVaultMarkPainter oldDelegate) {
    return backgroundColor != oldDelegate.backgroundColor ||
        foregroundColor != oldDelegate.foregroundColor ||
        accentColor != oldDelegate.accentColor ||
        borderColor != oldDelegate.borderColor;
  }
}

class _AppTitle extends StatelessWidget {
  const _AppTitle();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 36) {
          return const SizedBox.shrink();
        }
        if (constraints.maxWidth < 118) {
          return Text(
            'BenchVault',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.titleLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          );
        }
        return Row(
          children: [
            BenchVaultMark(
              size: 40,
              backgroundColor: Colors.white.withValues(alpha: 0.12),
              foregroundColor: Colors.white,
              accentColor: _nihCoolAccent,
              borderColor: Colors.white.withValues(alpha: 0.16),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'BenchVault',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  if (constraints.maxWidth >= 210)
                    Text(
                      'Offline notebook backup viewer',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelSmall?.copyWith(
                        color: Colors.white.withValues(alpha: 0.78),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class BenchVaultHome extends StatefulWidget {
  const BenchVaultHome({super.key});

  @override
  State<BenchVaultHome> createState() => _BenchVaultHomeState();
}

class _BenchVaultHomeState extends State<BenchVaultHome> {
  late final BackupService _service;
  Future<void>? _loader;
  List<NotebookSummary> _notebooks = const [];
  List<BackupRecord> _backups = const [];
  BackupRunManifest? _latestRun;
  BackupRecord? _selectedBackup;
  RenderNotebook? _selectedNotebook;
  RenderNode? _selectedNode;
  NotebookSearchHit? _selectedSearchHit;
  Set<String>? _selectedNotebookNbids;
  BackupIntegrityCheck? _integrityCheck;
  BackupPreflightReport? _preflightReport;
  LocalSetupStatus? _setupStatus;
  BackupSchedule _schedule = BackupSchedule.disabled();
  String _backupRootPath = '';
  Timer? _scheduleTimer;
  DateTime? _nextAutomaticBackup;
  String _status = 'Loading local LabArchives context...';
  final List<String> _log = <String>[];
  final _searchController = TextEditingController();
  NotebookSearchResult? _searchResult;
  NotebookSearchScope _searchScope = NotebookSearchScope.all;
  bool _searchExactPhrase = false;
  bool _searchVerifiedOnly = false;
  bool _openAiSearchReady = false;
  bool _searchPanelOpen = false;
  bool _allowUnverifiedCopy = false;
  bool _busy = false;
  bool _setupBusy = false;
  bool _restoreBusy = false;
  bool _searchBusy = false;
  bool _preflightBusy = false;
  bool _auditBusy = false;
  bool _certificationBusy = false;
  bool _openedDemoSchedule = false;
  bool _productDemoActive = false;

  bool get _isDemoSession => _demoMode || _productDemoActive;

  @override
  void initState() {
    super.initState();
    _service = BackupService(secretStore: const NativeSecretStore());
    _nativeMenuChannel.setMethodCallHandler(_handleNativeMenuCommand);
    _backupRootPath = _service.defaultBackupRootPath;
    _loader = _demoMode
        ? _loadDemo(showSearchShowcase: _demoSearchMode)
        : _refresh(propagateErrors: true);
  }

  @override
  void dispose() {
    _nativeMenuChannel.setMethodCallHandler(null);
    _scheduleTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _handleNativeMenuCommand(MethodCall call) async {
    switch (call.method) {
      case 'openHelp':
        await _showHelpDialog();
        return;
      case 'openDocumentation':
        await _openDocumentationSite();
        return;
    }
  }

  void _openSetupPanel() {
    setState(() {
      _productDemoActive = false;
      _setupStatus = const LocalSetupStatus(
        hasCredentials: false,
        hasUserAccess: false,
        hasNotebookIndex: false,
        notebookCount: 0,
      );
      _status = 'Setup needed: connect LabArchives credentials.';
    });
  }

  Future<void> _handleHomeMenuAction(_HomeMenuAction action) async {
    switch (action) {
      case _HomeMenuAction.setup:
        _openSetupPanel();
        return;
      case _HomeMenuAction.schedule:
        await _showScheduleDialog();
        return;
      case _HomeMenuAction.aiSearch:
        await _showSearchSettingsDialog();
        return;
      case _HomeMenuAction.certify:
        if (_selectedBackup != null) {
          await _showCertificationEmailDialog();
        }
        return;
      case _HomeMenuAction.refresh:
        setState(() => _loader = _refresh());
        return;
    }
  }

  Future<void> _refresh({bool propagateErrors = false}) async {
    if (_isDemoSession) {
      await _loadDemo(
        showSearchShowcase: _productDemoActive || _demoSearchMode,
      );
      return;
    }
    try {
      final setupStatus = await _service.loadSetupStatus();
      final backupSettings = await _service.loadBackupSettings();
      final openAiSettings = await _service.loadOpenAiSearchSettings();
      final notebooks = setupStatus.hasNotebookIndex
          ? await _service.loadNotebookSummaries()
          : <NotebookSummary>[];
      final backups = await _service.loadBackups();
      final latestRun = await _service.loadLatestBackupRun();
      final preflightReport = await _service.runPreflight();
      setState(() {
        _setupStatus = setupStatus;
        _preflightReport = preflightReport;
        _schedule = backupSettings.schedule;
        _backupRootPath = backupSettings.backupRootPath;
        _selectedNotebookNbids = backupSettings.selectedNotebookNbids?.toSet();
        _notebooks = notebooks;
        _backups = backups;
        _latestRun = latestRun;
        _selectedBackup = backups.isEmpty ? null : backups.first;
        _openAiSearchReady = openAiSettings?.hasApiKey ?? false;
        _status = !setupStatus.isReady
            ? 'Setup needed: connect LabArchives credentials.'
            : notebooks.isEmpty
            ? 'No notebooks found. Run the local auth helper first.'
            : 'Ready: ${notebooks.length} notebook${notebooks.length == 1 ? '' : 's'} available.';
        _rescheduleAutomaticBackup();
      });
      if (_selectedBackup != null) {
        await _selectBackup(_selectedBackup!);
      }
    } catch (error, stackTrace) {
      setState(() {
        _status = 'Setup needed: $error';
        _openAiSearchReady = false;
        _setupStatus = const LocalSetupStatus(
          hasCredentials: false,
          hasUserAccess: false,
          hasNotebookIndex: false,
          notebookCount: 0,
        );
        _preflightReport = null;
        _latestRun = null;
      });
      if (propagateErrors) {
        Error.throwWithStackTrace(error, stackTrace);
      }
    }
  }

  Future<void> _loadDemo({bool showSearchShowcase = false}) async {
    final demo = await loadBenchVaultProductDemo(_service);
    final notebook = demo.notebook;
    final backup = demo.backup;
    final searchShowcase = showSearchShowcase || _demoSearchMode;
    final previewGallery = demo.nodeByTitle('Preview Gallery');
    setState(() {
      _setupStatus = const LocalSetupStatus(
        hasCredentials: true,
        hasUserAccess: true,
        hasNotebookIndex: true,
        notebookCount: 1,
      );
      _schedule = const BackupSchedule(
        enabled: true,
        frequency: BackupFrequency.daily,
        minutesAfterMidnight: 7 * 60 + 30,
        weekday: DateTime.monday,
      );
      _backupRootPath = _service.defaultBackupRootPath;
      _notebooks = [
        NotebookSummary(
          name: demoNotebookName,
          nbid: 'demo-nichd-molecular-biology',
          isDefault: true,
        ),
      ];
      _backups = [backup];
      _latestRun = demo.latestRun;
      _selectedBackup = backup;
      _selectedNotebook = notebook;
      _selectedNode = previewGallery ?? notebook.firstPage;
      _selectedSearchHit = null;
      _selectedNotebookNbids = null;
      _integrityCheck = demo.integrityCheck;
      _preflightReport = demo.preflightReport;
      _openAiSearchReady = true;
      _searchPanelOpen = searchShowcase;
      _allowUnverifiedCopy = false;
      _searchController.text = demoShowcaseSearchQuery;
      if (searchShowcase) {
        _searchResult = demo.searchResult;
      } else {
        _searchResult = null;
      }
      _log
        ..clear()
        ..addAll(demo.log);
      _status = searchShowcase
          ? 'Demo tour: preview gallery, Certify Copy, and AI-assisted search are ready.'
          : 'Demo mode: preview gallery opened with verified full-size originals.';
      _rescheduleAutomaticBackup();
    });
    if (_demoScheduleMode && !_openedDemoSchedule) {
      _openedDemoSchedule = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(_showScheduleDialog());
        }
      });
    }
  }

  Future<BackupPreflightReport?> _refreshPreflight() async {
    if (_isDemoSession) {
      return _preflightReport;
    }
    setState(() => _preflightBusy = true);
    try {
      final report = await _service.runPreflight();
      if (mounted) {
        setState(() => _preflightReport = report);
      }
      return report;
    } catch (error) {
      if (mounted) {
        setState(() => _status = 'Backup readiness check failed: $error');
      }
      return null;
    } finally {
      if (mounted) {
        setState(() => _preflightBusy = false);
      }
    }
  }

  Future<void> _selectBackup(BackupRecord backup) async {
    setState(() {
      _integrityCheck = null;
    });
    final integrityCheck = await _service.verifyBackupIntegrity(backup);
    RenderNotebook? notebook;
    Object? loadError;
    try {
      notebook = await _service.loadRenderNotebook(backup);
    } catch (error) {
      loadError = error;
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _selectedBackup = backup;
      _selectedNotebook = notebook;
      _selectedNode = notebook?.firstPage;
      _selectedSearchHit = null;
      _integrityCheck = integrityCheck;
      _allowUnverifiedCopy = false;
      if (loadError != null) {
        _status = 'Viewer could not load backup: $loadError';
      }
    });
  }

  Future<void> _showIntegrityWarning(BackupIntegrityCheck check) async {
    if (!mounted) {
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        icon: Icon(
          check.hasManifest ? Icons.warning_amber_outlined : Icons.gpp_bad,
          color: Theme.of(context).colorScheme.error,
        ),
        title: Text(check.statusTitle),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(check.summary),
                if (check.manifestPath != null) ...[
                  const SizedBox(height: 10),
                  SelectableText('Manifest: ${check.manifestPath}'),
                ],
                if (check.changedFiles.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Changed files:',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  for (final path in check.changedFiles.take(8))
                    SelectableText(path),
                ],
                if (check.missingFiles.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Missing files:',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  for (final path in check.missingFiles.take(8))
                    SelectableText(path),
                ],
                if (check.extraFiles.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Unexpected files:',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  for (final path in check.extraFiles.take(8))
                    SelectableText(path),
                ],
              ],
            ),
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _showBackupHealthDetails() async {
    final preflight = _preflightReport;
    final integrity = _integrityCheck;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        icon: Icon(
          integrity?.needsWarning == true
              ? Icons.warning_amber_outlined
              : Icons.health_and_safety_outlined,
          color: integrity?.needsWarning == true
              ? Theme.of(context).colorScheme.error
              : _nihSuccess,
        ),
        title: const Text('Notebook Protection Details'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680, maxHeight: 560),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'BenchVault reads LabArchives through login, user-access lookup, and full-size notebook-backup endpoints only. It does not send add, update, delete, upload, or write-back requests.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                if (integrity != null) ...[
                  const SizedBox(height: 14),
                  Text(
                    'Selected Backup',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  _IntegrityDetailLine(
                    label: integrity.statusTitle,
                    value: integrity.summary,
                  ),
                  if (integrity.manifestPath != null)
                    _IntegrityDetailLine(
                      label: 'Manifest',
                      value: integrity.manifestPath!,
                    ),
                ],
                if (preflight != null) ...[
                  const SizedBox(height: 14),
                  Text(
                    'Backup Readiness',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  for (final check in preflight.checks)
                    _PreflightCheckRow(check: check),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _openUnverifiedCopy() {
    setState(() => _allowUnverifiedCopy = true);
  }

  Future<void> _exportAuditSummary() async {
    final backup = _selectedBackup;
    if (backup == null || _auditBusy) {
      return;
    }
    setState(() {
      _auditBusy = true;
      _status = 'Exporting backup audit summary...';
    });
    try {
      final audit = await _service.exportAuditSummary(backup);
      if (!mounted) {
        return;
      }
      setState(() {
        _integrityCheck = audit.integrityCheck;
        _status = 'Audit summary exported.';
      });
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          icon: Icon(
            audit.integrityCheck.isVerified
                ? Icons.verified_outlined
                : Icons.warning_amber_outlined,
            color: audit.integrityCheck.isVerified
                ? _nihSuccess
                : Theme.of(context).colorScheme.error,
          ),
          title: const Text('Audit Summary Exported'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(audit.integrityCheck.summary),
                const SizedBox(height: 12),
                _IntegrityDetailLine(
                  label: 'Markdown summary',
                  value: audit.markdownPath,
                ),
                _IntegrityDetailLine(
                  label: 'Machine-readable JSON',
                  value: audit.jsonPath,
                ),
                _IntegrityDetailLine(
                  label: 'Integrity file CSV',
                  value: audit.csvPath,
                ),
                _IntegrityDetailLine(
                  label: 'External hash anchor',
                  value: audit.hashAnchorPath,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _status = 'Audit export failed: $error');
    } finally {
      if (mounted) {
        setState(() => _auditBusy = false);
      }
    }
  }

  Future<void> _showCertificationEmailDialog() async {
    final backup = _selectedBackup;
    if (backup == null || _certificationBusy) {
      return;
    }
    final recipient = await _askCertificationEmailRecipient();
    if (recipient == null) {
      return;
    }
    setState(() {
      _certificationBusy = true;
      _status = 'Preparing certified backup-copy email...';
    });
    try {
      final draft = await _service.createCertificationEmailDraft(backup);
      final opened = await _openMailDraft(
        recipient: recipient,
        subject: draft.subject,
        body: draft.body,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _integrityCheck = draft.audit.integrityCheck;
        _status = opened
            ? 'Certification email draft opened.'
            : 'Certification email prepared and copied to the clipboard.';
      });
      if (!opened) {
        await Clipboard.setData(
          ClipboardData(text: 'Subject: ${draft.subject}\n\n${draft.body}'),
        );
      }
      await _showCertificationEmailResult(draft: draft, openedMailApp: opened);
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _status = 'Certification email failed: $error');
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          icon: Icon(
            Icons.warning_amber_outlined,
            color: Theme.of(context).colorScheme.error,
          ),
          title: const Text('Backup Copy Not Certified'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Text(
              'BenchVault only prepares a certification email when the selected local backup copy is verified. $error',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _certificationBusy = false);
      }
    }
  }

  Future<String?> _askCertificationEmailRecipient() async {
    final controller = TextEditingController();
    try {
      return showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          icon: const Icon(Icons.verified_outlined, color: _nihSuccess),
          title: const Text('Certify This Backup Copy'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'BenchVault will open an email draft with the selected backup copy fingerprint. Sending it to a colleague, supervisor, SD, records staff, or a shared institutional mailbox creates an outside witness record.',
                ),
                const SizedBox(height: 12),
                const Text(
                  'This certifies the local backup copy only. It does not certify the live LabArchives notebook or any later online edits.',
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: controller,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Recipient email (optional)',
                    hintText: 'colleague, supervisor, SD, or records mailbox',
                    prefixIcon: Icon(Icons.alternate_email_outlined),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(null),
              child: const Text('Skip'),
            ),
            FilledButton.icon(
              onPressed: () =>
                  Navigator.of(context).pop(controller.text.trim()),
              icon: const Icon(Icons.outgoing_mail),
              label: const Text('Open Email Draft'),
            ),
          ],
        ),
      );
    } finally {
      controller.dispose();
    }
  }

  Future<void> _showCertificationEmailResult({
    required BackupCertificationEmailDraft draft,
    required bool openedMailApp,
  }) async {
    if (!mounted) {
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        icon: Icon(
          openedMailApp ? Icons.mark_email_read_outlined : Icons.content_copy,
          color: _nihSuccess,
        ),
        title: Text(
          openedMailApp
              ? 'Certification Email Draft Opened'
              : 'Certification Email Copied',
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                openedMailApp
                    ? 'Review the draft and send it when you are ready. The email contains fingerprints and metadata only, not notebook contents or credentials.'
                    : 'BenchVault could not open a local mail app, so it copied the subject and body to the clipboard.',
              ),
              const SizedBox(height: 12),
              _IntegrityDetailLine(label: 'Subject', value: draft.subject),
              _IntegrityDetailLine(
                label: 'Hash anchor',
                value: draft.audit.hashAnchorPath,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _selectSearchHit(NotebookSearchHit hit) async {
    BackupRecord? backup;
    for (final candidate in _backups) {
      if (candidate.id == hit.chunk.backupId) {
        backup = candidate;
        break;
      }
    }
    if (backup == null) {
      return;
    }
    final integrityCheck = await _service.verifyBackupIntegrity(backup);
    final notebook = await _service.loadRenderNotebook(backup);
    RenderNode? node;
    for (final candidate in notebook.nodes) {
      if (candidate.id == hit.chunk.nodeId) {
        node = candidate;
        break;
      }
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _selectedBackup = backup;
      _selectedNotebook = notebook;
      _selectedNode = node ?? notebook.firstPage;
      _selectedSearchHit = hit;
      _integrityCheck = integrityCheck;
      _allowUnverifiedCopy = false;
    });
  }

  Future<void> _runSearch() async {
    if (_searchBusy) {
      return;
    }
    var query = _searchController.text.trim();
    if (query.isEmpty && _isDemoSession) {
      query = demoShowcaseSearchQuery;
      _searchController.text = query;
    }
    if (query.isEmpty) {
      setState(() {
        _searchResult = const NotebookSearchResult(
          query: '',
          answer: 'Enter a notebook search question.',
          hits: [],
          usedOpenAi: false,
        );
      });
      return;
    }
    setState(() {
      _searchBusy = true;
      _status = 'Searching backed-up notebooks...';
    });
    try {
      if (_isDemoSession &&
          _openAiSearchReady &&
          _isDemoShowcaseSearchQuery(query)) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
        if (!mounted) {
          return;
        }
        setState(() {
          _searchResult = demoOpenAiSearchResult(query: query);
          _status =
              'Demo AI-assisted search complete with local source references.';
        });
        return;
      }
      final result = await NotebookSearchService(_service).search(
        query,
        filters: NotebookSearchFilters(
          scope: _searchScope,
          exactPhrase: _searchExactPhrase,
          verifiedOnly: _searchVerifiedOnly,
        ),
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _searchResult = result;
        _status = result.usedOpenAi
            ? 'Natural-language notebook search complete.'
            : 'Local notebook search complete.';
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _searchResult = NotebookSearchResult(
          query: query,
          answer: 'Search failed: $error',
          hits: const [],
          usedOpenAi: false,
        );
        _status = 'Notebook search failed: $error';
      });
    } finally {
      if (mounted) {
        setState(() => _searchBusy = false);
      }
    }
  }

  Future<void> _runBackup({bool automatic = false}) async {
    if (_busy || _setupBusy) {
      if (automatic && mounted) {
        setState(() {
          _status =
              'Auto backup while app is open postponed while another task is running.';
          _nextAutomaticBackup = DateTime.now().add(const Duration(minutes: 5));
          _scheduleTimer?.cancel();
          _scheduleTimer = Timer(
            _nextAutomaticBackup!.difference(DateTime.now()),
            () {
              unawaited(_runBackup(automatic: true));
            },
          );
        });
      }
      return;
    }
    if (_isDemoSession) {
      setState(() {
        _busy = true;
        _preflightBusy = true;
        _status = automatic
            ? 'Demo auto backup: refreshing the verified demo copy...'
            : 'Demo backup: refreshing the verified demo copy...';
      });
      try {
        await _loadDemo(showSearchShowcase: true);
        if (mounted) {
          setState(() {
            _status =
                'Demo backup complete: originals verified, integrity sealed, and search indexed.';
          });
        }
      } finally {
        if (mounted) {
          setState(() {
            _busy = false;
            _preflightBusy = false;
          });
        }
      }
      return;
    }
    setState(() {
      _busy = true;
      _preflightBusy = true;
      _status = 'Checking backup readiness...';
    });
    try {
      final preflight = _demoMode
          ? _preflightReport
          : await _service.runPreflight();
      if (!mounted) {
        return;
      }
      setState(() {
        if (preflight != null) {
          _preflightReport = preflight;
        }
        _preflightBusy = false;
      });
      if (preflight != null && !preflight.canRunBackup) {
        final firstBlocker = preflight.blockingChecks.first;
        setState(() {
          _busy = false;
          _status =
              'Backup blocked: ${firstBlocker.title}. ${firstBlocker.nextAction ?? firstBlocker.detail}';
        });
        _rescheduleAutomaticBackup();
        return;
      }
      setState(() {
        _log.clear();
        _status = automatic
            ? 'Auto backup while app is open: checking backup rights and backing up visible notebooks...'
            : 'Checking backup rights and backing up visible notebooks...';
      });
      final records = await _service.backupConfiguredNotebooks(
        onProgress: (message) {
          if (mounted) {
            setState(() => _log.insert(0, message));
          }
        },
      );
      final backups = await _service.loadBackups();
      final latestRun = await _service.loadLatestBackupRun();
      if (!mounted) {
        return;
      }
      setState(() {
        _backups = backups;
        _latestRun = latestRun;
        _status =
            '${automatic ? 'Auto backup complete' : 'Backup complete'}: ${records.length} notebook archive${records.length == 1 ? '' : 's'} created.';
      });
      if (records.isNotEmpty) {
        await _selectBackup(records.first);
      }
      await _refreshPreflight();
    } catch (error) {
      if (mounted) {
        await _refreshBackupRunStateAfterFailure();
        setState(() {
          _status = 'Backup failed: $error';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _preflightBusy = false;
          _rescheduleAutomaticBackup();
        });
      }
    }
  }

  Future<void> _retryLatestRunFailures() async {
    final run = _latestRun;
    if (run == null || !run.hasRetryableFailures || _busy || _setupBusy) {
      return;
    }
    setState(() {
      _busy = true;
      _log.clear();
      _status =
          'Retrying ${run.retryableFailureCount} eligible skipped notebook${run.retryableFailureCount == 1 ? '' : 's'}...';
    });
    try {
      final records = await _service.retryFailedNotebooksFromRun(
        run,
        onProgress: (message) {
          if (mounted) {
            setState(() => _log.insert(0, message));
          }
        },
      );
      final backups = await _service.loadBackups();
      final latestRun = await _service.loadLatestBackupRun();
      if (!mounted) {
        return;
      }
      setState(() {
        _backups = backups;
        _latestRun = latestRun;
        _status =
            'Retry complete: ${records.length} notebook archive${records.length == 1 ? '' : 's'} created.';
      });
      if (records.isNotEmpty) {
        await _selectBackup(records.first);
      }
      await _refreshPreflight();
    } catch (error) {
      if (mounted) {
        await _refreshBackupRunStateAfterFailure();
        setState(() => _status = 'Retry failed: $error');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _refreshBackupRunStateAfterFailure() async {
    try {
      final backups = await _service.loadBackups();
      final latestRun = await _service.loadLatestBackupRun();
      if (!mounted) {
        return;
      }
      setState(() {
        _backups = backups;
        _latestRun = latestRun;
      });
    } catch (_) {
      // Keep the original failure visible if local manifest refresh also fails.
    }
  }

  Future<void> _downloadAttachment(RenderPart part) async {
    final backup = _selectedBackup;
    if (backup == null || _restoreBusy) {
      return;
    }
    String? selectedFolder;
    try {
      selectedFolder = await _chooseDirectoryPath(
        _backupRootPath.trim().isEmpty
            ? _service.defaultBackupRootPath
            : _backupRootPath,
        prompt: 'Choose attachment download folder',
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      final message = _displayError(error);
      setState(() => _status = 'Copy original failed: $message');
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
      return;
    }
    if (selectedFolder == null || selectedFolder.trim().isEmpty) {
      return;
    }
    setState(() {
      _restoreBusy = true;
      _status = 'Saving original ${part.attachmentName ?? 'attachment'}...';
    });
    try {
      final restored = await _service.restoreAttachment(
        record: backup,
        part: part,
        destination: Directory(selectedFolder),
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _status = 'Original saved: ${restored.path}';
        _log.insert(
          0,
          'Saved original ${part.attachmentName ?? restored.path}',
        );
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Original saved: ${restored.uri.pathSegments.last}'),
        ),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _status = 'Copy original failed: $error');
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Copy original failed: $error')));
    } finally {
      if (mounted) {
        setState(() => _restoreBusy = false);
      }
    }
  }

  Future<void> _connectWithBrowser(LabArchivesSetupInput input) async {
    setState(() {
      _setupBusy = true;
      _status = 'Waiting for LabArchives authorization...';
      _log.clear();
    });
    try {
      final snapshot = await _service.authorizeWithBrowser(
        input: input,
        onLoginUrl: (url) {
          Clipboard.setData(ClipboardData(text: url));
          if (mounted) {
            setState(() => _log.insert(0, 'Login URL copied.'));
          }
        },
        onProgress: (message) {
          if (mounted) {
            setState(() => _log.insert(0, message));
          }
        },
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _status =
            'Connected: ${snapshot.notebooks.length} notebook${snapshot.notebooks.length == 1 ? '' : 's'} found.';
      });
      await _refresh();
    } catch (error) {
      if (mounted) {
        setState(() => _status = 'Setup failed: $error');
      }
    } finally {
      if (mounted) {
        setState(() => _setupBusy = false);
      }
    }
  }

  Future<void> _connectWithAuthCode(LabArchivesSetupInput input) async {
    setState(() {
      _setupBusy = true;
      _status = 'Exchanging LabArchives auth code...';
      _log.clear();
    });
    try {
      final snapshot = await _service.authorizeWithAuthCode(input);
      if (!mounted) {
        return;
      }
      setState(() {
        _status =
            'Connected: ${snapshot.notebooks.length} notebook${snapshot.notebooks.length == 1 ? '' : 's'} found.';
      });
      await _refresh();
    } catch (error) {
      if (mounted) {
        setState(() => _status = 'Setup failed: $error');
      }
    } finally {
      if (mounted) {
        setState(() => _setupBusy = false);
      }
    }
  }

  void _openProductDemo() {
    if (_busy || _setupBusy) {
      return;
    }
    setState(() {
      _productDemoActive = true;
      _status = 'Opening demo backup tour...';
      _loader = _loadDemo(showSearchShowcase: true);
    });
  }

  RenderNode? _selectedNotebookNodeByTitle(String title) {
    final notebook = _selectedNotebook;
    if (notebook == null) {
      return null;
    }
    for (final node in notebook.nodes) {
      if (node.title == title) {
        return node;
      }
    }
    return null;
  }

  void _openDemoPage(String title, String status) {
    final node = _selectedNotebookNodeByTitle(title);
    if (node == null) {
      return;
    }
    setState(() {
      _selectedNode = node;
      _selectedSearchHit = null;
      _searchPanelOpen = false;
      _status = status;
    });
  }

  void _showDemoAttachmentGallery() {
    _openDemoPage(
      'Preview Gallery',
      'Demo: preview gallery selected. Attachment cards show inline previews and local summaries.',
    );
  }

  void _showDemoBrowsePage() {
    _openDemoPage(
      'qPCR Cytokine Panel',
      'Demo: qPCR page selected. Use the Pages pane or tab to browse the rest of the notebook.',
    );
  }

  Future<void> _tryDemoSearch() async {
    final showcaseNode =
        _selectedNotebookNodeByTitle('AI-Assisted Search Showcase') ??
        _selectedNode;
    setState(() {
      _selectedNode = showcaseNode;
      _selectedSearchHit = null;
      _searchController.text = 'zebrafish cytokine attachment previews';
      _searchScope = NotebookSearchScope.all;
      _searchExactPhrase = false;
      _searchVerifiedOnly = false;
      _searchPanelOpen = true;
      _status = 'Demo: running local fallback search on the readable copy...';
    });
    await _runSearch();
  }

  Set<String> get _visibleNotebookNbids {
    return {
      for (final notebook in _notebooks)
        if (notebook.nbid.trim().isNotEmpty) notebook.nbid.trim(),
    };
  }

  Set<String> get _effectiveSelectedNotebookNbids {
    final visible = _visibleNotebookNbids;
    if (_selectedNotebookNbids == null) {
      return visible;
    }
    return _selectedNotebookNbids!
        .where((nbid) => visible.contains(nbid))
        .toSet();
  }

  String get _backupButtonLabel {
    if (_notebooks.isEmpty) {
      return 'Back Up Notebooks';
    }
    final selectedCount = _effectiveSelectedNotebookNbids.length;
    if (selectedCount == 0) {
      return 'Select Notebooks to Back Up';
    }
    return 'Back Up $selectedCount Selected';
  }

  Future<void> _updateNotebookBackupSelection(
    Set<String>? selectedNbids,
  ) async {
    final normalized = selectedNbids == null
        ? null
        : {
            for (final nbid in selectedNbids)
              if (nbid.trim().isNotEmpty) nbid.trim(),
          };
    setState(() {
      _selectedNotebookNbids = normalized;
      _status = _notebookSelectionStatus(normalized);
    });
    if (_isDemoSession) {
      return;
    }
    try {
      final settings = await _service.loadBackupSettings();
      final selectedList = normalized == null
          ? null
          : (normalized.toList()..sort());
      await _service.saveBackupSettings(
        settings.copyWith(
          selectedNotebookNbids: selectedList,
          backupAllNotebooks: normalized == null,
        ),
      );
      if (mounted) {
        await _refreshPreflight();
      }
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _status = 'Notebook selection could not be saved: $error';
      });
    }
  }

  String _notebookSelectionStatus(Set<String>? selectedNbids) {
    if (_notebooks.isEmpty) {
      return 'No notebooks are available for backup selection.';
    }
    if (selectedNbids == null) {
      return 'Notebook selection: all ${_notebooks.length} visible notebooks will be backed up.';
    }
    final selectedCount = _effectiveSelectedNotebookNbids.length;
    if (selectedCount == 0) {
      return 'Notebook selection: no notebooks selected. Select at least one notebook before backup.';
    }
    return 'Notebook selection: $selectedCount of ${_notebooks.length} visible notebooks will be backed up.';
  }

  Future<void> _showScheduleDialog() async {
    final updated = await showDialog<BackupSettings>(
      context: context,
      builder: (context) => _ScheduleDialog(
        initial: BackupSettings(
          schedule: _schedule,
          backupRootPath: _backupRootPath,
          selectedNotebookNbids: _selectedNotebookNbids?.toList(),
        ),
      ),
    );
    if (updated == null) {
      return;
    }
    if (_isDemoSession) {
      setState(() {
        _schedule = updated.schedule;
        _backupRootPath = updated.backupRootPath;
        _selectedNotebookNbids = updated.selectedNotebookNbids?.toSet();
        _status = updated.schedule.enabled
            ? 'Demo schedule preview updated. Real backup settings were not changed.'
            : 'Demo schedule preview disabled. Real backup settings were not changed.';
        _rescheduleAutomaticBackup();
      });
      return;
    }
    await _service.saveBackupSettings(updated);
    if (!mounted) {
      return;
    }
    setState(() {
      _schedule = updated.schedule;
      _backupRootPath = updated.backupRootPath;
      _selectedNotebookNbids = updated.selectedNotebookNbids?.toSet();
      _status = updated.schedule.enabled
          ? 'Auto backup while app is open scheduled.'
          : 'Auto backup while app is open disabled.';
      _rescheduleAutomaticBackup();
    });
    await _refreshPreflight();
  }

  Future<void> _showSearchSettingsDialog() async {
    final current =
        await _service.loadOpenAiSearchSettings() ??
        const OpenAiSearchSettings(apiKey: '');
    if (!mounted) {
      return;
    }
    final updated = await showDialog<OpenAiSearchSettings>(
      context: context,
      builder: (context) => _SearchSettingsDialog(initial: current),
    );
    if (updated == null) {
      return;
    }
    await _service.saveOpenAiSearchSettings(updated);
    if (!mounted) {
      return;
    }
    setState(() {
      _openAiSearchReady = updated.hasApiKey;
      _status = updated.hasApiKey
          ? 'AI search key saved locally.'
          : 'AI search key removed.';
    });
    await _refreshPreflight();
  }

  Future<void> _showHelpDialog() async {
    if (!mounted) {
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (context) => _HelpDialog(
        service: HelpSearchService(_service),
        onOpenDocumentation: _openDocumentationSite,
      ),
    );
  }

  Future<void> _openDocumentationSite() async {
    final url = HelpSearchService.documentationHome;
    try {
      if (Platform.isMacOS) {
        await Process.run('open', [url]);
      } else if (Platform.isWindows) {
        await Process.run('cmd', ['/c', 'start', '', url]);
      } else {
        await Process.run('xdg-open', [url]);
      }
      if (mounted) {
        setState(() => _status = 'Opened BenchVault documentation.');
      }
    } catch (error) {
      if (!mounted) {
        return;
      }
      await Clipboard.setData(ClipboardData(text: url));
      setState(
        () => _status =
            'Could not open the documentation site, so the link was copied.',
      );
    }
  }

  void _rescheduleAutomaticBackup() {
    _scheduleTimer?.cancel();
    _scheduleTimer = null;
    _nextAutomaticBackup = null;
    if (!_schedule.enabled || !(_setupStatus?.isReady ?? false)) {
      return;
    }
    final now = DateTime.now();
    final nextRun = _schedule.nextRunAfter(now);
    _nextAutomaticBackup = nextRun;
    _scheduleTimer = Timer(nextRun.difference(now), () {
      unawaited(_runBackup(automatic: true));
    });
  }

  String? get _scheduleDetail {
    if (_backupRootPath.trim().isEmpty) {
      return null;
    }
    if (!_schedule.enabled) {
      return 'Backup folder: $_backupFolderLabel';
    }
    final next = _nextAutomaticBackup;
    if (next == null) {
      return 'Auto backup waits for setup.';
    }
    return 'Auto backup while app is open: ${_formatDateTime(next)} · $_backupFolderLabel';
  }

  String get _backupFolderLabel {
    final parts = _backupRootPath
        .trim()
        .replaceAll('\\', '/')
        .split('/')
        .where((part) => part.trim().isNotEmpty)
        .toList();
    return parts.isEmpty ? 'selected backup folder' : parts.last;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _loader,
      builder: (context, snapshot) {
        final loadingInitial =
            snapshot.connectionState == ConnectionState.waiting &&
            _setupStatus == null &&
            _notebooks.isEmpty &&
            _backups.isEmpty;
        return Scaffold(
          appBar: AppBar(
            flexibleSpace: const _AppBarBackdrop(),
            title: const _AppTitle(),
            centerTitle: false,
            actions: [
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                onPressed: _busy || _setupBusy
                    ? null
                    : () =>
                          setState(() => _searchPanelOpen = !_searchPanelOpen),
                icon: Icon(_searchPanelOpen ? Icons.search_off : Icons.search),
                label: const Text('Search'),
              ),
              const SizedBox(width: 4),
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                onPressed: _busy || _setupBusy ? null : _showHelpDialog,
                icon: const Icon(Icons.help_outline),
                label: const Text('Help'),
              ),
              const SizedBox(width: 8),
              Tooltip(
                message: 'Back up the selected visible notebooks',
                child: FilledButton.icon(
                  onPressed:
                      _busy ||
                          _setupBusy ||
                          _notebooks.isEmpty ||
                          _effectiveSelectedNotebookNbids.isEmpty
                      ? null
                      : () => _runBackup(),
                  icon: _busy
                      ? const SizedBox.square(
                          dimension: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.archive_outlined),
                  label: Text(_backupButtonLabel),
                ),
              ),
              const SizedBox(width: 6),
              PopupMenuButton<_HomeMenuAction>(
                tooltip: 'Tools',
                onSelected: (action) =>
                    unawaited(_handleHomeMenuAction(action)),
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: _HomeMenuAction.setup,
                    child: ListTile(
                      dense: true,
                      leading: Icon(Icons.manage_accounts_outlined),
                      title: Text('LabArchives Setup'),
                    ),
                  ),
                  const PopupMenuItem(
                    value: _HomeMenuAction.schedule,
                    child: ListTile(
                      dense: true,
                      leading: Icon(Icons.schedule_outlined),
                      title: Text('Automatic Backup'),
                    ),
                  ),
                  const PopupMenuItem(
                    value: _HomeMenuAction.aiSearch,
                    child: ListTile(
                      dense: true,
                      leading: Icon(Icons.psychology_alt_outlined),
                      title: Text('AI Search Settings'),
                    ),
                  ),
                  PopupMenuItem(
                    value: _HomeMenuAction.certify,
                    enabled:
                        !_busy &&
                        !_setupBusy &&
                        !_certificationBusy &&
                        _selectedBackup != null,
                    child: ListTile(
                      dense: true,
                      leading: _certificationBusy
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.verified_outlined),
                      title: const Text('Certify Selected Copy'),
                    ),
                  ),
                  const PopupMenuDivider(),
                  const PopupMenuItem(
                    value: _HomeMenuAction.refresh,
                    child: ListTile(
                      dense: true,
                      leading: Icon(Icons.refresh),
                      title: Text('Refresh Local Data'),
                    ),
                  ),
                ],
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  child: IconTheme.merge(
                    data: const IconThemeData(color: Colors.white, size: 20),
                    child: DefaultTextStyle.merge(
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.tune_outlined),
                          SizedBox(width: 6),
                          Text('Tools'),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
            ],
          ),
          body: _WorkbenchBackground(
            child: snapshot.hasError
                ? _InitialLoadErrorPanel(
                    error: snapshot.error!,
                    onRetry: () {
                      setState(() {
                        _loader = _isDemoSession
                            ? _loadDemo(
                                showSearchShowcase:
                                    _productDemoActive || _demoSearchMode,
                              )
                            : _refresh(propagateErrors: true);
                      });
                    },
                    onOpenSetup: () {
                      setState(() {
                        _productDemoActive = false;
                        _loader = Future<void>.value();
                        _setupStatus = const LocalSetupStatus(
                          hasCredentials: false,
                          hasUserAccess: false,
                          hasNotebookIndex: false,
                          notebookCount: 0,
                        );
                        _status =
                            'Setup needed: connect LabArchives credentials.';
                      });
                    },
                  )
                : loadingInitial
                ? _InitialLoadingState(status: _status)
                : Column(
                    children: [
                      _BackupHealthStrip(
                        status: _status,
                        detail: _scheduleDetail,
                        setupReady: _setupStatus?.isReady ?? false,
                        preflight: _preflightReport,
                        integrity: _integrityCheck,
                        latestRun: _latestRun,
                        selectedBackup: _selectedBackup,
                        busy: _busy || _setupBusy,
                        preflightBusy: _preflightBusy,
                        auditBusy: _auditBusy,
                        onDetails: _showBackupHealthDetails,
                        onRefresh: () => unawaited(_refreshPreflight()),
                        onChooseBackupFolder: _showScheduleDialog,
                        onExportAudit: _selectedBackup == null
                            ? null
                            : _exportAuditSummary,
                      ),
                      if (_isDemoSession && (_setupStatus?.isReady ?? false))
                        _DemoTourBar(
                          onPreviewAttachments: _showDemoAttachmentGallery,
                          onBrowsePages: _showDemoBrowsePage,
                          onTrySearch: () => unawaited(_tryDemoSearch()),
                        ),
                      if ((_setupStatus?.isReady ?? false) &&
                          (_searchPanelOpen ||
                              _searchResult != null ||
                              _searchBusy))
                        _SearchPanel(
                          controller: _searchController,
                          result: _searchResult,
                          busy: _searchBusy,
                          openAiReady: _openAiSearchReady,
                          demoMode: _isDemoSession,
                          scope: _searchScope,
                          exactPhrase: _searchExactPhrase,
                          verifiedOnly: _searchVerifiedOnly,
                          onScopeChanged: (scope) =>
                              setState(() => _searchScope = scope),
                          onExactPhraseChanged: (value) =>
                              setState(() => _searchExactPhrase = value),
                          onVerifiedOnlyChanged: (value) =>
                              setState(() => _searchVerifiedOnly = value),
                          onSearch: _runSearch,
                          onSettings: _showSearchSettingsDialog,
                          onSelectHit: _selectSearchHit,
                        ),
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            if (!(_setupStatus?.isReady ?? false)) {
                              return _CredentialSetupPanel(
                                busy: _setupBusy,
                                initialBackupRootPath: _backupRootPath,
                                onConnectBrowser: _connectWithBrowser,
                                onConnectAuthCode: _connectWithAuthCode,
                                onOpenDemo: _openProductDemo,
                              );
                            }
                            if (constraints.maxWidth < 840) {
                              return _NarrowLayout(
                                service: _service,
                                notebooks: _notebooks,
                                selectedNotebookNbids: _selectedNotebookNbids,
                                backups: _backups,
                                latestRun: _latestRun,
                                selectedBackup: _selectedBackup,
                                notebook: _selectedNotebook,
                                selectedNode: _selectedNode,
                                selectedSearchHit: _selectedSearchHit,
                                integrityCheck: _integrityCheck,
                                allowUnverifiedCopy: _allowUnverifiedCopy,
                                log: _log,
                                onSelectBackup: _selectBackup,
                                onNotebookSelectionChanged:
                                    _updateNotebookBackupSelection,
                                onSelectNode: (node) =>
                                    setState(() => _selectedNode = node),
                                onDownloadAttachment: _downloadAttachment,
                                onReviewIntegrity: () {
                                  final check = _integrityCheck;
                                  if (check != null) {
                                    unawaited(_showIntegrityWarning(check));
                                  }
                                },
                                onOpenUnverifiedCopy: _openUnverifiedCopy,
                                onRetryRunFailures: _busy || _setupBusy
                                    ? null
                                    : _retryLatestRunFailures,
                                initialTabIndex: _isDemoSession
                                    ? _demoInitialTabIndex
                                    : 0,
                              );
                            }
                            return _WideLayout(
                              service: _service,
                              notebooks: _notebooks,
                              selectedNotebookNbids: _selectedNotebookNbids,
                              backups: _backups,
                              latestRun: _latestRun,
                              selectedBackup: _selectedBackup,
                              notebook: _selectedNotebook,
                              selectedNode: _selectedNode,
                              selectedSearchHit: _selectedSearchHit,
                              integrityCheck: _integrityCheck,
                              allowUnverifiedCopy: _allowUnverifiedCopy,
                              log: _log,
                              onSelectBackup: _selectBackup,
                              onNotebookSelectionChanged:
                                  _updateNotebookBackupSelection,
                              onSelectNode: (node) =>
                                  setState(() => _selectedNode = node),
                              onDownloadAttachment: _downloadAttachment,
                              onReviewIntegrity: () {
                                final check = _integrityCheck;
                                if (check != null) {
                                  unawaited(_showIntegrityWarning(check));
                                }
                              },
                              onOpenUnverifiedCopy: _openUnverifiedCopy,
                              onRetryRunFailures: _busy || _setupBusy
                                  ? null
                                  : _retryLatestRunFailures,
                            );
                          },
                        ),
                      ),
                    ],
                  ),
          ),
        );
      },
    );
  }
}

class _InitialLoadingState extends StatelessWidget {
  const _InitialLoadingState({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(_panelRadius),
            border: Border.all(color: colors.outlineVariant),
            boxShadow: _surfaceShadow(alpha: 0.06, dy: 7),
          ),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.2),
                ),
                const SizedBox(width: 12),
                Flexible(
                  child: Text(
                    status,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InitialLoadErrorPanel extends StatelessWidget {
  const _InitialLoadErrorPanel({
    required this.error,
    required this.onRetry,
    required this.onOpenSetup,
  });

  final Object error;
  final VoidCallback onRetry;
  final VoidCallback onOpenSetup;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(_panelRadius),
            border: Border.all(color: colors.error.withValues(alpha: 0.35)),
            boxShadow: _surfaceShadow(alpha: 0.06, dy: 7),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.error_outline, color: colors.error),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'BenchVault could not load local context',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(color: colors.error),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '$error',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: colors.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    FilledButton.icon(
                      onPressed: onRetry,
                      icon: const Icon(Icons.refresh_outlined),
                      label: const Text('Retry'),
                    ),
                    OutlinedButton.icon(
                      onPressed: onOpenSetup,
                      icon: const Icon(Icons.manage_accounts_outlined),
                      label: const Text('LabArchives Setup'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

bool get _demoMode => Platform.environment['BENCHVAULT_DEMO_MODE'] == '1';

bool get _demoSearchMode =>
    Platform.environment['BENCHVAULT_DEMO_SEARCH'] == '1';

bool get _demoScheduleMode =>
    Platform.environment['BENCHVAULT_DEMO_SCHEDULE'] == '1';

int get _demoInitialTabIndex {
  return switch (Platform.environment['BENCHVAULT_DEMO_TAB']) {
    'pages' => 1,
    'viewer' => 2,
    _ => 2,
  };
}

bool _isDemoShowcaseSearchQuery(String query) {
  final normalized = _normalizeDemoSearchQuery(query);
  final showcase = _normalizeDemoSearchQuery(demoShowcaseSearchQuery);
  return normalized == showcase ||
      (normalized.contains('preview') &&
          normalized.contains('certification') &&
          normalized.contains('qpcr')) ||
      (normalized.contains('benchvault') &&
          normalized.contains('search') &&
          normalized.contains('preview'));
}

String _normalizeDemoSearchQuery(String value) {
  return value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
}

class _DemoTourBar extends StatelessWidget {
  const _DemoTourBar({
    required this.onPreviewAttachments,
    required this.onBrowsePages,
    required this.onTrySearch,
  });

  final VoidCallback onPreviewAttachments;
  final VoidCallback onBrowsePages;
  final VoidCallback onTrySearch;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            _nihBlueLightest.withValues(alpha: 0.58),
            colors.surface.withValues(alpha: 0.96),
          ],
        ),
        border: Border(bottom: BorderSide(color: colors.outlineVariant)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final summary = Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: colors.primary.withValues(alpha: 0.16),
                  ),
                  boxShadow: _surfaceShadow(alpha: 0.04, dy: 2),
                ),
                child: Icon(Icons.explore_outlined, color: colors.primary),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Demo backup is open', style: textTheme.labelLarge),
                    Text(
                      'Browse pages, preview attachments, or try search on the readable copy.',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
          final actions = Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: onPreviewAttachments,
                icon: const Icon(Icons.preview_outlined),
                label: const Text('Preview Attachments'),
              ),
              OutlinedButton.icon(
                onPressed: onBrowsePages,
                icon: const Icon(Icons.account_tree_outlined),
                label: const Text('Browse Pages'),
              ),
              FilledButton.icon(
                onPressed: onTrySearch,
                icon: const Icon(Icons.manage_search),
                label: const Text('Try Search'),
              ),
            ],
          );
          if (constraints.maxWidth < 760) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                summary,
                const SizedBox(height: 10),
                Align(alignment: Alignment.centerLeft, child: actions),
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: summary),
              const SizedBox(width: 12),
              actions,
            ],
          );
        },
      ),
    );
  }
}

class _BackupHealthStrip extends StatelessWidget {
  const _BackupHealthStrip({
    required this.status,
    required this.detail,
    required this.setupReady,
    required this.preflight,
    required this.integrity,
    required this.latestRun,
    required this.selectedBackup,
    required this.busy,
    required this.preflightBusy,
    required this.auditBusy,
    required this.onDetails,
    required this.onRefresh,
    required this.onChooseBackupFolder,
    required this.onExportAudit,
  });

  final String status;
  final String? detail;
  final bool setupReady;
  final BackupPreflightReport? preflight;
  final BackupIntegrityCheck? integrity;
  final BackupRunManifest? latestRun;
  final BackupRecord? selectedBackup;
  final bool busy;
  final bool preflightBusy;
  final bool auditBusy;
  final VoidCallback onDetails;
  final VoidCallback onRefresh;
  final VoidCallback onChooseBackupFolder;
  final VoidCallback? onExportAudit;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final blockers = preflight?.blockingChecks.toList() ?? const [];
    final warnings = preflight?.warningChecks.toList() ?? const [];
    final failedOutcomes = latestRun?.failedOutcomes ?? const [];
    final backupFolderBlocked = blockers.any(
      (check) => check.id == 'backup_folder',
    );
    final ownerSkipCount = failedOutcomes
        .where((outcome) => outcome.category == BackupFailureCategory.notOwner)
        .length;
    final retryableCount = failedOutcomes
        .where((outcome) => outcome.category != BackupFailureCategory.notOwner)
        .length;

    late final IconData icon;
    late final String title;
    late final String message;
    late final Color tone;
    late final bool strong;

    if (!setupReady) {
      icon = Icons.manage_accounts_outlined;
      title = 'Setup needed';
      message =
          'Connect a LabArchives owner account to list visible notebooks.';
      tone = _nihWarning;
      strong = true;
    } else if (integrity?.needsWarning == true) {
      icon = Icons.warning_amber_outlined;
      title = 'Local copy not verified';
      message = 'Changed, missing, or unexpected files detected.';
      tone = colors.error;
      strong = true;
    } else if (blockers.isNotEmpty) {
      final first = blockers.first;
      icon = Icons.error_outline;
      title = 'Backup blocked';
      message = '${first.title}: ${first.nextAction ?? first.detail}';
      tone = colors.error;
      strong = true;
    } else if (failedOutcomes.isNotEmpty) {
      icon = retryableCount > 0
          ? Icons.report_problem_outlined
          : Icons.admin_panel_settings_outlined;
      title = 'Backup status';
      message = _latestRunExceptionMessage(
        latestRun,
        ownerSkipCount: ownerSkipCount,
        retryableCount: retryableCount,
      );
      tone = _nihWarning;
      strong = true;
    } else if (integrity?.isVerified == true) {
      icon = Icons.verified_user_outlined;
      title = _verifiedLocalCopyTitle(selectedBackup);
      message = detail ?? 'Read-only LabArchives access is active.';
      tone = _nihSuccess;
      strong = false;
    } else if (warnings.isNotEmpty) {
      final first = warnings.first;
      icon = Icons.report_problem_outlined;
      title = 'Backup readiness warning';
      message = '${first.title}: ${first.nextAction ?? first.detail}';
      tone = _nihWarning;
      strong = false;
    } else {
      icon = Icons.lock_outline;
      title = 'Read-only LabArchives access';
      message = detail ?? status;
      tone = colors.primary;
      strong = false;
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            tone.withValues(alpha: strong ? 0.16 : 0.10),
            colors.surface.withValues(alpha: 0.96),
          ],
        ),
        border: Border(bottom: BorderSide(color: colors.outlineVariant)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 16,
              vertical: strong ? 13 : 10,
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final leading = busy || preflightBusy
                    ? Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: tone.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(_panelRadius),
                          border: Border.all(
                            color: tone.withValues(alpha: 0.22),
                          ),
                        ),
                        alignment: Alignment.center,
                        child: SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: tone,
                          ),
                        ),
                      )
                    : Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: tone.withValues(alpha: strong ? 0.13 : 0.10),
                          borderRadius: BorderRadius.circular(_panelRadius),
                          border: Border.all(
                            color: tone.withValues(alpha: 0.24),
                          ),
                        ),
                        child: Icon(icon, color: tone, size: strong ? 23 : 21),
                      );
                final summary = Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                            (strong
                                    ? textTheme.titleSmall
                                    : textTheme.labelLarge)
                                ?.copyWith(
                                  color: _strongTone(tone),
                                  fontWeight: FontWeight.w800,
                                ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        message,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                );
                final actions = Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.end,
                  children: [
                    IconButton.filledTonal(
                      tooltip: 'Refresh protection checks',
                      onPressed: busy || preflightBusy ? null : onRefresh,
                      icon: const Icon(Icons.refresh_outlined),
                    ),
                    if (backupFolderBlocked)
                      OutlinedButton.icon(
                        onPressed: busy || preflightBusy
                            ? null
                            : onChooseBackupFolder,
                        icon: const Icon(Icons.folder_special_outlined),
                        label: const Text('Choose Folder'),
                      ),
                    OutlinedButton.icon(
                      onPressed: onDetails,
                      icon: const Icon(Icons.fact_check_outlined),
                      label: const Text('View Details'),
                    ),
                    OutlinedButton.icon(
                      onPressed: auditBusy ? null : onExportAudit,
                      icon: auditBusy
                          ? const SizedBox.square(
                              dimension: 15,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.ios_share_outlined),
                      label: const Text('Export Audit'),
                    ),
                  ],
                );
                final main = Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [leading, const SizedBox(width: 10), summary],
                );
                if (constraints.maxWidth < 820) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      main,
                      const SizedBox(height: 10),
                      Align(alignment: Alignment.centerRight, child: actions),
                    ],
                  );
                }
                return Row(
                  children: [
                    leading,
                    const SizedBox(width: 10),
                    summary,
                    const SizedBox(width: 12),
                    actions,
                  ],
                );
              },
            ),
          ),
          if (busy || preflightBusy) LinearProgressIndicator(minHeight: 2),
        ],
      ),
    );
  }

  String _verifiedLocalCopyTitle(BackupRecord? backup) {
    final record = backup;
    final pieces = <String>['Selected local copy verified'];
    if (record != null) {
      pieces.add('Last backup ${record.createdAtLabel}');
      final verification = record.contentVerification;
      if (verification != null) {
        pieces.add(
          '${verification.verifiedOriginalAttachmentCount}/${verification.expectedOriginalAttachmentCount} originals',
        );
      }
    }
    return pieces.join(' · ');
  }

  String _latestRunExceptionMessage(
    BackupRunManifest? run, {
    required int ownerSkipCount,
    required int retryableCount,
  }) {
    final successCount = run?.successCount ?? 0;
    final pieces = <String>[
      '$successCount backed up',
      if (ownerSkipCount > 0)
        '$ownerSkipCount need${ownerSkipCount == 1 ? 's' : ''} PI/owner',
      if (retryableCount > 0)
        '$retryableCount retryable issue${retryableCount == 1 ? '' : 's'}',
    ];
    return '${pieces.join(', ')}.';
  }
}

class _PreflightCheckRow extends StatelessWidget {
  const _PreflightCheckRow({required this.check});

  final PreflightCheck check;

  @override
  Widget build(BuildContext context) {
    final color = _preflightColor(context, check.status);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(_preflightIcon(check.status), color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      check.title,
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    _StatusPill(label: check.status.label, color: color),
                  ],
                ),
                const SizedBox(height: 2),
                Text(check.detail),
                if (check.nextAction != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    check.nextAction!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final foreground = _strongTone(color);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: foreground.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: foreground.withValues(alpha: 0.24)),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: foreground,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

Color _strongTone(Color color) {
  if (color == _nihCoolAccent) {
    return _nihSuccess;
  }
  if (color == _nihGold) {
    return _nihWarning;
  }
  return color;
}

Color _preflightColor(BuildContext context, PreflightStatus status) {
  return switch (status) {
    PreflightStatus.pass => _nihSuccess,
    PreflightStatus.warning => _nihWarning,
    PreflightStatus.fail => Theme.of(context).colorScheme.error,
    PreflightStatus.info => Theme.of(context).colorScheme.primary,
  };
}

IconData _preflightIcon(PreflightStatus status) {
  return switch (status) {
    PreflightStatus.pass => Icons.check_circle_outline,
    PreflightStatus.warning => Icons.report_problem_outlined,
    PreflightStatus.fail => Icons.error_outline,
    PreflightStatus.info => Icons.info_outline,
  };
}

class _IntegrityDetailLine extends StatelessWidget {
  const _IntegrityDetailLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelLarge),
          SelectableText(value),
        ],
      ),
    );
  }
}

class _CredentialSetupPanel extends StatefulWidget {
  const _CredentialSetupPanel({
    required this.busy,
    required this.initialBackupRootPath,
    required this.onConnectBrowser,
    required this.onConnectAuthCode,
    required this.onOpenDemo,
  });

  final bool busy;
  final String initialBackupRootPath;
  final ValueChanged<LabArchivesSetupInput> onConnectBrowser;
  final ValueChanged<LabArchivesSetupInput> onConnectAuthCode;
  final VoidCallback onOpenDemo;

  @override
  State<_CredentialSetupPanel> createState() => _CredentialSetupPanelState();
}

class _CredentialSetupPanelState extends State<_CredentialSetupPanel> {
  final _email = TextEditingController();
  final _accessId = TextEditingController();
  final _accessKey = TextEditingController();
  final _authCode = TextEditingController();
  final _openAiKey = TextEditingController();
  final _openAiModel = TextEditingController(
    text: OpenAiSearchSettings.defaultModel,
  );
  late final TextEditingController _backupRoot;
  bool _showKey = false;
  bool _showOpenAiKey = false;
  bool _showAuthCode = false;
  bool _openAiEnabled = false;
  int _stepIndex = 0;
  String? _emailError;
  String? _accessIdError;
  String? _accessKeyError;
  String? _backupRootError;
  String? _openAiKeyError;
  String? _authCodeError;

  @override
  void initState() {
    super.initState();
    _backupRoot = TextEditingController(text: widget.initialBackupRootPath);
  }

  @override
  void dispose() {
    _email.dispose();
    _accessId.dispose();
    _accessKey.dispose();
    _authCode.dispose();
    _openAiKey.dispose();
    _openAiModel.dispose();
    _backupRoot.dispose();
    super.dispose();
  }

  Future<void> _chooseBackupFolder() async {
    String? selected;
    try {
      selected = await _chooseDirectoryPath(_backupRoot.text);
    } catch (error) {
      if (mounted) {
        setState(() => _backupRootError = _displayError(error));
      }
      return;
    }
    final chosen = selected;
    if (chosen != null && mounted) {
      setState(() {
        _backupRoot.text = chosen;
        _backupRootError = null;
      });
    }
  }

  LabArchivesSetupInput _input() {
    return LabArchivesSetupInput(
      email: _email.text,
      accessId: _accessId.text,
      accessKey: _accessKey.text,
      backupRootPath: _backupRoot.text,
      authCode: _authCode.text,
      openAiApiKey: _openAiEnabled ? _openAiKey.text : null,
      openAiModel: _openAiModel.text,
    );
  }

  bool _validateStep(int step, {bool requireAuthCode = false}) {
    var valid = true;
    setState(() {
      if (step == 0) {
        _emailError = _email.text.trim().isEmpty
            ? 'Enter the LabArchives email.'
            : null;
        _accessIdError = _accessId.text.trim().isEmpty
            ? 'Enter the access ID.'
            : null;
        _accessKeyError = _accessKey.text.trim().isEmpty
            ? 'Enter the access key.'
            : null;
        valid =
            _emailError == null &&
            _accessIdError == null &&
            _accessKeyError == null;
      }
      if (step == 1) {
        _backupRootError = backupRootPathValidationError(_backupRoot.text);
        valid = _backupRootError == null;
      }
      if (step == 2) {
        _openAiKeyError = _openAiEnabled && _openAiKey.text.trim().isEmpty
            ? 'Enter an AI API key or turn off AI-assisted search.'
            : null;
        valid = _openAiKeyError == null;
      }
      if (step == 3) {
        _authCodeError = requireAuthCode && _authCode.text.trim().isEmpty
            ? 'Paste the LabArchives auth code.'
            : null;
        valid = _authCodeError == null;
      }
    });
    return valid;
  }

  bool _validateAll({bool requireAuthCode = false}) {
    for (var step = 0; step < _setupSteps.length; step++) {
      if (!_validateStep(step, requireAuthCode: requireAuthCode)) {
        setState(() => _stepIndex = step);
        return false;
      }
    }
    return true;
  }

  void _goNext() {
    if (!_validateStep(_stepIndex)) {
      return;
    }
    setState(() => _stepIndex = (_stepIndex + 1).clamp(0, 3));
  }

  void _connectWithBrowser() {
    if (_validateAll()) {
      widget.onConnectBrowser(_input());
    }
  }

  void _connectWithAuthCode() {
    if (_validateAll(requireAuthCode: true)) {
      widget.onConnectAuthCode(_input());
    }
  }

  @override
  Widget build(BuildContext context) {
    return _WorkbenchBackground(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final narrow = constraints.maxWidth < 920;
          final content = ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1040),
            child: narrow
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _ProductDemoPitchCard(
                        busy: widget.busy,
                        onOpenDemo: widget.onOpenDemo,
                      ),
                      const SizedBox(height: 14),
                      _SetupWizardCard(
                        stepIndex: _stepIndex,
                        busy: widget.busy,
                        onBack: _stepIndex == 0
                            ? null
                            : () => setState(() => _stepIndex -= 1),
                        onNext: _stepIndex == 3 ? null : _goNext,
                        onConnectBrowser: _stepIndex == 3
                            ? (_showAuthCode
                                  ? _connectWithAuthCode
                                  : _connectWithBrowser)
                            : null,
                        onConnectAuthCode: _stepIndex == 3 && !_showAuthCode
                            ? () => setState(() => _showAuthCode = true)
                            : null,
                        child: _currentStep(context),
                      ),
                      const SizedBox(height: 14),
                      const _SetupTrustRail(),
                    ],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 322,
                        child: Column(
                          children: [
                            _ProductDemoPitchCard(
                              busy: widget.busy,
                              onOpenDemo: widget.onOpenDemo,
                            ),
                            const SizedBox(height: 14),
                            const _SetupTrustRail(),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _SetupWizardCard(
                          stepIndex: _stepIndex,
                          busy: widget.busy,
                          onBack: _stepIndex == 0
                              ? null
                              : () => setState(() => _stepIndex -= 1),
                          onNext: _stepIndex == 3 ? null : _goNext,
                          onConnectBrowser: _stepIndex == 3
                              ? (_showAuthCode
                                    ? _connectWithAuthCode
                                    : _connectWithBrowser)
                              : null,
                          onConnectAuthCode: _stepIndex == 3 && !_showAuthCode
                              ? () => setState(() => _showAuthCode = true)
                              : null,
                          child: _currentStep(context),
                        ),
                      ),
                    ],
                  ),
          );
          return SingleChildScrollView(
            padding: EdgeInsets.all(narrow ? 16 : 24),
            child: Center(child: content),
          );
        },
      ),
    );
  }

  Widget _currentStep(BuildContext context) {
    return switch (_stepIndex) {
      0 => _authorizationStep(),
      1 => _storageStep(),
      2 => _searchStep(),
      _ => _reviewStep(),
    };
  }

  Widget _authorizationStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SetupStepTitle(
          icon: Icons.lock_person_outlined,
          title: 'Authorize read-only backup access',
          detail:
              'Use a LabArchives owner account. BenchVault only calls login, user-access lookup, and full-size notebook-backup endpoints.',
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _email,
          enabled: !widget.busy,
          autofillHints: const [AutofillHints.email],
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          onChanged: (_) => setState(() => _emailError = null),
          decoration: InputDecoration(
            labelText: 'LabArchives email',
            prefixIcon: const Icon(Icons.alternate_email),
            errorText: _emailError,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _accessId,
          enabled: !widget.busy,
          textInputAction: TextInputAction.next,
          onChanged: (_) => setState(() => _accessIdError = null),
          decoration: InputDecoration(
            labelText: 'Access ID',
            prefixIcon: const Icon(Icons.badge_outlined),
            helperText: 'Stored locally and never committed to GitHub.',
            errorText: _accessIdError,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _accessKey,
          enabled: !widget.busy,
          obscureText: !_showKey,
          textInputAction: TextInputAction.next,
          onChanged: (_) => setState(() => _accessKeyError = null),
          decoration: InputDecoration(
            labelText: 'Access key',
            prefixIcon: const Icon(Icons.key_outlined),
            helperText: 'Stored in Keychain on macOS when available.',
            errorText: _accessKeyError,
            suffixIcon: IconButton(
              tooltip: _showKey ? 'Hide access key' : 'Show access key',
              onPressed: widget.busy
                  ? null
                  : () => setState(() => _showKey = !_showKey),
              icon: Icon(
                _showKey
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _storageStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SetupStepTitle(
          icon: Icons.folder_special_outlined,
          title: 'Choose where protected copies live',
          detail:
              'Pick a folder you can protect with local machine, disk, or institutional storage controls.',
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _backupRoot,
          enabled: !widget.busy,
          textInputAction: TextInputAction.done,
          onChanged: (_) => setState(() => _backupRootError = null),
          decoration: InputDecoration(
            labelText: 'Backup folder',
            prefixIcon: const Icon(Icons.folder_outlined),
            helperText:
                'BenchVault will create organized notebook folders inside this location.',
            errorText: _backupRootError,
            suffixIcon: IconButton(
              tooltip: 'Choose backup folder',
              onPressed: widget.busy ? null : _chooseBackupFolder,
              icon: const Icon(Icons.drive_folder_upload_outlined),
            ),
          ),
        ),
        const SizedBox(height: 16),
        _SetupPathPreview(rootLabel: _backupRoot.text.trim()),
      ],
    );
  }

  Widget _searchStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SetupStepTitle(
          icon: Icons.manage_search_outlined,
          title: 'Set up notebook search',
          detail: 'Local search works offline. AI-assisted search is optional.',
        ),
        const SizedBox(height: 12),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Enable AI-assisted notebook search'),
          subtitle: const Text(
            'You can leave this off and still use local search.',
          ),
          value: _openAiEnabled,
          onChanged: widget.busy
              ? null
              : (value) => setState(() {
                  _openAiEnabled = value;
                  if (!value) {
                    _openAiKeyError = null;
                  }
                }),
        ),
        const _OpenAiDisclosureNote(),
        if (_openAiEnabled) ...[
          const SizedBox(height: 12),
          TextField(
            controller: _openAiKey,
            enabled: !widget.busy,
            obscureText: !_showOpenAiKey,
            textInputAction: TextInputAction.next,
            onChanged: (_) => setState(() => _openAiKeyError = null),
            decoration: InputDecoration(
              labelText: 'AI API key',
              prefixIcon: const Icon(Icons.psychology_alt_outlined),
              helperText: 'Stored locally; never pushed to GitHub.',
              errorText: _openAiKeyError,
              suffixIcon: IconButton(
                tooltip: _showOpenAiKey ? 'Hide AI key' : 'Show AI key',
                onPressed: widget.busy
                    ? null
                    : () => setState(() => _showOpenAiKey = !_showOpenAiKey),
                icon: Icon(
                  _showOpenAiKey
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _openAiModel,
            enabled: !widget.busy,
            textInputAction: TextInputAction.done,
            decoration: const InputDecoration(
              labelText: 'AI model',
              prefixIcon: Icon(Icons.auto_awesome_outlined),
            ),
          ),
        ],
        const SizedBox(height: 14),
        const _SetupFinishNote(),
      ],
    );
  }

  Widget _reviewStep() {
    final email = _email.text.trim();
    final accessId = _accessId.text.trim();
    final backupRoot = _backupRoot.text.trim();
    final openAiModel = _openAiModel.text.trim().isEmpty
        ? OpenAiSearchSettings.defaultModel
        : _openAiModel.text.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SetupStepTitle(
          icon: Icons.fact_check_outlined,
          title: 'Review setup',
          detail:
              'BenchVault will list visible notebooks now. Backup rights are confirmed per notebook during backup.',
        ),
        const SizedBox(height: 16),
        _SetupReviewItem(
          icon: Icons.alternate_email,
          title: 'Account',
          value: email.isEmpty ? 'Not provided' : email,
          detail: accessId.isEmpty
              ? 'Access ID not provided yet.'
              : 'Access ID ${_maskValue(accessId)}; access key provided.',
        ),
        _SetupReviewItem(
          icon: Icons.folder_outlined,
          title: 'Backup folder',
          value: backupRoot.isEmpty ? 'Not selected' : backupRoot,
          detail: 'Archives, manifests, search indexes, and audits stay here.',
        ),
        _SetupReviewItem(
          icon: Icons.manage_search_outlined,
          title: 'AI-assisted search',
          value: _openAiEnabled ? 'Enabled' : 'Disabled',
          detail: _openAiEnabled
              ? 'Model: $openAiModel'
              : 'Local search remains available offline.',
        ),
        _SetupReviewItem(
          icon: Icons.lock_outline,
          title: 'LabArchives access',
          value: 'Read-only access',
          detail:
              'Uses login, user-access lookup, and full-size notebook-backup endpoints.',
        ),
        const _SetupReviewItem(
          icon: Icons.admin_panel_settings_outlined,
          title: 'Backup rights',
          value: 'Checked during backup',
          detail:
              'Visible notebooks may be skipped unless this account owns them and can download the full-size archive.',
        ),
        const SizedBox(height: 8),
        const _OpenAiDisclosureNote(),
        if (_showAuthCode) ...[
          const SizedBox(height: 12),
          TextField(
            controller: _authCode,
            enabled: !widget.busy,
            textInputAction: TextInputAction.done,
            onChanged: (_) => setState(() => _authCodeError = null),
            decoration: InputDecoration(
              labelText: 'LabArchives auth code',
              hintText: 'Paste the code from the manual browser flow',
              prefixIcon: const Icon(Icons.pin_outlined),
              errorText: _authCodeError,
            ),
          ),
        ],
        const SizedBox(height: 14),
        const _SetupFinishNote(),
      ],
    );
  }

  String _maskValue(String value) {
    final clean = value.trim();
    if (clean.length <= 4) {
      return 'provided';
    }
    return '${clean.substring(0, 2)}...${clean.substring(clean.length - 2)}';
  }
}

class _SetupStepMeta {
  const _SetupStepMeta({
    required this.icon,
    required this.label,
    required this.detail,
  });

  final IconData icon;
  final String label;
  final String detail;
}

const _setupSteps = [
  _SetupStepMeta(
    icon: Icons.lock_person_outlined,
    label: 'Authorize',
    detail: 'Read-only LabArchives access',
  ),
  _SetupStepMeta(
    icon: Icons.folder_special_outlined,
    label: 'Store',
    detail: 'Protected local backup folder',
  ),
  _SetupStepMeta(
    icon: Icons.manage_search_outlined,
    label: 'Search',
    detail: 'Local search, optional AI',
  ),
  _SetupStepMeta(
    icon: Icons.fact_check_outlined,
    label: 'Review',
    detail: 'Review account and backup caveats',
  ),
];

class _ProductDemoPitchCard extends StatelessWidget {
  const _ProductDemoPitchCard({required this.busy, required this.onOpenDemo});

  final bool busy;
  final VoidCallback onOpenDemo;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            colors.primaryContainer.withValues(alpha: 0.82),
            colors.surface.withValues(alpha: 0.96),
          ],
        ),
        borderRadius: BorderRadius.circular(_panelRadius),
        border: Border.all(color: colors.primary.withValues(alpha: 0.20)),
        boxShadow: _surfaceShadow(alpha: 0.045, dy: 5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(_panelRadius),
                    border: Border.all(
                      color: colors.primary.withValues(alpha: 0.20),
                    ),
                  ),
                  child: Icon(Icons.play_circle_outline, color: colors.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Try the demo backup',
                        style: textTheme.titleSmall?.copyWith(
                          color: _nihBlueDark,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Open a synthetic NICHD notebook before connecting LabArchives.',
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.onPrimaryContainer,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const _DemoPitchLine(
              icon: Icons.preview_outlined,
              text:
                  'Preview CSV, FASTA, AB1, DNA, SDF, PDF, Office, Jupyter, TIFF, ZIP, image, and media files.',
            ),
            const _DemoPitchLine(
              icon: Icons.verified_outlined,
              text: 'Use Certify Copy on a verified local backup fingerprint.',
            ),
            const _DemoPitchLine(
              icon: Icons.psychology_alt_outlined,
              text:
                  'See AI-assisted search with source references, with local fallback search still available.',
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: busy ? null : onOpenDemo,
                icon: const Icon(Icons.play_arrow_outlined),
                label: const Text('Open Demo Backup'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DemoPitchLine extends StatelessWidget {
  const _DemoPitchLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: colors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: colors.onPrimaryContainer),
            ),
          ),
        ],
      ),
    );
  }
}

class _SetupTrustRail extends StatelessWidget {
  const _SetupTrustRail();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_nihBlueDark, Color(0xff10233f)],
        ),
        borderRadius: BorderRadius.circular(_panelRadius),
        boxShadow: _surfaceShadow(alpha: 0.08, dy: 8),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            BenchVaultMark(
              size: 44,
              backgroundColor: Colors.white.withValues(alpha: 0.12),
              foregroundColor: Colors.white,
              accentColor: _nihCoolAccent,
              borderColor: Colors.white.withValues(alpha: 0.20),
            ),
            const SizedBox(height: 16),
            Text(
              'Protect LabArchives notebooks',
              style: textTheme.headlineSmall?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'First launch gathers only what BenchVault needs to list visible notebooks, check backup rights during backup, and read local copies offline.',
              style: textTheme.bodyMedium?.copyWith(
                color: Colors.white.withValues(alpha: 0.82),
              ),
            ),
            const SizedBox(height: 18),
            const _SetupTrustItem(
              icon: Icons.lock_outline,
              title: 'Read-only LabArchives access',
              detail: 'No add, update, delete, upload, or write-back calls.',
            ),
            const _SetupTrustItem(
              icon: Icons.admin_panel_settings_outlined,
              title: 'Owner-only backups',
              detail:
                  'At NIH/NICHD, full-size backup is for lab chiefs/PIs who own the notebook.',
            ),
            const _SetupTrustItem(
              icon: Icons.key_outlined,
              title: 'Credentials stay local',
              detail: 'Keys are saved locally and never pushed to GitHub.',
            ),
            const _SetupTrustItem(
              icon: Icons.folder_outlined,
              title: 'Copies stay where you choose',
              detail:
                  'Archives, manifests, search indexes, and audits are local.',
            ),
          ],
        ),
      ),
    );
  }
}

class _SetupTrustItem extends StatelessWidget {
  const _SetupTrustItem({
    required this.icon,
    required this.title,
    required this.detail,
  });

  final IconData icon;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: _nihCoolAccent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(_panelRadius),
            ),
            child: Icon(icon, color: Colors.white, size: 17),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: textTheme.labelLarge?.copyWith(color: Colors.white),
                ),
                const SizedBox(height: 2),
                Text(
                  detail,
                  style: textTheme.bodySmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.74),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SetupWizardCard extends StatelessWidget {
  const _SetupWizardCard({
    required this.stepIndex,
    required this.busy,
    required this.child,
    required this.onBack,
    required this.onNext,
    required this.onConnectBrowser,
    required this.onConnectAuthCode,
  });

  final int stepIndex;
  final bool busy;
  final Widget child;
  final VoidCallback? onBack;
  final VoidCallback? onNext;
  final VoidCallback? onConnectBrowser;
  final VoidCallback? onConnectAuthCode;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final finalStep = stepIndex == _setupSteps.length - 1;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(_panelRadius),
        border: Border.all(color: colors.outlineVariant),
        boxShadow: _surfaceShadow(alpha: 0.055, dy: 7),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (busy) const LinearProgressIndicator(minHeight: 2),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _SetupStepIndicator(current: stepIndex),
                const SizedBox(height: 20),
                child,
                const SizedBox(height: 22),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.end,
                  children: [
                    if (onBack != null)
                      TextButton.icon(
                        onPressed: busy ? null : onBack,
                        icon: const Icon(Icons.arrow_back),
                        label: const Text('Back'),
                      ),
                    if (finalStep && onConnectAuthCode != null)
                      OutlinedButton.icon(
                        onPressed: busy ? null : onConnectAuthCode,
                        icon: const Icon(Icons.password_outlined),
                        label: const Text('Use Auth Code Instead'),
                      ),
                    FilledButton.icon(
                      onPressed: busy
                          ? null
                          : finalStep
                          ? onConnectBrowser
                          : onNext,
                      icon: busy
                          ? const SizedBox.square(
                              dimension: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Icon(
                              finalStep
                                  ? Icons.login_outlined
                                  : Icons.arrow_forward,
                            ),
                      label: Text(
                        finalStep
                            ? onConnectAuthCode == null
                                  ? 'Connect with Auth Code'
                                  : 'Connect and Check Notebook Access'
                            : 'Next',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SetupStepIndicator extends StatelessWidget {
  const _SetupStepIndicator({required this.current});

  final int current;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (var index = 0; index < _setupSteps.length; index++)
          _SetupStepChip(
            step: _setupSteps[index],
            index: index,
            selected: index == current,
            complete: index < current,
            color: index == current || index < current
                ? colors.primary
                : colors.onSurfaceVariant,
          ),
      ],
    );
  }
}

class _SetupStepChip extends StatelessWidget {
  const _SetupStepChip({
    required this.step,
    required this.index,
    required this.selected,
    required this.complete,
    required this.color,
  });

  final _SetupStepMeta step;
  final int index;
  final bool selected;
  final bool complete;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: step.detail,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: color.withValues(alpha: selected ? 0.12 : 0.07),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                complete ? Icons.check_circle_outline : step.icon,
                size: 17,
                color: color,
              ),
              const SizedBox(width: 7),
              Text(
                '${index + 1}. ${step.label}',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: color,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SetupStepTitle extends StatelessWidget {
  const _SetupStepTitle({
    required this.icon,
    required this.title,
    required this.detail,
  });

  final IconData icon;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: colors.primaryContainer.withValues(alpha: 0.60),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: colors.primary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: _nihBlueDark,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                detail,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SetupPathPreview extends StatelessWidget {
  const _SetupPathPreview({required this.rootLabel});

  final String rootLabel;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final cleanRoot = rootLabel.isEmpty ? 'BenchVault_Backups' : rootLabel;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _nihMist.withValues(alpha: 0.58),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.account_tree_outlined, color: colors.primary),
                const SizedBox(width: 8),
                Text(
                  'Folder structure preview',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ],
            ),
            const SizedBox(height: 8),
            SelectableText(
              '$cleanRoot/\n'
              '  notebooks/\n'
              '    notebook_name/\n'
              '      yyyy/mm/dd/backup_id/\n'
              '        notebook.7z\n'
              '        render_notebook.json\n'
              '        readable/notebook.md\n'
              '        audit/',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontFamily: 'Menlo',
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SetupReviewItem extends StatelessWidget {
  const _SetupReviewItem({
    required this.icon,
    required this.title,
    required this.value,
    required this.detail,
  });

  final IconData icon;
  final String title;
  final String value;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceContainerHighest.withValues(alpha: 0.42),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: colors.outlineVariant),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: colors.primary, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: textTheme.labelLarge),
                    const SizedBox(height: 2),
                    Text(
                      value,
                      style: textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      detail,
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OpenAiDisclosureNote extends StatelessWidget {
  const _OpenAiDisclosureNote();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.primaryContainer.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.primary.withValues(alpha: 0.20)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.info_outline, color: colors.primary, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _openAiDisclosureCopy,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colors.onPrimaryContainer,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SetupFinishNote extends StatelessWidget {
  const _SetupFinishNote();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _nihGoldLight.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _nihGold.withValues(alpha: 0.45)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.info_outline, color: colors.onSecondaryContainer),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'After connection, BenchVault will fetch your user access list, show which notebooks are visible, and back up only notebooks your account is eligible to download at full size.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScheduleDialog extends StatefulWidget {
  const _ScheduleDialog({required this.initial});

  final BackupSettings initial;

  @override
  State<_ScheduleDialog> createState() => _ScheduleDialogState();
}

class _ScheduleDialogState extends State<_ScheduleDialog> {
  late bool _enabled;
  late BackupFrequency _frequency;
  late int _minutesAfterMidnight;
  late int _weekday;
  late final TextEditingController _backupRoot;
  String? _backupRootError;

  @override
  void initState() {
    super.initState();
    _enabled = widget.initial.schedule.enabled;
    _frequency = widget.initial.schedule.frequency;
    _minutesAfterMidnight = widget.initial.schedule.minutesAfterMidnight;
    _weekday = widget.initial.schedule.weekday;
    _backupRoot = TextEditingController(text: widget.initial.backupRootPath);
  }

  @override
  void dispose() {
    _backupRoot.dispose();
    super.dispose();
  }

  Future<void> _chooseBackupFolder() async {
    String? selected;
    try {
      selected = await _chooseDirectoryPath(_backupRoot.text);
    } catch (error) {
      if (mounted) {
        setState(() => _backupRootError = _displayError(error));
      }
      return;
    }
    final chosen = selected;
    if (chosen != null && mounted) {
      setState(() {
        _backupRoot.text = chosen;
        _backupRootError = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final selectedTime = TimeOfDay(
      hour: _minutesAfterMidnight ~/ 60,
      minute: _minutesAfterMidnight % 60,
    );
    return AlertDialog(
      title: const Text('Auto backup while app is open'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Run auto backup while app is open'),
              subtitle: const Text('Repeats only while BenchVault is open.'),
              value: _enabled,
              onChanged: (value) => setState(() => _enabled = value),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<BackupFrequency>(
              initialValue: _frequency,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                labelText: 'Frequency',
                prefixIcon: Icon(Icons.repeat_outlined),
              ),
              items: BackupFrequency.values
                  .map(
                    (frequency) => DropdownMenuItem(
                      value: frequency,
                      child: Text(frequency.label),
                    ),
                  )
                  .toList(),
              onChanged: _enabled
                  ? (value) {
                      if (value != null) {
                        setState(() => _frequency = value);
                      }
                    }
                  : null,
            ),
            if (_frequency == BackupFrequency.weekly) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: _weekday,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  labelText: 'Day',
                  prefixIcon: Icon(Icons.calendar_month_outlined),
                ),
                items: List.generate(DateTime.sunday, (index) {
                  final weekday = index + 1;
                  return DropdownMenuItem(
                    value: weekday,
                    child: Text(_weekdayName(weekday)),
                  );
                }),
                onChanged: _enabled
                    ? (value) {
                        if (value != null) {
                          setState(() => _weekday = value);
                        }
                      }
                    : null,
              ),
            ],
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.schedule_outlined),
              title: Text(selectedTime.format(context)),
              trailing: const Icon(Icons.edit_outlined),
              enabled: _enabled,
              onTap: !_enabled
                  ? null
                  : () async {
                      final picked = await showTimePicker(
                        context: context,
                        initialTime: selectedTime,
                      );
                      if (picked != null) {
                        setState(() {
                          _minutesAfterMidnight =
                              picked.hour * 60 + picked.minute;
                        });
                      }
                    },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _backupRoot,
              onChanged: (_) => setState(() => _backupRootError = null),
              decoration: InputDecoration(
                border: const OutlineInputBorder(),
                labelText: 'Backup folder',
                errorText: _backupRootError,
                prefixIcon: const Icon(Icons.folder_outlined),
                suffixIcon: IconButton(
                  tooltip: 'Choose backup folder',
                  onPressed: _chooseBackupFolder,
                  icon: const Icon(Icons.drive_folder_upload_outlined),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final backupRootError = backupRootPathValidationError(
              _backupRoot.text,
            );
            if (backupRootError != null) {
              setState(() => _backupRootError = backupRootError);
              return;
            }
            Navigator.of(context).pop(
              BackupSettings(
                schedule: BackupSchedule(
                  enabled: _enabled,
                  frequency: _frequency,
                  minutesAfterMidnight: _minutesAfterMidnight,
                  weekday: _weekday,
                ),
                backupRootPath: _backupRoot.text.trim(),
                selectedNotebookNbids: widget.initial.selectedNotebookNbids,
              ),
            );
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _SearchSettingsDialog extends StatefulWidget {
  const _SearchSettingsDialog({required this.initial});

  final OpenAiSearchSettings initial;

  @override
  State<_SearchSettingsDialog> createState() => _SearchSettingsDialogState();
}

class _SearchSettingsDialogState extends State<_SearchSettingsDialog> {
  late final TextEditingController _apiKey;
  late final TextEditingController _model;
  bool _showKey = false;

  @override
  void initState() {
    super.initState();
    _apiKey = TextEditingController(text: widget.initial.apiKey);
    _model = TextEditingController(
      text: widget.initial.model.trim().isEmpty
          ? OpenAiSearchSettings.defaultModel
          : widget.initial.model,
    );
  }

  @override
  void dispose() {
    _apiKey.dispose();
    _model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Notebook Search'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _apiKey,
              obscureText: !_showKey,
              decoration: InputDecoration(
                border: const OutlineInputBorder(),
                labelText: 'AI API key',
                prefixIcon: const Icon(Icons.psychology_alt_outlined),
                suffixIcon: IconButton(
                  tooltip: _showKey ? 'Hide AI key' : 'Show AI key',
                  onPressed: () => setState(() => _showKey = !_showKey),
                  icon: Icon(
                    _showKey
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _model,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                labelText: 'AI model',
                prefixIcon: Icon(Icons.auto_awesome_outlined),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(
                  Icons.lock_outline,
                  size: 16,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Saved locally only. AI-assisted search uses selected matching excerpts and keeps local fallback available.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        OutlinedButton(
          onPressed: () => Navigator.of(
            context,
          ).pop(OpenAiSearchSettings(apiKey: '', model: _model.text.trim())),
          child: const Text('Remove Key'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(
            OpenAiSearchSettings(
              apiKey: _apiKey.text.trim(),
              model: _model.text.trim(),
            ),
          ),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _HelpDialog extends StatefulWidget {
  const _HelpDialog({required this.service, required this.onOpenDocumentation});

  final HelpSearchService service;
  final Future<void> Function() onOpenDocumentation;

  @override
  State<_HelpDialog> createState() => _HelpDialogState();
}

class _HelpDialogState extends State<_HelpDialog> {
  final _question = TextEditingController();
  HelpSearchResult? _result;
  bool _busy = false;

  @override
  void dispose() {
    _question.dispose();
    super.dispose();
  }

  Future<void> _ask([String? question]) async {
    final query = (question ?? _question.text).trim();
    if (query.isEmpty || _busy) {
      return;
    }
    _question.text = query;
    setState(() => _busy = true);
    try {
      final result = await widget.service.search(query);
      if (!mounted) {
        return;
      }
      setState(() => _result = result);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final result = _result;
    return AlertDialog(
      title: const Text('BenchVault Help'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720, maxHeight: 620),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _question,
                enabled: !_busy,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _ask(),
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.help_outline),
                  labelText: 'Ask about BenchVault',
                  helperText:
                      'Searches the project docs. Uses AI-assisted help when a key is saved locally.',
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _HelpSuggestionChip(
                    label: 'Backup folder blocked',
                    onPressed: _busy
                        ? null
                        : () => _ask('Why is my backup folder blocked?'),
                  ),
                  _HelpSuggestionChip(
                    label: 'Select notebooks',
                    onPressed: _busy
                        ? null
                        : () => _ask('How do I select notebooks to back up?'),
                  ),
                  _HelpSuggestionChip(
                    label: 'Certify copy',
                    onPressed: _busy
                        ? null
                        : () => _ask('What does Certify Copy mean?'),
                  ),
                  _HelpSuggestionChip(
                    label: 'Offline viewer',
                    onPressed: _busy
                        ? null
                        : () => _ask('How does the offline viewer work?'),
                  ),
                ],
              ),
              if (_busy) ...[
                const SizedBox(height: 14),
                const LinearProgressIndicator(),
              ],
              if (result != null) ...[
                const SizedBox(height: 14),
                Row(
                  children: [
                    Icon(
                      result.usedOpenAi
                          ? Icons.auto_awesome
                          : Icons.manage_search_outlined,
                      color: colors.primary,
                      size: 18,
                    ),
                    const SizedBox(width: 7),
                    Text(
                      result.usedOpenAi
                          ? 'AI-assisted help'
                          : 'Local documentation search',
                      style: textTheme.labelLarge?.copyWith(
                        color: colors.primary,
                      ),
                    ),
                  ],
                ),
                if (result.warning != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    result.warning!,
                    style: textTheme.bodySmall?.copyWith(color: colors.error),
                  ),
                ],
                const SizedBox(height: 8),
                SelectableText(result.answer),
                if (result.hits.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text('Sources', style: textTheme.labelLarge),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final hit in result.hits.take(6))
                        ActionChip(
                          avatar: const Icon(Icons.description_outlined),
                          label: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 260),
                            child: Text(
                              '${hit.document.title} · ${hit.document.path}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          onPressed: () async {
                            await Clipboard.setData(
                              ClipboardData(text: hit.document.githubUrl),
                            );
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('GitHub source link copied.'),
                                ),
                              );
                            }
                          },
                        ),
                    ],
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton.icon(
          onPressed: () => widget.onOpenDocumentation(),
          icon: const Icon(Icons.open_in_new_outlined),
          label: const Text('Open Documentation'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
        FilledButton.icon(
          onPressed: _busy ? null : () => _ask(),
          icon: _busy
              ? const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.manage_search),
          label: const Text('Ask'),
        ),
      ],
    );
  }
}

class _HelpSuggestionChip extends StatelessWidget {
  const _HelpSuggestionChip({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      avatar: const Icon(Icons.lightbulb_outline, size: 16),
      label: Text(label),
      onPressed: onPressed,
    );
  }
}

class _SearchPanel extends StatelessWidget {
  const _SearchPanel({
    required this.controller,
    required this.result,
    required this.busy,
    required this.openAiReady,
    required this.demoMode,
    required this.scope,
    required this.exactPhrase,
    required this.verifiedOnly,
    required this.onScopeChanged,
    required this.onExactPhraseChanged,
    required this.onVerifiedOnlyChanged,
    required this.onSearch,
    required this.onSettings,
    required this.onSelectHit,
  });

  final TextEditingController controller;
  final NotebookSearchResult? result;
  final bool busy;
  final bool openAiReady;
  final bool demoMode;
  final NotebookSearchScope scope;
  final bool exactPhrase;
  final bool verifiedOnly;
  final ValueChanged<NotebookSearchScope> onScopeChanged;
  final ValueChanged<bool> onExactPhraseChanged;
  final ValueChanged<bool> onVerifiedOnlyChanged;
  final VoidCallback onSearch;
  final VoidCallback onSettings;
  final ValueChanged<NotebookSearchHit> onSelectHit;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final searchResult = result;
    final isFallback =
        searchResult != null &&
        !searchResult.usedOpenAi &&
        searchResult.warning != null;
    final filtersActive =
        scope != NotebookSearchScope.all || exactPhrase || verifiedOnly;
    final maxPanelHeight = (MediaQuery.sizeOf(context).height * 0.42).clamp(
      260.0,
      460.0,
    );
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxPanelHeight),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              _nihMist.withValues(alpha: 0.55),
              colors.surface.withValues(alpha: 0.96),
            ],
          ),
          border: Border(bottom: BorderSide(color: colors.outlineVariant)),
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: controller,
                      enabled: !busy,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => onSearch(),
                      decoration: const InputDecoration(
                        isDense: true,
                        border: OutlineInputBorder(),
                        hintText: 'Search backed-up notebooks',
                        prefixIcon: Icon(Icons.search),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: busy ? null : onSearch,
                    icon: busy
                        ? const SizedBox.square(
                            dimension: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.manage_search),
                    label: const Text('Search'),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Theme(
                data: Theme.of(context).copyWith(
                  dividerColor: Colors.transparent,
                  visualDensity: VisualDensity.compact,
                ),
                child: ExpansionTile(
                  key: const PageStorageKey<String>('notebook-search-filters'),
                  initiallyExpanded: filtersActive,
                  tilePadding: EdgeInsets.zero,
                  childrenPadding: EdgeInsets.zero,
                  leading: Icon(
                    Icons.filter_alt_outlined,
                    color: filtersActive ? colors.primary : null,
                    size: 18,
                  ),
                  title: Row(
                    children: [
                      Text(
                        'Filters',
                        style: textTheme.labelLarge?.copyWith(
                          color: filtersActive ? colors.primary : null,
                        ),
                      ),
                      if (filtersActive) ...[
                        const SizedBox(width: 8),
                        _StatusPill(
                          label: _searchFilterSummary(
                            scope: scope,
                            exactPhrase: exactPhrase,
                            verifiedOnly: verifiedOnly,
                          ),
                          color: colors.primary,
                        ),
                      ],
                    ],
                  ),
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _SearchModeBadge(
                            openAiReady: openAiReady,
                            demoMode: demoMode,
                          ),
                          SegmentedButton<NotebookSearchScope>(
                            segments: const [
                              ButtonSegment(
                                value: NotebookSearchScope.all,
                                icon: Icon(Icons.all_inbox_outlined, size: 16),
                                label: Text('All'),
                              ),
                              ButtonSegment(
                                value: NotebookSearchScope.pageText,
                                icon: Icon(Icons.notes_outlined, size: 16),
                                label: Text('Text'),
                              ),
                              ButtonSegment(
                                value: NotebookSearchScope.attachments,
                                icon: Icon(Icons.attach_file, size: 16),
                                label: Text('Files'),
                              ),
                              ButtonSegment(
                                value: NotebookSearchScope.comments,
                                icon: Icon(Icons.comment_outlined, size: 16),
                                label: Text('Comments'),
                              ),
                            ],
                            selected: {scope},
                            onSelectionChanged: busy
                                ? null
                                : (selection) =>
                                      onScopeChanged(selection.first),
                            style: const ButtonStyle(
                              visualDensity: VisualDensity.compact,
                            ),
                          ),
                          FilterChip(
                            avatar: const Icon(
                              Icons.format_quote_outlined,
                              size: 16,
                            ),
                            label: const Text('Exact phrase'),
                            selected: exactPhrase,
                            onSelected: busy ? null : onExactPhraseChanged,
                          ),
                          FilterChip(
                            avatar: const Icon(
                              Icons.verified_outlined,
                              size: 16,
                            ),
                            label: const Text('Verified only'),
                            selected: verifiedOnly,
                            onSelected: busy ? null : onVerifiedOnlyChanged,
                          ),
                          TextButton.icon(
                            onPressed: busy ? null : onSettings,
                            icon: Icon(
                              openAiReady
                                  ? Icons.psychology_alt
                                  : Icons.psychology_alt_outlined,
                              size: 18,
                            ),
                            label: Text(
                              openAiReady
                                  ? 'AI-assisted summary on'
                                  : 'AI search settings',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (searchResult != null) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(
                      searchResult.usedOpenAi
                          ? Icons.auto_awesome
                          : isFallback
                          ? Icons.travel_explore
                          : Icons.manage_search_outlined,
                      size: 16,
                      color: colors.primary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      searchResult.usedOpenAi
                          ? 'AI-assisted answer'
                          : isFallback
                          ? 'Showing local search results'
                          : 'Local search results',
                      style: textTheme.labelMedium?.copyWith(
                        color: colors.primary,
                      ),
                    ),
                    if (searchResult.warning != null) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          searchResult.warning!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            color: colors.error,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 6),
                if (!searchResult.filters.isDefault) ...[
                  Text(
                    'Filters: ${searchResult.filters.summary}',
                    style: textTheme.labelSmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 5),
                ],
                SelectableText(searchResult.answer),
                if (searchResult.usedOpenAi) ...[
                  const SizedBox(height: 5),
                  Text(
                    'Check the source pages before relying on this answer.',
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
                if (searchResult.hits.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text('Source pages', style: textTheme.labelLarge),
                  const SizedBox(height: 6),
                  for (final hit in searchResult.hits.take(6)) ...[
                    _SearchSourceResultTile(
                      hit: hit,
                      onOpen: () => onSelectHit(hit),
                    ),
                    const SizedBox(height: 6),
                  ],
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

String _searchFilterSummary({
  required NotebookSearchScope scope,
  required bool exactPhrase,
  required bool verifiedOnly,
}) {
  final pieces = <String>[
    if (scope != NotebookSearchScope.all) scope.label,
    if (exactPhrase) 'Exact phrase',
    if (verifiedOnly) 'Verified only',
  ];
  return pieces.join(' · ');
}

class _SearchSourceResultTile extends StatelessWidget {
  const _SearchSourceResultTile({required this.hit, required this.onOpen});

  final NotebookSearchHit hit;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final title = hit.chunk.pageTitle.trim().isEmpty
        ? 'Untitled page'
        : hit.chunk.pageTitle.trim();
    final path = hit.chunk.path.trim().isEmpty ? title : hit.chunk.path.trim();
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(_panelRadius),
        border: Border.all(color: colors.outlineVariant),
        boxShadow: _surfaceShadow(alpha: 0.035, dy: 3),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.article_outlined, size: 20, color: colors.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${hit.chunk.notebookName} / $path',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    hit.snippet,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            TextButton.icon(
              onPressed: onOpen,
              icon: const Icon(Icons.open_in_new, size: 16),
              label: const Text('Open'),
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchModeBadge extends StatelessWidget {
  const _SearchModeBadge({required this.openAiReady, required this.demoMode});

  final bool openAiReady;
  final bool demoMode;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final color = openAiReady ? colors.primary : colors.onSurfaceVariant;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: openAiReady ? 0.10 : 0.07),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              openAiReady ? Icons.psychology_alt : Icons.manage_search_outlined,
              size: 16,
              color: color,
            ),
            const SizedBox(width: 6),
            Text(
              demoMode
                  ? 'Demo search'
                  : openAiReady
                  ? 'AI-assisted summary'
                  : 'Local search',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: color,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WideLayout extends StatelessWidget {
  const _WideLayout({
    required this.service,
    required this.notebooks,
    required this.selectedNotebookNbids,
    required this.backups,
    required this.latestRun,
    required this.selectedBackup,
    required this.notebook,
    required this.selectedNode,
    required this.selectedSearchHit,
    required this.integrityCheck,
    required this.allowUnverifiedCopy,
    required this.log,
    required this.onSelectBackup,
    required this.onNotebookSelectionChanged,
    required this.onSelectNode,
    required this.onDownloadAttachment,
    required this.onReviewIntegrity,
    required this.onOpenUnverifiedCopy,
    required this.onRetryRunFailures,
  });

  final BackupService service;
  final List<NotebookSummary> notebooks;
  final Set<String>? selectedNotebookNbids;
  final List<BackupRecord> backups;
  final BackupRunManifest? latestRun;
  final BackupRecord? selectedBackup;
  final RenderNotebook? notebook;
  final RenderNode? selectedNode;
  final NotebookSearchHit? selectedSearchHit;
  final BackupIntegrityCheck? integrityCheck;
  final bool allowUnverifiedCopy;
  final List<String> log;
  final ValueChanged<BackupRecord> onSelectBackup;
  final ValueChanged<Set<String>?> onNotebookSelectionChanged;
  final ValueChanged<RenderNode> onSelectNode;
  final ValueChanged<RenderPart> onDownloadAttachment;
  final VoidCallback onReviewIntegrity;
  final VoidCallback onOpenUnverifiedCopy;
  final VoidCallback? onRetryRunFailures;

  @override
  Widget build(BuildContext context) {
    return _WorkbenchBackground(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            SizedBox(
              width: 312,
              child: _WorkspacePane(
                child: _BackupList(
                  notebooks: notebooks,
                  selectedNotebookNbids: selectedNotebookNbids,
                  backups: backups,
                  latestRun: latestRun,
                  selected: selectedBackup,
                  onSelect: onSelectBackup,
                  onNotebookSelectionChanged: onNotebookSelectionChanged,
                  onRetryRunFailures: onRetryRunFailures,
                  log: log,
                ),
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 342,
              child: _WorkspacePane(
                child: _NotebookTree(
                  notebook: notebook,
                  selectedNode: selectedNode,
                  onSelectNode: onSelectNode,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _WorkspacePane(
                child: _EntryViewer(
                  service: service,
                  backup: selectedBackup,
                  notebook: notebook,
                  node: selectedNode,
                  selectedSearchHit: selectedSearchHit,
                  integrityCheck: integrityCheck,
                  allowUnverifiedCopy: allowUnverifiedCopy,
                  onDownloadAttachment: onDownloadAttachment,
                  onReviewIntegrity: onReviewIntegrity,
                  onOpenUnverifiedCopy: onOpenUnverifiedCopy,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WorkspacePane extends StatelessWidget {
  const _WorkspacePane({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(_panelRadius),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.86),
        ),
        boxShadow: _surfaceShadow(alpha: 0.055, dy: 7),
      ),
      child: child,
    );
  }
}

class _NarrowLayout extends StatelessWidget {
  const _NarrowLayout({
    required this.service,
    required this.notebooks,
    required this.selectedNotebookNbids,
    required this.backups,
    required this.latestRun,
    required this.selectedBackup,
    required this.notebook,
    required this.selectedNode,
    required this.selectedSearchHit,
    required this.integrityCheck,
    required this.allowUnverifiedCopy,
    required this.log,
    required this.onSelectBackup,
    required this.onNotebookSelectionChanged,
    required this.onSelectNode,
    required this.onDownloadAttachment,
    required this.onReviewIntegrity,
    required this.onOpenUnverifiedCopy,
    required this.onRetryRunFailures,
    required this.initialTabIndex,
  });

  final BackupService service;
  final List<NotebookSummary> notebooks;
  final Set<String>? selectedNotebookNbids;
  final List<BackupRecord> backups;
  final BackupRunManifest? latestRun;
  final BackupRecord? selectedBackup;
  final RenderNotebook? notebook;
  final RenderNode? selectedNode;
  final NotebookSearchHit? selectedSearchHit;
  final BackupIntegrityCheck? integrityCheck;
  final bool allowUnverifiedCopy;
  final List<String> log;
  final ValueChanged<BackupRecord> onSelectBackup;
  final ValueChanged<Set<String>?> onNotebookSelectionChanged;
  final ValueChanged<RenderNode> onSelectNode;
  final ValueChanged<RenderPart> onDownloadAttachment;
  final VoidCallback onReviewIntegrity;
  final VoidCallback onOpenUnverifiedCopy;
  final VoidCallback? onRetryRunFailures;
  final int initialTabIndex;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      initialIndex: initialTabIndex,
      child: Column(
        children: [
          const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.inventory_2_outlined), text: 'Backups'),
              Tab(icon: Icon(Icons.account_tree_outlined), text: 'Pages'),
              Tab(icon: Icon(Icons.article_outlined), text: 'Viewer'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _BackupList(
                  notebooks: notebooks,
                  selectedNotebookNbids: selectedNotebookNbids,
                  backups: backups,
                  latestRun: latestRun,
                  selected: selectedBackup,
                  onSelect: onSelectBackup,
                  onNotebookSelectionChanged: onNotebookSelectionChanged,
                  onRetryRunFailures: onRetryRunFailures,
                  log: log,
                ),
                _NotebookTree(
                  notebook: notebook,
                  selectedNode: selectedNode,
                  onSelectNode: onSelectNode,
                ),
                _EntryViewer(
                  service: service,
                  backup: selectedBackup,
                  notebook: notebook,
                  node: selectedNode,
                  selectedSearchHit: selectedSearchHit,
                  integrityCheck: integrityCheck,
                  allowUnverifiedCopy: allowUnverifiedCopy,
                  onDownloadAttachment: onDownloadAttachment,
                  onReviewIntegrity: onReviewIntegrity,
                  onOpenUnverifiedCopy: onOpenUnverifiedCopy,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BackupList extends StatelessWidget {
  const _BackupList({
    required this.notebooks,
    required this.selectedNotebookNbids,
    required this.backups,
    required this.latestRun,
    required this.selected,
    required this.onSelect,
    required this.onNotebookSelectionChanged,
    required this.onRetryRunFailures,
    required this.log,
  });

  final List<NotebookSummary> notebooks;
  final Set<String>? selectedNotebookNbids;
  final List<BackupRecord> backups;
  final BackupRunManifest? latestRun;
  final BackupRecord? selected;
  final ValueChanged<BackupRecord> onSelect;
  final ValueChanged<Set<String>?> onNotebookSelectionChanged;
  final VoidCallback? onRetryRunFailures;
  final List<String> log;

  @override
  Widget build(BuildContext context) {
    final notebookStatuses = _buildNotebookBackupStatuses(
      notebooks: notebooks,
      backups: backups,
      latestRun: latestRun,
    );
    final visibleNotebookIds = {
      for (final notebook in notebooks)
        if (notebook.nbid.trim().isNotEmpty) notebook.nbid.trim(),
    };
    final effectiveSelectedIds = selectedNotebookNbids == null
        ? visibleNotebookIds
        : selectedNotebookNbids!
              .where((nbid) => visibleNotebookIds.contains(nbid))
              .toSet();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _PaneHeader(
          icon: Icons.inventory_2_outlined,
          title: 'Notebooks to Back Up',
        ),
        Expanded(
          child:
              backups.isEmpty &&
                  notebookStatuses.isEmpty &&
                  latestRun == null &&
                  log.isEmpty
              ? const _EmptyState(
                  icon: Icons.archive_outlined,
                  text:
                      'No saved notebook backups yet. Choose notebooks, then use Back Up Selected to create local read-only copies.',
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
                  children: [
                    if (latestRun != null) ...[
                      _BackupRunSummary(
                        run: latestRun!,
                        onRetryFailures: onRetryRunFailures,
                      ),
                      const SizedBox(height: 8),
                    ],
                    if (notebooks.isNotEmpty) ...[
                      const _BackupSectionLabel(
                        'Choose notebooks for the next backup',
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                        child: Text(
                          'Changing this selection only affects future backups. Existing local copies are not deleted.',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                        ),
                      ),
                      _NotebookSelectionControls(
                        selectedCount: effectiveSelectedIds.length,
                        totalCount: notebooks.length,
                        onSelectAll: () => onNotebookSelectionChanged(null),
                        onSelectNone: () =>
                            onNotebookSelectionChanged(<String>{}),
                      ),
                      const SizedBox(height: 8),
                    ],
                    if (notebookStatuses.isNotEmpty) ...[
                      for (final status in notebookStatuses) ...[
                        _NotebookBackupStatusCard(
                          status: status,
                          includedInBackups: status.notebookNbid == null
                              ? null
                              : effectiveSelectedIds.contains(
                                  status.notebookNbid,
                                ),
                          onIncludedChanged: status.notebookNbid == null
                              ? null
                              : (included) {
                                  final updated = <String>{
                                    ...effectiveSelectedIds,
                                  };
                                  if (included) {
                                    updated.add(status.notebookNbid!);
                                  } else {
                                    updated.remove(status.notebookNbid);
                                  }
                                  onNotebookSelectionChanged(
                                    updated.length == visibleNotebookIds.length
                                        ? null
                                        : updated,
                                  );
                                },
                          selectedRecordId: selected?.id,
                          onSelect: onSelect,
                        ),
                        const SizedBox(height: 8),
                      ],
                    ],
                    if (backups.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      const _BackupSectionLabel('Saved Backup Copies'),
                      for (final backup in backups)
                        _BackupRecordTile(
                          backup: backup,
                          selected: selected?.id == backup.id,
                          onSelect: onSelect,
                        ),
                    ] else if (notebookStatuses.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'No backup copies yet.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                    if (log.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      const Divider(height: 1),
                      const SizedBox(height: 8),
                      const _BackupSectionLabel('Recent Activity'),
                      for (final item in log.take(80))
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 4,
                          ),
                          child: Text(
                            item,
                            style: Theme.of(context).textTheme.bodySmall,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

class _BackupSectionLabel extends StatelessWidget {
  const _BackupSectionLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 2, 4, 6),
      child: Text(label, style: Theme.of(context).textTheme.labelLarge),
    );
  }
}

class _NotebookSelectionControls extends StatelessWidget {
  const _NotebookSelectionControls({
    required this.selectedCount,
    required this.totalCount,
    required this.onSelectAll,
    required this.onSelectNone,
  });

  final int selectedCount;
  final int totalCount;
  final VoidCallback onSelectAll;
  final VoidCallback onSelectNone;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final noneSelected = selectedCount == 0;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: noneSelected
            ? colors.errorContainer.withValues(alpha: 0.22)
            : _nihBlueLightest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: noneSelected
              ? colors.error.withValues(alpha: 0.28)
              : colors.primary.withValues(alpha: 0.14),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  noneSelected
                      ? Icons.report_problem_outlined
                      : Icons.playlist_add_check_outlined,
                  color: noneSelected ? colors.error : colors.primary,
                  size: 19,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '$selectedCount of $totalCount selected for next backup',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: noneSelected ? colors.error : _nihBlueDark,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: selectedCount == totalCount ? null : onSelectAll,
                  icon: const Icon(Icons.done_all_outlined),
                  label: const Text('Select All'),
                ),
                OutlinedButton.icon(
                  onPressed: noneSelected ? null : onSelectNone,
                  icon: const Icon(Icons.remove_done_outlined),
                  label: const Text('Select None'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _NotebookBackupStatusCard extends StatelessWidget {
  const _NotebookBackupStatusCard({
    required this.status,
    required this.includedInBackups,
    required this.onIncludedChanged,
    required this.selectedRecordId,
    required this.onSelect,
  });

  final _NotebookBackupStatus status;
  final bool? includedInBackups;
  final ValueChanged<bool>? onIncludedChanged;
  final String? selectedRecordId;
  final ValueChanged<BackupRecord> onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tone = _notebookStatusTone(context, status);
    final selected = status.latestRecord?.id == selectedRecordId;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(8),
      side: BorderSide(
        color: selected ? colors.primary : colors.outlineVariant,
        width: selected ? 1.4 : 1,
      ),
    );
    return Material(
      color: selected
          ? colors.primaryContainer.withValues(alpha: 0.55)
          : colors.surface,
      elevation: selected ? 1 : 0,
      shadowColor: _nihBlueDark.withValues(alpha: 0.12),
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: status.latestRecord == null
            ? null
            : () => onSelect(status.latestRecord!),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (includedInBackups != null) ...[
                    SizedBox.square(
                      dimension: 24,
                      child: Checkbox(
                        value: includedInBackups,
                        onChanged: (value) {
                          if (value != null) {
                            onIncludedChanged?.call(value);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  Icon(_notebookStatusIcon(status), color: tone, size: 19),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      status.notebookName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                status.detail,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _StatusPill(label: status.statusLabel, color: tone),
                  if (includedInBackups != null)
                    _StatusPill(
                      label: includedInBackups!
                          ? 'Selected for backup'
                          : 'Skipped by selection',
                      color: includedInBackups! ? colors.primary : _nihWarning,
                    ),
                  if (status.backupCount > 0)
                    _StatusPill(
                      label:
                          '${status.backupCount} local ${status.backupCount == 1 ? 'copy' : 'copies'}',
                      color: colors.primary,
                    ),
                  if (status.latestOutcome != null &&
                      !status.latestOutcome!.isSuccess)
                    _StatusPill(
                      label: status.latestOutcome!.category.label,
                      color: _backupOutcomeTone(context, status.latestOutcome!),
                    ),
                  if (status.latestRecord?.contentVerification != null)
                    _StatusPill(
                      label: status.latestRecord!.contentVerification!.summary,
                      color: _nihSuccess,
                    )
                  else if (status.latestRecord != null)
                    _StatusPill(
                      label: 'Older backup: integrity seal unavailable',
                      color: _nihWarning,
                    ),
                  if (status.latestRecord?.integrityManifestPath != null)
                    _StatusPill(
                      label: 'Tamper-evidence active',
                      color: _nihSuccess,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BackupRecordTile extends StatelessWidget {
  const _BackupRecordTile({
    required this.backup,
    required this.selected,
    required this.onSelect,
  });

  final BackupRecord backup;
  final bool selected;
  final ValueChanged<BackupRecord> onSelect;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      selected: selected,
      selectedTileColor: Theme.of(
        context,
      ).colorScheme.primaryContainer.withValues(alpha: 0.48),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(
          color: selected
              ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.45)
              : Colors.transparent,
        ),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      leading: Icon(
        selected ? Icons.folder_special_outlined : Icons.folder_zip_outlined,
      ),
      title: Text(
        backup.notebookName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        '${backup.createdAtLabel} · ${backup.pageCount} pages · ${backup.contentVerification?.summary ?? 'Older backup: integrity seal unavailable'}',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      onTap: () => onSelect(backup),
    );
  }
}

class _NotebookBackupStatus {
  const _NotebookBackupStatus({
    required this.notebookName,
    this.notebookNbid,
    required this.backupCount,
    this.latestRecord,
    this.latestOutcome,
  });

  final String notebookName;
  final String? notebookNbid;
  final int backupCount;
  final BackupRecord? latestRecord;
  final BackupNotebookOutcome? latestOutcome;

  String get statusLabel {
    final outcome = latestOutcome;
    if (outcome != null) {
      if (outcome.isSuccess) {
        return 'Backed up latest run';
      }
      if (outcome.category == BackupFailureCategory.notOwner) {
        return latestRecord == null ? 'Owner action needed' : 'Needs owner';
      }
      return latestRecord == null ? 'Needs attention' : 'Previous copy only';
    }
    if (latestRecord != null) {
      return 'Saved previously';
    }
    return 'Not backed up';
  }

  String get detail {
    final outcome = latestOutcome;
    final record = latestRecord;
    if (outcome != null && !outcome.isSuccess) {
      final prior = record == null
          ? 'No local backup copy is available yet.'
          : 'Latest local copy is from ${record.createdAtLabel}.';
      return '${outcome.message} ${outcome.nextAction ?? prior}';
    }
    if (record != null) {
      return 'Last backup ${record.createdAtLabel} · ${record.pageCount} pages · ${record.contentVerification?.summary ?? 'Older backup: integrity seal unavailable'}.';
    }
    return 'This notebook is in the local notebook index, but no backup record has been created yet.';
  }
}

List<_NotebookBackupStatus> _buildNotebookBackupStatuses({
  required List<NotebookSummary> notebooks,
  required List<BackupRecord> backups,
  required BackupRunManifest? latestRun,
}) {
  final namesByKey = <String, String>{};
  final nbidsByKey = <String, String>{};
  final orderedKeys = <String>[];

  void remember(String name, {String? nbid}) {
    final clean = name.trim().isEmpty ? 'Notebook' : name.trim();
    final key = _notebookStatusKey(clean);
    if (namesByKey.containsKey(key)) {
      if (nbid != null && nbid.trim().isNotEmpty) {
        nbidsByKey[key] = nbid.trim();
      }
      return;
    }
    namesByKey[key] = clean;
    if (nbid != null && nbid.trim().isNotEmpty) {
      nbidsByKey[key] = nbid.trim();
    }
    orderedKeys.add(key);
  }

  for (final notebook in notebooks) {
    remember(notebook.name, nbid: notebook.nbid);
  }
  for (final outcome
      in latestRun?.outcomes ?? const <BackupNotebookOutcome>[]) {
    remember(outcome.notebookName, nbid: outcome.notebookNbid);
  }
  for (final backup in backups) {
    remember(backup.notebookName);
  }

  final recordsByKey = <String, List<BackupRecord>>{};
  for (final backup in backups) {
    final key = _notebookStatusKey(backup.notebookName);
    recordsByKey.putIfAbsent(key, () => <BackupRecord>[]).add(backup);
  }

  final outcomesByKey = <String, BackupNotebookOutcome>{};
  for (final outcome
      in latestRun?.outcomes ?? const <BackupNotebookOutcome>[]) {
    outcomesByKey[_notebookStatusKey(outcome.notebookName)] = outcome;
  }

  return [
    for (final key in orderedKeys)
      _NotebookBackupStatus(
        notebookName: namesByKey[key]!,
        notebookNbid: nbidsByKey[key],
        backupCount: recordsByKey[key]?.length ?? 0,
        latestRecord: recordsByKey[key]?.first,
        latestOutcome: outcomesByKey[key],
      ),
  ];
}

String _notebookStatusKey(String value) => value.trim().toLowerCase();

Color _notebookStatusTone(BuildContext context, _NotebookBackupStatus status) {
  final outcome = status.latestOutcome;
  if (outcome != null) {
    if (outcome.isSuccess) {
      return _nihSuccess;
    }
    if (status.latestRecord != null) {
      return _nihWarning;
    }
    return _backupOutcomeTone(context, outcome);
  }
  if (status.latestRecord != null) {
    return _nihSuccess;
  }
  return _nihWarning;
}

IconData _notebookStatusIcon(_NotebookBackupStatus status) {
  final outcome = status.latestOutcome;
  if (outcome != null) {
    if (outcome.isSuccess) {
      return Icons.verified_outlined;
    }
    if (outcome.category == BackupFailureCategory.notOwner) {
      return Icons.admin_panel_settings_outlined;
    }
    return _backupOutcomeIcon(outcome);
  }
  if (status.latestRecord != null) {
    return Icons.history_toggle_off_outlined;
  }
  return Icons.inventory_2_outlined;
}

class _BackupRunSummary extends StatelessWidget {
  const _BackupRunSummary({required this.run, required this.onRetryFailures});

  final BackupRunManifest run;
  final VoidCallback? onRetryFailures;

  void _showDetails(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) =>
          _BackupRunDetailsDialog(run: run, onRetryFailures: onRetryFailures),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tone = run.hasFailures ? _nihWarning : _nihSuccess;
    final skipped = run.outcomes
        .where((outcome) => !outcome.isSuccess)
        .toList();
    final focus = skipped.isNotEmpty ? skipped.first : null;
    final visibleOutcomes = run.outcomes.take(3).toList(growable: false);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(_panelRadius),
        border: Border.all(color: tone.withValues(alpha: 0.20)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                run.hasFailures
                    ? Icons.report_problem_outlined
                    : Icons.task_alt_outlined,
                color: tone,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Last run · ${run.createdAtLabel}',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ),
              if (run.hasRetryableFailures)
                TextButton.icon(
                  onPressed: onRetryFailures,
                  icon: const Icon(Icons.replay_outlined, size: 16),
                  label: Text('Retry ${run.retryableFailureCount}'),
                ),
              TextButton.icon(
                onPressed: () => _showDetails(context),
                icon: const Icon(Icons.fact_check_outlined, size: 16),
                label: const Text('Details'),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _StatusPill(label: run.summary, color: tone),
              _StatusPill(
                label: '${run.totalNotebookCount} notebooks checked',
                color: colors.primary,
              ),
            ],
          ),
          if (focus != null) ...[
            const SizedBox(height: 8),
            Text(
              '${focus.notebookName}: ${focus.category.label}. ${focus.summary}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          if (visibleOutcomes.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (final outcome in visibleOutcomes) ...[
              _BackupOutcomeRow(outcome: outcome, dense: true),
              const SizedBox(height: 6),
            ],
            if (run.outcomes.length > visibleOutcomes.length)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => _showDetails(context),
                  child: Text('Show all ${run.outcomes.length} outcomes'),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _BackupRunDetailsDialog extends StatelessWidget {
  const _BackupRunDetailsDialog({
    required this.run,
    required this.onRetryFailures,
  });

  final BackupRunManifest run;
  final VoidCallback? onRetryFailures;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tone = run.hasFailures ? _nihWarning : _nihSuccess;
    return AlertDialog(
      title: const Text('Backup Run Details'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720, maxHeight: 560),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _StatusPill(label: run.summary, color: tone),
                  _StatusPill(
                    label: '${run.totalNotebookCount} notebooks checked',
                    color: colors.primary,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _IntegrityDetailLine(label: 'Started', value: run.createdAtLabel),
              _IntegrityDetailLine(
                label: 'Completed',
                value: _formatDateTime(run.completedAt),
              ),
              _IntegrityDetailLine(label: 'Manifest ID', value: run.id),
              _IntegrityDetailLine(label: 'Run mode', value: run.runMode),
              if (run.retryOfRunId != null)
                _IntegrityDetailLine(
                  label: 'Retry of run',
                  value: run.retryOfRunId!,
                ),
              const SizedBox(height: 14),
              Text(
                'Notebook Outcomes',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              if (run.outcomes.isEmpty)
                Text(
                  'No per-notebook outcomes were recorded for this legacy run.',
                  style: Theme.of(context).textTheme.bodyMedium,
                )
              else
                for (final outcome in run.outcomes) ...[
                  _BackupOutcomeRow(outcome: outcome, dense: false),
                  const SizedBox(height: 8),
                ],
              if (run.log.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text('Run Log', style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 8),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerHighest.withValues(
                      alpha: 0.36,
                    ),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: colors.outlineVariant),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final item in run.log.take(80))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 5),
                            child: SelectableText(
                              item,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                        if (run.log.length > 80)
                          Text(
                            '${run.log.length - 80} older log lines omitted here.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        if (run.hasRetryableFailures)
          TextButton.icon(
            onPressed: onRetryFailures == null
                ? null
                : () {
                    Navigator.of(context).pop();
                    onRetryFailures!();
                  },
            icon: const Icon(Icons.replay_outlined, size: 16),
            label: Text('Retry ${run.retryableFailureCount} eligible'),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

class _BackupOutcomeRow extends StatelessWidget {
  const _BackupOutcomeRow({required this.outcome, required this.dense});

  final BackupNotebookOutcome outcome;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tone = _backupOutcomeTone(context, outcome);
    final queueLabel =
        outcome.queueIndex == null || outcome.totalQueueCount == null
        ? null
        : '${outcome.queueIndex}/${outcome.totalQueueCount}';
    final durationLabel = outcome.duration == null
        ? null
        : _formatDuration(outcome.duration!);
    final detail = outcome.isSuccess
        ? outcome.summary
        : '${outcome.category.label}: ${outcome.summary}';
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: dense ? 0.62 : 1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: tone.withValues(alpha: 0.24)),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: dense ? 8 : 10,
          vertical: dense ? 7 : 9,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(_backupOutcomeIcon(outcome), color: tone, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    outcome.notebookName,
                    maxLines: dense ? 1 : 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  if (detail.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      detail,
                      maxLines: dense ? 2 : 5,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                  if (!dense &&
                      outcome.nextAction != null &&
                      outcome.nextAction!.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      outcome.nextAction!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: tone,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              alignment: WrapAlignment.end,
              children: [
                if (queueLabel != null)
                  _StatusPill(
                    label: queueLabel,
                    color: colors.onSurfaceVariant,
                  ),
                if (durationLabel != null)
                  _StatusPill(label: durationLabel, color: colors.secondary),
                _StatusPill(label: outcome.status.label, color: tone),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Color _backupOutcomeTone(BuildContext context, BackupNotebookOutcome outcome) {
  if (outcome.isSuccess) {
    return _nihSuccess;
  }
  return switch (outcome.category) {
    BackupFailureCategory.notOwner => _nihWarning,
    BackupFailureCategory.authorization => _nihWarning,
    BackupFailureCategory.storage => Theme.of(context).colorScheme.error,
    BackupFailureCategory.extraction => Theme.of(context).colorScheme.error,
    BackupFailureCategory.verification => Theme.of(context).colorScheme.error,
    BackupFailureCategory.network => _nihWarning,
    BackupFailureCategory.setup => _nihWarning,
    BackupFailureCategory.unknown => Theme.of(context).colorScheme.error,
    BackupFailureCategory.none => _nihWarning,
  };
}

IconData _backupOutcomeIcon(BackupNotebookOutcome outcome) {
  if (outcome.isSuccess) {
    return Icons.verified_outlined;
  }
  return switch (outcome.category) {
    BackupFailureCategory.notOwner => Icons.admin_panel_settings_outlined,
    BackupFailureCategory.authorization => Icons.lock_outline,
    BackupFailureCategory.storage => Icons.storage_outlined,
    BackupFailureCategory.extraction => Icons.inventory_2_outlined,
    BackupFailureCategory.verification => Icons.gpp_maybe_outlined,
    BackupFailureCategory.network => Icons.wifi_off_outlined,
    BackupFailureCategory.setup => Icons.tune_outlined,
    BackupFailureCategory.unknown => Icons.report_problem_outlined,
    BackupFailureCategory.none => Icons.info_outline,
  };
}

class _NotebookTree extends StatelessWidget {
  const _NotebookTree({
    required this.notebook,
    required this.selectedNode,
    required this.onSelectNode,
  });

  final RenderNotebook? notebook;
  final RenderNode? selectedNode;
  final ValueChanged<RenderNode> onSelectNode;

  @override
  Widget build(BuildContext context) {
    final nb = notebook;
    if (nb == null) {
      return const _EmptyState(
        icon: Icons.account_tree_outlined,
        text: 'Select a backup to browse pages.',
      );
    }
    final pageCount = nb.nodes.where((node) => node.isPage).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PaneHeader(
          icon: Icons.account_tree_outlined,
          title: 'Notebook Pages',
          trailing: _StatusPill(
            label: '$pageCount page${pageCount == 1 ? '' : 's'}',
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
        Expanded(
          child: ListView(
            children: nb.rootNodes
                .map(
                  (node) => _TreeNodeTile(
                    notebook: nb,
                    node: node,
                    selectedNode: selectedNode,
                    onSelectNode: onSelectNode,
                  ),
                )
                .toList(),
          ),
        ),
      ],
    );
  }
}

class _TreeNodeTile extends StatelessWidget {
  const _TreeNodeTile({
    required this.notebook,
    required this.node,
    required this.selectedNode,
    required this.onSelectNode,
    this.depth = 0,
  });

  final RenderNotebook notebook;
  final RenderNode node;
  final RenderNode? selectedNode;
  final ValueChanged<RenderNode> onSelectNode;
  final int depth;

  @override
  Widget build(BuildContext context) {
    final children = notebook.childrenOf(node.id);
    final selected = selectedNode?.id == node.id;
    final colors = Theme.of(context).colorScheme;
    final tile = ListTile(
      dense: true,
      selected: selected,
      selectedTileColor: colors.primaryContainer.withValues(alpha: 0.55),
      contentPadding: EdgeInsets.only(left: 12 + depth * 18, right: 8),
      leading: Icon(
        node.isPage ? Icons.article_outlined : Icons.folder_outlined,
        size: 19,
        color: selected ? colors.primary : null,
      ),
      title: Text(
        node.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: selected
            ? Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(color: colors.primary)
            : null,
      ),
      subtitle: node.isPage
          ? Text(
              '${node.parts.length} item${node.parts.length == 1 ? '' : 's'}',
            )
          : null,
      onTap: node.isPage ? () => onSelectNode(node) : null,
    );
    if (children.isEmpty) {
      return tile;
    }
    return ExpansionTile(
      initiallyExpanded: depth < 1,
      tilePadding: EdgeInsets.only(left: 12 + depth * 18, right: 8),
      leading: const Icon(Icons.folder_outlined, size: 19),
      title: Text(node.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      children: children
          .map(
            (child) => _TreeNodeTile(
              notebook: notebook,
              node: child,
              selectedNode: selectedNode,
              onSelectNode: onSelectNode,
              depth: depth + 1,
            ),
          )
          .toList(),
    );
  }
}

class _EntryViewer extends StatelessWidget {
  const _EntryViewer({
    required this.service,
    required this.backup,
    required this.notebook,
    required this.node,
    required this.selectedSearchHit,
    required this.integrityCheck,
    required this.allowUnverifiedCopy,
    required this.onDownloadAttachment,
    required this.onReviewIntegrity,
    required this.onOpenUnverifiedCopy,
  });

  final BackupService service;
  final BackupRecord? backup;
  final RenderNotebook? notebook;
  final RenderNode? node;
  final NotebookSearchHit? selectedSearchHit;
  final BackupIntegrityCheck? integrityCheck;
  final bool allowUnverifiedCopy;
  final ValueChanged<RenderPart> onDownloadAttachment;
  final VoidCallback onReviewIntegrity;
  final VoidCallback onOpenUnverifiedCopy;

  @override
  Widget build(BuildContext context) {
    final selected = node;
    if (notebook == null || selected == null) {
      return const _EmptyState(
        icon: Icons.article_outlined,
        text: 'Select a page to render its backed-up contents.',
      );
    }
    final landingHit = selectedSearchHit?.chunk.nodeId == selected.id
        ? selectedSearchHit
        : null;
    final attachmentCount = _attachmentCount(selected);
    final hasAttachmentGuide = attachmentCount > 0;
    final attachmentParts = _attachmentGalleryParts(selected.parts);
    final unverified = integrityCheck?.needsWarning == true;
    final blockUnverified = unverified && !allowUnverifiedCopy;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PaneHeader(
          icon: Icons.article_outlined,
          title: selected.title,
          trailing: Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (unverified && allowUnverifiedCopy)
                const _UnverifiedMarker(compact: true),
              Text(_pageCountSummary(selected)),
            ],
          ),
        ),
        _PageContextBar(notebook: notebook!, node: selected),
        if (landingHit != null) _SearchLandingBanner(hit: landingHit),
        Expanded(
          child: blockUnverified
              ? _UnverifiedBackupPanel(
                  check: integrityCheck!,
                  onReviewDetails: onReviewIntegrity,
                  onOpenUnverifiedCopy: onOpenUnverifiedCopy,
                )
              : selected.parts.isEmpty
              ? const _EmptyState(
                  icon: Icons.notes_outlined,
                  text: 'This backed-up page has no rendered items.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
                  itemCount:
                      selected.parts.length + 1 + (hasAttachmentGuide ? 1 : 0),
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    if (hasAttachmentGuide && index == 0) {
                      return _ViewerContentWidth(
                        child: _AttachmentPreviewGuide(
                          service: service,
                          backup: backup,
                          attachmentCount: attachmentCount,
                          attachmentParts: attachmentParts,
                        ),
                      );
                    }
                    if (index == (hasAttachmentGuide ? 1 : 0)) {
                      return _ViewerContentWidth(
                        child: _PageOutline(parts: selected.parts),
                      );
                    }
                    final partIndex = index - 1 - (hasAttachmentGuide ? 1 : 0);
                    final part = selected.parts[partIndex];
                    return _ViewerContentWidth(
                      child: _EntryPartView(
                        service: service,
                        backup: backup,
                        part: part,
                        highlight: _partMatchesSearchHit(part, landingHit),
                        unverified: unverified && allowUnverifiedCopy,
                        onDownloadAttachment: onDownloadAttachment,
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _UnverifiedBackupPanel extends StatelessWidget {
  const _UnverifiedBackupPanel({
    required this.check,
    required this.onReviewDetails,
    required this.onOpenUnverifiedCopy,
  });

  final BackupIntegrityCheck check;
  final VoidCallback onReviewDetails;
  final VoidCallback onOpenUnverifiedCopy;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.errorContainer.withValues(alpha: 0.28),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: colors.error.withValues(alpha: 0.32)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.warning_amber_outlined,
                      color: colors.error,
                      size: 28,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Local copy not verified',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(color: colors.error),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Protected files changed, are missing, or were added after the integrity seal was created. Open this copy only for review, not as a verified record.',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            check.summary,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    FilledButton.icon(
                      onPressed: onReviewDetails,
                      icon: const Icon(Icons.fact_check_outlined),
                      label: const Text('Review Details'),
                    ),
                    OutlinedButton.icon(
                      onPressed: onOpenUnverifiedCopy,
                      icon: const Icon(Icons.visibility_outlined),
                      label: const Text('Open for Triage Only'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _UnverifiedMarker extends StatelessWidget {
  const _UnverifiedMarker({this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.error;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 7 : 8,
          vertical: compact ? 4 : 5,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.warning_amber_outlined, size: 15, color: color),
            const SizedBox(width: 5),
            Text(
              compact ? 'UNVERIFIED' : 'UNVERIFIED LOCAL COPY',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: color,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ViewerContentWidth extends StatelessWidget {
  const _ViewerContentWidth({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 980),
        child: child,
      ),
    );
  }
}

class _PageContextBar extends StatelessWidget {
  const _PageContextBar({required this.notebook, required this.node});

  final RenderNotebook notebook;
  final RenderNode node;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final path = _nodePathParts(notebook, node);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 9, 14, 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            colors.primaryContainer.withValues(alpha: 0.34),
            colors.surface.withValues(alpha: 0.92),
          ],
        ),
        border: Border(bottom: BorderSide(color: colors.outlineVariant)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 5,
            runSpacing: 5,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Icon(Icons.route_outlined, size: 16, color: colors.primary),
              for (var index = 0; index < path.length; index++) ...[
                if (index > 0)
                  Icon(
                    Icons.chevron_right,
                    size: 15,
                    color: colors.onSurfaceVariant,
                  ),
                Text(
                  path[index],
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: index == path.length - 1
                        ? colors.onSurface
                        : colors.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 7),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _StatusPill(
                label: _pageCountSummary(node),
                color: colors.primary,
              ),
              _StatusPill(
                label:
                    '${_attachmentCount(node)} attachment${_attachmentCount(node) == 1 ? '' : 's'}',
                color: _nihCoolAccent,
              ),
              _StatusPill(
                label:
                    '${_commentCount(node)} comment${_commentCount(node) == 1 ? '' : 's'}',
                color: _nihWarning,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SearchLandingBanner extends StatelessWidget {
  const _SearchLandingBanner({required this.hit});

  final NotebookSearchHit hit;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 9),
      decoration: BoxDecoration(
        color: colors.secondaryContainer.withValues(alpha: 0.45),
        border: Border(bottom: BorderSide(color: colors.outlineVariant)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.manage_search_outlined, color: colors.primary, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Opened from search: ${hit.chunk.path}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
                const SizedBox(height: 2),
                Text(
                  hit.snippet,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _StatusPill(
            label: 'score ${hit.score.toStringAsFixed(1)}',
            color: colors.primary,
          ),
        ],
      ),
    );
  }
}

class _PageOutline extends StatelessWidget {
  const _PageOutline({required this.parts});

  final List<RenderPart> parts;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final sortedParts = [...parts]
      ..sort((a, b) => a.position.compareTo(b.position));
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _nihBlueLightest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.primary.withValues(alpha: 0.14)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.view_list_outlined, color: colors.primary, size: 18),
                const SizedBox(width: 8),
                Text(
                  'Page Outline',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var index = 0; index < sortedParts.length; index++)
                  _PartOutlineChip(part: sortedParts[index], index: index + 1),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AttachmentPreviewGuide extends StatelessWidget {
  const _AttachmentPreviewGuide({
    required this.service,
    required this.backup,
    required this.attachmentCount,
    required this.attachmentParts,
  });

  final BackupService service;
  final BackupRecord? backup;
  final int attachmentCount;
  final List<RenderPart> attachmentParts;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.tertiary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.tertiary.withValues(alpha: 0.24)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.preview_outlined, color: _nihSuccess, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$attachmentCount attachment preview${attachmentCount == 1 ? '' : 's'}',
                    style: textTheme.labelLarge?.copyWith(color: _nihBlueDark),
                  ),
                  if (attachmentParts.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        for (final part in attachmentParts)
                          _AttachmentPreviewSample(
                            service: service,
                            backup: backup,
                            part: part,
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 8),
                  Text(
                    'Every attachment on this page is listed here first. The full notebook entries remain below in page order.',
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

List<RenderPart> _attachmentGalleryParts(List<RenderPart> parts) {
  return parts.where((part) => part.isAttachment).toList()
    ..sort((a, b) => a.position.compareTo(b.position));
}

class _AttachmentPreviewSample extends StatelessWidget {
  const _AttachmentPreviewSample({
    required this.service,
    required this.backup,
    required this.part,
  });

  final BackupService service;
  final BackupRecord? backup;
  final RenderPart part;

  @override
  Widget build(BuildContext context) {
    final support = attachmentFormatSupport(part);
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      width: 236,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: colors.outlineVariant),
        ),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(_attachmentOutlineIcon(support), size: 17),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      part.attachmentName ?? 'Attachment',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                  ),
                ],
              ),
              SizedBox(
                height: 188,
                child: SingleChildScrollView(
                  physics: const NeverScrollableScrollPhysics(),
                  child: _AttachmentPreview(
                    service: service,
                    backup: backup,
                    part: part,
                    support: support,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PartOutlineChip extends StatelessWidget {
  const _PartOutlineChip({required this.part, required this.index});

  final RenderPart part;
  final int index;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final support = part.isAttachment ? attachmentFormatSupport(part) : null;
    final icon = part.isAttachment
        ? _attachmentOutlineIcon(support!)
        : part.kindLabel.toLowerCase().contains('heading')
        ? Icons.title
        : Icons.notes_outlined;
    final label = part.isAttachment
        ? part.attachmentName ?? 'Attachment'
        : part.kindLabel;
    return Tooltip(
      message: label,
      child: Chip(
        avatar: Icon(icon, size: 16, color: colors.primary),
        label: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 180),
          child: Text(
            '$index. $label',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        visualDensity: VisualDensity.compact,
      ),
    );
  }
}

class _EntryPartView extends StatelessWidget {
  const _EntryPartView({
    required this.service,
    required this.backup,
    required this.part,
    required this.highlight,
    required this.unverified,
    required this.onDownloadAttachment,
  });

  final BackupService service;
  final BackupRecord? backup;
  final RenderPart part;
  final bool highlight;
  final bool unverified;
  final ValueChanged<RenderPart> onDownloadAttachment;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    if (part.isAttachment) {
      final support = attachmentFormatSupport(part);
      final hasOriginal =
          part.attachmentOriginalPath != null &&
          part.attachmentOriginalPath!.isNotEmpty;
      return DecoratedBox(
        decoration: _partDecoration(context, highlight: highlight),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(_attachmentIcon(support), size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          part.attachmentName ?? 'Attachment',
                          style: textTheme.titleSmall,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          part.attachmentSummary,
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  if (unverified) ...[
                    const _UnverifiedMarker(compact: true),
                    const SizedBox(width: 8),
                  ],
                  IconButton.filledTonal(
                    tooltip: hasOriginal
                        ? 'Copy original attachment to a local folder'
                        : 'Original attachment was not found in this backup',
                    onPressed: hasOriginal
                        ? () => onDownloadAttachment(part)
                        : null,
                    icon: const Icon(Icons.download_outlined),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _AttachmentSupportBadge(support: support),
              const SizedBox(height: 8),
              Text(
                'Preview',
                style: textTheme.labelMedium?.copyWith(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              _AttachmentPreview(
                service: service,
                backup: backup,
                part: part,
                support: support,
              ),
              _AttachmentThumbnail(
                service: service,
                backup: backup,
                part: part,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _AttachmentEvidenceChip(
                    icon: hasOriginal
                        ? Icons.verified_outlined
                        : Icons.report_problem_outlined,
                    label: hasOriginal
                        ? 'Original file preserved'
                        : 'Original file not found',
                    color: hasOriginal
                        ? _nihSuccess
                        : Theme.of(context).colorScheme.error,
                  ),
                  _AttachmentEvidenceChip(
                    icon: support.labArchivesDirectView
                        ? Icons.visibility_outlined
                        : Icons.open_in_new_outlined,
                    label: support.labArchivesDirectView
                        ? 'LabArchives-viewable format'
                        : 'Copy for local app',
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  if (support.hasInlinePreview)
                    _AttachmentEvidenceChip(
                      icon: Icons.preview_outlined,
                      label: 'BenchVault preview available',
                      color: _nihCoolAccent,
                    ),
                  if (part.attachmentThumbnailPath != null &&
                      part.attachmentThumbnailPath!.isNotEmpty)
                    _AttachmentEvidenceChip(
                      icon: Icons.photo_size_select_actual_outlined,
                      label: 'Thumbnail preserved',
                      color: _nihCoolAccent,
                    ),
                  if (part.attachmentSize != null)
                    _AttachmentEvidenceChip(
                      icon: Icons.sd_storage_outlined,
                      label: _formatByteCount(part.attachmentSize!),
                      color: Theme.of(context).colorScheme.secondary,
                    ),
                ],
              ),
              if (hasOriginal) ...[
                const SizedBox(height: 8),
                SelectableText(
                  'Original file in backup: ${part.attachmentOriginalPath}',
                  style: textTheme.bodySmall,
                ),
              ],
              if (part.attachmentThumbnailPath != null &&
                  part.attachmentThumbnailPath!.isNotEmpty) ...[
                const SizedBox(height: 5),
                SelectableText(
                  'Thumbnail in backup: ${part.attachmentThumbnailPath}',
                  style: textTheme.bodySmall,
                ),
              ],
              if (part.renderText.trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                SelectableText(part.renderText),
              ],
              if (part.comments.isNotEmpty) ...[
                const SizedBox(height: 10),
                _CommentList(comments: part.comments),
              ],
            ],
          ),
        ),
      );
    }

    final isHeading = part.kindLabel.toLowerCase().contains('heading');
    return DecoratedBox(
      decoration: _partDecoration(context, highlight: highlight),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(isHeading ? Icons.title : Icons.notes_outlined, size: 18),
                const SizedBox(width: 8),
                Text(
                  part.kindLabel,
                  style: textTheme.labelMedium?.copyWith(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SelectableText(
              part.renderText.isEmpty ? '(empty)' : part.renderText,
              style: isHeading ? textTheme.titleMedium : textTheme.bodyMedium,
            ),
            if (part.comments.isNotEmpty) ...[
              const SizedBox(height: 10),
              _CommentList(comments: part.comments),
            ],
          ],
        ),
      ),
    );
  }

  IconData _attachmentIcon(AttachmentFormatSupport support) {
    return switch (support.previewMode) {
      AttachmentPreviewMode.inlineImage => Icons.image_outlined,
      AttachmentPreviewMode.inlineText => Icons.description_outlined,
      AttachmentPreviewMode.inlineTable => Icons.table_chart_outlined,
      AttachmentPreviewMode.sequenceViewer => Icons.biotech_outlined,
      AttachmentPreviewMode.sangerTrace => Icons.show_chart_outlined,
      AttachmentPreviewMode.jupyterSummary => Icons.data_object_outlined,
      AttachmentPreviewMode.chemistrySketch => Icons.hub_outlined,
      AttachmentPreviewMode.generatedPreview => Icons.preview_outlined,
      AttachmentPreviewMode.structuredSummary => Icons.fact_check_outlined,
      AttachmentPreviewMode.archiveSummary => Icons.inventory_2_outlined,
      AttachmentPreviewMode.downloadOnly => Icons.attach_file,
    };
  }

  BoxDecoration _partDecoration(
    BuildContext context, {
    required bool highlight,
  }) {
    final colors = Theme.of(context).colorScheme;
    return BoxDecoration(
      border: Border.all(
        color: highlight ? colors.primary : colors.outlineVariant,
        width: highlight ? 1.6 : 1,
      ),
      borderRadius: BorderRadius.circular(8),
      color: highlight
          ? colors.primaryContainer.withValues(alpha: 0.28)
          : colors.surface,
      boxShadow: [
        BoxShadow(
          color: _nihBlueDark.withValues(alpha: highlight ? 0.08 : 0.04),
          blurRadius: highlight ? 16 : 10,
          offset: const Offset(0, 4),
        ),
      ],
    );
  }
}

bool _partMatchesSearchHit(RenderPart part, NotebookSearchHit? hit) {
  if (hit == null) {
    return false;
  }
  final haystack = [
    part.kindLabel,
    part.renderText,
    part.attachmentName ?? '',
    part.attachmentContentType ?? '',
    part.attachmentOriginalPath ?? '',
  ].join(' ').toLowerCase();
  final snippetTokens = hit.snippet
      .toLowerCase()
      .split(RegExp(r'[^a-z0-9_.-]+'))
      .where((token) => token.length >= 4)
      .take(12);
  return snippetTokens.any(haystack.contains);
}

class _AttachmentThumbnail extends StatelessWidget {
  const _AttachmentThumbnail({
    required this.service,
    required this.backup,
    required this.part,
  });

  final BackupService service;
  final BackupRecord? backup;
  final RenderPart part;

  @override
  Widget build(BuildContext context) {
    final record = backup;
    final thumbnailPath = part.attachmentThumbnailPath;
    if (record == null || thumbnailPath == null || thumbnailPath.isEmpty) {
      return const SizedBox.shrink();
    }
    return FutureBuilder<File?>(
      future: service.resolveAttachmentThumbnailFile(
        record: record,
        part: part,
      ),
      builder: (context, snapshot) {
        final file = snapshot.data;
        if (snapshot.connectionState != ConnectionState.done ||
            file == null ||
            !file.existsSync()) {
          return const SizedBox.shrink();
        }
        final colors = Theme.of(context).colorScheme;
        return Container(
          margin: const EdgeInsets.only(top: 10),
          constraints: const BoxConstraints(maxHeight: 150),
          width: double.infinity,
          decoration: BoxDecoration(
            border: Border.all(color: colors.outlineVariant),
            borderRadius: BorderRadius.circular(6),
            color: colors.surfaceContainerHighest.withValues(alpha: 0.28),
          ),
          clipBehavior: Clip.antiAlias,
          child: Image.file(
            file,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
        );
      },
    );
  }
}

List<String> _nodePathParts(RenderNotebook notebook, RenderNode node) {
  final nodesById = {for (final item in notebook.nodes) item.id: item};
  final parts = <String>[];
  var current = node;
  final seen = <int>{};
  while (seen.add(current.id)) {
    parts.insert(0, current.title);
    if (current.parentId == 0) {
      break;
    }
    final parent = nodesById[current.parentId];
    if (parent == null) {
      break;
    }
    current = parent;
  }
  return parts.isEmpty ? [node.title] : parts;
}

int _attachmentCount(RenderNode node) {
  return node.parts.where((part) => part.isAttachment).length;
}

int _commentCount(RenderNode node) {
  return node.parts.fold(0, (count, part) => count + part.comments.length);
}

String _pageCountSummary(RenderNode node) {
  final count = node.parts.length;
  return '$count item${count == 1 ? '' : 's'}';
}

String _formatDuration(Duration duration) {
  if (duration.inSeconds < 1) {
    return '${duration.inMilliseconds} ms';
  }
  if (duration.inMinutes < 1) {
    return '${duration.inSeconds} s';
  }
  final minutes = duration.inMinutes;
  final seconds = duration.inSeconds.remainder(60);
  return '${minutes}m ${seconds}s';
}

IconData _attachmentOutlineIcon(AttachmentFormatSupport support) {
  return switch (support.previewMode) {
    AttachmentPreviewMode.inlineImage => Icons.image_outlined,
    AttachmentPreviewMode.inlineText => Icons.description_outlined,
    AttachmentPreviewMode.inlineTable => Icons.table_chart_outlined,
    AttachmentPreviewMode.sequenceViewer => Icons.biotech_outlined,
    AttachmentPreviewMode.sangerTrace => Icons.show_chart_outlined,
    AttachmentPreviewMode.jupyterSummary => Icons.data_object_outlined,
    AttachmentPreviewMode.chemistrySketch => Icons.hub_outlined,
    AttachmentPreviewMode.generatedPreview => Icons.preview_outlined,
    AttachmentPreviewMode.structuredSummary => Icons.fact_check_outlined,
    AttachmentPreviewMode.archiveSummary => Icons.inventory_2_outlined,
    AttachmentPreviewMode.downloadOnly => Icons.attach_file,
  };
}

class _AttachmentEvidenceChip extends StatelessWidget {
  const _AttachmentEvidenceChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final foreground = _strongTone(color);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: foreground.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: foreground.withValues(alpha: 0.24)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: foreground),
            const SizedBox(width: 5),
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: foreground,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AttachmentSupportBadge extends StatelessWidget {
  const _AttachmentSupportBadge({required this.support});

  final AttachmentFormatSupport support;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: support.hasInlinePreview
            ? colors.primaryContainer.withValues(alpha: 0.42)
            : colors.secondaryContainer.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              support.family,
              style: textTheme.labelMedium?.copyWith(
                color: colors.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              support.benchvaultSupport,
              style: textTheme.bodySmall?.copyWith(
                color: colors.onPrimaryContainer,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AttachmentPreview extends StatelessWidget {
  const _AttachmentPreview({
    required this.service,
    required this.backup,
    required this.part,
    required this.support,
  });

  final BackupService service;
  final BackupRecord? backup;
  final RenderPart part;
  final AttachmentFormatSupport support;

  @override
  Widget build(BuildContext context) {
    if (!support.hasInlinePreview) {
      return _AttachmentPreviewHint(support: support);
    }
    final record = backup;
    if (record == null) {
      return const _AttachmentPreviewMessage(
        message: 'Select a backup record to preview the original file.',
      );
    }
    return FutureBuilder<File?>(
      future: service.resolveOriginalAttachmentFile(record: record, part: part),
      builder: (context, snapshot) {
        final file = snapshot.data;
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.only(top: 10),
            child: LinearProgressIndicator(),
          );
        }
        if (file == null || !file.existsSync()) {
          return const _AttachmentPreviewMessage(
            message:
                'Original file is not available for inline preview in this local backup.',
          );
        }
        return switch (support.previewMode) {
          AttachmentPreviewMode.inlineImage => _InlineImagePreview(
            file: file,
            fallback: _InlineStructuredPreview(
              service: service,
              record: record,
              part: part,
            ),
          ),
          AttachmentPreviewMode.inlineText => _InlineTextPreview(
            service: service,
            record: record,
            part: part,
          ),
          AttachmentPreviewMode.inlineTable => _InlineTablePreview(
            service: service,
            record: record,
            part: part,
          ),
          AttachmentPreviewMode.sequenceViewer => _InlineSequencePreview(
            service: service,
            record: record,
            part: part,
          ),
          AttachmentPreviewMode.sangerTrace => _InlineSangerTracePreview(
            service: service,
            record: record,
            part: part,
          ),
          AttachmentPreviewMode.jupyterSummary => _InlineJupyterPreview(
            service: service,
            record: record,
            part: part,
          ),
          AttachmentPreviewMode.chemistrySketch => _InlineChemistryPreview(
            service: service,
            record: record,
            part: part,
          ),
          AttachmentPreviewMode.generatedPreview =>
            _InlineGeneratedAttachmentPreview(
              service: service,
              record: record,
              part: part,
              originalFile: file,
            ),
          AttachmentPreviewMode.structuredSummary ||
          AttachmentPreviewMode.archiveSummary => _InlineStructuredPreview(
            service: service,
            record: record,
            part: part,
          ),
          _ => _AttachmentPreviewHint(support: support),
        };
      },
    );
  }
}

class _InlineImagePreview extends StatelessWidget {
  const _InlineImagePreview({required this.file, this.fallback});

  final File file;
  final Widget? fallback;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(top: 10),
      constraints: const BoxConstraints(maxHeight: 260),
      width: double.infinity,
      decoration: BoxDecoration(
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(6),
        color: colors.surfaceContainerHighest.withValues(alpha: 0.32),
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.file(
        file,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) =>
            fallback ??
            const _AttachmentPreviewMessage(
              message: 'This image format could not be previewed inline.',
            ),
      ),
    );
  }
}

class _InlineGeneratedAttachmentPreview extends StatelessWidget {
  const _InlineGeneratedAttachmentPreview({
    required this.service,
    required this.record,
    required this.part,
    required this.originalFile,
  });

  final BackupService service;
  final BackupRecord record;
  final RenderPart part;
  final File originalFile;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<File?>(
      future: service.resolveGeneratedAttachmentPreviewFile(
        record: record,
        part: part,
      ),
      builder: (context, snapshot) {
        final previewFile = snapshot.data;
        final showProgress =
            snapshot.connectionState != ConnectionState.done &&
            Platform.isMacOS;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (showProgress)
              const Padding(
                padding: EdgeInsets.only(top: 10),
                child: LinearProgressIndicator(),
              ),
            if (previewFile != null && previewFile.existsSync())
              _InlineImagePreview(file: previewFile),
            if (previewFile == null || !previewFile.existsSync())
              _GeneratedAttachmentVisualFallback(
                service: service,
                record: record,
                part: part,
                file: originalFile,
              ),
            if (_isSpreadsheetPreview(part))
              _InlineSpreadsheetPreview(file: originalFile),
            _InlineStructuredPreview(
              service: service,
              record: record,
              part: part,
            ),
          ],
        );
      },
    );
  }
}

class _GeneratedAttachmentVisualFallback extends StatelessWidget {
  const _GeneratedAttachmentVisualFallback({
    required this.service,
    required this.record,
    required this.part,
    required this.file,
  });

  final BackupService service;
  final BackupRecord record;
  final RenderPart part;
  final File file;

  @override
  Widget build(BuildContext context) {
    final extension = attachmentExtension(part.attachmentName);
    if (!_usesGeneratedVisualFallback(extension, part.attachmentContentType)) {
      return const SizedBox.shrink();
    }
    return FutureBuilder<String?>(
      future: service.loadAttachmentStructuredPreview(
        record: record,
        part: part,
      ),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const SizedBox.shrink();
        }
        final lines = _previewDetailLines(snapshot.data);
        final lower = extension.toLowerCase();
        final contentType = (part.attachmentContentType ?? '').toLowerCase();
        if (lower == '.pdf' || contentType == 'application/pdf') {
          return _PdfVisualPreview(part: part, detailLines: lines);
        }
        if (lower == '.tif' || lower == '.tiff') {
          return _TiffVisualPreview(part: part, detailLines: lines);
        }
        if (_isMediaPreviewExtension(lower) ||
            contentType.startsWith('audio/') ||
            contentType.startsWith('video/')) {
          return _MediaVisualPreview(part: part, detailLines: lines);
        }
        if (_isOfficePreviewExtension(lower)) {
          return _OfficeVisualPreview(part: part, detailLines: lines);
        }
        return const SizedBox.shrink();
      },
    );
  }
}

bool _usesGeneratedVisualFallback(String extension, String? contentType) {
  final lower = extension.toLowerCase();
  final type = (contentType ?? '').toLowerCase();
  return lower == '.pdf' ||
      type == 'application/pdf' ||
      lower == '.tif' ||
      lower == '.tiff' ||
      _isMediaPreviewExtension(lower) ||
      type.startsWith('audio/') ||
      type.startsWith('video/') ||
      _isOfficePreviewExtension(lower);
}

bool _isMediaPreviewExtension(String extension) {
  return const {
    '.mp3',
    '.wav',
    '.m4a',
    '.aac',
    '.mp4',
    '.mov',
    '.m4v',
    '.avi',
  }.contains(extension);
}

bool _isOfficePreviewExtension(String extension) {
  return const {
    '.doc',
    '.docx',
    '.xls',
    '.xlsx',
    '.xlsm',
    '.xlsb',
    '.ppt',
    '.pptx',
    '.pps',
    '.ppsx',
  }.contains(extension);
}

List<String> _previewDetailLines(String? text) {
  if (text == null || text.trim().isEmpty) {
    return const [];
  }
  return const LineSplitter()
      .convert(text)
      .skip(1)
      .where((line) => line.trim().isNotEmpty)
      .where(
        (line) =>
            !line.startsWith('File:') &&
            !line.startsWith('Size:') &&
            !line.startsWith('Type:'),
      )
      .take(8)
      .toList();
}

String _previewDetailValue(List<String> lines, String label) {
  final prefix = '$label:';
  for (final line in lines) {
    if (line.startsWith(prefix)) {
      return line.substring(prefix.length).trim();
    }
  }
  return '';
}

class _PdfVisualPreview extends StatelessWidget {
  const _PdfVisualPreview({required this.part, required this.detailLines});

  final RenderPart part;
  final List<String> detailLines;

  @override
  Widget build(BuildContext context) {
    final title = _previewDetailValue(detailLines, 'Title');
    final pages = _previewDetailValue(
      detailLines,
      'Estimated pages found locally',
    );
    final version = _previewDetailValue(detailLines, 'PDF version');
    return _GeneratedVisualFrame(
      icon: Icons.picture_as_pdf_outlined,
      title: 'PDF page preview',
      accent: Theme.of(context).colorScheme.error,
      visual: _DocumentPageMiniature(
        title: title.isEmpty ? part.attachmentName ?? 'PDF document' : title,
        subtitle: [
          if (pages.isNotEmpty) '$pages page${pages == '1' ? '' : 's'}',
          if (version.isNotEmpty) 'PDF $version',
        ].join(' · '),
        icon: Icons.picture_as_pdf_outlined,
      ),
      detailLines: detailLines,
    );
  }
}

class _OfficeVisualPreview extends StatelessWidget {
  const _OfficeVisualPreview({required this.part, required this.detailLines});

  final RenderPart part;
  final List<String> detailLines;

  @override
  Widget build(BuildContext context) {
    final extension = attachmentExtension(part.attachmentName);
    final isSheet =
        extension == '.xlsx' ||
        extension == '.xlsm' ||
        extension == '.xlsb' ||
        extension == '.xls';
    final isSlides =
        extension == '.ppt' ||
        extension == '.pptx' ||
        extension == '.pps' ||
        extension == '.ppsx';
    return _GeneratedVisualFrame(
      icon: isSheet
          ? Icons.table_chart_outlined
          : isSlides
          ? Icons.slideshow_outlined
          : Icons.description_outlined,
      title: isSheet
          ? 'Spreadsheet preview'
          : isSlides
          ? 'Presentation preview'
          : 'Document preview',
      accent: Theme.of(context).colorScheme.primary,
      visual: _OfficeDocumentMiniature(
        name: part.attachmentName ?? 'Office file',
        isSheet: isSheet,
        isSlides: isSlides,
      ),
      detailLines: detailLines,
    );
  }
}

class _TiffVisualPreview extends StatelessWidget {
  const _TiffVisualPreview({required this.part, required this.detailLines});

  final RenderPart part;
  final List<String> detailLines;

  @override
  Widget build(BuildContext context) {
    final dimensions = _previewDetailValue(detailLines, 'Image size');
    return _GeneratedVisualFrame(
      icon: Icons.image_search_outlined,
      title: 'TIFF microscopy preview',
      accent: _nihCoolAccent,
      visual: _MicroscopyMiniature(
        label: dimensions.isEmpty
            ? part.attachmentName ?? 'TIFF image'
            : dimensions,
      ),
      detailLines: detailLines,
    );
  }
}

class _MediaVisualPreview extends StatelessWidget {
  const _MediaVisualPreview({required this.part, required this.detailLines});

  final RenderPart part;
  final List<String> detailLines;

  @override
  Widget build(BuildContext context) {
    final extension = attachmentExtension(part.attachmentName);
    final isAudio =
        (part.attachmentContentType ?? '').startsWith('audio/') ||
        const {'.mp3', '.wav', '.m4a', '.aac'}.contains(extension);
    return _GeneratedVisualFrame(
      icon: isAudio ? Icons.graphic_eq_outlined : Icons.play_circle_outline,
      title: isAudio ? 'Audio preview' : 'Video preview',
      accent: _nihBlueDark,
      visual: _MediaMiniature(
        name: part.attachmentName ?? 'Media file',
        isAudio: isAudio,
      ),
      detailLines: detailLines,
    );
  }
}

class _GeneratedVisualFrame extends StatelessWidget {
  const _GeneratedVisualFrame({
    required this.icon,
    required this.title,
    required this.accent,
    required this.visual,
    required this.detailLines,
  });

  final IconData icon;
  final String title;
  final Color accent;
  final Widget visual;
  final List<String> detailLines;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Icon(icon, color: accent, size: 18),
              Text(title, style: textTheme.labelLarge),
              _StatusPill(label: 'visual fallback', color: accent),
            ],
          ),
          const SizedBox(height: 10),
          visual,
          if (detailLines.isNotEmpty) ...[
            const SizedBox(height: 10),
            for (final line in detailLines.take(4))
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  line,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _DocumentPageMiniature extends StatelessWidget {
  const _DocumentPageMiniature({
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  final String title;
  final String subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return AspectRatio(
      aspectRatio: 1.9,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceContainerHighest.withValues(alpha: 0.36),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: colors.outlineVariant),
        ),
        child: Center(
          child: Container(
            width: 92,
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: colors.outlineVariant),
              boxShadow: [
                BoxShadow(
                  color: _nihBlueDark.withValues(alpha: 0.08),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 24, color: colors.error),
                const SizedBox(height: 7),
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelSmall,
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OfficeDocumentMiniature extends StatelessWidget {
  const _OfficeDocumentMiniature({
    required this.name,
    required this.isSheet,
    required this.isSlides,
  });

  final String name;
  final bool isSheet;
  final bool isSlides;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final accent = isSheet
        ? _nihSuccess
        : isSlides
        ? _nihWarning
        : colors.primary;
    return AspectRatio(
      aspectRatio: 1.9,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: accent.withValues(alpha: 0.28)),
        ),
        child: Row(
          children: [
            Container(
              width: 62,
              height: double.infinity,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: accent.withValues(alpha: 0.28)),
              ),
              child: Icon(
                isSheet
                    ? Icons.grid_on_outlined
                    : isSlides
                    ? Icons.slideshow_outlined
                    : Icons.article_outlined,
                color: accent,
                size: 30,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: _strongTone(accent),
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (isSheet)
                    for (var row = 0; row < 3; row++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Row(
                          children: [
                            for (var column = 0; column < 4; column++)
                              Expanded(
                                child: Container(
                                  height: 8,
                                  margin: const EdgeInsets.only(right: 3),
                                  color: accent.withValues(alpha: 0.18),
                                ),
                              ),
                          ],
                        ),
                      )
                  else
                    for (var line = 0; line < 3; line++)
                      Container(
                        height: 7,
                        width: line == 2 ? 92 : double.infinity,
                        margin: const EdgeInsets.only(bottom: 5),
                        color: accent.withValues(alpha: 0.20),
                      ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MicroscopyMiniature extends StatelessWidget {
  const _MicroscopyMiniature({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return AspectRatio(
      aspectRatio: 1.9,
      child: CustomPaint(
        painter: _MicroscopyMiniaturePainter(
          primary: _nihCoolAccent,
          background: colors.surfaceContainerHighest,
        ),
        child: Align(
          alignment: Alignment.bottomLeft,
          child: Container(
            margin: const EdgeInsets.all(10),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: BoxDecoration(
              color: colors.surface.withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(5),
            ),
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: _nihBlueDark,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MicroscopyMiniaturePainter extends CustomPainter {
  const _MicroscopyMiniaturePainter({
    required this.primary,
    required this.background,
  });

  final Color primary;
  final Color background;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(6)),
      Paint()..color = background.withValues(alpha: 0.42),
    );
    final gridPaint = Paint()
      ..color = primary.withValues(alpha: 0.18)
      ..strokeWidth = 1;
    for (var x = 0.0; x < size.width; x += 28) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (var y = 0.0; y < size.height; y += 28) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
    final cellPaint = Paint()..color = primary.withValues(alpha: 0.28);
    final nucleusPaint = Paint()..color = _nihBlue.withValues(alpha: 0.34);
    final centers = [
      Offset(size.width * 0.25, size.height * 0.34),
      Offset(size.width * 0.48, size.height * 0.50),
      Offset(size.width * 0.72, size.height * 0.36),
      Offset(size.width * 0.62, size.height * 0.72),
    ];
    for (final center in centers) {
      canvas.drawOval(
        Rect.fromCenter(center: center, width: 54, height: 34),
        cellPaint,
      );
      canvas.drawCircle(center, 7, nucleusPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _MicroscopyMiniaturePainter oldDelegate) {
    return oldDelegate.primary != primary ||
        oldDelegate.background != background;
  }
}

class _MediaMiniature extends StatelessWidget {
  const _MediaMiniature({required this.name, required this.isAudio});

  final String name;
  final bool isAudio;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return AspectRatio(
      aspectRatio: 1.9,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: _nihBlueDark,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: colors.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Center(
                child: Icon(
                  isAudio ? Icons.graphic_eq_outlined : Icons.play_circle_fill,
                  color: Colors.white,
                  size: 42,
                ),
              ),
            ),
            Row(
              children: [
                Icon(
                  isAudio ? Icons.audiotrack_outlined : Icons.movie_outlined,
                  color: Colors.white70,
                  size: 16,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(
                      context,
                    ).textTheme.labelSmall?.copyWith(color: Colors.white),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _InlineStructuredPreview extends StatelessWidget {
  const _InlineStructuredPreview({
    required this.service,
    required this.record,
    required this.part,
  });

  final BackupService service;
  final BackupRecord record;
  final RenderPart part;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: service.loadAttachmentStructuredPreview(
        record: record,
        part: part,
      ),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.only(top: 10),
            child: LinearProgressIndicator(),
          );
        }
        final text = snapshot.data?.trim();
        if (text == null || text.isEmpty) {
          return const _AttachmentPreviewMessage(
            message:
                'No local preview summary is available for this attachment.',
          );
        }
        return _StructuredPreviewCard(text: text);
      },
    );
  }
}

class _StructuredPreviewCard extends StatelessWidget {
  const _StructuredPreviewCard({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final lines = const LineSplitter().convert(text).toList();
    final title = lines.isEmpty ? 'Local preview' : lines.first;
    final details = lines.skip(1).where((line) => !line.startsWith(' - '));
    final files = lines
        .skip(1)
        .where((line) => line.startsWith(' - '))
        .map((line) => line.replaceFirst(RegExp(r'^\s*-\s*'), ''))
        .toList();
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      constraints: const BoxConstraints(maxHeight: 300),
      decoration: BoxDecoration(
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(6),
        color: colors.surface,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Icon(Icons.preview_outlined, color: colors.primary, size: 18),
                Text(title, style: textTheme.labelLarge),
              ],
            ),
            const SizedBox(height: 8),
            for (final detail in details) ...[
              _StructuredPreviewLine(line: detail),
              const SizedBox(height: 5),
            ],
            if (files.isNotEmpty) ...[
              const SizedBox(height: 5),
              Text('Contained files', style: textTheme.labelMedium),
              const SizedBox(height: 5),
              for (final file in files.take(16))
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: [
                      Icon(
                        Icons.insert_drive_file_outlined,
                        size: 15,
                        color: colors.primary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          file,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StructuredPreviewLine extends StatelessWidget {
  const _StructuredPreviewLine({required this.line});

  final String line;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final index = line.indexOf(':');
    if (index > 0 && index < 42) {
      final label = line.substring(0, index).trim();
      final value = line.substring(index + 1).trim();
      return LayoutBuilder(
        builder: (context, constraints) {
          final labelWidth = math.min(
            150.0,
            math.max(74.0, constraints.maxWidth * 0.34),
          );
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: labelWidth,
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceVariant,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  value,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          );
        },
      );
    }
    return Text(line, style: Theme.of(context).textTheme.bodySmall);
  }
}

class _InlineTextPreview extends StatelessWidget {
  const _InlineTextPreview({
    required this.service,
    required this.record,
    required this.part,
  });

  final BackupService service;
  final BackupRecord record;
  final RenderPart part;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: service.loadAttachmentTextPreview(record: record, part: part),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.only(top: 10),
            child: LinearProgressIndicator(),
          );
        }
        final text = snapshot.data?.trim();
        if (text == null || text.isEmpty) {
          return const _AttachmentPreviewMessage(
            message: 'No safe text preview is available for this attachment.',
          );
        }
        return _AttachmentTextBox(text: text);
      },
    );
  }
}

class _InlineTablePreview extends StatelessWidget {
  const _InlineTablePreview({
    required this.service,
    required this.record,
    required this.part,
  });

  final BackupService service;
  final BackupRecord record;
  final RenderPart part;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: service.loadAttachmentTextPreview(record: record, part: part),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.only(top: 10),
            child: LinearProgressIndicator(),
          );
        }
        final table = _DelimitedPreviewTable.fromText(
          snapshot.data,
          part: part,
        );
        if (table == null) {
          return const _AttachmentPreviewMessage(
            message: 'No table rows were readable in this attachment.',
          );
        }
        return _TablePreviewCard(table: table);
      },
    );
  }
}

class _TablePreviewCard extends StatelessWidget {
  const _TablePreviewCard({required this.table});

  final _DelimitedPreviewTable table;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final shownHeaders = table.headers.take(table.shownColumnCount).toList();
    final shownRows = table.rows.take(table.shownRowCount).toList();
    return Container(
      margin: const EdgeInsets.only(top: 10),
      constraints: const BoxConstraints(maxHeight: 300),
      decoration: BoxDecoration(
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(6),
        color: colors.surface,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            color: colors.primaryContainer.withValues(alpha: 0.45),
            child: Wrap(
              spacing: 10,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Table preview',
                  style: textTheme.labelLarge?.copyWith(
                    color: colors.onPrimaryContainer,
                  ),
                ),
                _StatusPill(
                  label: '${table.totalRows} rows',
                  color: colors.primary,
                ),
                _StatusPill(
                  label: '${table.totalColumns} columns',
                  color: colors.primary,
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SingleChildScrollView(
                child: DataTable(
                  headingRowColor: WidgetStatePropertyAll(
                    colors.surfaceContainerHighest.withValues(alpha: 0.65),
                  ),
                  dataRowMinHeight: 34,
                  dataRowMaxHeight: 46,
                  headingTextStyle: textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: colors.onSurface,
                  ),
                  columns: [
                    for (final header in shownHeaders)
                      DataColumn(
                        label: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 150),
                          child: Text(
                            header,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                  ],
                  rows: [
                    for (final row in shownRows)
                      DataRow(
                        cells: [
                          for (
                            var index = 0;
                            index < shownHeaders.length;
                            index++
                          )
                            DataCell(
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 170,
                                ),
                                child: Text(
                                  index < row.length ? row[index] : '',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (table.hasMore)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
              child: Text(
                'Showing the first ${table.shownRowCount} rows and ${table.shownColumnCount} columns. Copy Original for the complete table.',
                style: textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _DelimitedPreviewTable {
  const _DelimitedPreviewTable({
    required this.headers,
    required this.rows,
    required this.totalRows,
    required this.totalColumns,
  });

  final List<String> headers;
  final List<List<String>> rows;
  final int totalRows;
  final int totalColumns;

  int get shownColumnCount => math.min(totalColumns, 8);
  int get shownRowCount => math.min(rows.length, 18);
  bool get hasMore =>
      totalRows > shownRowCount || totalColumns > shownColumnCount;

  static _DelimitedPreviewTable? fromText(
    String? raw, {
    required RenderPart part,
  }) {
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }
    final extension = attachmentExtension(part.attachmentName);
    final meaningfulLines = const LineSplitter()
        .convert(raw)
        .where((line) => line.trim().isNotEmpty)
        .where((line) => !line.startsWith('##'))
        .take(120)
        .toList();
    if (meaningfulLines.isEmpty) {
      return null;
    }
    final delimiter = _tableDelimiter(extension, meaningfulLines.first);
    final records = meaningfulLines
        .map((line) => _parseDelimitedRow(line, delimiter))
        .where((row) => row.any((cell) => cell.trim().isNotEmpty))
        .toList();
    return fromRecords(records, forceHeader: extension == '.vcf');
  }

  static _DelimitedPreviewTable? fromRecords(
    List<List<String>> records, {
    bool forceHeader = false,
  }) {
    if (records.isEmpty) {
      return null;
    }
    final first = records.first
        .map((cell) => cell.replaceFirst(RegExp(r'^#'), '').trim())
        .toList();
    final firstIsHeader =
        forceHeader ||
        first.any((cell) => RegExp(r'[A-Za-z_]').hasMatch(cell)) &&
            records.length > 1;
    final headers = firstIsHeader
        ? first
        : [
            for (var index = 0; index < records.first.length; index++)
              'Column ${index + 1}',
          ];
    final rows = firstIsHeader ? records.skip(1).toList() : records;
    final totalColumns = math.max(
      headers.length,
      rows.fold<int>(0, (maxColumns, row) => math.max(maxColumns, row.length)),
    );
    if (totalColumns == 0 || rows.isEmpty && !firstIsHeader) {
      return null;
    }
    final normalizedHeaders = [
      for (var index = 0; index < totalColumns; index++)
        index < headers.length && headers[index].trim().isNotEmpty
            ? headers[index].trim()
            : 'Column ${index + 1}',
    ];
    return _DelimitedPreviewTable(
      headers: normalizedHeaders,
      rows: rows.map((row) => row.map((cell) => cell.trim()).toList()).toList(),
      totalRows: rows.length,
      totalColumns: totalColumns,
    );
  }

  static String _tableDelimiter(String extension, String firstLine) {
    if (extension == '.csv') {
      return ',';
    }
    if (firstLine.contains('\t')) {
      return '\t';
    }
    if (firstLine.contains(',')) {
      return ',';
    }
    return '\t';
  }

  static List<String> _parseDelimitedRow(String line, String delimiter) {
    if (delimiter != ',') {
      return line.split(delimiter);
    }
    final cells = <String>[];
    final buffer = StringBuffer();
    var inQuotes = false;
    for (var index = 0; index < line.length; index++) {
      final char = line[index];
      if (char == '"') {
        if (inQuotes && index + 1 < line.length && line[index + 1] == '"') {
          buffer.write('"');
          index += 1;
        } else {
          inQuotes = !inQuotes;
        }
      } else if (char == ',' && !inQuotes) {
        cells.add(buffer.toString());
        buffer.clear();
      } else {
        buffer.write(char);
      }
    }
    cells.add(buffer.toString());
    return cells;
  }
}

bool _isSpreadsheetPreview(RenderPart part) {
  final extension = attachmentExtension(part.attachmentName);
  return extension == '.xlsx' || extension == '.xlsm';
}

class _InlineSpreadsheetPreview extends StatelessWidget {
  const _InlineSpreadsheetPreview({required this.file});

  final File file;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_DelimitedPreviewTable?>(
      future: _loadSpreadsheetPreview(file),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.only(top: 10),
            child: LinearProgressIndicator(),
          );
        }
        final table = snapshot.data;
        if (table == null) {
          return const _AttachmentPreviewMessage(
            message:
                'Spreadsheet table preview was not readable locally. The original spreadsheet is preserved.',
          );
        }
        return _TablePreviewCard(table: table);
      },
    );
  }
}

Future<_DelimitedPreviewTable?> _loadSpreadsheetPreview(File file) async {
  if (!await file.exists()) {
    return null;
  }
  final bytes = await file.readAsBytes();
  final entries = _zipEntryMap(bytes);
  if (entries.isEmpty) {
    return null;
  }
  final sharedStringsXml = _zipTextEntry(
    bytes,
    entries['xl/sharedStrings.xml'],
  );
  final sharedStrings = _parseSharedStrings(sharedStringsXml);
  final sheetEntry =
      entries.keys
          .where(
            (name) => RegExp(r'^xl/worksheets/sheet\d+\.xml$').hasMatch(name),
          )
          .toList()
        ..sort();
  if (sheetEntry.isEmpty) {
    return null;
  }
  final sheetXml = _zipTextEntry(bytes, entries[sheetEntry.first]);
  if (sheetXml == null) {
    return null;
  }
  final rows = _parseWorksheetRows(sheetXml, sharedStrings);
  return _DelimitedPreviewTable.fromRecords(rows);
}

class _ZipPreviewEntry {
  const _ZipPreviewEntry({
    required this.name,
    required this.method,
    required this.compressedSize,
    required this.uncompressedSize,
    required this.localHeaderOffset,
  });

  final String name;
  final int method;
  final int compressedSize;
  final int uncompressedSize;
  final int localHeaderOffset;
}

Map<String, _ZipPreviewEntry> _zipEntryMap(Uint8List bytes) {
  if (bytes.length < 22) {
    return const {};
  }
  final data = ByteData.sublistView(bytes);
  var eocd = -1;
  for (
    var offset = bytes.length - 22;
    offset >= math.max(0, bytes.length - 1024 * 1024);
    offset--
  ) {
    if (data.getUint32(offset, Endian.little) == 0x06054b50) {
      eocd = offset;
      break;
    }
  }
  if (eocd < 0 || eocd + 22 > bytes.length) {
    return const {};
  }
  final centralDirectorySize = data.getUint32(eocd + 12, Endian.little);
  final centralDirectoryOffset = data.getUint32(eocd + 16, Endian.little);
  if (centralDirectoryOffset + centralDirectorySize > bytes.length) {
    return const {};
  }
  final entries = <String, _ZipPreviewEntry>{};
  var offset = centralDirectoryOffset;
  final end = centralDirectoryOffset + centralDirectorySize;
  while (offset + 46 <= end &&
      offset + 46 <= bytes.length &&
      data.getUint32(offset, Endian.little) == 0x02014b50) {
    final method = data.getUint16(offset + 10, Endian.little);
    final compressedSize = data.getUint32(offset + 20, Endian.little);
    final uncompressedSize = data.getUint32(offset + 24, Endian.little);
    final nameLength = data.getUint16(offset + 28, Endian.little);
    final extraLength = data.getUint16(offset + 30, Endian.little);
    final commentLength = data.getUint16(offset + 32, Endian.little);
    final localHeaderOffset = data.getUint32(offset + 42, Endian.little);
    final nameStart = offset + 46;
    final nameEnd = nameStart + nameLength;
    if (nameEnd > bytes.length) {
      break;
    }
    final name = utf8.decode(
      bytes.sublist(nameStart, nameEnd),
      allowMalformed: true,
    );
    if (name.isNotEmpty && !name.endsWith('/')) {
      entries[name] = _ZipPreviewEntry(
        name: name,
        method: method,
        compressedSize: compressedSize,
        uncompressedSize: uncompressedSize,
        localHeaderOffset: localHeaderOffset,
      );
    }
    offset = nameEnd + extraLength + commentLength;
  }
  return entries;
}

String? _zipTextEntry(Uint8List zipBytes, _ZipPreviewEntry? entry) {
  final bytes = _zipEntryBytes(zipBytes, entry);
  if (bytes == null) {
    return null;
  }
  return utf8.decode(bytes, allowMalformed: true);
}

List<int>? _zipEntryBytes(Uint8List zipBytes, _ZipPreviewEntry? entry) {
  if (entry == null ||
      entry.localHeaderOffset < 0 ||
      entry.localHeaderOffset + 30 > zipBytes.length) {
    return null;
  }
  final data = ByteData.sublistView(zipBytes);
  final offset = entry.localHeaderOffset;
  if (data.getUint32(offset, Endian.little) != 0x04034b50) {
    return null;
  }
  final nameLength = data.getUint16(offset + 26, Endian.little);
  final extraLength = data.getUint16(offset + 28, Endian.little);
  final start = offset + 30 + nameLength + extraLength;
  final end = start + entry.compressedSize;
  if (start < 0 || end > zipBytes.length || end < start) {
    return null;
  }
  final compressed = zipBytes.sublist(start, end);
  try {
    if (entry.method == 0) {
      return compressed;
    }
    if (entry.method == 8) {
      final inflated = ZLibDecoder(raw: true).convert(compressed);
      if (entry.uncompressedSize > 0 &&
          inflated.length > entry.uncompressedSize + 1024) {
        return null;
      }
      return inflated;
    }
  } catch (_) {
    return null;
  }
  return null;
}

List<String> _parseSharedStrings(String? xml) {
  if (xml == null || xml.isEmpty) {
    return const [];
  }
  final strings = <String>[];
  for (final match in RegExp(
    r'<si[^>]*>(.*?)</si>',
    dotAll: true,
  ).allMatches(xml)) {
    final itemXml = match.group(1) ?? '';
    final text = RegExp(r'<t[^>]*>(.*?)</t>', dotAll: true)
        .allMatches(itemXml)
        .map((textMatch) => _xmlText(textMatch.group(1) ?? ''))
        .join();
    strings.add(text);
  }
  return strings;
}

List<List<String>> _parseWorksheetRows(String xml, List<String> sharedStrings) {
  final rows = <List<String>>[];
  for (final rowMatch in RegExp(
    r'<row[^>]*>(.*?)</row>',
    dotAll: true,
  ).allMatches(xml).take(40)) {
    final rowXml = rowMatch.group(1) ?? '';
    final valuesByColumn = <int, String>{};
    var sequentialColumn = 0;
    for (final cellMatch in RegExp(
      r'<c\b([^>]*)>(.*?)</c>',
      dotAll: true,
    ).allMatches(rowXml)) {
      final attrs = cellMatch.group(1) ?? '';
      final cellXml = cellMatch.group(2) ?? '';
      final ref = RegExp(r'\br="([A-Z]+)\d+"').firstMatch(attrs)?.group(1);
      final column = ref == null ? sequentialColumn : _columnIndex(ref);
      sequentialColumn = column + 1;
      final type = RegExp(r'\bt="([^"]+)"').firstMatch(attrs)?.group(1);
      final rawValue =
          RegExp(
            r'<v[^>]*>(.*?)</v>',
            dotAll: true,
          ).firstMatch(cellXml)?.group(1) ??
          RegExp(
            r'<t[^>]*>(.*?)</t>',
            dotAll: true,
          ).firstMatch(cellXml)?.group(1) ??
          '';
      var value = _xmlText(rawValue);
      if (type == 's') {
        final index = int.tryParse(value);
        if (index != null && index >= 0 && index < sharedStrings.length) {
          value = sharedStrings[index];
        }
      }
      valuesByColumn[column] = value;
    }
    if (valuesByColumn.isNotEmpty) {
      final maxColumn = valuesByColumn.keys.reduce(math.max);
      rows.add([
        for (var column = 0; column <= maxColumn; column++)
          valuesByColumn[column] ?? '',
      ]);
    }
  }
  return rows;
}

int _columnIndex(String letters) {
  var value = 0;
  for (final codeUnit in letters.codeUnits) {
    value = value * 26 + (codeUnit - 64);
  }
  return math.max(0, value - 1);
}

String _xmlText(String value) {
  return value
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&amp;', '&')
      .replaceAll('&quot;', '"')
      .replaceAll('&apos;', "'")
      .trim();
}

class _InlineSequencePreview extends StatelessWidget {
  const _InlineSequencePreview({
    required this.service,
    required this.record,
    required this.part,
  });

  final BackupService service;
  final BackupRecord record;
  final RenderPart part;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: service.loadAttachmentTextPreview(record: record, part: part),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.only(top: 10),
            child: LinearProgressIndicator(),
          );
        }
        final preview = _SequencePreview.fromText(snapshot.data);
        if (preview == null) {
          return const _AttachmentPreviewMessage(
            message: 'No sequence record was readable in this attachment.',
          );
        }
        return _SequencePreviewCard(preview: preview);
      },
    );
  }
}

class _SequencePreviewCard extends StatelessWidget {
  const _SequencePreviewCard({required this.preview});

  final _SequencePreview preview;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final shown = preview.sequence.length > 360
        ? preview.sequence.substring(0, 360)
        : preview.sequence;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(6),
        color: colors.surface,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Icon(Icons.biotech_outlined, color: colors.primary, size: 18),
              Text(
                preview.title,
                style: textTheme.labelLarge?.copyWith(color: colors.onSurface),
              ),
              _StatusPill(
                label: '${preview.length} bases',
                color: colors.primary,
              ),
              _StatusPill(
                label: 'GC ${preview.gcPercent.toStringAsFixed(1)}%',
                color: _nihSuccess,
              ),
              if (preview.recordCount > 1)
                _StatusPill(
                  label: '${preview.recordCount} records',
                  color: colors.secondary,
                ),
            ],
          ),
          if (preview.description.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              preview.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 2,
            runSpacing: 2,
            children: [
              for (final base in shown.characters)
                _BaseTile(base: base.toUpperCase()),
            ],
          ),
          if (preview.sequence.length > shown.length) ...[
            const SizedBox(height: 8),
            Text(
              'Showing the first ${shown.length} bases. Copy Original for the full sequence.',
              style: textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _BaseTile extends StatelessWidget {
  const _BaseTile({required this.base});

  final String base;

  @override
  Widget build(BuildContext context) {
    final color = _baseColor(base, Theme.of(context).colorScheme);
    return Container(
      width: 15,
      height: 20,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(3),
        border: Border.all(color: color.withValues(alpha: 0.30)),
      ),
      child: Text(
        base,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: _strongTone(color),
          fontWeight: FontWeight.w800,
          fontFamily: 'monospace',
        ),
      ),
    );
  }
}

Color _baseColor(String base, ColorScheme colors) {
  return switch (base) {
    'A' => _nihSuccess,
    'C' => colors.primary,
    'G' => _nihWarning,
    'T' => colors.error,
    'U' => colors.tertiary,
    _ => colors.onSurfaceVariant,
  };
}

class _SequencePreview {
  const _SequencePreview({
    required this.title,
    required this.description,
    required this.sequence,
    required this.recordCount,
  });

  final String title;
  final String description;
  final String sequence;
  final int recordCount;

  int get length => sequence.length;
  double get gcPercent {
    final gc = RegExp('[GC]', caseSensitive: false).allMatches(sequence).length;
    final acgt = RegExp(
      '[ACGT]',
      caseSensitive: false,
    ).allMatches(sequence).length;
    return acgt == 0 ? 0 : (gc / acgt) * 100;
  }

  static _SequencePreview? fromText(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }
    final lines = const LineSplitter().convert(raw);
    if (lines.isEmpty) {
      return null;
    }
    final trimmedFirst = lines.first.trim();
    if (trimmedFirst.startsWith('>')) {
      final records = lines.where((line) => line.trim().startsWith('>')).length;
      final title = trimmedFirst.substring(1).trim();
      final buffer = StringBuffer();
      for (final line in lines.skip(1)) {
        if (line.trim().startsWith('>')) {
          break;
        }
        buffer.write(line.trim());
      }
      final sequence = _cleanSequence(buffer.toString());
      return sequence.isEmpty
          ? null
          : _SequencePreview(
              title: 'FASTA sequence',
              description: title,
              sequence: sequence,
              recordCount: math.max(records, 1),
            );
    }
    if (trimmedFirst.startsWith('@') && lines.length >= 2) {
      final sequence = _cleanSequence(lines[1]);
      return sequence.isEmpty
          ? null
          : _SequencePreview(
              title: 'FASTQ sequence',
              description: trimmedFirst.substring(1).trim(),
              sequence: sequence,
              recordCount: 1,
            );
    }
    final originIndex = lines.indexWhere(
      (line) => line.trimLeft().toUpperCase().startsWith('ORIGIN'),
    );
    if (originIndex >= 0) {
      final sequence = _cleanSequence(lines.skip(originIndex + 1).join());
      final locus = lines.firstWhere(
        (line) => line.trimLeft().toUpperCase().startsWith('LOCUS'),
        orElse: () => '',
      );
      return sequence.isEmpty
          ? null
          : _SequencePreview(
              title: 'GenBank sequence',
              description: locus.trim(),
              sequence: sequence,
              recordCount: 1,
            );
    }
    final sequence = _cleanSequence(raw);
    if (sequence.length < 12) {
      return null;
    }
    return _SequencePreview(
      title: 'Sequence preview',
      description: '',
      sequence: sequence,
      recordCount: 1,
    );
  }

  static String _cleanSequence(String value) {
    return value.toUpperCase().replaceAll(RegExp(r'[^ACGTUNRYKMSWBDHV]'), '');
  }
}

class _InlineSangerTracePreview extends StatelessWidget {
  const _InlineSangerTracePreview({
    required this.service,
    required this.record,
    required this.part,
  });

  final BackupService service;
  final BackupRecord record;
  final RenderPart part;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List?>(
      future: service.loadAttachmentBytesPreview(record: record, part: part),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.only(top: 10),
            child: LinearProgressIndicator(),
          );
        }
        final preview = SangerTracePreview.fromBytes(snapshot.data);
        if (preview == null) {
          return _InlineStructuredPreview(
            service: service,
            record: record,
            part: part,
          );
        }
        return _SangerTracePreviewCard(preview: preview);
      },
    );
  }
}

class _SangerTracePreviewCard extends StatelessWidget {
  const _SangerTracePreviewCard({required this.preview});

  final SangerTracePreview preview;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Icon(Icons.show_chart_outlined, color: colors.primary, size: 18),
              Text(preview.title, style: textTheme.labelLarge),
              _StatusPill(
                label: '${preview.baseCount} bases',
                color: colors.primary,
              ),
              _StatusPill(
                label: '${preview.channels.length} channels',
                color: _nihSuccess,
              ),
              if (preview.abifVersion != null)
                _StatusPill(
                  label: 'ABIF ${preview.abifVersion}',
                  color: colors.secondary,
                ),
              if (preview.synthetic)
                _StatusPill(label: 'marker preview', color: _nihWarning),
            ],
          ),
          if (preview.sampleName.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              preview.sampleName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 10),
          SizedBox(
            height: 260,
            width: double.infinity,
            child: CustomPaint(
              painter: _SangerTracePainter(preview: preview, colors: colors),
            ),
          ),
          if (preview.synthetic) ...[
            const SizedBox(height: 8),
            Text(
              'This file has an ABIF marker but no readable base-call directory in the preview window. BenchVault drew a labeled trace preview and preserved the original file for a trace viewer.',
              style: textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SangerTracePainter extends CustomPainter {
  const _SangerTracePainter({required this.preview, required this.colors});

  final SangerTracePreview preview;
  final ColorScheme colors;

  @override
  void paint(Canvas canvas, Size size) {
    final traceLength = preview.traceLength;
    if (traceLength <= 1 || preview.channels.isEmpty) {
      return;
    }
    final plot = Rect.fromLTWH(
      34,
      10,
      math.max(1, size.width - 46),
      math.max(1, size.height - 48),
    );
    final gridPaint = Paint()
      ..color = colors.outlineVariant.withValues(alpha: 0.55)
      ..strokeWidth = 1;
    for (var line = 0; line <= 4; line++) {
      final y = plot.top + plot.height * line / 4;
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), gridPaint);
    }
    canvas.drawLine(
      Offset(plot.left, plot.bottom),
      Offset(plot.right, plot.bottom),
      Paint()
        ..color = colors.onSurfaceVariant.withValues(alpha: 0.45)
        ..strokeWidth = 1.2,
    );

    final maxValue = preview.channels.fold<int>(
      1,
      (maxValue, channel) =>
          math.max(maxValue, channel.values.fold<int>(0, math.max)),
    );
    double xForPosition(int position) {
      final clamped = position.clamp(0, traceLength - 1).toDouble();
      return plot.left + clamped * plot.width / (traceLength - 1);
    }

    for (final channel in preview.channels) {
      if (channel.values.isEmpty) {
        continue;
      }
      final paint = Paint()
        ..color = _baseColor(channel.base, colors).withValues(alpha: 0.78)
        ..strokeWidth = 1.8
        ..style = PaintingStyle.stroke;
      final path = Path();
      for (var index = 0; index < channel.values.length; index++) {
        final x = xForPosition(index);
        final y = plot.bottom - channel.values[index] * plot.height / maxValue;
        if (index == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(path, paint);
    }

    final calls = preview.baseCalls.take(80).toList();
    for (final call in calls) {
      final x = xForPosition(call.position);
      if (x < plot.left || x > plot.right) {
        continue;
      }
      canvas.drawLine(
        Offset(x, plot.bottom),
        Offset(x, plot.bottom + 5),
        gridPaint,
      );
      final textPainter = TextPainter(
        text: TextSpan(
          text: call.base,
          style: TextStyle(
            color: _strongTone(_baseColor(call.base, colors)),
            fontSize: 11,
            fontWeight: FontWeight.w800,
            fontFamily: 'monospace',
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      textPainter.paint(
        canvas,
        Offset(x - textPainter.width / 2, plot.bottom + 8),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SangerTracePainter oldDelegate) {
    return oldDelegate.preview != preview || oldDelegate.colors != colors;
  }
}

class _InlineChemistryPreview extends StatelessWidget {
  const _InlineChemistryPreview({
    required this.service,
    required this.record,
    required this.part,
  });

  final BackupService service;
  final BackupRecord record;
  final RenderPart part;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: service.loadAttachmentTextPreview(record: record, part: part),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.only(top: 10),
            child: LinearProgressIndicator(),
          );
        }
        final sketch = _MoleculeSketch.fromMolText(snapshot.data);
        if (sketch == null) {
          return _InlineStructuredPreview(
            service: service,
            record: record,
            part: part,
          );
        }
        return _MoleculePreviewCard(sketch: sketch);
      },
    );
  }
}

class _MoleculePreviewCard extends StatelessWidget {
  const _MoleculePreviewCard({required this.sketch});

  final _MoleculeSketch sketch;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Icon(Icons.hub_outlined, size: 18, color: colors.primary),
              Text(
                'Molecule sketch',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              _StatusPill(
                label: '${sketch.atoms.length} atoms',
                color: colors.primary,
              ),
              _StatusPill(
                label: '${sketch.bonds.length} bonds',
                color: _nihSuccess,
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 240,
            width: double.infinity,
            child: CustomPaint(
              painter: _MoleculePainter(sketch: sketch, colors: colors),
            ),
          ),
        ],
      ),
    );
  }
}

class _MoleculeSketch {
  const _MoleculeSketch({required this.atoms, required this.bonds});

  final List<_MoleculeAtom> atoms;
  final List<_MoleculeBond> bonds;

  static _MoleculeSketch? fromMolText(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }
    final lines = const LineSplitter().convert(raw);
    var countsIndex = -1;
    var atomCount = 0;
    var bondCount = 0;
    for (var index = 0; index < math.min(lines.length, 20); index++) {
      final pieces = lines[index].trim().split(RegExp(r'\s+'));
      if (pieces.length < 2) {
        continue;
      }
      final atoms = int.tryParse(pieces[0]);
      final bonds = int.tryParse(pieces[1]);
      if (atoms != null && bonds != null && atoms > 0) {
        countsIndex = index;
        atomCount = atoms;
        bondCount = bonds;
        break;
      }
    }
    if (countsIndex < 0 || countsIndex + atomCount >= lines.length) {
      return null;
    }
    final atoms = <_MoleculeAtom>[];
    for (var index = 0; index < atomCount; index++) {
      final pieces = lines[countsIndex + 1 + index].trim().split(
        RegExp(r'\s+'),
      );
      if (pieces.length < 4) {
        return null;
      }
      final x = double.tryParse(pieces[0]);
      final y = double.tryParse(pieces[1]);
      final symbol = pieces[3].replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
      if (x == null || y == null || symbol.isEmpty) {
        return null;
      }
      atoms.add(_MoleculeAtom(x: x, y: y, symbol: symbol));
    }
    final bonds = <_MoleculeBond>[];
    for (var index = 0; index < bondCount; index++) {
      final lineIndex = countsIndex + 1 + atomCount + index;
      if (lineIndex >= lines.length) {
        break;
      }
      final pieces = lines[lineIndex].trim().split(RegExp(r'\s+'));
      if (pieces.length < 3) {
        continue;
      }
      final start = int.tryParse(pieces[0]);
      final end = int.tryParse(pieces[1]);
      final order = int.tryParse(pieces[2]) ?? 1;
      if (start != null &&
          end != null &&
          start >= 1 &&
          end >= 1 &&
          start <= atoms.length &&
          end <= atoms.length) {
        bonds.add(_MoleculeBond(start: start - 1, end: end - 1, order: order));
      }
    }
    return _MoleculeSketch(atoms: atoms, bonds: bonds);
  }
}

class _MoleculeAtom {
  const _MoleculeAtom({required this.x, required this.y, required this.symbol});

  final double x;
  final double y;
  final String symbol;
}

class _MoleculeBond {
  const _MoleculeBond({
    required this.start,
    required this.end,
    required this.order,
  });

  final int start;
  final int end;
  final int order;
}

class _MoleculePainter extends CustomPainter {
  const _MoleculePainter({required this.sketch, required this.colors});

  final _MoleculeSketch sketch;
  final ColorScheme colors;

  @override
  void paint(Canvas canvas, Size size) {
    if (sketch.atoms.isEmpty) {
      return;
    }
    final minX = sketch.atoms.map((atom) => atom.x).reduce(math.min);
    final maxX = sketch.atoms.map((atom) => atom.x).reduce(math.max);
    final minY = sketch.atoms.map((atom) => atom.y).reduce(math.min);
    final maxY = sketch.atoms.map((atom) => atom.y).reduce(math.max);
    final width = math.max(maxX - minX, 1);
    final height = math.max(maxY - minY, 1);
    final scale = math.min(
      (size.width - 40) / width,
      (size.height - 40) / height,
    );
    final center = Offset(size.width / 2, size.height / 2);
    Offset point(_MoleculeAtom atom) {
      final x = (atom.x - minX - width / 2) * scale + center.dx;
      final y = -(atom.y - minY - height / 2) * scale + center.dy;
      return Offset(x, y);
    }

    final bondPaint = Paint()
      ..color = colors.onSurface.withValues(alpha: 0.72)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (final bond in sketch.bonds) {
      final a = point(sketch.atoms[bond.start]);
      final b = point(sketch.atoms[bond.end]);
      if (bond.order <= 1) {
        canvas.drawLine(a, b, bondPaint);
      } else {
        final delta = b - a;
        final length = delta.distance == 0 ? 1 : delta.distance;
        final normal = Offset(-delta.dy / length, delta.dx / length) * 3;
        canvas.drawLine(a + normal, b + normal, bondPaint);
        canvas.drawLine(a - normal, b - normal, bondPaint);
      }
    }

    for (final atom in sketch.atoms) {
      final position = point(atom);
      final elementColor = _elementColor(atom.symbol, colors);
      canvas.drawCircle(
        position,
        14,
        Paint()..color = elementColor.withValues(alpha: 0.16),
      );
      canvas.drawCircle(
        position,
        14,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = elementColor.withValues(alpha: 0.78),
      );
      final textPainter = TextPainter(
        text: TextSpan(
          text: atom.symbol,
          style: TextStyle(
            color: _strongTone(elementColor),
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      textPainter.paint(
        canvas,
        position - Offset(textPainter.width / 2, textPainter.height / 2),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MoleculePainter oldDelegate) {
    return oldDelegate.sketch != sketch || oldDelegate.colors != colors;
  }
}

Color _elementColor(String symbol, ColorScheme colors) {
  return switch (symbol.toUpperCase()) {
    'C' => colors.onSurfaceVariant,
    'N' => colors.primary,
    'O' => colors.error,
    'S' => _nihWarning,
    'P' => colors.tertiary,
    'CL' => _nihSuccess,
    'F' => _nihSuccess,
    _ => colors.secondary,
  };
}

class _InlineJupyterPreview extends StatelessWidget {
  const _InlineJupyterPreview({
    required this.service,
    required this.record,
    required this.part,
  });

  final BackupService service;
  final BackupRecord record;
  final RenderPart part;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: service.loadAttachmentTextPreview(record: record, part: part),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.only(top: 10),
            child: LinearProgressIndicator(),
          );
        }
        final preview = _JupyterPreview.fromJsonText(snapshot.data);
        if (preview == null) {
          return const _AttachmentPreviewMessage(
            message:
                'Jupyter notebook file could not be parsed locally. Copy Original to inspect it in Jupyter or a compatible viewer.',
          );
        }
        return _JupyterPreviewCard(preview: preview);
      },
    );
  }
}

class _JupyterPreviewCard extends StatelessWidget {
  const _JupyterPreviewCard({required this.preview});

  final _JupyterPreview preview;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      constraints: const BoxConstraints(maxHeight: 340),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Icon(
                  Icons.data_object_outlined,
                  color: colors.primary,
                  size: 18,
                ),
                Text('Notebook preview', style: textTheme.labelLarge),
                _StatusPill(label: preview.language, color: colors.primary),
                _StatusPill(
                  label: '${preview.markdownCells} markdown',
                  color: _nihSuccess,
                ),
                _StatusPill(
                  label: '${preview.codeCells} code',
                  color: _nihWarning,
                ),
              ],
            ),
            if (preview.title.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                preview.title,
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
            const SizedBox(height: 10),
            for (final cell in preview.cells.take(6)) ...[
              _NotebookCellPreview(cell: cell),
              const SizedBox(height: 8),
            ],
            if (preview.cells.length > 6)
              Text(
                'Showing the first 6 cells. Copy Original for the complete notebook.',
                style: textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _NotebookCellPreview extends StatelessWidget {
  const _NotebookCellPreview({required this.cell});

  final _JupyterCellPreview cell;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isCode = cell.type == 'code';
    return DecoratedBox(
      decoration: BoxDecoration(
        color: isCode
            ? colors.surfaceContainerHighest.withValues(alpha: 0.36)
            : colors.primaryContainer.withValues(alpha: 0.26),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _StatusPill(
              label: isCode ? 'code cell' : 'markdown cell',
              color: isCode ? _nihWarning : colors.primary,
            ),
            const SizedBox(height: 6),
            Text(
              cell.source,
              maxLines: isCode ? 6 : 4,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontFamily: isCode ? 'monospace' : null,
                fontWeight: !isCode && cell.source.startsWith('#')
                    ? FontWeight.w800
                    : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _JupyterPreview {
  const _JupyterPreview({
    required this.language,
    required this.title,
    required this.markdownCells,
    required this.codeCells,
    required this.cells,
  });

  final String language;
  final String title;
  final int markdownCells;
  final int codeCells;
  final List<_JupyterCellPreview> cells;

  static _JupyterPreview? fromJsonText(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      return null;
    }
    if (decoded is! Map<String, Object?>) {
      return null;
    }
    final cells = (decoded['cells'] as List<Object?>? ?? const []);
    var markdownCells = 0;
    var codeCells = 0;
    var title = '';
    final previews = <_JupyterCellPreview>[];
    for (final cell in cells.whereType<Map<String, Object?>>()) {
      final sourceText = _cellSourceText(cell['source']);
      final cellType = cell['cell_type'];
      if (cellType == 'markdown') {
        markdownCells += 1;
        title = title.isEmpty ? _firstMarkdownHeading(sourceText) ?? '' : title;
        previews.add(
          _JupyterCellPreview(
            type: 'markdown',
            source: sourceText.trim().isEmpty
                ? '(empty markdown cell)'
                : sourceText.trim(),
          ),
        );
      } else if (cellType == 'code') {
        codeCells += 1;
        previews.add(
          _JupyterCellPreview(
            type: 'code',
            source: sourceText.trim().isEmpty
                ? '(empty code cell)'
                : sourceText.trim(),
          ),
        );
      }
    }
    final language = _notebookLanguage(decoded);
    return _JupyterPreview(
      language: language,
      title: title,
      markdownCells: markdownCells,
      codeCells: codeCells,
      cells: previews,
    );
  }

  static String _cellSourceText(Object? source) {
    if (source is String) {
      return source;
    }
    if (source is List<Object?>) {
      return source.map((line) => line?.toString() ?? '').join();
    }
    return '';
  }

  static String? _firstMarkdownHeading(String sourceText) {
    for (final line in const LineSplitter().convert(sourceText)) {
      final trimmed = line.trimLeft();
      if (trimmed.startsWith('#')) {
        final title = trimmed.replaceFirst(RegExp(r'^#+\s*'), '').trim();
        if (title.isNotEmpty) {
          return title;
        }
      }
    }
    return null;
  }

  static String _notebookLanguage(Map<String, Object?> notebook) {
    final metadata = notebook['metadata'];
    if (metadata is Map<String, Object?>) {
      final languageInfo = metadata['language_info'];
      if (languageInfo is Map<String, Object?>) {
        final name = languageInfo['name'];
        if (name is String && name.trim().isNotEmpty) {
          return name;
        }
      }
      final kernelSpec = metadata['kernelspec'];
      if (kernelSpec is Map<String, Object?>) {
        final language = kernelSpec['language'];
        if (language is String && language.trim().isNotEmpty) {
          return language;
        }
      }
    }
    return 'unknown';
  }
}

class _JupyterCellPreview {
  const _JupyterCellPreview({required this.type, required this.source});

  final String type;
  final String source;
}

class _AttachmentTextBox extends StatelessWidget {
  const _AttachmentTextBox({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(10),
      constraints: const BoxConstraints(maxHeight: 260),
      decoration: BoxDecoration(
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(6),
        color: colors.surfaceContainerHighest.withValues(alpha: 0.32),
      ),
      child: SingleChildScrollView(
        child: SelectableText(
          text,
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(fontFamily: 'monospace'),
        ),
      ),
    );
  }
}

class _AttachmentPreviewHint extends StatelessWidget {
  const _AttachmentPreviewHint({required this.support});

  final AttachmentFormatSupport support;

  @override
  Widget build(BuildContext context) {
    final message = support.labArchivesDirectView
        ? '${support.labArchivesSupport} ${support.benchvaultSupport}'
        : support.benchvaultSupport;
    return _AttachmentPreviewMessage(message: message);
  }
}

class _AttachmentPreviewMessage extends StatelessWidget {
  const _AttachmentPreviewMessage({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(message, style: Theme.of(context).textTheme.bodySmall),
    );
  }
}

class _CommentList extends StatelessWidget {
  const _CommentList({required this.comments});

  final List<RenderComment> comments;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: colors.primary, width: 3)),
        color: colors.primaryContainer.withValues(alpha: 0.28),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.comment_outlined, size: 16, color: colors.primary),
                const SizedBox(width: 6),
                Text(
                  comments.length == 1 ? 'Comment' : 'Comments',
                  style: textTheme.labelMedium?.copyWith(color: colors.primary),
                ),
              ],
            ),
            const SizedBox(height: 6),
            for (final comment in comments) ...[
              SelectableText(
                comment.text.isEmpty ? '(empty comment)' : comment.text,
                style: textTheme.bodySmall,
              ),
              if (comment.createdAt.isNotEmpty || comment.author != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    [
                      if (comment.author != null) comment.author!,
                      if (comment.createdAt.isNotEmpty) comment.createdAt,
                    ].join(' · '),
                    style: textTheme.labelSmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              if (comment != comments.last) const SizedBox(height: 8),
            ],
          ],
        ),
      ),
    );
  }
}

class _PaneHeader extends StatelessWidget {
  const _PaneHeader({required this.icon, required this.title, this.trailing});

  final IconData icon;
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            _nihMist.withValues(alpha: 0.72),
            colors.surface.withValues(alpha: 0.96),
          ],
        ),
        border: Border(bottom: BorderSide(color: colors.outlineVariant)),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(_panelRadius),
              border: Border.all(color: colors.primary.withValues(alpha: 0.18)),
              boxShadow: _surfaceShadow(alpha: 0.035, dy: 2),
            ),
            child: Icon(icon, size: 17, color: colors.primary),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: _nihBlueDark,
                fontWeight: FontWeight.w700,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: colors.primaryContainer.withValues(alpha: 0.42),
                borderRadius: BorderRadius.circular(_panelRadius),
                border: Border.all(
                  color: colors.primary.withValues(alpha: 0.14),
                ),
              ),
              child: Icon(icon, size: 28, color: colors.primary),
            ),
            const SizedBox(height: 14),
            Text(
              text,
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

Future<String?> _chooseDirectoryPath(
  String initialDirectory, {
  String prompt = 'Choose backup folder',
}) async {
  final initial = initialDirectory.trim();
  if (Platform.isIOS) {
    final selected = initial.isNotEmpty
        ? initial
        : Directory.current.absolute.path;
    if (!isAbsoluteBackupRootPath(selected)) {
      throw UnsupportedError(
        'iPad backup storage must use the app sandbox folder in this build.',
      );
    }
    await Directory(selected).create(recursive: true);
    return selected;
  }
  if (Platform.isMacOS) {
    try {
      final selected = await _nativeFolderPickerChannel.invokeMethod<String>(
        'chooseDirectory',
        {'initialDirectory': initial, 'prompt': prompt},
      );
      final cleanSelected = selected?.trim();
      return cleanSelected == null || cleanSelected.isEmpty
          ? null
          : cleanSelected;
    } on MissingPluginException {
      // Older developer builds fall back to AppleScript.
    } on PlatformException catch (error) {
      throw UnsupportedError(error.message ?? error.code);
    }
    final defaultClause = Directory(initial).existsSync()
        ? ' default location POSIX file "${_escapeAppleScript(initial)}"'
        : '';
    final script =
        'set chosenFolder to choose folder with prompt "${_escapeAppleScript(prompt)}"$defaultClause\n'
        'POSIX path of chosenFolder';
    final result = await Process.run('osascript', ['-e', script]);
    if (result.exitCode == 0) {
      final selected = '${result.stdout}'.trim();
      return selected.isEmpty ? null : selected;
    }
  }
  if (Platform.isWindows) {
    const outputEncoding =
        '[Console]::OutputEncoding = [System.Text.Encoding]::UTF8;';
    final initialPath = _escapePowerShellSingleQuoted(initial);
    final script = [
      outputEncoding,
      'Add-Type -AssemblyName System.Windows.Forms;',
      r'$dialog = New-Object System.Windows.Forms.FolderBrowserDialog;',
      "\$dialog.Description = '${_escapePowerShellSingleQuoted(prompt)}';",
      r'$dialog.ShowNewFolderButton = $true;',
      "\$initial = '$initialPath';",
      r'if ([System.IO.Directory]::Exists($initial)) { $dialog.SelectedPath = $initial; }',
      r'if ($dialog.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) { Write-Output $dialog.SelectedPath; }',
    ].join(' ');
    final result = await Process.run('powershell.exe', [
      '-NoProfile',
      '-STA',
      '-Command',
      script,
    ]);
    if (result.exitCode == 0) {
      final selected = '${result.stdout}'.trim();
      return selected.isEmpty ? null : selected;
    }
  }
  return null;
}

String _displayError(Object error) {
  final text = '$error';
  const unsupportedPrefix = 'Unsupported operation: ';
  if (text.startsWith(unsupportedPrefix)) {
    return text.substring(unsupportedPrefix.length);
  }
  return text;
}

Future<bool> _openMailDraft({
  required String recipient,
  required String subject,
  required String body,
}) async {
  final uri = Uri(
    scheme: 'mailto',
    path: recipient.trim(),
    queryParameters: {'subject': subject, 'body': body},
  );
  try {
    if (Platform.isMacOS) {
      final result = await Process.run('open', [uri.toString()]);
      return result.exitCode == 0;
    }
    if (Platform.isWindows) {
      final result = await Process.run('rundll32', [
        'url.dll,FileProtocolHandler',
        uri.toString(),
      ]);
      return result.exitCode == 0;
    }
    if (Platform.isLinux) {
      final result = await Process.run('xdg-open', [uri.toString()]);
      return result.exitCode == 0;
    }
  } catch (_) {
    return false;
  }
  return false;
}

String _escapeAppleScript(String value) {
  return value.replaceAll(r'\', r'\\').replaceAll('"', r'\"');
}

String _escapePowerShellSingleQuoted(String value) {
  return value.replaceAll("'", "''");
}

String _formatDateTime(DateTime value) {
  final local = value.toLocal();
  final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minute = local.minute.toString().padLeft(2, '0');
  final period = local.hour < 12 ? 'AM' : 'PM';
  return '${local.month}/${local.day}/${local.year} $hour:$minute $period';
}

String _formatByteCount(int bytes) {
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit += 1;
  }
  if (unit == 0) {
    return '$bytes ${units[unit]}';
  }
  return '${value.toStringAsFixed(value >= 10 ? 1 : 2)} ${units[unit]}';
}

String _weekdayName(int weekday) {
  switch (weekday) {
    case DateTime.monday:
      return 'Monday';
    case DateTime.tuesday:
      return 'Tuesday';
    case DateTime.wednesday:
      return 'Wednesday';
    case DateTime.thursday:
      return 'Thursday';
    case DateTime.friday:
      return 'Friday';
    case DateTime.saturday:
      return 'Saturday';
    case DateTime.sunday:
      return 'Sunday';
  }
  return 'Monday';
}
