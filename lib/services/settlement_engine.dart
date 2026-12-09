import '../models/expense.dart';
import '../models/group_member.dart';
import '../models/split_group.dart';

class MemberBalance {
  final GroupMember member;
  final double paidToVendors;
  final double paidToFriends;
  final double receivedFromFriends;
  final double expenseShare;
  final double netBalance;
  final double estimatedShare;

  const MemberBalance({
    required this.member,
    required this.paidToVendors,
    required this.paidToFriends,
    required this.receivedFromFriends,
    required this.expenseShare,
    required this.netBalance,
    required this.estimatedShare,
  });

  double get netPaidOut => paidToVendors + paidToFriends - receivedFromFriends;
}

class SettlementInstruction {
  final GroupMember fromMember;
  final GroupMember toMember;
  final double amount;

  const SettlementInstruction({
    required this.fromMember,
    required this.toMember,
    required this.amount,
  });
}

class GroupSummary {
  final double totalSpentSoFar;
  final double totalExpectedFromPartialExpenses;
  final double totalTransfers;
  final double totalEstimatedBudget;
  final List<MemberBalance> memberBalances;
  final List<SettlementInstruction> settlements;

  const GroupSummary({
    required this.totalSpentSoFar,
    required this.totalExpectedFromPartialExpenses,
    required this.totalTransfers,
    required this.totalEstimatedBudget,
    required this.memberBalances,
    required this.settlements,
  });

  double get remainingBudget =>
      (totalEstimatedBudget - totalSpentSoFar).clamp(0.0, double.infinity);

  double get remainingOnPartialBills =>
      (totalExpectedFromPartialExpenses - totalSpentSoFar)
          .clamp(0.0, double.infinity);
}

class SettlementEngine {
  static GroupSummary calculate(SplitGroup group) {
    final membersById = {for (final m in group.members) m.id: m};
    final paidToVendors = {for (final m in group.members) m.id: 0.0};
    final paidToFriends = {for (final m in group.members) m.id: 0.0};
    final receivedFromFriends = {for (final m in group.members) m.id: 0.0};
    final expenseShare = {for (final m in group.members) m.id: 0.0};
    final estimatedShare = {for (final m in group.members) m.id: 0.0};

    double totalSpentSoFar = 0.0;
    double totalExpectedFromPartial = 0.0;
    double totalTransfers = 0.0;

    for (final exp in group.expenses) {
      if (exp.kind == TransactionKind.transfer) {
        final recipientId = exp.recipientMemberId;
        for (final payer in exp.payers) {
          if (paidToFriends.containsKey(payer.memberId)) {
            paidToFriends[payer.memberId] =
                paidToFriends[payer.memberId]! + payer.amount;
          }
          if (recipientId != null &&
              receivedFromFriends.containsKey(recipientId)) {
            receivedFromFriends[recipientId] =
                receivedFromFriends[recipientId]! + payer.amount;
          }
          totalTransfers += payer.amount;
        }
      } else {
        for (final payer in exp.payers) {
          if (paidToVendors.containsKey(payer.memberId)) {
            paidToVendors[payer.memberId] =
                paidToVendors[payer.memberId]! + payer.amount;
          }
        }
        totalSpentSoFar += exp.totalPaid;
        totalExpectedFromPartial += exp.expectedTotalAmount ?? exp.totalPaid;

        final shares = exp.computeShares();
        shares.forEach((memberId, shareAmt) {
          if (expenseShare.containsKey(memberId)) {
            expenseShare[memberId] = expenseShare[memberId]! + shareAmt;
          }
        });
      }
    }

    double totalEstimatedBudget = 0.0;
    for (final item in group.budgetItems) {
      totalEstimatedBudget += item.estimatedAmount;
      final shares = item.computeEstimatedShares();
      shares.forEach((memberId, shareAmt) {
        if (estimatedShare.containsKey(memberId)) {
          estimatedShare[memberId] = estimatedShare[memberId]! + shareAmt;
        }
      });
    }

    final balances = <MemberBalance>[];
    final netCents = <String, int>{};

    for (final m in group.members) {
      final pVendor = paidToVendors[m.id] ?? 0.0;
      final pFriend = paidToFriends[m.id] ?? 0.0;
      final rFriend = receivedFromFriends[m.id] ?? 0.0;
      final share = expenseShare[m.id] ?? 0.0;
      final net = pVendor + pFriend - rFriend - share;

      balances.add(
        MemberBalance(
          member: m,
          paidToVendors: pVendor,
          paidToFriends: pFriend,
          receivedFromFriends: rFriend,
          expenseShare: share,
          netBalance: double.parse(net.toStringAsFixed(2)),
          estimatedShare:
              double.parse((estimatedShare[m.id] ?? 0.0).toStringAsFixed(2)),
        ),
      );
      netCents[m.id] = (net * 100).round();
    }

    final settlements = _computeMinCashFlow(netCents, membersById);

    return GroupSummary(
      totalSpentSoFar: totalSpentSoFar,
      totalExpectedFromPartialExpenses: totalExpectedFromPartial,
      totalTransfers: totalTransfers,
      totalEstimatedBudget: totalEstimatedBudget,
      memberBalances: balances,
      settlements: settlements,
    );
  }

  static List<SettlementInstruction> _computeMinCashFlow(
    Map<String, int> netCents,
    Map<String, GroupMember> membersById,
  ) {
    final creditors = <MapEntry<String, int>>[];
    final debtors = <MapEntry<String, int>>[];

    netCents.forEach((id, cents) {
      if (cents > 1) {
        creditors.add(MapEntry(id, cents));
      } else if (cents < -1) {
        debtors.add(MapEntry(id, -cents)); // store positive owed amount
      }
    });

    creditors.sort((a, b) => b.value.compareTo(a.value));
    debtors.sort((a, b) => b.value.compareTo(a.value));

    final instructions = <SettlementInstruction>[];
    int i = 0;
    int j = 0;

    while (i < debtors.length && j < creditors.length) {
      final debtor = debtors[i];
      final creditor = creditors[j];
      final transferCents =
          debtor.value < creditor.value ? debtor.value : creditor.value;

      if (transferCents > 1) {
        final fromM = membersById[debtor.key];
        final toM = membersById[creditor.key];
        if (fromM != null && toM != null) {
          instructions.add(
            SettlementInstruction(
              fromMember: fromM,
              toMember: toM,
              amount: transferCents / 100.0,
            ),
          );
        }
      }

      final remDebtor = debtor.value - transferCents;
      final remCreditor = creditor.value - transferCents;

      debtors[i] = MapEntry(debtor.key, remDebtor);
      creditors[j] = MapEntry(creditor.key, remCreditor);

      if (remDebtor <= 1) i++;
      if (remCreditor <= 1) j++;
    }

    return instructions;
  }
}
