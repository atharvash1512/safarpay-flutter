import 'package:flutter/material.dart';
import 'package:myapp/grpmodel.dart';
import 'package:myapp/services/firestore_service.dart';

class HomePage extends StatelessWidget {
  const HomePage({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final Color primaryPurple = const Color(0xFF982598);
    final Color softPink = const Color(0xFFE491C9);
    final Color lightBg = const Color(0xFFF7F2F8);
    final service = FirestoreService();

    return StreamBuilder<AppUserModel?>(
      stream: service.watchCurrentUser(),
      builder: (context, userSnapshot) {
        final user = userSnapshot.data;

        return StreamBuilder<List<GroupModel>>(
          stream: service.watchUserGroups(),
          builder: (context, groupSnapshot) {
            final groups = groupSnapshot.data ?? const <GroupModel>[];

            return Scaffold(
              backgroundColor: lightBg,
              body: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: ListView(
                    children: [
                      const SizedBox(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Safar Pay',
                                style: TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.bold,
                                  color: primaryPurple,
                                ),
                              ),
                              Text(
                                'Split smart. Travel easy.',
                                style: TextStyle(
                                  color: Colors.grey[600],
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                          CircleAvatar(
                            radius: 34,
                            backgroundColor: softPink.withOpacity(0.3),
                            child: Text(
                              _initials(user?.name ?? 'U'),
                              style: TextStyle(
                                color: primaryPurple,
                                fontWeight: FontWeight.bold,
                                fontSize: 20,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 15),
                      Text(
                        user?.name ?? 'User Name',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 20),
                      FutureBuilder<DashboardSummary>(
                        future: service.buildDashboardSummary(groups),
                        builder: (context, summarySnapshot) {
                          final summary = summarySnapshot.data ??
                              DashboardSummary(
                                youOwe: 0,
                                youAreOwed: 0,
                                totalSpent: 0,
                                groupCount: groups.length,
                              );
                          return _balanceCard(
                            primaryPurple: primaryPurple,
                            softPink: softPink,
                            youOwe: summary.youOwe,
                            youAreOwed: summary.youAreOwed,
                          );
                        },
                      ),
                      const SizedBox(height: 30),
                      const Text(
                        'Friends',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 15),
                      SizedBox(
                        height: 70,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: _friendNames(groups, user?.uid ?? '')
                              .map(
                                (friend) => Padding(
                                  padding: const EdgeInsets.only(right: 12),
                                  child: CircleAvatar(
                                    radius: 28,
                                    backgroundColor: softPink.withOpacity(0.3),
                                    child: Text(
                                      _initials(friend),
                                      style: TextStyle(
                                        color: primaryPurple,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      ),
                      const SizedBox(height: 30),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Your Groups',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              Navigator.pushNamed(context, '/creategrp');
                            },
                            child: Text(
                              'Create',
                              style: TextStyle(color: primaryPurple),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 15),
                      if (groups.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Text('No groups yet. Create or join one to start splitting expenses.'),
                        ),
                      ...groups.map((group) {
                        return GestureDetector(
                          onTap: () {
                            Navigator.pushNamed(context, '/settlement', arguments: group);
                          },
                          child: _groupTile(
                            primaryPurple: primaryPurple,
                            softPink: softPink,
                            title: group.name,
                            subtitle: 'Group code: ${group.code}',
                          ),
                        );
                      }),
                      const SizedBox(height: 100),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _balanceCard({
    required Color primaryPurple,
    required Color softPink,
    required double youOwe,
    required double youAreOwed,
  }) {
    final netBalance = youAreOwed - youOwe;
    return Container(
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
            'Your Balance',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _balanceColumn('You Owe', youOwe),
              Container(
                height: 40,
                width: 1,
                color: Colors.white38,
              ),
              _balanceColumn('You Are Owed', youAreOwed),
            ],
          ),
          const SizedBox(height: 15),
          const Divider(color: Colors.white38),
          const SizedBox(height: 10),
          Text(
            'Net Balance: ${netBalance >= 0 ? '+' : '-'} Rs ${netBalance.abs().toStringAsFixed(0)}',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _balanceColumn(String title, double amount) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(color: Colors.white70),
        ),
        const SizedBox(height: 5),
        Text(
          'Rs ${amount.toStringAsFixed(0)}',
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      ],
    );
  }

  Widget _groupTile({
    required Color primaryPurple,
    required Color softPink,
    required String title,
    required String subtitle,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      padding: const EdgeInsets.symmetric(
        horizontal: 18,
        vertical: 16,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: softPink.withOpacity(0.3),
            child: Icon(
              Icons.group,
              color: primaryPurple,
            ),
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: Colors.grey,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.arrow_forward_ios,
            size: 16,
            color: Colors.grey,
          ),
        ],
      ),
    );
  }

  List<String> _friendNames(List<GroupModel> groups, String currentUserId) {
    final friends = <String>{};
    for (final group in groups) {
      for (final member in group.members) {
        if (member.uid != currentUserId) {
          friends.add(member.name);
        }
      }
    }
    return friends.take(8).toList();
  }

  String _initials(String value) {
    final parts = value.trim().split(RegExp(r'\s+')).where((part) => part.isNotEmpty).toList();
    if (parts.isEmpty) {
      return 'U';
    }
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }
}
