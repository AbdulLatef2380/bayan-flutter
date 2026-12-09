import 'dart:math' as math;
import 'errors.dart';
import 'formatting.dart';

const List<String> invMethods = ['FIFO', 'LIFO', 'Weighted average'];

const Map<String, String> _invKinds = {
  'B': 'B',
  'BEG': 'B',
  'P': 'P',
  'PUR': 'P',
  'S': 'S',
  'SALE': 'S',
  'ر': 'B',
  'ش': 'P',
  'ب': 'S',
  'م': 'S',
};

class _InvEvent {
  final String kind;
  final double qty;
  final double? cost;
  final int lineNo;

  const _InvEvent(this.kind, this.qty, this.cost, this.lineNo);
}

class _InvResult {
  final double cogs;
  final double end;
  final double units;
  final List<List<double>> layers;

  const _InvResult({
    required this.cogs,
    required this.end,
    required this.units,
    required this.layers,
  });
}

List<_InvEvent> _parseInvEvents(String txt) {
  final lines = txt
      .replaceAll('،', ',')
      .split(RegExp(r'\r?\n'))
      .where((x) => x.trim().isNotEmpty)
      .toList();
  if (lines.isEmpty) {
    throw const CalcException(CalcError.invalid, 'Fill all required fields');
  }
  final ev = <_InvEvent>[];
  for (var i = 0; i < lines.length; i++) {
    final lineNo = i + 1;
    final t = lines[i]
        .trim()
        .split(RegExp(r'[,;\s]+'))
        .where((x) => x.isNotEmpty)
        .toList();
    final k = t.isNotEmpty ? _invKinds[t[0].toUpperCase()] : null;
    if (k == null || t.length < (k == 'B' || k == 'P' ? 3 : 2)) {
      throw CalcException(CalcError.invalid, 'Invalid line $lineNo');
    }
    final q = parseNum(t[1]);
    final c = t.length > 2 ? parseNum(t[2]) : null;
    if (q == null || q <= 0 || (c != null && c < 0)) {
      throw const CalcException(CalcError.invalid, 'Invalid number');
    }
    ev.add(_InvEvent(k, q, c ?? 0.0, lineNo));
  }
  return ev;
}

_InvResult _invPerpetual(List<_InvEvent> ev, String method) {
  final layers = <List<double>>[];
  var tq = 0.0;
  var tc = 0.0;
  var cogs = 0.0;

  for (final e in ev) {
    if (e.kind == 'B' || e.kind == 'P') {
      final c = e.cost ?? 0.0;
      layers.add([e.qty, c]);
      tq += e.qty;
      tc += e.qty * c;
      continue;
    }
    if (e.qty > tq + 1e-9) {
      throw CalcException(
        CalcError.invalid,
        'Not enough stock for sale ${e.lineNo}',
      );
    }
    double cost;
    if (method == 'Weighted average') {
      cost = e.qty * tc / tq;
    } else {
      cost = 0.0;
      var need = e.qty;
      while (need > 1e-12) {
        final idx = method == 'FIFO' ? 0 : layers.length - 1;
        final take = math.min(need, layers[idx][0]);
        cost += take * layers[idx][1];
        layers[idx][0] -= take;
        need -= take;
        if (layers[idx][0] <= 1e-12) {
          layers.removeAt(idx);
        }
      }
    }
    cogs += cost;
    tc -= cost;
    tq -= e.qty;
  }

  return _InvResult(
    cogs: cogs,
    end: tc,
    units: tq,
    layers: method == 'Weighted average' ? [] : layers,
  );
}

_InvResult _invPeriodic(List<_InvEvent> ev, String method) {
  final layers = <List<double>>[
    for (final e in ev)
      if (e.kind == 'B' || e.kind == 'P') [e.qty, e.cost ?? 0.0],
  ];
  var availQ = 0.0;
  var availC = 0.0;
  for (final l in layers) {
    availQ += l[0];
    availC += l[0] * l[1];
  }
  var sold = 0.0;
  for (final e in ev) {
    if (e.kind == 'S') sold += e.qty;
  }
  if (sold > availQ + 1e-9) {
    throw const CalcException(
        CalcError.invalid, 'Sales exceed goods available');
  }
  final endQ = availQ - sold;
  var kept = <List<double>>[];
  var endVal = 0.0;

  if (method == 'Weighted average') {
    endVal = availQ != 0 ? endQ * availC / availQ : 0.0;
  } else {
    var need = endQ;
    final iter = method == 'FIFO' ? layers.reversed : layers;
    for (final l in iter) {
      if (need <= 1e-12) break;
      final take = math.min(need, l[0]);
      kept.add([take, l[1]]);
      endVal += take * l[1];
      need -= take;
    }
    if (method == 'FIFO') {
      kept = kept.reversed.toList();
    }
  }

  return _InvResult(
    cogs: availC - endVal,
    end: endVal,
    units: endQ,
    layers: kept,
  );
}

List<List<dynamic>> evalInventory(
  String linesText, {
  String sys = 'Perpetual',
  String method = 'FIFO',
  String cur = 'SAR',
}) {
  final ev = _parseInvEvents(linesText);
  final calc = sys == 'Perpetual' ? _invPerpetual : _invPeriodic;
  final res = <String, _InvResult>{
    for (final m in invMethods) m: calc(ev, m),
  };
  final x = res[method]!;
  var avail = 0.0;
  final sales = <(double, double?)>[];
  for (final e in ev) {
    if (e.kind == 'B' || e.kind == 'P') {
      avail += e.qty * (e.cost ?? 0.0);
    } else if (e.kind == 'S') {
      sales.add((e.qty, e.cost));
    }
  }

  final rows = <List<dynamic>>[
    ['Goods available for sale', money(avail, cur: cur)],
    ['Cost of goods sold', money(x.cogs, cur: cur), true],
    ['Ending inventory', money(x.end, cur: cur)],
    ['Units on hand', numg(x.units)],
  ];

  if (sales.isNotEmpty && sales.every((s) => s.$2 != null)) {
    var rev = 0.0;
    for (final (q, p) in sales) {
      rev += q * p!;
    }
    rows.add(['Sales revenue', money(rev, cur: cur)]);
    rows.add(['Gross profit', money(rev - x.cogs, cur: cur)]);
  }

  if (x.layers.isNotEmpty) {
    rows.add(['Ending layers', '']);
    for (var i = 0; i < x.layers.length; i++) {
      final l = x.layers[i];
      rows.add([
        ['Layer {}', i + 1],
        '${numg(l[0])} × ${numf(l[1], 2)}',
      ]);
    }
  } else if (method == 'Weighted average' && x.units > 1e-12) {
    rows.add(['Average cost', money(x.end / x.units, cur: cur)]);
  }

  rows.add([
    'TABLE_HEADER',
    ['Method', 'COGS', 'Ending inv.'],
  ]);
  for (final m in invMethods) {
    final rm = res[m]!;
    rows.add([
      'TABLE_ROW',
      [m, numf(rm.cogs, 2), numf(rm.end, 2)],
    ]);
  }
  return rows;
}
