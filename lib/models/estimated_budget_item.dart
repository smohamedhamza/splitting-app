import 'split_calculator.dart';

class EstimatedBudgetItem {
  final String id;
  final String title;
  final String category;
  final double estimatedAmount;
  final SplitType splitType;
  final List<String> involvedMemberIds;
  final Map<String, double> customWeights;
  final String note;
  final DateTime createdAt;

  const EstimatedBudgetItem({
    required this.id,
    required this.title,
    this.category = 'General',
    required this.estimatedAmount,
    this.splitType = SplitType.equal,
    required this.involvedMemberIds,
    this.customWeights = const {},
    this.note = '',
    required this.createdAt,
  });

  Map<String, double> computeEstimatedShares() {
    return SplitCalculator.allocateAmount(
      totalAmount: estimatedAmount,
      splitType: splitType,
      involvedMemberIds: involvedMemberIds,
      customWeights: customWeights,
    );
  }

  EstimatedBudgetItem copyWith({
    String? title,
    String? category,
    double? estimatedAmount,
    SplitType? splitType,
    List<String>? involvedMemberIds,
    Map<String, double>? customWeights,
    String? note,
  }) {
    return EstimatedBudgetItem(
      id: id,
      title: title ?? this.title,
      category: category ?? this.category,
      estimatedAmount: estimatedAmount ?? this.estimatedAmount,
      splitType: splitType ?? this.splitType,
      involvedMemberIds: involvedMemberIds ?? this.involvedMemberIds,
      customWeights: customWeights ?? this.customWeights,
      note: note ?? this.note,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'category': category,
        'estimatedAmount': estimatedAmount,
        'splitType': splitType.name,
        'involvedMemberIds': involvedMemberIds,
        'customWeights': customWeights,
        'note': note,
        'createdAt': createdAt.toIso8601String(),
      };

  factory EstimatedBudgetItem.fromJson(Map<String, dynamic> json) {
    final weightsJson = json['customWeights'] as Map<String, dynamic>? ?? {};
    return EstimatedBudgetItem(
      id: json['id'] as String,
      title: json['title'] as String,
      category: json['category'] as String? ?? 'General',
      estimatedAmount: (json['estimatedAmount'] as num).toDouble(),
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
      note: json['note'] as String? ?? '',
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}
