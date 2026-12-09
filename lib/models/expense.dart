import 'split_calculator.dart';

enum TransactionKind {
  /// Paid to an external vendor (e.g., Room guy, Restaurant, Cab)
  expense,

  /// Paid directly to another group member (e.g., Hamza paid 1000 to Prashant)
  transfer,
}

class PayerEntry {
  final String memberId;
  final double amount;

  const PayerEntry({
    required this.memberId,
    required this.amount,
  });

  PayerEntry copyWith({String? memberId, double? amount}) {
    return PayerEntry(
      memberId: memberId ?? this.memberId,
      amount: amount ?? this.amount,
    );
  }

  Map<String, dynamic> toJson() => {
        'memberId': memberId,
        'amount': amount,
      };

  factory PayerEntry.fromJson(Map<String, dynamic> json) {
    return PayerEntry(
      memberId: json['memberId'] as String,
      amount: (json['amount'] as num).toDouble(),
    );
  }
}

class Expense {
  final String id;
  final String title;
  final String category;
  final TransactionKind kind;
  final List<PayerEntry> payers;
  final double? expectedTotalAmount;
  final String? recipientMemberId;
  final SplitType splitType;
  final List<String> involvedMemberIds;
  final Map<String, double> customWeights;
  final String? budgetItemId;
  final String note;
  final String createdByMemberId;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Expense({
    required this.id,
    required this.title,
    this.category = 'General',
    this.kind = TransactionKind.expense,
    required this.payers,
    this.expectedTotalAmount,
    this.recipientMemberId,
    this.splitType = SplitType.equal,
    required this.involvedMemberIds,
    this.customWeights = const {},
    this.budgetItemId,
    this.note = '',
    required this.createdByMemberId,
    required this.createdAt,
    required this.updatedAt,
  });

  double get totalPaid => payers.fold(0.0, (sum, p) => sum + p.amount);

  bool get isPartiallyPaid =>
      kind == TransactionKind.expense &&
      expectedTotalAmount != null &&
      expectedTotalAmount! > totalPaid + 0.01;

  double get remainingToPay =>
      isPartiallyPaid ? (expectedTotalAmount! - totalPaid) : 0.0;

  Map<String, double> computeShares() {
    if (kind == TransactionKind.transfer) {
      return {};
    }
    return SplitCalculator.allocateAmount(
      totalAmount: totalPaid,
      splitType: splitType,
      involvedMemberIds: involvedMemberIds,
      customWeights: customWeights,
    );
  }

  Expense copyWith({
    String? title,
    String? category,
    TransactionKind? kind,
    List<PayerEntry>? payers,
    double? expectedTotalAmount,
    bool clearExpectedTotal = false,
    String? recipientMemberId,
    SplitType? splitType,
    List<String>? involvedMemberIds,
    Map<String, double>? customWeights,
    String? budgetItemId,
    String? note,
    DateTime? updatedAt,
  }) {
    return Expense(
      id: id,
      title: title ?? this.title,
      category: category ?? this.category,
      kind: kind ?? this.kind,
      payers: payers ?? this.payers,
      expectedTotalAmount: clearExpectedTotal
          ? null
          : (expectedTotalAmount ?? this.expectedTotalAmount),
      recipientMemberId: recipientMemberId ?? this.recipientMemberId,
      splitType: splitType ?? this.splitType,
      involvedMemberIds: involvedMemberIds ?? this.involvedMemberIds,
      customWeights: customWeights ?? this.customWeights,
      budgetItemId: budgetItemId ?? this.budgetItemId,
      note: note ?? this.note,
      createdByMemberId: createdByMemberId,
      createdAt: createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'category': category,
        'kind': kind.name,
        'payers': payers.map((p) => p.toJson()).toList(),
        'expectedTotalAmount': expectedTotalAmount,
        'recipientMemberId': recipientMemberId,
        'splitType': splitType.name,
        'involvedMemberIds': involvedMemberIds,
        'customWeights': customWeights,
        'budgetItemId': budgetItemId,
        'note': note,
        'createdByMemberId': createdByMemberId,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory Expense.fromJson(Map<String, dynamic> json) {
    final weightsJson = json['customWeights'] as Map<String, dynamic>? ?? {};
    return Expense(
      id: json['id'] as String,
      title: json['title'] as String,
      category: json['category'] as String? ?? 'General',
      kind: TransactionKind.values.firstWhere(
        (k) => k.name == json['kind'],
        orElse: () => TransactionKind.expense,
      ),
      payers: (json['payers'] as List<dynamic>? ?? [])
          .map((e) => PayerEntry.fromJson(e as Map<String, dynamic>))
          .toList(),
      expectedTotalAmount: (json['expectedTotalAmount'] as num?)?.toDouble(),
      recipientMemberId: json['recipientMemberId'] as String?,
      splitType: SplitType.values.firstWhere(
        (s) => s.name == json['splitType'],
        orElse: () => SplitType.equal,
      ),
      involvedMemberIds: (json['involvedMemberIds'] as List<dynamic>? ?? [])
          .map((e) => e as String)
          .toList(),
      customWeights: weightsJson.map(
        (k, v) => MapEntry(k, (v as num).toDouble()),
      ),
      budgetItemId: json['budgetItemId'] as String?,
      note: json['note'] as String? ?? '',
      createdByMemberId: json['createdByMemberId'] as String? ?? '',
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}
