import 'package:flutter_test/flutter_test.dart';
import 'package:myapp/grpmodel.dart';

void main() {
  test('computeGroupBalance calculates owed amounts from expenses', () {
    final expenses = [
      ExpenseModel(
        id: 'expense_1',
        groupId: 'group_1',
        groupName: 'Trip',
        title: 'Dinner',
        category: 'Food',
        description: '',
        amount: 300,
        date: DateTime(2026, 4, 7),
        paidById: 'user_a',
        paidByName: 'Alice',
        paidByAvatar: '',
        participants: const ['Alice', 'Bob', 'Cara'],
        participantIds: const ['user_a', 'user_b', 'user_c'],
      ),
    ];

    final result = computeGroupBalance(
      currentUserId: 'user_b',
      expenses: expenses,
    );

    expect(result.totalYouOwe, 100);
    expect(result.totalOweYou, 0);
  });

  test('computeGroupBalance removes paid settlements from outstanding balances', () {
    final expenses = [
      ExpenseModel(
        id: 'expense_1',
        groupId: 'group_1',
        groupName: 'Trip',
        title: 'Dinner',
        category: 'Food',
        description: '',
        amount: 300,
        date: DateTime(2026, 4, 7),
        paidById: 'user_a',
        paidByName: 'Alice',
        paidByAvatar: '',
        participants: const ['Alice', 'Bob', 'Cara'],
        participantIds: const ['user_a', 'user_b', 'user_c'],
      ),
    ];

    final result = computeGroupBalance(
      currentUserId: 'user_b',
      expenses: expenses,
      settlements: [
        SettlementModel(
          id: 'settlement_1',
          groupId: 'group_1',
          fromUserId: 'user_b',
          fromUserName: 'Bob',
          toUserId: 'user_a',
          toUserName: 'Alice',
          amount: 75,
          status: 'paid',
          createdAt: DateTime(2026, 4, 7),
        ),
      ],
    );

    expect(result.totalYouOwe, 25);
    expect(result.totalOweYou, 0);
  });

  test('computeGroupBalance ignores pending settlements until they are paid', () {
    final expenses = [
      ExpenseModel(
        id: 'expense_1',
        groupId: 'group_1',
        groupName: 'Trip',
        title: 'Cab',
        category: 'Travel',
        description: '',
        amount: 200,
        date: DateTime(2026, 4, 7),
        paidById: 'user_a',
        paidByName: 'Alice',
        paidByAvatar: '',
        participants: const ['Alice', 'Bob'],
        participantIds: const ['user_a', 'user_b'],
      ),
    ];

    final result = computeGroupBalance(
      currentUserId: 'user_b',
      expenses: expenses,
      settlements: [
        SettlementModel(
          id: 'settlement_1',
          groupId: 'group_1',
          fromUserId: 'user_b',
          fromUserName: 'Bob',
          toUserId: 'user_a',
          toUserName: 'Alice',
          amount: 100,
          createdAt: DateTime(2026, 4, 7),
        ),
      ],
    );

    expect(result.totalYouOwe, 100);
    expect(result.totalOweYou, 0);
  });

  test('ExpenseModel supports soft delete state', () {
    final expense = ExpenseModel(
      id: 'expense_1',
      groupId: 'group_1',
      groupName: 'Trip',
      title: 'Deleted',
      category: 'Other',
      description: '',
      amount: 100,
      date: DateTime(2026, 4, 7),
      paidById: 'user_a',
      paidByName: 'Alice',
      paidByAvatar: '',
      participants: const ['Alice', 'Bob'],
      participantIds: const ['user_a', 'user_b'],
      isDeleted: true,
    );

    expect(expense.isDeleted, isTrue);
  });
}
