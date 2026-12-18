/// Feature hashing for the local account classifier (Bayan AI Engine v1,
/// phase 2). Pure Dart: no I/O, no network, no Flutter.
///
/// Phase 2 only needs a stable, privacy-preserving representation of a
/// transaction description so feedback can be stored WITHOUT the raw text
/// (spec section 7.3). The classifier that consumes it arrives in phase 3.
import 'dart:typed_data';

import '../smart_ai_text.dart';

/// Sparse hashed bag-of-words features with a stable fingerprint.
class AiFeatureVector {
  /// Hashed feature index -> occurrence count (sorted by index).
  final Map<int, int> counts;

  /// Stable hash of the normalized token sequence, task type and schema
  /// version. Used to avoid storing the same example twice.
  final String fingerprint;

  final int schemaVersion;
  final int normalizerVersion;

  const AiFeatureVector({
    required this.counts,
    required this.fingerprint,
    required this.schemaVersion,
    required this.normalizerVersion,
  });

  bool get isEmpty => counts.isEmpty;

  /// Compact binary form: `[schema u8][count u16][(index u32, count u16)*]`
  /// little-endian. Never contains the original text.
  Uint8List toBytes() {
    final entries = counts.entries.toList()..sort((a, b) => a.key.compareTo(b.key));
    final data = ByteData(3 + entries.length * 6);
    data.setUint8(0, schemaVersion);
    data.setUint16(1, entries.length, Endian.little);
    var o = 3;
    for (final e in entries) {
      data.setUint32(o, e.key, Endian.little);
      data.setUint16(o + 4, e.value.clamp(1, 0xFFFF), Endian.little);
      o += 6;
    }
    return data.buffer.asUint8List();
  }

  /// Parses [toBytes] output; returns null for truncated, oversized or
  /// schema-incompatible data instead of throwing.
  static Map<int, int>? countsFromBytes(Uint8List bytes, {required int expectedSchema}) {
    if (bytes.length < 3) return null;
    final b = bytes;
    final data = ByteData.sublistView(b);
    if (data.getUint8(0) != expectedSchema) return null;
    final n = data.getUint16(1, Endian.little);
    if (b.length != 3 + n * 6) return null;
    final out = <int, int>{};
    var o = 3;
    for (var i = 0; i < n; i++) {
      final idx = data.getUint32(o, Endian.little);
      if (idx >= AiFeatureVectorizer.dimension) return null;
      out[idx] = data.getUint16(o + 4, Endian.little);
      o += 6;
    }
    return out;
  }
}

class AiFeatureVectorizer {
  AiFeatureVectorizer._();

  /// Bump when the feature construction below changes; stored examples and
  /// models with another value must be ignored/retrained.
  static const int schemaVersion = 1;

  /// Hash space size (2^18).
  static const int dimension = 1 << 18;

  static const int _maxTokens = 64;

  /// Builds word unigram + bigram features. Purely numeric tokens are dropped
  /// so amounts, dates and reference numbers never enter the features.
  static AiFeatureVector vectorize(String description, {required String taskType}) {
    final tokens = SmartTextTools.tokenize(description)
        .where((t) => !RegExp(r'^[0-9]+$').hasMatch(t))
        .take(_maxTokens)
        .toList();

    final counts = <int, int>{};
    void add(String feature) {
      final idx = _fnv1a(feature, 0x811C9DC5) % dimension;
      counts[idx] = (counts[idx] ?? 0) + 1;
    }

    for (var i = 0; i < tokens.length; i++) {
      add('w:${tokens[i]}');
      if (i + 1 < tokens.length) add('b:${tokens[i]} ${tokens[i + 1]}');
    }

    final canonical = '$taskType|v$schemaVersion|n${SmartTextTools.normalizationVersion}|${tokens.join(' ')}';
    final h1 = _fnv1a(canonical, 0x811C9DC5);
    final h2 = _fnv1a(canonical, 0x1B873593);
    final fp = h1.toRadixString(16).padLeft(8, '0') + h2.toRadixString(16).padLeft(8, '0');

    return AiFeatureVector(
      counts: Map.fromEntries(counts.entries.toList()..sort((a, b) => a.key.compareTo(b.key))),
      fingerprint: fp,
      schemaVersion: schemaVersion,
      normalizerVersion: SmartTextTools.normalizationVersion,
    );
  }

  /// 32-bit FNV-1a over UTF-16 code units; deterministic across app versions.
  static int _fnv1a(String s, int seed) {
    var h = seed & 0xFFFFFFFF;
    for (final c in s.codeUnits) {
      h ^= c;
      h = (h * 0x01000193) & 0xFFFFFFFF;
    }
    return h;
  }
}
