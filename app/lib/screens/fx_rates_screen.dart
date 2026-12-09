import 'package:bayan_core/bayan_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/app_providers.dart';

class FxRatesScreen extends ConsumerStatefulWidget {
  const FxRatesScreen({super.key});

  @override
  ConsumerState<FxRatesScreen> createState() => _FxRatesScreenState();
}

class _FxRatesScreenState extends ConsumerState<FxRatesScreen> {
  final _amtCtrl = TextEditingController(text: '100');
  String _from = 'USD';
  String _to = 'SDG';
  final _rateCtrl = TextEditingController();

  @override
  void dispose() {
    _amtCtrl.dispose();
    _rateCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fx = ref.watch(fxRatesProvider);
    final isAr = ref.watch(settingsProvider).isAr;

    final currencies = fx.keys.toList()..sort();
    final amt = double.tryParse(a2e(_amtCtrl.text).replaceAll(',', '').trim()) ?? 0.0;
    final fromRate = fx[_from] ?? 1.0;
    final toRate = fx[_to] ?? 1.0;
    final converted = fromRate == 0 ? 0.0 : (amt / fromRate) * toRate;

    return Scaffold(
      appBar: AppBar(title: Text(isAr ? 'أسعار الصرف والعملات' : 'FX Rates & Converter')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          TextField(
            controller: _amtCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: isAr ? 'المبلغ' : 'Amount'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: currencies.contains(_from) ? _from : currencies.first,
                  decoration: InputDecoration(labelText: isAr ? 'من' : 'From'),
                  items: currencies.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                  onChanged: (v) => setState(() => _from = v ?? _from),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: currencies.contains(_to) ? _to : currencies.first,
                  decoration: InputDecoration(labelText: isAr ? 'إلى' : 'To'),
                  items: currencies.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                  onChanged: (v) => setState(() => _to = v ?? _to),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                '${numf(converted)} $_to',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
              ),
            ),
          ),
          const Divider(height: 28),
          Text(
            isAr ? 'الأسعار مقابل 1 USD (اضغط للتعديل)' : 'Rates per 1 USD (tap to edit)',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          ...currencies.map(
            (code) => ListTile(
              title: Text(code),
              trailing: Text(
                numf(fx[code] ?? 1.0, 4),
                style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()]),
              ),
              onTap: () => _editRateDialog(context, code, fx[code] ?? 1.0, isAr),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _editRateDialog(
    BuildContext context,
    String code,
    double current,
    bool isAr,
  ) async {
    _rateCtrl.text = current.toString();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${isAr ? 'تعديل سعر' : 'Edit rate'}: $code'),
        content: TextField(
          controller: _rateCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(isAr ? 'إلغاء' : 'Cancel')),
          FilledButton(
            onPressed: () async {
              final val = double.tryParse(a2e(_rateCtrl.text).trim());
              if (val != null && val > 0) {
                await ref.read(fxRatesProvider.notifier).setRate(code, val);
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: Text(isAr ? 'حفظ' : 'Save'),
          ),
        ],
      ),
    );
  }
}
