import 'package:cloud_firestore/cloud_firestore.dart';

class GroupMember {
  final String uid;
  final String name;
  final String email;
  final String status;

  const GroupMember({
    required this.uid,
    required this.name,
    required this.email,
    this.status = 'active',
  });

  factory GroupMember.fromMap(Map<String, dynamic> map) {
    return GroupMember(
      uid: map['uid'] as String? ?? '',
      name: map['name'] as String? ?? 'Unknown',
      email: map['email'] as String? ?? '',
      status: map['status'] as String? ?? 'active',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'name': name,
      'email': email,
      'status': status,
    };
  }
}

class GroupModel {
  final String id;
  final String name;
  final String code;
  final String createdBy;
  final DateTime createdAt;
  final bool isArchived;
  final List<GroupMember> members;
  final List<String> pendingMemberEmails;

  const GroupModel({
    required this.id,
    required this.name,
    required this.code,
    required this.createdBy,
    required this.createdAt,
    this.isArchived = false,
    required this.members,
    this.pendingMemberEmails = const [],
  });

  List<String> get memberNames => members.map((member) => member.name).toList();

  List<String> get memberIds => members.map((member) => member.uid).toList();

  bool containsUser(String uid) => memberIds.contains(uid);

  String memberNameForId(String uid) {
    for (final member in members) {
      if (member.uid == uid) {
        return member.name;
      }
    }
    return uid;
  }

  String memberIdForName(String name) {
    for (final member in members) {
      if (member.name == name) {
        return member.uid;
      }
    }
    return name;
  }

  factory GroupModel.fromDocument(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};
    final membersData = (data['members'] as List<dynamic>? ?? <dynamic>[])
        .map((entry) => GroupMember.fromMap(Map<String, dynamic>.from(entry as Map)))
        .toList();

    return GroupModel(
      id: doc.id,
      name: data['name'] as String? ?? 'Untitled Group',
      code: data['code'] as String? ?? '',
      createdBy: data['createdBy'] as String? ?? '',
      createdAt: _readDateTime(data['createdAt']),
      isArchived: data['isArchived'] as bool? ?? false,
      members: membersData,
      pendingMemberEmails: List<String>.from(
        data['pendingMemberEmails'] as List<dynamic>? ?? <dynamic>[],
      ),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'code': code,
      'createdBy': createdBy,
      'createdAt': Timestamp.fromDate(createdAt),
      'isArchived': isArchived,
      'memberIds': memberIds,
      'members': members.map((member) => member.toMap()).toList(),
      'pendingMemberEmails': pendingMemberEmails,
    };
  }
}

class ExpenseModel {
  final String id;
  final String groupId;
  final String groupName;
  final String title;
  final String category;
  final String description;
  final double amount;
  final DateTime date;
  final String paidById;
  final String paidByName;
  final String paidByAvatar;
  final List<String> participants;
  final List<String> participantIds;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final bool isDeleted;

  const ExpenseModel({
    required this.id,
    required this.groupId,
    required this.groupName,
    required this.title,
    required this.category,
    required this.description,
    required this.amount,
    required this.date,
    required this.paidById,
    required this.paidByName,
    required this.paidByAvatar,
    required this.participants,
    required this.participantIds,
    DateTime? createdAt,
    this.updatedAt,
    this.isDeleted = false,
  }) : createdAt = createdAt ?? date;

  factory ExpenseModel.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> doc, {
    String? fallbackGroupId,
    String? fallbackGroupName,
  }) {
    final data = doc.data() ?? <String, dynamic>{};
    return ExpenseModel(
      id: doc.id,
      groupId: data['groupId'] as String? ?? fallbackGroupId ?? '',
      groupName: data['groupName'] as String? ?? fallbackGroupName ?? '',
      title: data['title'] as String? ?? '',
      category: data['category'] as String? ?? 'Other',
      description: data['description'] as String? ?? '',
      amount: (data['amount'] as num?)?.toDouble() ?? 0,
      date: _readDateTime(data['date']),
      paidById: data['paidById'] as String? ?? '',
      paidByName: data['paidByName'] as String? ?? '',
      paidByAvatar: data['paidByAvatar'] as String? ?? '',
      participants: List<String>.from(data['participants'] as List<dynamic>? ?? <dynamic>[]),
      participantIds: List<String>.from(data['participantIds'] as List<dynamic>? ?? <dynamic>[]),
      createdAt: _readDateTime(data['createdAt']),
      updatedAt: _readNullableDateTime(data['updatedAt']),
      isDeleted: data['isDeleted'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'groupId': groupId,
      'groupName': groupName,
      'title': title,
      'category': category,
      'description': description,
      'amount': amount,
      'date': Timestamp.fromDate(date),
      'paidById': paidById,
      'paidByName': paidByName,
      'paidByAvatar': paidByAvatar,
      'participants': participants,
      'participantIds': participantIds,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      'isDeleted': isDeleted,
    };
  }
}

class SettlementModel {
  final String id;
  final String groupId;
  final String fromUserId;
  final String fromUserName;
  final String toUserId;
  final String toUserName;
  final double amount;
  final String status;
  final String referenceNote;
  final DateTime? paidAt;
  final DateTime createdAt;

  const SettlementModel({
    required this.id,
    this.groupId = '',
    required this.fromUserId,
    required this.fromUserName,
    required this.toUserId,
    required this.toUserName,
    required this.amount,
    this.status = 'pending',
    this.referenceNote = '',
    this.paidAt,
    required this.createdAt,
  });

  factory SettlementModel.fromDocument(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};
    return SettlementModel(
      id: doc.id,
      groupId: data['groupId'] as String? ?? '',
      fromUserId: data['fromUserId'] as String? ?? '',
      fromUserName: data['fromUserName'] as String? ?? '',
      toUserId: data['toUserId'] as String? ?? '',
      toUserName: data['toUserName'] as String? ?? '',
      amount: (data['amount'] as num?)?.toDouble() ?? 0,
      status: data['status'] as String? ?? 'pending',
      referenceNote: data['referenceNote'] as String? ?? '',
      paidAt: _readNullableDateTime(data['paidAt']),
      createdAt: _readDateTime(data['createdAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'groupId': groupId,
      'fromUserId': fromUserId,
      'fromUserName': fromUserName,
      'toUserId': toUserId,
      'toUserName': toUserName,
      'amount': amount,
      'status': status,
      'referenceNote': referenceNote,
      'paidAt': paidAt == null ? null : Timestamp.fromDate(paidAt!),
      'createdAt': FieldValue.serverTimestamp(),
    };
  }
}

class InviteModel {
  final String id;
  final String groupId;
  final String email;
  final String status;
  final DateTime createdAt;
  final DateTime? acceptedAt;

  const InviteModel({
    required this.id,
    required this.groupId,
    required this.email,
    this.status = 'pending',
    required this.createdAt,
    this.acceptedAt,
  });

  factory InviteModel.fromDocument(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};
    return InviteModel(
      id: doc.id,
      groupId: data['groupId'] as String? ?? '',
      email: data['email'] as String? ?? '',
      status: data['status'] as String? ?? 'pending',
      createdAt: _readDateTime(data['createdAt']),
      acceptedAt: _readNullableDateTime(data['acceptedAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'groupId': groupId,
      'email': email.trim().toLowerCase(),
      'status': status,
      'createdAt': FieldValue.serverTimestamp(),
      'acceptedAt': acceptedAt == null ? null : Timestamp.fromDate(acceptedAt!),
    };
  }
}

class ActivityModel {
  final String id;
  final String type;
  final String userId;
  final String userName;
  final String groupId;
  final String groupName;
  final String title;
  final double? amount;
  final String details;
  final DateTime timestamp;
  final List<String> memberIds;

  const ActivityModel({
    required this.id,
    required this.type,
    required this.userId,
    required this.userName,
    required this.groupId,
    required this.groupName,
    required this.title,
    required this.amount,
    required this.details,
    required this.timestamp,
    required this.memberIds,
  });

  factory ActivityModel.fromDocument(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};
    return ActivityModel(
      id: doc.id,
      type: data['type'] as String? ?? '',
      userId: data['userId'] as String? ?? '',
      userName: data['userName'] as String? ?? '',
      groupId: data['groupId'] as String? ?? '',
      groupName: data['groupName'] as String? ?? '',
      title: data['title'] as String? ?? '',
      amount: (data['amount'] as num?)?.toDouble(),
      details: data['details'] as String? ?? '',
      timestamp: _readDateTime(data['timestamp']),
      memberIds: List<String>.from(data['memberIds'] as List<dynamic>? ?? <dynamic>[]),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'type': type,
      'userId': userId,
      'userName': userName,
      'groupId': groupId,
      'groupName': groupName,
      'title': title,
      'amount': amount,
      'details': details,
      'timestamp': FieldValue.serverTimestamp(),
      'memberIds': memberIds,
    };
  }
}

class AppUserModel {
  final String uid;
  final String name;
  final String email;
  final String currency;
  final String language;
  final bool notificationsEnabled;
  final bool darkMode;
  final double rating;
  final String photoUrl;
  final List<String> groups;
  final DateTime createdAt;

  const AppUserModel({
    required this.uid,
    required this.name,
    required this.email,
    required this.currency,
    required this.language,
    required this.notificationsEnabled,
    required this.darkMode,
    required this.rating,
    required this.photoUrl,
    this.groups = const [],
    required this.createdAt,
  });

  factory AppUserModel.fromDocument(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};
    return AppUserModel(
      uid: doc.id,
      name: data['name'] as String? ?? 'User Name',
      email: data['email'] as String? ?? '',
      currency: data['currency'] as String? ?? 'INR',
      language: data['language'] as String? ?? 'English',
      notificationsEnabled: data['notificationsEnabled'] as bool? ?? true,
      darkMode: data['darkMode'] as bool? ?? false,
      rating: (data['rating'] as num?)?.toDouble() ?? 4.0,
      photoUrl: data['photoUrl'] as String? ?? '',
      groups: List<String>.from(data['groups'] as List<dynamic>? ?? <dynamic>[]),
      createdAt: _readDateTime(data['createdAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'email': email,
      'currency': currency,
      'language': language,
      'notificationsEnabled': notificationsEnabled,
      'darkMode': darkMode,
      'rating': rating,
      'photoUrl': photoUrl,
      'groups': groups,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}

class GroupBalanceResult {
  final Map<String, double> youOweMap;
  final Map<String, double> oweYouMap;

  const GroupBalanceResult({
    required this.youOweMap,
    required this.oweYouMap,
  });

  double get totalYouOwe => youOweMap.values.fold(0, (sum, value) => sum + value);

  double get totalOweYou => oweYouMap.values.fold(0, (sum, value) => sum + value);
}

class DashboardSummary {
  final double youOwe;
  final double youAreOwed;
  final double totalSpent;
  final int groupCount;

  const DashboardSummary({
    required this.youOwe,
    required this.youAreOwed,
    required this.totalSpent,
    required this.groupCount,
  });
}

class ProfileSummary {
  final int joinedGroups;
  final double totalExpenses;
  final double youOwe;
  final double oweToYou;

  const ProfileSummary({
    required this.joinedGroups,
    required this.totalExpenses,
    required this.youOwe,
    required this.oweToYou,
  });
}

GroupBalanceResult computeGroupBalance({
  required String currentUserId,
  required List<ExpenseModel> expenses,
  List<SettlementModel> settlements = const [],
}) {
  final youOweMap = <String, double>{};
  final oweYouMap = <String, double>{};

  for (final expense in expenses) {
    final ids = expense.participantIds.isNotEmpty ? expense.participantIds : expense.participants;
    final names = expense.participants.isNotEmpty ? expense.participants : expense.participantIds;

    if (ids.isEmpty) {
      continue;
    }

    final splitAmount = expense.amount / ids.length;

    for (var index = 0; index < ids.length; index++) {
      final participantId = ids[index];
      final participantName = index < names.length ? names[index] : participantId;

      if (participantId == expense.paidById) {
        continue;
      }

      if (expense.paidById == currentUserId) {
        oweYouMap[participantName] = (oweYouMap[participantName] ?? 0) + splitAmount;
      } else if (participantId == currentUserId) {
        youOweMap[expense.paidByName] = (youOweMap[expense.paidByName] ?? 0) + splitAmount;
      }
    }
  }

  for (final settlement in settlements) {
    if (settlement.status != 'paid') {
      continue;
    }

    if (settlement.fromUserId == currentUserId) {
      _reduceBalance(youOweMap, settlement.toUserName, settlement.amount);
    } else if (settlement.toUserId == currentUserId) {
      _reduceBalance(oweYouMap, settlement.fromUserName, settlement.amount);
    }
  }

  return GroupBalanceResult(
    youOweMap: youOweMap,
    oweYouMap: oweYouMap,
  );
}

void _reduceBalance(Map<String, double> source, String key, double amount) {
  final current = source[key];
  if (current == null) {
    return;
  }

  final next = current - amount;
  if (next <= 0.01) {
    source.remove(key);
  } else {
    source[key] = next;
  }
}

DateTime _readDateTime(dynamic value) {
  if (value is Timestamp) {
    return value.toDate();
  }

  if (value is DateTime) {
    return value;
  }

  return DateTime.now();
}

DateTime? _readNullableDateTime(dynamic value) {
  if (value == null) {
    return null;
  }

  if (value is Timestamp) {
    return value.toDate();
  }

  if (value is DateTime) {
    return value;
  }

  return null;
}
