import 'package:bayan_core/bayan_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/app_providers.dart';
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
  void dispose() {
    _convCtrl.dispose();
    super.dispose();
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
          return Column(
            children: [
              ListTile(
                title: Text(
                  isAr ? 'السجل (${hist.length})' : 'History (${hist.length})',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                trailing: TextButton(
                  onPressed: () => sheetRef.read(calculatorProvider.notifier).clearHistory(),
                  child: Text(isAr ? 'مسح الكل' : 'Clear all'),
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: hist.isEmpty
                    ? Center(child: Text(isAr ? 'لا يوجد سجل بعد' : 'No history yet'))
                    : ListView.builder(
                        itemCount: hist.length,
                        itemBuilder: (_, i) {
                          final (expr, res) = hist[i];
                          return ListTile(
                            title: Text(settings.fmtNum(expr)),
                            trailing: Text(
                              settings.fmtNum(res),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                            onTap: () {
                              sheetRef.read(calculatorProvider.notifier).append(res);
                              Navigator.pop(ctx);
                            },
                          );
                        },
                      ),
              ),
            ],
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

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyK, control: true): () =>
            showCommandPalette(context, ref),
      },
      child: Focus(
        autofocus: false,
        child: Scaffold(
          appBar: AppBar(
            titleSpacing: 12,
            title: Row(
              children: [
                Text(
                  isAr ? 'بيان برو' : 'Bayan Pro',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(width: 8),
                InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => context.go('/books'),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primary.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Theme.of(context).colorScheme.primary.withOpacity(0.35),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.swap_horiz,
                          size: 14,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          isAr ? 'المحاسبة' : 'Accounting',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: isAr ? 'الأوامر والبحث (Ctrl+K)' : 'Command Palette (Ctrl+K)',
                icon: const Icon(Icons.search),
                onPressed: () => showCommandPalette(context, ref),
              ),
              IconButton(
                tooltip: isAr ? 'السجل' : 'History',
                icon: const Icon(Icons.history),
                onPressed: () => _showHistorySheet(context, isAr),
              ),
              IconButton(
                tooltip: isAr ? 'شريط المراجعة' : 'Review Tape',
                icon: const Icon(Icons.receipt_long_outlined),
                onPressed: () => context.go('/calc/tape'),
              ),
              IconButton(
                tooltip: isAr ? 'الإعدادات' : 'Settings',
                icon: const Icon(Icons.settings_outlined),
                onPressed: () => context.push('/settings'),
              ),
            ],
          ),
          body: SafeArea(
            top: false,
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
                          icon: const Icon(Icons.functions, size: 16),
                          label: Text(isAr ? 'علمي' : 'Scientific', overflow: TextOverflow.ellipsis),
                        ),
                        ButtonSegment(
                          value: 'programmer',
                          icon: const Icon(Icons.memory, size: 16),
                          label: Text(isAr ? 'مبرمج' : 'Prog', overflow: TextOverflow.ellipsis),
                        ),
                        ButtonSegment(
                          value: 'converter',
                          icon: const Icon(Icons.straighten, size: 16),
                          label: Text(isAr ? 'محول' : 'Convert', overflow: TextOverflow.ellipsis),
                        ),
                      ],
                      selected: {calc.mode},
                      onSelectionChanged: (s) => calcNotif.setMode(s.first),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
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
    final units = unitFactors[_convCat]!.keys.toList();
    final rawResult = _convOut.isEmpty ? numg(convertUnit(_convCat, 1, _convFrom, _convTo)) : _convOut;

    return ListView(
      key: const ValueKey('converter'),
      padding: const EdgeInsets.all(16),
      children: [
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
              icon: const Icon(Icons.clear),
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
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: IconButton.filledTonal(
                tooltip: isAr ? 'تبديل' : 'Swap',
                icon: const Icon(Icons.swap_horiz),
                onPressed: () {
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
        const SizedBox(height: 20),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${isAr ? 'النتيجة' : 'Result'} ($_convTo)',
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                    IconButton(
                      icon: const Icon(Icons.copy, size: 18),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: rawResult));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(isAr ? 'تم النسخ' : 'Copied')),
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                SelectableText(
                  settings.fmtNum(rawResult),
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.primary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCalculator(
    CalculatorState calc,
    CalculatorNotifier calcNotif,
    SettingsState settings,
  ) {
    final theme = Theme.of(context);
    final isAr = settings.isAr;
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

    final pv = calc.progValue ?? 0;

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
                        onTap: () => calcNotif.setProgBase(b),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            children: [
                              Container(
                                width: 42,
                                padding: const EdgeInsets.symmetric(vertical: 2),
                                decoration: BoxDecoration(
                                  color: calc.progBase == b
                                      ? theme.colorScheme.primary
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  switch (b) { 10 => 'DEC', 16 => 'HEX', 8 => 'OCT', _ => 'BIN' },
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: calc.progBase == b ? theme.colorScheme.onPrimary : null,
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
                                    fontSize: 12,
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
        // Display Card
        Container(
          width: double.infinity,
          margin: const EdgeInsets.fromLTRB(12, 6, 12, 8),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          decoration: BoxDecoration(
            color: theme.cardTheme.color ?? theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: theme.colorScheme.outline.withOpacity(0.16)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      if (calc.mode == 'scientific')
                        InkWell(
                          onTap: () => ref.read(settingsProvider.notifier).toggleAngle(),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.secondary.withOpacity(0.16),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              settings.angle,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: theme.colorScheme.secondary,
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(width: 6),
                      if (calc.result.isNotEmpty && calc.error.isEmpty)
                        InkWell(
                          onTap: () {
                            ref.read(tapeProvider.notifier).addItem('+', calc.result, rate: settings.taxRate);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(isAr ? 'أُضيف إلى شريط المراجعة' : 'Added to Review Tape'),
                                duration: const Duration(seconds: 1),
                              ),
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primary.withOpacity(0.14),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              isAr ? '+ شريط' : '+ Tape',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (calc.result.isNotEmpty)
                    InkWell(
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: calc.result));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(isAr ? 'تم النسخ: ${calc.result}' : 'Copied: ${calc.result}'),
                            duration: const Duration(seconds: 1),
                          ),
                        );
                      },
                      child: Icon(Icons.copy, size: 16, color: theme.hintColor),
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
                    fontWeight: FontWeight.bold,
                    color: calc.error.isNotEmpty
                        ? theme.colorScheme.error
                        : theme.colorScheme.primary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ),
        // Keypad
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
            child: Column(
              children: keys.map((row) {
                return Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: row.map((label) {
                      final allowed = calc.mode != 'programmer' || _isDigitAllowed(label, calc.progBase);
                      final displayLabel = label == 'CLR' ? 'C' : label;
                      final isEquals = label == '=';
                      final isClear = label == 'CLR' || label == '⌫';
                      final isOp = const {'÷', '×', '−', '+', '%'}.contains(label);
                      final isDigit = const {'0', '1', '2', '3', '4', '5', '6', '7', '8', '9', '.', '00'}.contains(label);
                      final isActive2nd = label == '2nd' && _secondFn;

                      final Color bg = isEquals
                          ? theme.colorScheme.primary
                          : isActive2nd
                              ? theme.colorScheme.secondary.withOpacity(0.32)
                              : isClear
                                  ? theme.colorScheme.error.withOpacity(0.16)
                                  : isOp
                                      ? theme.colorScheme.secondary.withOpacity(0.16)
                                      : isDigit
                                          ? (theme.cardTheme.color ?? theme.colorScheme.surface)
                                          : theme.colorScheme.surfaceContainerHighest.withOpacity(0.55);

                      final Color fg = isEquals
                          ? theme.colorScheme.onPrimary
                          : isClear
                              ? theme.colorScheme.error
                              : isOp
                                  ? theme.colorScheme.secondary
                                  : theme.colorScheme.onSurface;

                      return Expanded(
                        flex: label == '0' && calc.mode == 'scientific' ? 1 : 1,
                        child: Padding(
                          padding: const EdgeInsets.all(3),
                          child: Material(
                            color: allowed ? bg : bg.withOpacity(0.35),
                            borderRadius: BorderRadius.circular(14),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: !allowed
                                  ? null
                                  : () {
                                      HapticFeedback.selectionClick();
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
                                    },
                              child: Center(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 4),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      displayLabel,
                                      maxLines: 1,
                                      style: TextStyle(
                                        fontSize: isDigit || isOp || isEquals ? 19 : 13.5,
                                        fontWeight: isDigit || isEquals ? FontWeight.w700 : FontWeight.w600,
                                        color: allowed ? fg : fg.withOpacity(0.3),
                                        fontFeatures: const [FontFeature.tabularFigures()],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
      ],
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

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(tapeProvider);
    final settings = ref.watch(settingsProvider);
    final isAr = settings.isAr;
    final (rows, total) = recalcTapeItems(items, defaultTaxRate: settings.taxRate);

    return Scaffold(
      appBar: AppBar(
        title: Text(isAr ? 'شريط المراجعة' : 'Review Tape'),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: () => ref.read(tapeProvider.notifier).clear(),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                DropdownButton<String>(
                  value: _op,
                  items: ['=', '+', '−', '×', '÷', 'TAX+', 'TAX-']
                      .map((o) => DropdownMenuItem(value: o, child: Text(o)))
                      .toList(),
                  onChanged: (v) => setState(() => _op = v ?? '+'),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _valCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      hintText: isAr ? 'القيمة' : 'Amount',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () {
                    final v = _valCtrl.text.trim();
                    if (v.isEmpty && _op != 'TAX+' && _op != 'TAX-') return;
                    ref.read(tapeProvider.notifier).addItem(
                          _op,
                          v.isEmpty ? '0' : v,
                          rate: settings.taxRate,
                        );
                    _valCtrl.clear();
                  },
                  child: Text(isAr ? 'إضافة' : 'Add'),
                ),
              ],
            ),
          ),
          Expanded(
            child: rows.isEmpty
                ? Center(child: Text(isAr ? 'الشريط فارغ' : 'Tape is empty'))
                : ListView.builder(
                    itemCount: rows.length,
                    itemBuilder: (ctx, i) {
                      final r = rows[i];
                      return ListTile(
                        leading: Chip(
                          label: Text('${r.item['op']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                        ),
                        title: Text(settings.fmtNum('${r.item['val']}')),
                        trailing: Text(
                          settings.fmtNum(numf(r.running)),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            color: Theme.of(context).colorScheme.primary.withOpacity(0.12),
            child: Text(
              settings.fmtNum('${isAr ? 'الإجمالي' : 'Total'}: ${money(total, cur: settings.cur)}'),
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}
