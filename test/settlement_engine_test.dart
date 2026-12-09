import 'package:flutter_test/flutter_test.dart';
import 'package:splitty/models/expense.dart';
import 'package:splitty/models/group_member.dart';
import 'package:splitty/models/split_calculator.dart';
import 'package:splitty/models/split_group.dart';
import 'package:splitty/services/settlement_engine.dart';

void main() {
  group('SettlementEngine', () {
    test('5-friend room advance + peer transfers scenario', () {
      const hamza = GroupMember(id: 'hamza', name: 'Hamza');
      const prashant = GroupMember(id: 'prashant', name: 'Prashant');
      const krishna = GroupMember(id: 'krishna', name: 'Krishna');
      const arivoli = GroupMember(id: 'arivoli', name: 'Arivoli');
      const ameen = GroupMember(id: 'ameen', name: 'Ameen');
      final allIds = ['hamza', 'prashant', 'krishna', 'arivoli', 'ameen'];
      final now = DateTime(2026, 12, 10);

      final group = SplitGroup(
        id: 'g1',
        name: 'Trip',
        inviteCode: 'TRIP01',
        members: const [hamza, prashant, krishna, arivoli, ameen],
        expenses: [
          Expense(
            id: 'e1',
            title: 'Room Advance',
            kind: TransactionKind.expense,
            payers: const [
              PayerEntry(memberId: 'arivoli', amount: 5000),
              PayerEntry(memberId: 'hamza', amount: 3750),
            ],
            expectedTotalAmount: 15000,
            splitType: SplitType.equal,
            involvedMemberIds: allIds,
            createdByMemberId: 'hamza',
            createdAt: now,
            updatedAt: now,
          ),
          Expense(
            id: 't1',
            title: 'To Prashant',
            kind: TransactionKind.transfer,
            payers: const [PayerEntry(memberId: 'hamza', amount: 1000)],
            recipientMemberId: 'prashant',
            involvedMemberIds: const ['hamza', 'prashant'],
            createdByMemberId: 'hamza',
            createdAt: now,
            updatedAt: now,
          ),
          Expense(
            id: 't2',
            title: 'To Prashant',
            kind: TransactionKind.transfer,
            payers: const [PayerEntry(memberId: 'krishna', amount: 1000)],
            recipientMemberId: 'prashant',
            involvedMemberIds: const ['krishna', 'prashant'],
            createdByMemberId: 'krishna',
            createdAt: now,
            updatedAt: now,
          ),
          Expense(
            id: 't3',
            title: 'To Hamza',
            kind: TransactionKind.transfer,
            payers: const [PayerEntry(memberId: 'ameen', amount: 2000)],
            recipientMemberId: 'hamza',
            involvedMemberIds: const ['ameen', 'hamza'],
            createdByMemberId: 'ameen',
            createdAt: now,
            updatedAt: now,
          ),
        ],
        createdAt: now,
        updatedAt: now,
      );

      final summary = SettlementEngine.calculate(group);
      expect(summary.totalSpentSoFar, 8750);
      expect(summary.remainingOnPartialBills, 6250);

      final byId = {
        for (final b in summary.memberBalances) b.member.id: b.netBalance,
      };
      expect(byId['arivoli'], 3250);
      expect(byId['hamza'], 1000);
      expect(byId['krishna'], -750);
      expect(byId['ameen'], 250);
      expect(byId['prashant'], -3750);

      // Total settled should equal total positive balances (3250 + 1000 + 250 = 4500)
      final totalSettled =
          summary.settlements.fold(0.0, (s, i) => s + i.amount);
      expect(totalSettled, 4500);
    });

    test('Proportional split allocates by weights accurately', () {
      final shares = SplitCalculator.allocateAmount(
        totalAmount: 1000,
        splitType: SplitType.proportional,
        involvedMemberIds: const ['a', 'b', 'c'],
        customWeights: const {'a': 2, 'b': 1, 'c': 1},
      );
      expect(shares['a'], 500);
      expect(shares['b'], 250);
      expect(shares['c'], 250);
    });
  });
}
