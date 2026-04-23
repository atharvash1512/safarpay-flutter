import 'package:flutter/material.dart';
import 'package:myapp/grpmodel.dart';
import 'package:myapp/services/auth_service.dart';
import 'package:myapp/services/firestore_service.dart';

class SettlementPage extends StatelessWidget {
  final GroupModel group;

  const SettlementPage({Key? key, required this.group}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final Color primaryPurple = const Color(0xFF982598);
    final Color softPink = const Color(0xFFE491C9);
    final Color lightBg = const Color(0xFFF7F2F8);
    final service = FirestoreService();
    final currentUserId = AuthService().currentUser?.uid ?? '';
    final isAdmin = group.createdBy == currentUserId;

    return StreamBuilder<List<ExpenseModel>>(
      stream: service.watchGroupExpenses(group.id, groupName: group.name),
      builder: (context, expenseSnapshot) {
        final expenses = expenseSnapshot.data ?? const <ExpenseModel>[];

        return StreamBuilder<List<SettlementModel>>(
          stream: service.watchGroupSettlements(group.id),
          builder: (context, settlementSnapshot) {
            final settlements = settlementSnapshot.data ?? const <SettlementModel>[];
            final balances = computeGroupBalance(
              currentUserId: currentUserId,
              expenses: expenses,
              settlements: settlements,
            );
            final totalYouOwe = balances.totalYouOwe;
            final totalOweYou = balances.totalOweYou;
            final net = totalOweYou - totalYouOwe;

            return DefaultTabController(
              length: 3,
              child: Scaffold(
                backgroundColor: lightBg,
                appBar: AppBar(
                  backgroundColor: primaryPurple,
                  title: Text(group.name),
                  actions: [
                    PopupMenuButton<String>(
                      onSelected: (value) {
                        if (value == 'members') {
                          _showMemberManagementDialog(
                            context: context,
                            group: group,
                            currentUserId: currentUserId,
                            service: service,
                          );
                        } else if (value == 'leave') {
                          _confirmLeaveGroup(
                            context: context,
                            group: group,
                            service: service,
                          );
                        } else if (value == 'delete') {
                          _confirmDeleteGroup(
                            context: context,
                            group: group,
                            service: service,
                          );
                        }
                      },
                      itemBuilder: (context) => [
                        if (isAdmin)
                          const PopupMenuItem(
                            value: 'members',
                            child: Text('Manage Members'),
                          ),
                        if (!isAdmin)
                          const PopupMenuItem(
                            value: 'leave',
                            child: Text('Leave Group'),
                          ),
                        if (isAdmin)
                          const PopupMenuItem(
                            value: 'delete',
                            child: Text('Delete Group'),
                          ),
                      ],
                    ),
                  ],
                ),
                floatingActionButton: FloatingActionButton.extended(
                  backgroundColor: primaryPurple,
                  foregroundColor: Colors.white,
                  icon: const Icon(Icons.add),
                  label: const Text(
                    'Add Expense',
                    style: TextStyle(color: Colors.white),
                  ),
                  onPressed: () {
                    Navigator.pushNamed(context, '/addexpense', arguments: group);
                  },
                ),
                body: Column(
                  children: [
                    Container(
                      margin: const EdgeInsets.all(20),
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [primaryPurple, softPink],
                        ),
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Group Balance',
                            style: TextStyle(color: Colors.white70),
                          ),
                          const SizedBox(height: 18),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              _balanceColumn('You Owe', totalYouOwe),
                              Container(
                                height: 40,
                                width: 1,
                                color: Colors.white38,
                              ),
                              _balanceColumn('You Are Owed', totalOweYou),
                            ],
                          ),
                          const SizedBox(height: 15),
                          const Divider(color: Colors.white38),
                          const SizedBox(height: 10),
                          Text(
                            'Net Balance: ${net >= 0 ? '+' : '-'} Rs ${net.abs().toStringAsFixed(0)}',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Group code: ${group.code}',
                            style: const TextStyle(color: Colors.white70),
                          ),
                        ],
                      ),
                    ),
                    if (isAdmin)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Container(
                          height: 50,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [
                                Color(0xFF7B1FA2),
                                Color(0xFF982598),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: ElevatedButton.icon(
                            icon: const Icon(Icons.handshake, color: Colors.white),
                            label: const Text(
                              'Settle All Balances',
                              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                            ),
                            onPressed: totalYouOwe == 0 && totalOweYou == 0
                                ? null
                                : () async {
                                    await service.settleGroupBalances(
                                      group: group,
                                      youOweMap: balances.youOweMap,
                                      oweYouMap: balances.oweYouMap,
                                    );
                                  },
                          ),
                        ),
                      ),
                    const SizedBox(height: 10),
                    TabBar(
                      labelColor: primaryPurple,
                      indicatorColor: primaryPurple,
                      tabs: const [
                        Tab(text: 'All'),
                        Tab(text: 'I Owe'),
                        Tab(text: 'Owe Me'),
                      ],
                    ),
                    Expanded(
                      child: TabBarView(
                        children: [
                          _allTab(context, expenses, primaryPurple, service),
                          _peopleTab(
                            context,
                            balances.youOweMap,
                            true,
                            primaryPurple,
                            service,
                            settlements,
                            currentUserId,
                          ),
                          _peopleTab(
                            context,
                            balances.oweYouMap,
                            false,
                            primaryPurple,
                            service,
                            settlements,
                            currentUserId,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _balanceColumn(String title, double amount) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(color: Colors.white70)),
        const SizedBox(height: 5),
        Text(
          'Rs ${amount.toStringAsFixed(0)}',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
        ),
      ],
    );
  }

  Widget _allTab(BuildContext context, List<ExpenseModel> expenses, Color primaryPurple, FirestoreService service) {
    if (expenses.isEmpty) {
      return const Center(child: Text('No expenses yet'));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(15),
      itemCount: expenses.length,
      itemBuilder: (context, index) {
        final exp = expenses[index];

        return Container(
          margin: const EdgeInsets.only(bottom: 15),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      exp.title,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                  ),
                  Text(
                    'Rs ${exp.amount.toStringAsFixed(0)}',
                    style: TextStyle(
                      color: primaryPurple,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.more_vert),
                    onPressed: () {
                      _showExpenseActions(
                        context: context,
                        service: service,
                        expense: exp,
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text('Category: ${exp.category}'),
              if (exp.description.isNotEmpty) Text('Desc: ${exp.description}'),
              Text('Paid by: ${exp.paidByName}'),
              Text('Date: ${exp.date.day}/${exp.date.month}/${exp.date.year}'),
              Text('Split between: ${exp.participants.join(', ')}'),
            ],
          ),
        );
      },
    );
  }

  Widget _peopleTab(
    BuildContext context,
    Map<String, double> balances,
    bool isOwe,
    Color primaryPurple,
    FirestoreService service,
    List<SettlementModel> settlements,
    String currentUserId,
  ) {
    if (balances.isEmpty) {
      return Center(
        child: Text(isOwe ? 'You owe nothing' : 'No one owes you'),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(15),
      children: balances.entries
          .map(
            (e) => _personCard(
              context,
              e.key,
              e.value,
              isOwe,
              primaryPurple,
              service,
              settlements,
              currentUserId,
            ),
          )
          .toList(),
    );
  }

  Widget _personCard(
    BuildContext context,
    String name,
    double amount,
    bool isOwe,
    Color primaryPurple,
    FirestoreService service,
    List<SettlementModel> settlements,
    String currentUserId,
  ) {
    SettlementModel? pendingSettlement;
    for (final settlement in settlements) {
      if (settlement.status == 'pending' &&
          settlement.fromUserId == currentUserId &&
          settlement.toUserName == name) {
        pendingSettlement = settlement;
        break;
      }
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          CircleAvatar(
            child: Text(name.substring(0, 1).toUpperCase()),
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
                Text(
                  'Rs ${amount.toStringAsFixed(0)}',
                  style: TextStyle(
                    color: isOwe ? Colors.red : Colors.green,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          if (isOwe)
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryPurple,
                foregroundColor: Colors.white,
              ),
              onPressed: pendingSettlement == null
                  ? null
                  : () {
                      _showRecordPaymentDialog(
                        context: context,
                        settlement: pendingSettlement!,
                        service: service,
                      );
                    },
              child: const Text('Pay'),
            )
        ],
      ),
    );
  }

  void _showExpenseActions({
    required BuildContext context,
    required FirestoreService service,
    required ExpenseModel expense,
  }) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('Edit Expense'),
              onTap: () {
                Navigator.pop(context);
                Navigator.pushNamed(
                  context,
                  '/addexpense',
                  arguments: {
                    'group': group,
                    'expense': expense,
                  },
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete, color: Colors.red),
              title: const Text('Delete Expense'),
              onTap: () async {
                Navigator.pop(context);
                final confirm = await showDialog<bool>(
                      context: context,
                      builder: (_) => AlertDialog(
                        title: const Text('Delete Expense'),
                        content: Text('Delete "${expense.title}"?'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: const Text('Cancel'),
                          ),
                          ElevatedButton(
                            onPressed: () => Navigator.pop(context, true),
                            child: const Text('Delete'),
                          ),
                        ],
                      ),
                    ) ??
                    false;

                if (!confirm) {
                  return;
                }

                try {
                  await service.deleteExpense(groupId: group.id, expenseId: expense.id);
                  if (!context.mounted) {
                    return;
                  }
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Expense deleted')),
                  );
                } catch (e) {
                  if (!context.mounted) {
                    return;
                  }
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Failed to delete expense: $e')),
                  );
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showRecordPaymentDialog({
    required BuildContext context,
    required SettlementModel settlement,
    required FirestoreService service,
  }) {
    final noteController = TextEditingController();

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Record Payment'),
        content: TextField(
          controller: noteController,
          decoration: const InputDecoration(labelText: 'Reference note'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              try {
                await service.recordPayment(
                  groupId: group.id,
                  settlementId: settlement.id,
                  referenceNote: noteController.text.trim(),
                );
                if (!context.mounted) {
                  return;
                }
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Payment recorded')),
                );
              } catch (e) {
                if (!context.mounted) {
                  return;
                }
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Failed to record payment: $e')),
                );
              }
            },
            child: const Text('Mark Paid'),
          ),
        ],
      ),
    );
  }

  void _showMemberManagementDialog({
    required BuildContext context,
    required GroupModel group,
    required String currentUserId,
    required FirestoreService service,
  }) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              leading: const Icon(Icons.person_add_alt_1),
              title: const Text('Add Member'),
              onTap: () {
                Navigator.pop(context);
                _showAddMemberDialog(
                  context: context,
                  group: group,
                  service: service,
                );
              },
            ),
            const Divider(),
            ...group.members
                .where((member) => member.uid != currentUserId)
                .map(
                  (member) => ListTile(
                    title: Text(member.name),
                    subtitle: Text(member.email.isEmpty ? member.status : member.email),
                    trailing: const Icon(Icons.remove_circle_outline, color: Colors.red),
                    onTap: () async {
                      try {
                        await service.removeMemberFromGroup(groupId: group.id, memberUid: member.uid);
                        if (!context.mounted) {
                          return;
                        }
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('${member.name} removed')),
                        );
                      } catch (e) {
                        if (!context.mounted) {
                          return;
                        }
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Failed to remove member: $e')),
                        );
                      }
                    },
                  ),
                ),
          ],
        ),
      ),
    );
  }

  void _showAddMemberDialog({
    required BuildContext context,
    required GroupModel group,
    required FirestoreService service,
  }) {
    final nameController = TextEditingController();
    final emailController = TextEditingController();

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Add Member'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: const InputDecoration(labelText: 'Name'),
            ),
            TextField(
              controller: emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final name = nameController.text.trim();
              final email = emailController.text.trim().toLowerCase();
              if (name.isEmpty && email.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Enter a name or email')),
                );
                return;
              }

              try {
                await service.addPeopleToGroup(
                  groupId: group.id,
                  peopleNames: name.isEmpty ? const [] : [name],
                  peopleEmails: email.isEmpty ? const [] : [email],
                );
                if (!context.mounted) {
                  return;
                }
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Member added')),
                );
              } catch (e) {
                if (!context.mounted) {
                  return;
                }
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Failed to add member: $e')),
                );
              }
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  void _confirmLeaveGroup({
    required BuildContext context,
    required GroupModel group,
    required FirestoreService service,
  }) async {
    final confirm = await showDialog<bool>(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('Leave Group'),
            content: Text('Leave "${group.name}"?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Leave'),
              ),
            ],
          ),
        ) ??
        false;

    if (!confirm) {
      return;
    }

    try {
      await service.leaveGroup(group.id);
      if (!context.mounted) {
        return;
      }
      Navigator.pop(context);
    } catch (e) {
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to leave group: $e')),
      );
    }
  }

  void _confirmDeleteGroup({
    required BuildContext context,
    required GroupModel group,
    required FirestoreService service,
  }) async {
    final confirm = await showDialog<bool>(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('Delete Group'),
            content: Text('Delete "${group.name}" permanently?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Delete'),
              ),
            ],
          ),
        ) ??
        false;

    if (!confirm) {
      return;
    }

    try {
      await service.deleteGroup(group.id);
      if (!context.mounted) {
        return;
      }
      Navigator.pop(context);
    } catch (e) {
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to delete group: $e')),
      );
    }
  }
}
