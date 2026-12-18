import 'package:bayan_core/bayan_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/app_providers.dart';
import '../widgets/bayan_ui.dart';
import 'command_palette_and_help.dart';

class CalculatorScreen extends ConsumerStatefulWidget {
  const CalculatorScreen({super.key});

  @override
  ConsumerState<CalculatorScreen> createState() => _CalculatorScreenState();
}

class _CalculatorScreenState extends ConsumerState<CalculatorScreen> {
  String _convCat = unitFactors.keys.first;
  String _convFrom = unitFactors.values.first.keys.first;
  String _convTo = unitFactors.values.first.keys.elementAt(1);
  final _convCtrl = TextEditingController(text: '1');
  String _convOut = '';
  bool _secondFn = false;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onHardwareKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onHardwareKey);
    _convCtrl.dispose();
    super.dispose();
  }

  /// Physical keyboard entry (desktop / web / tablets with keyboard).
  /// Ignored while a text field has focus, in converter mode, when another
  /// tab is showing, or when a page/sheet is open above the calculator.
  bool _onHardwareKey(KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return false;
    if (!mounted || !TickerMode.of(context)) return false;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return false;

    final kb = HardwareKeyboard.instance;
    if (kb.isControlPressed || kb.isMetaPressed || kb.isAltPressed) return false;

    final calc = ref.read(calculatorProvider);
    if (calc.mode == 'converter') return false;

    final focusCtx = FocusManager.instance.primaryFocus?.context;
    if (focusCtx != null &&
        (focusCtx.widget is EditableText ||
            focusCtx.findAncestorWidgetOfExactType<EditableText>() != null)) {
      return false;
    }

    final notifier = ref.read(calculatorProvider.notifier);
    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.backspace) {
      notifier.backspace();
      return true;
    }
    if (event is KeyRepeatEvent) return false;

    if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.numpadEnter) {
      notifier.evaluate();
      return true;
    }
    if (key == LogicalKeyboardKey.escape || key == LogicalKeyboardKey.delete) {
      notifier.clear();
      return true;
    }

    final ch = event.character;
    if (ch == null || ch.isEmpty) return false;
    if (ch == '=') {
      notifier.evaluate();
      return true;
    }

    final isProg = calc.mode == 'programmer';
    final mapped = switch (ch) {
      '*' => '×',
      '/' => '÷',
      '-' => '−',
      _ => ch,
    };

    const common = {'0', '1', '2', '3', '4', '5', '6', '7', '8', '9', '+', '−', '×', '÷', '(', ')', '^'};
    const sciOnly = {'.', '%', '!'};
    const progOnly = {'&', '|', '~'};
    final upper = mapped.toUpperCase();
    const hex = {'A', 'B', 'C', 'D', 'E', 'F'};

    String? token;
    if (common.contains(mapped)) {
      token = mapped;
    } else if (!isProg && sciOnly.contains(mapped)) {
      token = mapped;
    } else if (isProg && progOnly.contains(mapped)) {
      token = mapped;
    } else if (isProg && hex.contains(upper)) {
      token = upper;
    }
    if (token == null) return false;
    if (isProg && !_isDigitAllowed(token, calc.progBase)) return false;

    notifier.append(token);
    return true;
  }

  void _runConvert() {
    final val = double.tryParse(a2e(_convCtrl.text).replaceAll(',', '').trim());
    if (val == null) {
      setState(() => _convOut = '—');
      return;
    }
    final res = convertUnit(_convCat, val, _convFrom, _convTo);
    setState(() => _convOut = numg(res));
  }

  bool _isDigitAllowed(String label, int base) {
    const hexOnly = {'A', 'B', 'C', 'D', 'E', 'F'};
    if (hexOnly.contains(label)) return base == 16;
    final d = int.tryParse(label);
    if (d == null) return true;
    return d < base;
  }

  void _showHistorySheet(BuildContext context, bool isAr) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => Consumer(
        builder: (c, sheetRef, _) {
          final hist = sheetRef.watch(calculatorProvider).history;
          final settings = sheetRef.watch(settingsProvider);
          final theme = Theme.of(c);
          return SizedBox(
            height: MediaQuery.sizeOf(c).height * 0.55,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 12, 6),
                  child: Row(
                    children: [
                      Icon(Icons.history_outlined, color: theme.colorScheme.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isAr ? 'السجل (${hist.length})' : 'History (${hist.length})',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 17,
                          ),
                        ),
                      ),
                      if (hist.isNotEmpty)
                        TextButton.icon(
                          onPressed: () =>
                              sheetRef.read(calculatorProvider.notifier).clearHistory(),
                          icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                          label: Text(isAr ? 'مسح الكل' : 'Clear all'),
                        ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: hist.isEmpty
                      ? EmptyState(
                          icon: Icons.history_toggle_off_outlined,
                          title: isAr ? 'لا يوجد سجل بعد' : 'No history yet',
                          message: isAr
                              ? 'ستظهر هنا عملياتك الحسابية لتعيد استخدامها بلمسة.'
                              : 'Your calculations will appear here so you can reuse them.',
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                          itemCount: hist.length,
                          itemBuilder: (_, i) {
                            final (expr, res) = hist[i];
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 3),
                              child: Pressable(
                                borderRadius: BorderRadius.circular(14),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  color: theme.colorScheme.onSurface.withValues(alpha: 0.05),
                                ),
                                onTap: () {
                                  sheetRef.read(calculatorProvider.notifier).append(res);
                                  Navigator.pop(ctx);
                                },
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        settings.fmtNum(expr),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(color: theme.hintColor),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      settings.fmtNum(res),
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 16,
                                        color: theme.colorScheme.primary,
                                        fontFeatures: const [FontFeature.tabularFigures()],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final calc = ref.watch(calculatorProvider);
    final calcNotif = ref.read(calculatorProvider.notifier);
    final settings = ref.watch(settingsProvider);
    final isAr = settings.isAr;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 14,
        title: Row(
          children: [
            Flexible(
              child: Text(
                isAr ? 'بيان برو' : 'Bayan Pro',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(width: 8),
            PillButton(
              label: isAr ? 'المحاسبة' : 'Accounting',
              icon: Icons.swap_horiz_outlined,
              onTap: () => context.go('/books'),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: isAr ? 'الأوامر والبحث (Ctrl+K)' : 'Command Palette (Ctrl+K)',
            icon: const Icon(Icons.search_outlined),
            onPressed: () => showCommandPalette(context, ref),
          ),
          IconButton(
            tooltip: isAr ? 'السجل' : 'History',
            icon: const Icon(Icons.history_outlined),
            onPressed: () => _showHistorySheet(context, isAr),
          ),
          IconButton(
            tooltip: isAr ? 'شريط المراجعة' : 'Review Tape',
            icon: const Icon(Icons.receipt_long_outlined),
            onPressed: () => context.go('/calc/tape'),
          ),
          IconButton(
            tooltip: isAr ? 'الإعدادات (Ctrl+,)' : 'Settings (Ctrl+,)',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                  child: SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<String>(
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(
                          value: 'scientific',
                          icon: const Icon(Icons.functions_outlined, size: 16),
                          label: Text(isAr ? 'علمي' : 'Scientific', overflow: TextOverflow.ellipsis),
                        ),
                        ButtonSegment(
                          value: 'programmer',
                          icon: const Icon(Icons.memory_outlined, size: 16),
                          label: Text(isAr ? 'مبرمج' : 'Prog', overflow: TextOverflow.ellipsis),
                        ),
                        ButtonSegment(
                          value: 'converter',
                          icon: const Icon(Icons.straighten_outlined, size: 16),
                          label: Text(isAr ? 'محول' : 'Convert', overflow: TextOverflow.ellipsis),
                        ),
                      ],
                      selected: {calc.mode},
                      onSelectionChanged: (s) {
                        HapticFeedback.selectionClick();
                        calcNotif.setMode(s.first);
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: calc.mode == 'converter'
                        ? _buildConverter(settings)
                        : _buildCalculator(calc, calcNotif, settings),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildConverter(SettingsState settings) {
    final isAr = settings.isAr;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final units = unitFactors[_convCat]!.keys.toList();
    final rawResult = _convOut.isEmpty ? numg(convertUnit(_convCat, 1, _convFrom, _convTo)) : _convOut;

    return ListView(
      key: const ValueKey('converter'),
      padding: const EdgeInsets.all(16),
      children: [
        FadeSlideIn(
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(18, 16, 12, 16),
            decoration: BoxDecoration(
              gradient: BayanGradients.hero(cs),
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: cs.primary.withValues(alpha: 0.26),
                  blurRadius: 22,
                  offset: const Offset(0, 9),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        '${isAr ? 'النتيجة' : 'Result'} ($_convTo)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: cs.onPrimary.withValues(alpha: 0.85),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: isAr ? 'نسخ' : 'Copy',
                      icon: Icon(Icons.copy_outlined, size: 20, color: cs.onPrimary),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: rawResult));
                        showBayanSnack(context, isAr ? 'تم النسخ' : 'Copied');
                      },
                    ),
                  ],
                ),
                SelectableText(
                  settings.fmtNum(rawResult),
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: cs.onPrimary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          value: _convCat,
          decoration: InputDecoration(labelText: isAr ? 'الفئة' : 'Category'),
          items: unitFactors.keys
              .map((c) => DropdownMenuItem(value: c, child: Text(c)))
              .toList(),
          onChanged: (v) {
            if (v == null) return;
            final nextUnits = unitFactors[v]!.keys.toList();
            setState(() {
              _convCat = v;
              _convFrom = nextUnits.first;
              _convTo = nextUnits.length > 1 ? nextUnits[1] : nextUnits.first;
            });
            _runConvert();
          },
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _convCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
          decoration: InputDecoration(
            labelText: isAr ? 'القيمة' : 'Value',
            suffixIcon: IconButton(
              icon: const Icon(Icons.clear_outlined),
              onPressed: () {
                _convCtrl.clear();
                _runConvert();
              },
            ),
          ),
          onChanged: (_) => _runConvert(),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                value: _convFrom,
                isExpanded: true,
                decoration: InputDecoration(labelText: isAr ? 'من' : 'From'),
                items: units
                    .map((u) => DropdownMenuItem(value: u, child: Text(u, overflow: TextOverflow.ellipsis)))
                    .toList(),
                onChanged: (v) {
                  if (v == null) return;
                  setState(() => _convFrom = v);
                  _runConvert();
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: IconButton.filledTonal(
                tooltip: isAr ? 'تبديل' : 'Swap',
                icon: const Icon(Icons.swap_horiz_outlined),
                onPressed: () {
                  HapticFeedback.selectionClick();
                  setState(() {
                    final tmp = _convFrom;
                    _convFrom = _convTo;
                    _convTo = tmp;
                  });
                  _runConvert();
                },
              ),
            ),
            Expanded(
              child: DropdownButtonFormField<String>(
                value: _convTo,
                isExpanded: true,
                decoration: InputDecoration(labelText: isAr ? 'إلى' : 'To'),
                items: units
                    .map((u) => DropdownMenuItem(value: u, child: Text(u, overflow: TextOverflow.ellipsis)))
                    .toList(),
                onChanged: (v) {
                  if (v == null) return;
                  setState(() => _convTo = v);
                  _runConvert();
                },
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildKey(
    String label,
    CalculatorState calc,
    CalculatorNotifier calcNotif,
    SettingsState settings,
  ) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final cardColor = theme.cardTheme.color ?? cs.surface;
    final radius = BorderRadius.circular(16);

    final allowed = calc.mode != 'programmer' || _isDigitAllowed(label, calc.progBase);
    final displayLabel = label == 'CLR' ? 'C' : label;
    final isEquals = label == '=';
    final isClear = label == 'CLR' || label == '⌫';
    final isOp = const {'÷', '×', '−', '+', '%'}.contains(label);
    final isDigit = const {'0', '1', '2', '3', '4', '5', '6', '7', '8', '9', '.', '00'}.contains(label);
    final isActive2nd = label == '2nd' && _secondFn;

    final BoxDecoration deco;
    final Color fg;
    if (isEquals) {
      deco = BoxDecoration(gradient: BayanGradients.hero(cs), borderRadius: radius);
      fg = cs.onPrimary;
    } else if (isActive2nd) {
      deco = BoxDecoration(
        color: cs.secondary.withValues(alpha: 0.30),
        borderRadius: radius,
        border: Border.all(color: cs.secondary.withValues(alpha: 0.6)),
      );
      fg = cs.secondary;
    } else if (isClear) {
      deco = BoxDecoration(color: cs.error.withValues(alpha: 0.15), borderRadius: radius);
      fg = cs.error;
    } else if (isOp) {
      deco = BoxDecoration(color: cs.secondary.withValues(alpha: 0.16), borderRadius: radius);
      fg = cs.secondary;
    } else if (isDigit) {
      deco = BoxDecoration(
        color: cardColor,
        borderRadius: radius,
        border: Border.all(color: cs.onSurface.withValues(alpha: 0.07)),
      );
      fg = cs.onSurface;
    } else {
      deco = BoxDecoration(color: cs.onSurface.withValues(alpha: 0.07), borderRadius: radius);
      fg = cs.onSurface;
    }

    void onTap() {
      if (label == '=') {
        calcNotif.evaluate();
      } else if (label == 'CLR') {
        calcNotif.clear();
      } else if (label == '⌫') {
        calcNotif.backspace();
      } else if (label == '2nd') {
        setState(() => _secondFn = !_secondFn);
      } else if (label == 'DEG' || label == 'RAD') {
        ref.read(settingsProvider.notifier).toggleAngle();
      } else if (label == '√(') {
        calcNotif.append('sqrt(');
      } else {
        calcNotif.append(label);
      }
    }

    Widget key = Pressable(
      onTap: allowed ? onTap : null,
      onLongPress: allowed && label == '⌫' ? calcNotif.clear : null,
      borderRadius: radius,
      decoration: deco,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              displayLabel,
              maxLines: 1,
              style: TextStyle(
                fontSize: isDigit || isOp || isEquals ? 21 : 14,
                fontWeight: isDigit || isEquals ? FontWeight.w800 : FontWeight.w700,
                color: fg,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ),
    );

    if (isEquals) {
      key = DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: [
            BoxShadow(
              color: cs.primary.withValues(alpha: 0.32),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: key,
      );
    }

    return Expanded(
      child: Padding(
        padding: const EdgeInsets.all(2.5),
        child: Opacity(opacity: allowed ? 1.0 : 0.3, child: key),
      ),
    );
  }

  Widget _buildCalculator(
    CalculatorState calc,
    CalculatorNotifier calcNotif,
    SettingsState settings,
  ) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isAr = settings.isAr;
    final cardColor = theme.cardTheme.color ?? cs.surface;
    final sciTopRow = _secondFn
        ? ['asin(', 'acos(', 'atan(', 'exp(', 'cbrt(', 'abs(']
        : ['sin(', 'cos(', 'tan(', 'ln(', 'log(', '√('];

    final keys = calc.mode == 'programmer'
        ? [
            ['A', 'B', 'C', 'D', 'E', 'F'],
            ['&', '|', '^', '~', '<<', '>>'],
            ['7', '8', '9', '÷', '(', ')'],
            ['4', '5', '6', '×', '⌫', 'CLR'],
            ['1', '2', '3', '−', '=', '+'],
            ['0'],
          ]
        : [
            sciTopRow,
            ['2nd', '(', ')', '^', '!', 'π'],
            ['7', '8', '9', '÷', '⌫', 'CLR'],
            ['4', '5', '6', '×', 'Ans', settings.angle],
            ['1', '2', '3', '−', '%', '='],
            ['0', '.', '00', '+'],
          ];

    final pv = calc.progValue ?? BigInt.zero;

    return Column(
      key: ValueKey(calc.mode),
      children: [
        if (calc.mode == 'programmer')
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                child: Column(
                  children: [
                    for (final b in const [16, 10, 8, 2])
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () {
                          HapticFeedback.selectionClick();
                          calcNotif.setProgBase(b);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            children: [
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                width: 44,
                                padding: const EdgeInsets.symmetric(vertical: 3),
                                decoration: BoxDecoration(
                                  color: calc.progBase == b ? cs.primary : Colors.transparent,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  switch (b) { 10 => 'DEC', 16 => 'HEX', 8 => 'OCT', _ => 'BIN' },
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: calc.progBase == b ? cs.onPrimary : null,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  CalculatorEngine.toBase(pv, b),
                                  textAlign: TextAlign.end,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontFeatures: [FontFeature.tabularFigures()],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        // Display
        Container(
          width: double.infinity,
          margin: const EdgeInsets.fromLTRB(12, 6, 12, 8),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: cs.primary.withValues(alpha: 0.22)),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [cs.primary.withValues(alpha: 0.13), cardColor],
            ),
            boxShadow: [
              BoxShadow(
                color: cs.primary.withValues(alpha: 0.10),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          if (calc.mode == 'scientific')
                        _MiniChip(
                          label: settings.angle,
                          color: cs.secondary,
                          onTap: () => ref.read(settingsProvider.notifier).toggleAngle(),
                        ),
                      const SizedBox(width: 6),
                      if (calc.result.isNotEmpty && calc.error.isEmpty)
                        _MiniChip(
                          label: isAr ? '+ شريط' : '+ Tape',
                          color: cs.primary,
                          onTap: () {
                            ref.read(tapeProvider.notifier).addItem('+', calc.result, rate: settings.taxRate);
                            showBayanSnack(
                              context,
                              isAr ? 'أُضيف إلى شريط المراجعة' : 'Added to Review Tape',
                              icon: Icons.receipt_long_outlined,
                              duration: const Duration(seconds: 1),
                            );
                          },
                        ),
                      if (calc.mode == 'scientific' && calc.result.isNotEmpty && calc.error.isEmpty) ...[
                        const SizedBox(width: 6),
                        _MiniChip(
                          label: '+VAT',
                          color: cs.tertiary,
                          onTap: () => calcNotif.applyTax(add: true),
                        ),
                        const SizedBox(width: 4),
                        _MiniChip(
                          label: '-VAT',
                          color: cs.secondary,
                          onTap: () => calcNotif.applyTax(add: false),
                        ),
                      ],
                      if (calc.memory != 0) ...[
                        const SizedBox(width: 6),
                        _MiniChip(
                          label: 'M=${settings.fmtNum(calc.memory == calc.memory.roundToDouble() ? calc.memory.toInt().toString() : calc.memory.toStringAsFixed(2))}',
                          color: cs.primary,
                          onTap: calcNotif.memoryRecall,
                        ),
                      ],
                        ],
                      ),
                    ),
                  ),
                  if (calc.result.isNotEmpty)
                    InkResponse(
                      radius: 20,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        Clipboard.setData(ClipboardData(text: calc.result));
                        showBayanSnack(
                          context,
                          isAr ? 'تم النسخ: ${calc.result}' : 'Copied: ${calc.result}',
                          icon: Icons.copy_outlined,
                          duration: const Duration(seconds: 1),
                        );
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Icon(Icons.copy_outlined, size: 17, color: theme.hintColor),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                reverse: true,
                child: Text(
                  settings.fmtNum(calc.expr.isEmpty ? '0' : calc.expr),
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: theme.hintColor,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(height: 4),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                reverse: true,
                child: Text(
                  calc.error.isNotEmpty
                      ? calc.error
                      : settings.fmtNum(calc.result.isEmpty ? '0' : calc.result),
                  style: theme.textTheme.headlineLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: calc.error.isNotEmpty ? cs.error : cs.primary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              if (calc.error.isEmpty && calc.livePreview.isNotEmpty && calc.livePreview != calc.result)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: Text(
                      '= ${settings.fmtNum(calc.livePreview)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: cs.secondary,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (calc.mode == 'scientific')
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
            child: Row(
              children: [
                for (final item in [
                  ('MC', () => calcNotif.memoryClear()),
                  ('MR', () => calcNotif.memoryRecall()),
                  ('M+', () => calcNotif.memoryAdd(double.tryParse(calc.result.replaceAll(',', '')) ?? 0.0)),
                  ('M-', () => calcNotif.memoryAdd(-(double.tryParse(calc.result.replaceAll(',', '')) ?? 0.0))),
                ])
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2.5),
                      child: _MiniChip(
                        label: item.$1,
                        color: cs.onSurface.withValues(alpha: 0.72),
                        onTap: item.$2,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        // Keypad
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(9, 0, 9, 8),
            child: Column(
              children: [
                for (final row in keys)
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final label in row) _buildKey(label, calc, calcNotif, settings),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _MiniChip extends StatelessWidget {
  const _MiniChip({required this.label, required this.color, required this.onTap});

  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: color),
      ),
    );
  }
}

class TapeScreen extends ConsumerStatefulWidget {
  const TapeScreen({super.key});

  @override
  ConsumerState<TapeScreen> createState() => _TapeScreenState();
}

class _TapeScreenState extends ConsumerState<TapeScreen> {
  final _valCtrl = TextEditingController();
  String _op = '+';

  @override
  void dispose() {
    _valCtrl.dispose();
    super.dispose();
  }

  void _add(SettingsState settings) {
    final v = _valCtrl.text.trim();
    if (v.isEmpty && _op != 'TAX+' && _op != 'TAX-') return;
    HapticFeedback.selectionClick();
    ref.read(tapeProvider.notifier).addItem(
          _op,
          v.isEmpty ? '0' : v,
          rate: settings.taxRate,
        );
    _valCtrl.clear();
  }

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(tapeProvider);
    final settings = ref.watch(settingsProvider);
    final isAr = settings.isAr;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final (rows, total) = recalcTapeItems(items, defaultTaxRate: settings.taxRate);
    const ops = ['=', '+', '−', '×', '÷', 'TAX+', 'TAX-'];
    final totalText = settings.fmtNum(money(total, cur: settings.cur));

    return Scaffold(
      appBar: AppBar(
        title: Text(isAr ? 'شريط المراجعة' : 'Review Tape'),
        actions: [
          IconButton(
            tooltip: isAr ? 'مسح الشريط' : 'Clear tape',
            icon: const Icon(Icons.delete_outline),
            onPressed: rows.isEmpty
                ? null
                : () => ref.read(tapeProvider.notifier).clear(),
          ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 46,
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
              scrollDirection: Axis.horizontal,
              itemCount: ops.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (_, i) => ChoiceChip(
                label: Text(ops[i]),
                selected: _op == ops[i],
                showCheckmark: false,
                onSelected: (_) => setState(() => _op = ops[i]),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _valCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _add(settings),
                    decoration: InputDecoration(
                      hintText: isAr ? 'القيمة' : 'Amount',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: () => _add(settings),
                  icon: const Icon(Icons.add_outlined),
                  label: Text(isAr ? 'إضافة' : 'Add'),
                ),
              ],
            ),
          ),
          Expanded(
            child: rows.isEmpty
                ? EmptyState(
                    icon: Icons.receipt_long_outlined,
                    title: isAr ? 'الشريط فارغ' : 'Tape is empty',
                    message: isAr
                        ? 'أضف أرقامك هنا أو من زر «+ شريط» في الحاسبة.'
                        : 'Add numbers here or use the “+ Tape” chip on the calculator.',
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    itemCount: rows.length,
                    itemBuilder: (ctx, i) {
                      final r = rows[i];
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: theme.cardTheme.color ?? cs.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: cs.onSurface.withValues(alpha: 0.07)),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 40,
                                height: 36,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: cs.secondary.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                child: Text(
                                  '${r.item['op']}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: cs.secondary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  settings.fmtNum('${r.item['val']}'),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                              Text(
                                settings.fmtNum(numf(r.running)),
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: cs.primary,
                                  fontFeatures: const [FontFeature.tabularFigures()],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(18, 14, 10, 14),
            decoration: BoxDecoration(
              gradient: BayanGradients.hero(cs),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isAr ? 'الإجمالي' : 'Total',
                          style: TextStyle(
                            color: cs.onPrimary.withValues(alpha: 0.85),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            totalText,
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: cs.onPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: isAr ? 'نسخ الإجمالي' : 'Copy total',
                    icon: Icon(Icons.copy_outlined, color: cs.onPrimary),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: totalText));
                      showBayanSnack(context, isAr ? 'تم نسخ الإجمالي' : 'Total copied');
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
