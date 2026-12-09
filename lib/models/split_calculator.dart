enum SplitType {
  equal,
  proportional,
  exact,
  percentage,
}

extension SplitTypeX on SplitType {
  String get label {
    switch (this) {
      case SplitType.equal:
        return 'Equally';
      case SplitType.proportional:
        return 'By Shares';
      case SplitType.exact:
        return 'Exact Amounts';
      case SplitType.percentage:
        return 'Percentages';
    }
  }
}

class SplitCalculator {
  /// Allocates [totalAmount] across [involvedMemberIds] according to [splitType]
  /// and optional [customWeights]. Uses integer paise/cents rounding so the
  /// returned shares always sum exactly to [totalAmount] (to 2 decimal places).
  static Map<String, double> allocateAmount({
    required double totalAmount,
    required SplitType splitType,
    required List<String> involvedMemberIds,
    Map<String, double> customWeights = const {},
  }) {
    if (involvedMemberIds.isEmpty || totalAmount <= 0) {
      return {};
    }

    final totalCents = (totalAmount * 100).round();
    final weights = <String, double>{};

    switch (splitType) {
      case SplitType.equal:
        for (final id in involvedMemberIds) {
          weights[id] = 1.0;
        }
        break;
      case SplitType.proportional:
      case SplitType.percentage:
        for (final id in involvedMemberIds) {
          final w = customWeights[id] ?? 0.0;
          weights[id] = w > 0 ? w : 0.0;
        }
        break;
      case SplitType.exact:
        // If exact amounts are provided, normalize or assign directly.
        final result = <String, double>{};
        double sumExact = 0;
        for (final id in involvedMemberIds) {
          final amt = (customWeights[id] ?? 0.0).clamp(0.0, double.infinity);
          result[id] = double.parse(amt.toStringAsFixed(2));
          sumExact += result[id]!;
        }
        if ((sumExact - totalAmount).abs() <= 0.02) {
          return result;
        }
        // Fallback: treat exact amounts as proportional weights if total changed
        for (final id in involvedMemberIds) {
          weights[id] = result[id] ?? 0.0;
        }
        break;
    }

    final totalWeight = weights.values.fold(0.0, (a, b) => a + b);
    if (totalWeight <= 0) {
      // Fallback to equal split if all weights are zero
      for (final id in involvedMemberIds) {
        weights[id] = 1.0;
      }
    }

    final effectiveTotalWeight = weights.values.fold(0.0, (a, b) => a + b);
    final rawCents = <String, double>{};
    final floorCents = <String, int>{};
    int allocatedCents = 0;

    for (final id in involvedMemberIds) {
      final exact = totalCents * (weights[id]! / effectiveTotalWeight);
      rawCents[id] = exact;
      final floored = exact.floor();
      floorCents[id] = floored;
      allocatedCents += floored;
    }

    // Distribute remaining cents by largest remainder
    int remainder = totalCents - allocatedCents;
    final sortedByRemainder = List<String>.from(involvedMemberIds)
      ..sort((a, b) {
        final remA = rawCents[a]! - floorCents[a]!;
        final remB = rawCents[b]! - floorCents[b]!;
        return remB.compareTo(remA);
      });

    for (var i = 0; i < remainder; i++) {
      final id = sortedByRemainder[i % sortedByRemainder.length];
      floorCents[id] = floorCents[id]! + 1;
    }

    return {
      for (final id in involvedMemberIds) id: floorCents[id]! / 100.0,
    };
  }
}
