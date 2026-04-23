import 'package:flutter/material.dart';
import 'package:myapp/grpmodel.dart';
import 'package:myapp/services/firestore_service.dart';

class ActivityPage extends StatefulWidget {
  const ActivityPage({super.key});

  @override
  State<ActivityPage> createState() => _ActivityPageState();
}

class _ActivityPageState extends State<ActivityPage> {
  final FirestoreService _service = FirestoreService();
  String _selectedFilter = 'all';

  @override
  Widget build(BuildContext context) {
    const primaryPurple = Color(0xFF982598);
    const softPink = Color(0xFFE491C9);
    const lightBg = Color(0xFFF7F2F8);
    const surfaceTint = Color(0xFFFFF8FD);

    return Scaffold(
      backgroundColor: lightBg,
      body: SafeArea(
        child: StreamBuilder<List<ActivityModel>>(
          stream: _service.watchUserActivities(),
          builder: (context, snapshot) {
            final activities = snapshot.data ?? const <ActivityModel>[];
            final filteredActivities = _filteredActivities(activities);
            final sections = _buildSections(filteredActivities);

            return CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _header(primaryPurple),
                        const SizedBox(height: 20),
                        _summaryBand(
                          activities: activities,
                          filteredActivities: filteredActivities,
                          primaryPurple: primaryPurple,
                          softPink: softPink,
                          surfaceTint: surfaceTint,
                        ),
                        const SizedBox(height: 20),
                        _filterRow(primaryPurple),
                        const SizedBox(height: 18),
                        Text(
                          filteredActivities.isEmpty
                              ? 'Nothing to show yet'
                              : 'Recent timeline',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _timelineSubtitle(filteredActivities.length),
                          style: TextStyle(
                            color: Colors.grey.shade700,
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                    ),
                  ),
                ),
                if (snapshot.connectionState == ConnectionState.waiting &&
                    activities.isEmpty)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (filteredActivities.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: _emptyState(
                      primaryPurple: primaryPurple,
                      softPink: softPink,
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 120),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate((context, index) {
                        final section = sections[index];
                        return _section(
                          section: section,
                          primaryPurple: primaryPurple,
                          softPink: softPink,
                        );
                      }, childCount: sections.length),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _header(Color primaryPurple) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Activity',
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.bold,
                  color: primaryPurple,
                  height: 1,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Track expenses, settlements, and group changes across your trips.',
                style: TextStyle(
                  color: Colors.grey.shade700,
                  fontSize: 14,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: primaryPurple.withOpacity(0.08),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Icon(Icons.insights_rounded, color: primaryPurple, size: 26),
        ),
      ],
    );
  }

  Widget _summaryBand({
    required List<ActivityModel> activities,
    required List<ActivityModel> filteredActivities,
    required Color primaryPurple,
    required Color softPink,
    required Color surfaceTint,
  }) {
    final weeklyCount = activities.where((activity) {
      return DateTime.now().difference(activity.timestamp).inDays < 7;
    }).length;
    final expenseCount = activities
        .where((activity) => activity.type == 'expense')
        .length;
    final settlementCount = activities
        .where((activity) => activity.type == 'settlement')
        .length;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [primaryPurple, softPink],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: primaryPurple.withOpacity(0.22),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Activity Overview',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${filteredActivities.length} events in view',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _miniStatCard(
                  label: 'This week',
                  value: weeklyCount.toString(),
                  background: surfaceTint.withOpacity(0.18),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _miniStatCard(
                  label: 'Expenses',
                  value: expenseCount.toString(),
                  background: surfaceTint.withOpacity(0.14),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _miniStatCard(
                  label: 'Settled',
                  value: settlementCount.toString(),
                  background: surfaceTint.withOpacity(0.10),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _miniStatCard({
    required String label,
    required String value,
    required Color background,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _filterRow(Color primaryPurple) {
    final filters = <Map<String, String>>[
      {'id': 'all', 'label': 'All'},
      {'id': 'expense', 'label': 'Expenses'},
      {'id': 'settlement', 'label': 'Settlements'},
      {'id': 'group', 'label': 'Groups'},
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: filters.map((filter) {
          final isSelected = _selectedFilter == filter['id'];
          return Padding(
            padding: const EdgeInsets.only(right: 10),
            child: ChoiceChip(
              label: Text(filter['label']!),
              selected: isSelected,
              showCheckmark: false,
              backgroundColor: Colors.white,
              selectedColor: primaryPurple,
              labelStyle: TextStyle(
                color: isSelected ? Colors.white : Colors.grey.shade800,
                fontWeight: FontWeight.w600,
              ),
              side: BorderSide(
                color: isSelected ? primaryPurple : Colors.transparent,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              onSelected: (_) {
                setState(() {
                  _selectedFilter = filter['id']!;
                });
              },
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _emptyState({required Color primaryPurple, required Color softPink}) {
    final isFiltered = _selectedFilter != 'all';

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
      child: Center(
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: primaryPurple.withOpacity(0.08),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [softPink.withOpacity(0.45), Colors.white],
                  ),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.history_toggle_off_rounded,
                  color: primaryPurple,
                  size: 34,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                isFiltered ? 'No matching activity' : 'No activity yet',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                isFiltered
                    ? 'Try another filter to view expenses, settlements, or group updates.'
                    : 'Create a group, add expenses, or settle balances to start building your travel timeline.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade700, height: 1.45),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _section({
    required _ActivitySection section,
    required Color primaryPurple,
    required Color softPink,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              section.label,
              style: TextStyle(
                color: Colors.grey.shade700,
                fontWeight: FontWeight.w700,
                fontSize: 13,
                letterSpacing: 0.2,
              ),
            ),
          ),
          ...section.activities.map(
            (activity) => _activityCard(
              activity: activity,
              primaryPurple: primaryPurple,
              softPink: softPink,
            ),
          ),
        ],
      ),
    );
  }

  Widget _activityCard({
    required ActivityModel activity,
    required Color primaryPurple,
    required Color softPink,
  }) {
    final accentColor = _accentColor(activity.type, primaryPurple, softPink);
    final icon = _iconForType(activity.type);
    final amountText = activity.amount == null || activity.amount == 0
        ? null
        : 'Rs ${activity.amount!.toStringAsFixed(0)}';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: accentColor.withOpacity(0.10),
            blurRadius: 14,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: accentColor.withOpacity(0.14),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(icon, color: accentColor),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          style: const TextStyle(
                            fontSize: 15,
                            color: Colors.black87,
                            height: 1.35,
                          ),
                          children: [
                            TextSpan(
                              text: '${activity.userName} ',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            TextSpan(text: _getActionText(activity)),
                          ],
                        ),
                      ),
                    ),
                    if (amountText != null)
                      Container(
                        margin: const EdgeInsets.only(left: 10),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: accentColor.withOpacity(0.10),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          amountText,
                          style: TextStyle(
                            color: accentColor,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _tag(
                      icon: Icons.group_outlined,
                      label: activity.groupName.isEmpty
                          ? 'Shared activity'
                          : activity.groupName,
                      color: primaryPurple,
                    ),
                    _tag(
                      icon: Icons.schedule_rounded,
                      label: _formatTime(activity.timestamp),
                      color: Colors.teal,
                    ),
                    _tag(
                      icon: icon,
                      label: _typeLabel(activity.type),
                      color: accentColor,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tag({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  List<ActivityModel> _filteredActivities(List<ActivityModel> activities) {
    if (_selectedFilter == 'all') {
      return activities;
    }

    return activities
        .where((activity) => activity.type == _selectedFilter)
        .toList();
  }

  List<_ActivitySection> _buildSections(List<ActivityModel> activities) {
    final sections = <_ActivitySection>[];
    String? currentLabel;
    var bucket = <ActivityModel>[];

    for (final activity in activities) {
      final label = _dateSectionLabel(activity.timestamp);
      if (label != currentLabel) {
        if (bucket.isNotEmpty && currentLabel != null) {
          sections.add(
            _ActivitySection(label: currentLabel, activities: bucket),
          );
        }
        currentLabel = label;
        bucket = <ActivityModel>[activity];
      } else {
        bucket.add(activity);
      }
    }

    if (bucket.isNotEmpty && currentLabel != null) {
      sections.add(_ActivitySection(label: currentLabel, activities: bucket));
    }

    return sections;
  }

  String _timelineSubtitle(int count) {
    if (count == 0) {
      return 'Your latest group actions will appear here once you start using the app.';
    }
    if (_selectedFilter == 'all') {
      return 'A live feed of everything happening across your shared groups.';
    }
    return 'Showing $count ${_typeLabel(_selectedFilter).toLowerCase()} event${count == 1 ? '' : 's'}.';
  }

  String _getActionText(ActivityModel activity) {
    switch (activity.type) {
      case 'expense':
        if (activity.details == 'deleted an expense') {
          return 'deleted ${activity.title.isEmpty ? 'an expense' : activity.title}';
        }
        if (activity.details == 'edited an expense') {
          return 'updated ${activity.title.isEmpty ? 'an expense' : activity.title}';
        }
        return 'added ${activity.title.isEmpty ? 'an expense' : activity.title}';
      case 'settlement':
        if (activity.details == 'marked a settlement as paid') {
          return 'marked a settlement as paid';
        }
        return 'settled balances';
      case 'group':
        return activity.details;
      default:
        return activity.details;
    }
  }

  String _typeLabel(String type) {
    switch (type) {
      case 'expense':
        return 'Expense';
      case 'settlement':
        return 'Settlement';
      case 'group':
        return 'Group';
      default:
        return 'Activity';
    }
  }

  IconData _iconForType(String type) {
    switch (type) {
      case 'expense':
        return Icons.receipt_long_rounded;
      case 'settlement':
        return Icons.currency_exchange_rounded;
      case 'group':
        return Icons.group_rounded;
      default:
        return Icons.notifications_active_rounded;
    }
  }

  Color _accentColor(String type, Color primaryPurple, Color softPink) {
    switch (type) {
      case 'expense':
        return primaryPurple;
      case 'settlement':
        return const Color(0xFF14866D);
      case 'group':
        return softPink;
      default:
        return primaryPurple;
    }
  }

  String _formatTime(DateTime time) {
    final now = DateTime.now();
    final diff = now.difference(time);

    if (diff.inMinutes < 1) {
      return 'Just now';
    }
    if (diff.inMinutes < 60) {
      return '${diff.inMinutes} min${diff.inMinutes == 1 ? '' : 's'} ago';
    }
    if (diff.inHours < 24) {
      return '${diff.inHours} hr${diff.inHours == 1 ? '' : 's'} ago';
    }
    if (diff.inDays < 7) {
      return '${diff.inDays} day${diff.inDays == 1 ? '' : 's'} ago';
    }
    return _fullDateLabel(time);
  }

  String _dateSectionLabel(DateTime time) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(time.year, time.month, time.day);
    final diff = today.difference(target).inDays;

    if (diff == 0) {
      return 'Today';
    }
    if (diff == 1) {
      return 'Yesterday';
    }
    if (diff < 7) {
      return _weekdayLabel(time);
    }
    return _fullDateLabel(time);
  }

  String _weekdayLabel(DateTime time) {
    const weekdays = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    return weekdays[time.weekday - 1];
  }

  String _fullDateLabel(DateTime time) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${time.day} ${months[time.month - 1]} ${time.year}';
  }
}

class _ActivitySection {
  final String label;
  final List<ActivityModel> activities;

  const _ActivitySection({required this.label, required this.activities});
}
