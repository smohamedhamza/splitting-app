import 'estimated_budget_item.dart';
import 'expense.dart';
import 'group_member.dart';

class SplitGroup {
  final String id;
  final String name;
  final String description;
  final String emoji;
  final String inviteCode;
  final String currencySymbol;
  final List<GroupMember> members;
  final List<Expense> expenses;
  final List<EstimatedBudgetItem> budgetItems;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int version;

  const SplitGroup({
    required this.id,
    required this.name,
    this.description = '',
    this.emoji = '✈️',
    required this.inviteCode,
    this.currencySymbol = '₹',
    required this.members,
    this.expenses = const [],
    this.budgetItems = const [],
    required this.createdAt,
    required this.updatedAt,
    this.version = 1,
  });

  SplitGroup copyWith({
    String? name,
    String? description,
    String? emoji,
    String? currencySymbol,
    List<GroupMember>? members,
    List<Expense>? expenses,
    List<EstimatedBudgetItem>? budgetItems,
    DateTime? updatedAt,
    int? version,
  }) {
    return SplitGroup(
      id: id,
      name: name ?? this.name,
      description: description ?? this.description,
      emoji: emoji ?? this.emoji,
      inviteCode: inviteCode,
      currencySymbol: currencySymbol ?? this.currencySymbol,
      members: members ?? this.members,
      expenses: expenses ?? this.expenses,
      budgetItems: budgetItems ?? this.budgetItems,
      createdAt: createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
      version: version ?? (this.version + 1),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'emoji': emoji,
        'inviteCode': inviteCode,
        'currencySymbol': currencySymbol,
        'members': members.map((m) => m.toJson()).toList(),
        'expenses': expenses.map((e) => e.toJson()).toList(),
        'budgetItems': budgetItems.map((b) => b.toJson()).toList(),
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'version': version,
      };

  factory SplitGroup.fromJson(Map<String, dynamic> json) {
    return SplitGroup(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String? ?? '',
      emoji: json['emoji'] as String? ?? '✈️',
      inviteCode: json['inviteCode'] as String? ?? 'TRIP01',
      currencySymbol: json['currencySymbol'] as String? ?? '₹',
      members: (json['members'] as List<dynamic>? ?? [])
          .map((m) => GroupMember.fromJson(m as Map<String, dynamic>))
          .toList(),
      expenses: (json['expenses'] as List<dynamic>? ?? [])
          .map((e) => Expense.fromJson(e as Map<String, dynamic>))
          .toList(),
      budgetItems: (json['budgetItems'] as List<dynamic>? ?? [])
          .map((b) => EstimatedBudgetItem.fromJson(b as Map<String, dynamic>))
          .toList(),
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          DateTime.now(),
      version: json['version'] as int? ?? 1,
    );
  }
}
