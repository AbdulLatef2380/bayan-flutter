/// Sparse multiclass linear (softmax) model for account classification.
/// Pure Dart, no I/O, no network. Phase 3 of the Bayan AI Engine v1 spec.
///
/// Only features seen in training are stored, so the artifact stays small
/// (hard cap [maxBytes] = 4 MB, spec section 6.1).
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import '../accounting_books.dart' show Account;

class AiClassScore {
  final String code;

  /// Softmax output. Uncalibrated: use for ranking only, never show as a %.
  final double score;
  const AiClassScore(this.code, this.score);
}

/// A TF-IDF weighted, L2-normalised sparse vector over model feature slots.
class AiSparseVec {
  final List<int> idx;
  final List<double> val;
  const AiSparseVec(this.idx, this.val);
}

class AiLinearModel {
  static const int _magic = 0x42414931; // "BAI1"
  static const int formatVersion = 1;
  static const int maxBytes = 4 * 1024 * 1024;
  static const int maxClasses = 64;

  final String taskType;
  final int featureSchemaVersion;
  final int normalizerVersion;
  final List<String> classes;
  final Uint32List featureIndex; // sorted hashed indices
  final Float32List idf; // per feature slot
  final Float32List bias; // per class
  final Float32List weights; // [class * featureCount + slot]
  final Map<int, int> _pos;

  AiLinearModel({
    required this.taskType,
    required this.featureSchemaVersion,
    required this.normalizerVersion,
    required this.classes,
    required this.featureIndex,
    required this.idf,
    required this.bias,
    required this.weights,
  }) : _pos = {for (var i = 0; i < featureIndex.length; i++) featureIndex[i]: i};

  int get featureCount => featureIndex.length;

  /// TF-IDF vector shared by training and inference so they cannot diverge.
  static AiSparseVec? vectorize(
    Map<int, int> counts,
    Map<int, int> pos,
    List<double> idf,
  ) {
    final idx = <int>[];
    final val = <double>[];
    var norm = 0.0;
    counts.forEach((h, c) {
      final p = pos[h];
      if (p == null) return;
      final v = math.log(1 + c) * idf[p];
      idx.add(p);
      val.add(v);
      norm += v * v;
    });
    if (idx.isEmpty || norm <= 0) return null;
    final inv = 1 / math.sqrt(norm);
    for (var i = 0; i < val.length; i++) {
      val[i] *= inv;
    }
    return AiSparseVec(idx, val);
  }

  Map<int, int> get positions => _pos;

  /// Ranked class scores; empty when no known feature is present.
  List<AiClassScore> predict(Map<int, int> counts) {
    final v = vectorize(counts, _pos, idf);
    if (v == null) return const [];
    final n = featureCount;
    final logits = List<double>.filled(classes.length, 0);
    var maxLogit = double.negativeInfinity;
    for (var c = 0; c < classes.length; c++) {
      var s = bias[c].toDouble();
      final base = c * n;
      for (var k = 0; k < v.idx.length; k++) {
        s += weights[base + v.idx[k]] * v.val[k];
      }
      logits[c] = s;
      if (s > maxLogit) maxLogit = s;
    }
    var sum = 0.0;
    for (var c = 0; c < logits.length; c++) {
      logits[c] = math.exp(logits[c] - maxLogit);
      sum += logits[c];
    }
    final out = [
      for (var c = 0; c < classes.length; c++) AiClassScore(classes[c], logits[c] / sum),
    ]..sort((a, b) {
        final d = b.score.compareTo(a.score);
        return d != 0 ? d : a.code.compareTo(b.code);
      });
    return out;
  }

  /// False when the model must not be used: other feature/normaliser version,
  /// or a class account no longer exists with the expected type.
  bool compatibleWith({
    required int featureSchema,
    required int normalizer,
    required List<Account> accounts,
    required String accountType,
  }) {
    if (featureSchema != featureSchemaVersion || normalizer != normalizerVersion) return false;
    for (final code in classes) {
      if (!accounts.any((a) => a.code == code && a.type == accountType)) return false;
    }
    return true;
  }

  // ---- binary format ------------------------------------------------------

  static int sizeFor(String taskType, List<String> classes, int features) {
    var len = 4 + 1 + 2 + 2 + 1 + utf8.encode(taskType).length + 2;
    for (final c in classes) {
      len += 1 + utf8.encode(c).length;
    }
    len += 4;
    len += features * 8; // index + idf
    len += classes.length * 4; // bias
    len += classes.length * features * 4; // weights
    return len;
  }

  Uint8List toBytes() {
    final tt = utf8.encode(taskType);
    final cls = [for (final c in classes) utf8.encode(c)];
    if (tt.length > 255 || cls.any((c) => c.length > 255)) {
      throw StateError('name too long');
    }
    final n = featureCount;
    final bd = ByteData(sizeFor(taskType, classes, n));
    var o = 0;
    bd.setUint32(o, _magic, Endian.little);
    o += 4;
    bd.setUint8(o++, formatVersion);
    bd.setUint16(o, featureSchemaVersion, Endian.little);
    o += 2;
    bd.setUint16(o, normalizerVersion, Endian.little);
    o += 2;
    bd.setUint8(o++, tt.length);
    for (final b in tt) {
      bd.setUint8(o++, b);
    }
    bd.setUint16(o, classes.length, Endian.little);
    o += 2;
    for (final c in cls) {
      bd.setUint8(o++, c.length);
      for (final b in c) {
        bd.setUint8(o++, b);
      }
    }
    bd.setUint32(o, n, Endian.little);
    o += 4;
    for (var i = 0; i < n; i++) {
      bd.setUint32(o, featureIndex[i], Endian.little);
      o += 4;
    }
    for (var i = 0; i < n; i++) {
      bd.setFloat32(o, idf[i], Endian.little);
      o += 4;
    }
    for (var i = 0; i < bias.length; i++) {
      bd.setFloat32(o, bias[i], Endian.little);
      o += 4;
    }
    for (var i = 0; i < weights.length; i++) {
      bd.setFloat32(o, weights[i], Endian.little);
      o += 4;
    }
    return bd.buffer.asUint8List();
  }

  /// Returns null for truncated, oversized, wrong-version or malformed data.
  static AiLinearModel? fromBytes(Uint8List bytes) {
    if (bytes.length < 16 || bytes.length > maxBytes) return null;
    try {
      final bd = ByteData.sublistView(bytes);
      var o = 0;
      if (bd.getUint32(o, Endian.little) != _magic) return null;
      o += 4;
      if (bd.getUint8(o++) != formatVersion) return null;
      final schema = bd.getUint16(o, Endian.little);
      o += 2;
      final norm = bd.getUint16(o, Endian.little);
      o += 2;
      final ttLen = bd.getUint8(o++);
      final task = utf8.decode(bytes.sublist(o, o + ttLen));
      o += ttLen;
      final nc = bd.getUint16(o, Endian.little);
      o += 2;
      if (nc < 2 || nc > maxClasses) return null;
      final classes = <String>[];
      for (var i = 0; i < nc; i++) {
        final l = bd.getUint8(o++);
        classes.add(utf8.decode(bytes.sublist(o, o + l)));
        o += l;
      }
      final n = bd.getUint32(o, Endian.little);
      o += 4;
      if (n < 1 || sizeFor(task, classes, n) != bytes.length) return null;
      final fi = Uint32List(n);
      for (var i = 0; i < n; i++) {
        fi[i] = bd.getUint32(o, Endian.little);
        o += 4;
        if (i > 0 && fi[i] <= fi[i - 1]) return null; // must be strictly sorted
      }
      double f() {
        final v = bd.getFloat32(o, Endian.little);
        o += 4;
        return v;
      }

      final idf = Float32List(n);
      for (var i = 0; i < n; i++) {
        idf[i] = f();
      }
      final bias = Float32List(nc);
      for (var i = 0; i < nc; i++) {
        bias[i] = f();
      }
      final w = Float32List(nc * n);
      for (var i = 0; i < w.length; i++) {
        w[i] = f();
      }
      if (![...idf.take(8), ...bias, ...w.take(64)].every((v) => v.isFinite)) return null;
      return AiLinearModel(
        taskType: task,
        featureSchemaVersion: schema,
        normalizerVersion: norm,
        classes: classes,
        featureIndex: fi,
        idf: idf,
        bias: bias,
        weights: w,
      );
    } on RangeError {
      return null;
    } on FormatException {
      return null;
    }
  }
}
