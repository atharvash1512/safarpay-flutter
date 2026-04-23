import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:myapp/grpmodel.dart';

class FirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _users => _firestore.collection('users');
  CollectionReference<Map<String, dynamic>> get _groups => _firestore.collection('groups');
  CollectionReference<Map<String, dynamic>> get _activities => _firestore.collection('activities');
  CollectionReference<Map<String, dynamic>> get _invites => _firestore.collection('invites');

  String get _currentUid => _auth.currentUser?.uid ?? '';

  Future<void> saveUser(String name, String email) async {
    final user = _auth.currentUser;
    if (user == null) {
      return;
    }

    final normalizedEmail = email.trim().toLowerCase();
    final appUser = AppUserModel(
      uid: user.uid,
      name: name,
      email: normalizedEmail,
      currency: 'INR',
      language: 'English',
      notificationsEnabled: true,
      darkMode: false,
      rating: 4.0,
      photoUrl: '',
      groups: const [],
      createdAt: DateTime.now(),
    );

    await _users.doc(user.uid).set(appUser.toMap(), SetOptions(merge: true));
  }

  Future<void> ensureCurrentUserProfile({String? fallbackName, String? fallbackEmail}) async {
    final user = _auth.currentUser;
    if (user == null) {
      return;
    }

    final email = (fallbackEmail ?? user.email ?? '').trim().toLowerCase();
    final name = fallbackName ?? user.displayName ?? 'User Name';
    final snapshot = await _users.doc(user.uid).get();

    if (snapshot.exists) {
      await _users.doc(user.uid).set(
        {
          'name': name,
          'email': email,
        },
        SetOptions(merge: true),
      );
    } else {
      await saveUser(name, email);
    }

    await syncPendingInvitesForCurrentUser();
  }

  Stream<AppUserModel?> watchCurrentUser() {
    final uid = _currentUid;
    if (uid.isEmpty) {
      return Stream.value(null);
    }

    return _users.doc(uid).snapshots().map((snapshot) {
      if (!snapshot.exists) {
        return null;
      }
      return AppUserModel.fromDocument(snapshot);
    });
  }

  Future<AppUserModel?> getCurrentUser() async {
    final uid = _currentUid;
    if (uid.isEmpty) {
      return null;
    }

    final snapshot = await _users.doc(uid).get();
    if (!snapshot.exists) {
      return null;
    }
    return AppUserModel.fromDocument(snapshot);
  }

  Future<void> updateCurrentUser({
    String? name,
    String? currency,
    String? language,
    bool? notificationsEnabled,
    bool? darkMode,
    double? rating,
    String? photoUrl,
  }) async {
    final uid = _currentUid;
    if (uid.isEmpty) {
      return;
    }

    final updates = <String, dynamic>{};
    if (name != null) {
      updates['name'] = name;
      await _auth.currentUser?.updateDisplayName(name);
    }
    if (currency != null) {
      updates['currency'] = currency;
    }
    if (language != null) {
      updates['language'] = language;
    }
    if (notificationsEnabled != null) {
      updates['notificationsEnabled'] = notificationsEnabled;
    }
    if (darkMode != null) {
      updates['darkMode'] = darkMode;
    }
    if (rating != null) {
      updates['rating'] = rating;
    }
    if (photoUrl != null) {
      updates['photoUrl'] = photoUrl;
    }

    if (updates.isEmpty) {
      return;
    }

    await _users.doc(uid).set(updates, SetOptions(merge: true));
  }

  Future<void> updateCurrentUserPhotoUrl(String photoUrl) async {
    await updateCurrentUser(photoUrl: photoUrl);
  }

  Stream<List<GroupModel>> watchUserGroups() {
    final uid = _currentUid;
    if (uid.isEmpty) {
      return Stream.value(const <GroupModel>[]);
    }

    return _groups.where('memberIds', arrayContains: uid).snapshots().map((snapshot) {
      final groups = snapshot.docs
          .map(GroupModel.fromDocument)
          .where((group) => !group.isArchived)
          .toList();
      groups.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return groups;
    });
  }

  Future<GroupModel> createGroup({
    required String name,
    required List<String> invitedNames,
    List<String> invitedEmails = const [],
  }) async {
    final currentUser = await getCurrentUser();
    final authUser = _auth.currentUser;
    if (currentUser == null || authUser == null) {
      throw Exception('User not signed in');
    }

    final code = await _generateUniqueGroupCode();
    final docRef = _groups.doc();
    final members = <GroupMember>[
      GroupMember(
        uid: currentUser.uid,
        name: currentUser.name,
        email: currentUser.email,
      ),
      ...invitedNames.map(
        (name) => GroupMember(
          uid: 'guest_${_slugify(name)}',
          name: name,
          email: '',
          status: 'guest',
        ),
      ),
      ...await _resolveMembersByEmail(invitedEmails),
    ];

    final membersById = <String, GroupMember>{for (final member in members) member.uid: member};
    final pendingEmails = membersById.values
        .where((member) => member.status == 'pending' && member.email.isNotEmpty)
        .map((member) => member.email)
        .toSet()
        .toList();

    final group = GroupModel(
      id: docRef.id,
      name: name,
      code: code,
      createdBy: authUser.uid,
      createdAt: DateTime.now(),
      isArchived: false,
      members: membersById.values.toList(),
      pendingMemberEmails: pendingEmails,
    );

    final batch = _firestore.batch();
    batch.set(docRef, group.toMap());
    batch.set(
      _users.doc(currentUser.uid),
      {'groups': FieldValue.arrayUnion([group.id])},
      SetOptions(merge: true),
    );
    for (final member in membersById.values.where((member) => member.status == 'active')) {
      batch.set(
        _users.doc(member.uid),
        {'groups': FieldValue.arrayUnion([group.id])},
        SetOptions(merge: true),
      );
    }
    for (final email in invitedEmails.map((email) => email.trim().toLowerCase()).where((email) => email.isNotEmpty)) {
      batch.set(
        _invites.doc('${docRef.id}_${_slugify(email)}'),
        InviteModel(
          id: '',
          groupId: docRef.id,
          email: email,
          status: pendingEmails.contains(email) ? 'pending' : 'accepted',
          createdAt: DateTime.now(),
        ).toMap(),
        SetOptions(merge: true),
      );
    }
    await batch.commit();
    await _addActivity(
      ActivityModel(
        id: '',
        type: 'group',
        userId: currentUser.uid,
        userName: currentUser.name,
        groupId: group.id,
        groupName: group.name,
        title: group.name,
        amount: null,
        details: 'created the group',
        timestamp: DateTime.now(),
        memberIds: group.memberIds,
      ),
    );

    return group;
  }

  Future<GroupModel> addPeopleToGroup({
    required String groupId,
    List<String> peopleNames = const [],
    List<String> peopleEmails = const [],
  }) async {
    final cleanedNames = peopleNames
        .map((name) => name.trim())
        .where((name) => name.isNotEmpty)
        .toSet()
        .toList();
    final cleanedEmails = peopleEmails
        .map((email) => email.trim().toLowerCase())
        .where((email) => email.isNotEmpty)
        .toSet()
        .toList();

    final groupRef = _groups.doc(groupId);
    final emailMembers = await _resolveMembersByEmail(cleanedEmails);

    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(groupRef);
      final group = GroupModel.fromDocument(snapshot);
      final membersById = <String, GroupMember>{for (final member in group.members) member.uid: member};
      final pendingEmails = <String>{...group.pendingMemberEmails};

      for (final name in cleanedNames) {
        final member = GroupMember(
          uid: 'guest_${_slugify(name)}',
          name: name,
          email: '',
          status: 'guest',
        );
        membersById[member.uid] = member;
      }

      for (final member in emailMembers) {
        membersById[member.uid] = member;
        if (member.status == 'pending' && member.email.isNotEmpty) {
          pendingEmails.add(member.email);
        }
      }

      transaction.update(groupRef, {
        'memberIds': membersById.keys.toList(),
        'members': membersById.values.map((member) => member.toMap()).toList(),
        'pendingMemberEmails': pendingEmails.toList(),
      });
    });

    final batch = _firestore.batch();
    for (final member in emailMembers.where((member) => member.status == 'active')) {
      batch.set(
        _users.doc(member.uid),
        {'groups': FieldValue.arrayUnion([groupId])},
        SetOptions(merge: true),
      );
    }
    for (final email in cleanedEmails) {
      batch.set(
        _invites.doc('${groupId}_${_slugify(email)}'),
        InviteModel(
          id: '',
          groupId: groupId,
          email: email,
          status: emailMembers.any((member) => member.email == email && member.status == 'active')
              ? 'accepted'
              : 'pending',
          createdAt: DateTime.now(),
        ).toMap(),
        SetOptions(merge: true),
      );
    }
    await batch.commit();

    final updated = await groupRef.get();
    return GroupModel.fromDocument(updated);
  }

  Future<GroupModel?> findGroupByCode(String code) async {
    final query = await _groups.where('code', isEqualTo: code.trim().toUpperCase()).limit(1).get();
    if (query.docs.isEmpty) {
      return null;
    }
    final group = GroupModel.fromDocument(query.docs.first);
    return group.isArchived ? null : group;
  }

  Future<GroupModel?> joinGroupByCode(String code) async {
    final currentUser = await getCurrentUser();
    if (currentUser == null) {
      throw Exception('User not signed in');
    }

    final group = await findGroupByCode(code);
    if (group == null) {
      return null;
    }

    final groupRef = _groups.doc(group.id);
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(groupRef);
      final existing = GroupModel.fromDocument(snapshot);

      if (existing.containsUser(currentUser.uid)) {
        return;
      }

      final updatedMembers = <String, GroupMember>{for (final member in existing.members) member.uid: member};
      updatedMembers[currentUser.uid] = GroupMember(
        uid: currentUser.uid,
        name: currentUser.name,
        email: currentUser.email,
        status: 'active',
      );

      final pendingEmails = existing.pendingMemberEmails
          .where((email) => email.trim().toLowerCase() != currentUser.email.trim().toLowerCase())
          .toList();

      transaction.update(groupRef, {
        'memberIds': updatedMembers.keys.toList(),
        'members': updatedMembers.values.map((member) => member.toMap()).toList(),
        'pendingMemberEmails': pendingEmails,
      });
      transaction.set(
        _users.doc(currentUser.uid),
        {'groups': FieldValue.arrayUnion([existing.id])},
        SetOptions(merge: true),
      );
      transaction.set(
        _invites.doc('${existing.id}_${_slugify(currentUser.email)}'),
        {
          'groupId': existing.id,
          'email': currentUser.email.trim().toLowerCase(),
          'status': 'accepted',
          'createdAt': FieldValue.serverTimestamp(),
          'acceptedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    });

    final updatedSnapshot = await groupRef.get();
    final updatedGroup = GroupModel.fromDocument(updatedSnapshot);

    await _addActivity(
      ActivityModel(
        id: '',
        type: 'group',
        userId: currentUser.uid,
        userName: currentUser.name,
        groupId: updatedGroup.id,
        groupName: updatedGroup.name,
        title: updatedGroup.name,
        amount: null,
        details: 'joined the group',
        timestamp: DateTime.now(),
        memberIds: updatedGroup.memberIds,
      ),
    );

    return updatedGroup;
  }

  Future<void> syncPendingInvitesForCurrentUser() async {
    final currentUser = await getCurrentUser();
    if (currentUser == null || currentUser.email.isEmpty) {
      return;
    }

    final email = currentUser.email.trim().toLowerCase();
    final query = await _groups.where('pendingMemberEmails', arrayContains: email).get();

    for (final groupDoc in query.docs) {
      await _replacePendingInviteWithRealUser(
        groupId: groupDoc.id,
        email: email,
        currentUser: currentUser,
      );
    }

    final inviteQuery = await _invites
        .where('email', isEqualTo: email)
        .where('status', isEqualTo: 'pending')
        .get();
    for (final invite in inviteQuery.docs) {
      final inviteGroupId = invite.data()['groupId'] as String? ?? '';
      if (inviteGroupId.isEmpty) {
        continue;
      }
      await _replacePendingInviteWithRealUser(
        groupId: inviteGroupId,
        email: email,
        currentUser: currentUser,
      );
    }
  }

  Stream<List<ExpenseModel>> watchGroupExpenses(String groupId, {String? groupName}) {
    return _groups
        .doc(groupId)
        .collection('expenses')
        .orderBy('date', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map(
                (doc) => ExpenseModel.fromDocument(
                  doc,
                  fallbackGroupId: groupId,
                  fallbackGroupName: groupName,
                ),
              )
              .where((expense) => !expense.isDeleted)
              .toList(),
        );
  }

  Future<void> editExpense({
    required String groupId,
    required String expenseId,
    String? title,
    String? category,
    String? description,
    double? amount,
    DateTime? date,
    List<String>? participantNames,
  }) async {
    final currentUser = await getCurrentUser();
    if (currentUser == null) {
      throw Exception('User not signed in');
    }

    final groupSnapshot = await _groups.doc(groupId).get();
    if (!groupSnapshot.exists) {
      throw Exception('Group not found');
    }

    final group = GroupModel.fromDocument(groupSnapshot);
    if (!group.containsUser(currentUser.uid) || group.isArchived) {
      throw Exception('You are not a member of this group');
    }

    final updates = <String, dynamic>{};
    if (title != null) {
      updates['title'] = title;
    }
    if (category != null) {
      updates['category'] = category;
    }
    if (description != null) {
      updates['description'] = description;
    }
    if (amount != null) {
      if (amount <= 0) {
        throw Exception('Expense amount must be greater than zero');
      }
      updates['amount'] = amount;
    }
    if (date != null) {
      updates['date'] = Timestamp.fromDate(date);
    }
    if (participantNames != null) {
      updates['participants'] = participantNames;
      updates['participantIds'] = participantNames.map(group.memberIdForName).toList();
    }

    if (updates.isEmpty) {
      return;
    }
    updates['updatedAt'] = FieldValue.serverTimestamp();

    await _groups.doc(groupId).collection('expenses').doc(expenseId).set(
          updates,
          SetOptions(merge: true),
        );

    await _addActivity(
      ActivityModel(
        id: '',
        type: 'expense',
        userId: currentUser.uid,
        userName: currentUser.name,
        groupId: group.id,
        groupName: group.name,
        title: title ?? 'Expense updated',
        amount: amount,
        details: 'edited an expense',
        timestamp: DateTime.now(),
        memberIds: group.memberIds,
      ),
    );
  }

  Future<void> deleteExpense({
    required String groupId,
    required String expenseId,
  }) async {
    final currentUser = await getCurrentUser();
    if (currentUser == null) {
      throw Exception('User not signed in');
    }

    final groupSnapshot = await _groups.doc(groupId).get();
    if (!groupSnapshot.exists) {
      throw Exception('Group not found');
    }

    final group = GroupModel.fromDocument(groupSnapshot);
    if (!group.containsUser(currentUser.uid)) {
      throw Exception('You are not a member of this group');
    }

    final expenseRef = _groups.doc(groupId).collection('expenses').doc(expenseId);
    final expenseSnapshot = await expenseRef.get();
    if (!expenseSnapshot.exists) {
      throw Exception('Expense not found');
    }

    final expense = ExpenseModel.fromDocument(
      expenseSnapshot,
      fallbackGroupId: groupId,
      fallbackGroupName: group.name,
    );

    await expenseRef.set(
      {
        'isDeleted': true,
        'deletedBy': currentUser.uid,
        'deletedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );

    await _addActivity(
      ActivityModel(
        id: '',
        type: 'expense',
        userId: currentUser.uid,
        userName: currentUser.name,
        groupId: group.id,
        groupName: group.name,
        title: expense.title,
        amount: expense.amount,
        details: 'deleted an expense',
        timestamp: DateTime.now(),
        memberIds: group.memberIds,
      ),
    );
  }

  Stream<List<SettlementModel>> watchGroupSettlements(String groupId) {
    return _groups
        .doc(groupId)
        .collection('settlements')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map(SettlementModel.fromDocument).toList());
  }

  Future<void> addExpense({
    required GroupModel group,
    required String title,
    required String category,
    required String description,
    required double amount,
    required DateTime date,
    required List<String> participantNames,
  }) async {
    final currentUser = await getCurrentUser();
    if (currentUser == null) {
      throw Exception('User not signed in');
    }

    final participantIds = participantNames.map(group.memberIdForName).toList();
    if (amount <= 0) {
      throw Exception('Expense amount must be greater than zero');
    }
    if (participantIds.isEmpty) {
      throw Exception('Select at least one participant');
    }
    if (!group.containsUser(currentUser.uid) || group.isArchived) {
      throw Exception('You cannot add expenses to this group');
    }
    final expense = ExpenseModel(
      id: '',
      groupId: group.id,
      groupName: group.name,
      title: title,
      category: category,
      description: description,
      amount: amount,
      date: date,
      paidById: currentUser.uid,
      paidByName: currentUser.name,
      paidByAvatar: '',
      participants: participantNames,
      participantIds: participantIds,
    );

    await _groups.doc(group.id).collection('expenses').add(expense.toMap());
    await _addActivity(
      ActivityModel(
        id: '',
        type: 'expense',
        userId: currentUser.uid,
        userName: currentUser.name,
        groupId: group.id,
        groupName: group.name,
        title: title,
        amount: amount,
        details: 'added an expense',
        timestamp: DateTime.now(),
        memberIds: group.memberIds,
      ),
    );
  }

  Future<void> settleGroupBalances({
    required GroupModel group,
    required Map<String, double> youOweMap,
    required Map<String, double> oweYouMap,
  }) async {
    final currentUser = await getCurrentUser();
    if (currentUser == null) {
      throw Exception('User not signed in');
    }

    final batch = _firestore.batch();
    final settlementsRef = _groups.doc(group.id).collection('settlements');

    for (final entry in youOweMap.entries) {
      if (entry.value <= 0) {
        continue;
      }
      final counterpartyId = group.memberIdForName(entry.key);
      batch.set(
        settlementsRef.doc(),
        SettlementModel(
          id: '',
          groupId: group.id,
          fromUserId: currentUser.uid,
          fromUserName: currentUser.name,
          toUserId: counterpartyId,
          toUserName: entry.key,
          amount: entry.value,
          createdAt: DateTime.now(),
        ).toMap(),
      );
    }

    for (final entry in oweYouMap.entries) {
      if (entry.value <= 0) {
        continue;
      }
      final counterpartyId = group.memberIdForName(entry.key);
      batch.set(
        settlementsRef.doc(),
        SettlementModel(
          id: '',
          groupId: group.id,
          fromUserId: counterpartyId,
          fromUserName: entry.key,
          toUserId: currentUser.uid,
          toUserName: currentUser.name,
          amount: entry.value,
          createdAt: DateTime.now(),
        ).toMap(),
      );
    }

    await batch.commit();

    await _addActivity(
      ActivityModel(
        id: '',
        type: 'settlement',
        userId: currentUser.uid,
        userName: currentUser.name,
        groupId: group.id,
        groupName: group.name,
        title: 'Settle balances',
        amount: youOweMap.values.fold<double>(0, (total, value) => total + value),
        details: 'settled balances',
        timestamp: DateTime.now(),
        memberIds: group.memberIds,
      ),
    );
  }

  Future<void> recordPayment({
    required String groupId,
    required String settlementId,
    String referenceNote = '',
  }) async {
    final currentUser = await getCurrentUser();
    if (currentUser == null) {
      throw Exception('User not signed in');
    }

    final settlementRef = _groups.doc(groupId).collection('settlements').doc(settlementId);
    final settlementSnapshot = await settlementRef.get();
    if (!settlementSnapshot.exists) {
      throw Exception('Settlement not found');
    }

    final settlement = SettlementModel.fromDocument(settlementSnapshot);
    if (settlement.fromUserId != currentUser.uid && settlement.toUserId != currentUser.uid) {
      throw Exception('You are not part of this settlement');
    }

    await settlementRef.set(
      {
        'status': 'paid',
        'referenceNote': referenceNote,
        'paidAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );

    final groupSnapshot = await _groups.doc(groupId).get();
    if (groupSnapshot.exists) {
      final group = GroupModel.fromDocument(groupSnapshot);
      await _addActivity(
        ActivityModel(
          id: '',
          type: 'settlement',
          userId: currentUser.uid,
          userName: currentUser.name,
          groupId: group.id,
          groupName: group.name,
          title: 'Payment recorded',
          amount: settlement.amount,
          details: 'marked a settlement as paid',
          timestamp: DateTime.now(),
          memberIds: group.memberIds,
        ),
      );
    }
  }

  Future<void> markSettlementUnpaid({
    required String groupId,
    required String settlementId,
  }) async {
    final currentUser = await getCurrentUser();
    if (currentUser == null) {
      throw Exception('User not signed in');
    }

    final groupSnapshot = await _groups.doc(groupId).get();
    if (!groupSnapshot.exists) {
      throw Exception('Group not found');
    }

    final group = GroupModel.fromDocument(groupSnapshot);
    if (group.createdBy != currentUser.uid) {
      throw Exception('Only the group creator can mark payments unpaid');
    }

    await _groups.doc(groupId).collection('settlements').doc(settlementId).set(
      {
        'status': 'pending',
        'paidAt': null,
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }

  Future<void> removeMemberFromGroup({
    required String groupId,
    required String memberUid,
  }) async {
    final currentUser = await getCurrentUser();
    if (currentUser == null) {
      throw Exception('User not signed in');
    }

    final groupRef = _groups.doc(groupId);
    final groupSnapshot = await groupRef.get();
    if (!groupSnapshot.exists) {
      throw Exception('Group not found');
    }

    final group = GroupModel.fromDocument(groupSnapshot);
    if (group.createdBy != currentUser.uid) {
      throw Exception('Only the group creator can remove members');
    }

    if (group.createdBy == memberUid) {
      throw Exception('Creator cannot be removed from the group');
    }
    await _assertNoOutstandingBalance(group, memberUid);

    final targetMember = group.members.where((member) => member.uid == memberUid).toList();
    if (targetMember.isEmpty) {
      throw Exception('Member not found');
    }

    final nextMembers = group.members.where((member) => member.uid != memberUid).toList();
    final nextPendingEmails = group.pendingMemberEmails
        .where((email) => email.trim().toLowerCase() != targetMember.first.email.trim().toLowerCase())
        .toList();

    await groupRef.update({
      'memberIds': nextMembers.map((member) => member.uid).toList(),
      'members': nextMembers.map((member) => member.toMap()).toList(),
      'pendingMemberEmails': nextPendingEmails,
    });
    if (!memberUid.startsWith('guest_') && !memberUid.startsWith('pending_')) {
      await _users.doc(memberUid).set(
        {'groups': FieldValue.arrayRemove([groupId])},
        SetOptions(merge: true),
      );
    }

    await _addActivity(
      ActivityModel(
        id: '',
        type: 'group',
        userId: currentUser.uid,
        userName: currentUser.name,
        groupId: group.id,
        groupName: group.name,
        title: group.name,
        amount: null,
        details: 'removed ${targetMember.first.name} from the group',
        timestamp: DateTime.now(),
        memberIds: nextMembers.map((member) => member.uid).toList(),
      ),
    );
  }

  Future<void> leaveGroup(String groupId) async {
    final currentUser = await getCurrentUser();
    if (currentUser == null) {
      throw Exception('User not signed in');
    }

    final groupRef = _groups.doc(groupId);
    final groupSnapshot = await groupRef.get();
    if (!groupSnapshot.exists) {
      throw Exception('Group not found');
    }

    final group = GroupModel.fromDocument(groupSnapshot);
    if (!group.containsUser(currentUser.uid)) {
      throw Exception('You are not a member of this group');
    }

    if (group.createdBy == currentUser.uid) {
      throw Exception('Group creator must transfer ownership or delete the group');
    }
    await _assertNoOutstandingBalance(group, currentUser.uid);

    final nextMembers = group.members.where((member) => member.uid != currentUser.uid).toList();
    final nextPendingEmails = group.pendingMemberEmails
        .where((email) => email.trim().toLowerCase() != currentUser.email.trim().toLowerCase())
        .toList();

    await groupRef.update({
      'memberIds': nextMembers.map((member) => member.uid).toList(),
      'members': nextMembers.map((member) => member.toMap()).toList(),
      'pendingMemberEmails': nextPendingEmails,
    });
    await _users.doc(currentUser.uid).set(
      {'groups': FieldValue.arrayRemove([groupId])},
      SetOptions(merge: true),
    );

    await _addActivity(
      ActivityModel(
        id: '',
        type: 'group',
        userId: currentUser.uid,
        userName: currentUser.name,
        groupId: group.id,
        groupName: group.name,
        title: group.name,
        amount: null,
        details: 'left the group',
        timestamp: DateTime.now(),
        memberIds: nextMembers.map((member) => member.uid).toList(),
      ),
    );
  }

  Future<void> transferGroupOwnership({
    required String groupId,
    required String newOwnerUid,
  }) async {
    final currentUser = await getCurrentUser();
    if (currentUser == null) {
      throw Exception('User not signed in');
    }

    final groupRef = _groups.doc(groupId);
    final groupSnapshot = await groupRef.get();
    if (!groupSnapshot.exists) {
      throw Exception('Group not found');
    }

    final group = GroupModel.fromDocument(groupSnapshot);
    if (group.createdBy != currentUser.uid) {
      throw Exception('Only the group creator can transfer ownership');
    }

    final newOwner = group.members.where((member) => member.uid == newOwnerUid && member.status == 'active').toList();
    if (newOwner.isEmpty) {
      throw Exception('New owner must be an active group member');
    }

    await groupRef.set(
      {
        'createdBy': newOwnerUid,
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }

  Future<void> deleteGroup(String groupId) async {
    final currentUser = await getCurrentUser();
    if (currentUser == null) {
      throw Exception('User not signed in');
    }

    final groupRef = _groups.doc(groupId);
    final groupSnapshot = await groupRef.get();
    if (!groupSnapshot.exists) {
      throw Exception('Group not found');
    }

    final group = GroupModel.fromDocument(groupSnapshot);
    if (group.createdBy != currentUser.uid) {
      throw Exception('Only the group creator can archive the group');
    }

    await groupRef.set(
      {
        'isArchived': true,
        'archivedBy': currentUser.uid,
        'archivedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }

  Stream<List<ActivityModel>> watchUserActivities() {
    final uid = _currentUid;
    if (uid.isEmpty) {
      return Stream.value(const <ActivityModel>[]);
    }

    return _activities.where('memberIds', arrayContains: uid).snapshots().map((snapshot) {
      final activities = snapshot.docs.map(ActivityModel.fromDocument).toList();
      activities.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      return activities;
    });
  }

  Future<DashboardSummary> buildDashboardSummary(List<GroupModel> groups) async {
    final uid = _currentUid;
    if (uid.isEmpty || groups.isEmpty) {
      return DashboardSummary(
        youOwe: 0,
        youAreOwed: 0,
        totalSpent: 0,
        groupCount: groups.length,
      );
    }

    double youOwe = 0;
    double youAreOwed = 0;
    double totalSpent = 0;

    for (final group in groups) {
      final expenses = await _fetchGroupExpenses(group.id, groupName: group.name);
      final settlements = await _fetchGroupSettlements(group.id);
      final balance = computeGroupBalance(
        currentUserId: uid,
        expenses: expenses,
        settlements: settlements,
      );

      youOwe += balance.totalYouOwe;
      youAreOwed += balance.totalOweYou;
      totalSpent += expenses.where((expense) => expense.paidById == uid).fold<double>(
            0,
            (sum, expense) => sum + expense.amount,
          );
    }

    return DashboardSummary(
      youOwe: youOwe,
      youAreOwed: youAreOwed,
      totalSpent: totalSpent,
      groupCount: groups.length,
    );
  }

  Future<ProfileSummary> buildProfileSummary(List<GroupModel> groups) async {
    final dashboard = await buildDashboardSummary(groups);
    return ProfileSummary(
      joinedGroups: groups.length,
      totalExpenses: dashboard.totalSpent,
      youOwe: dashboard.youOwe,
      oweToYou: dashboard.youAreOwed,
    );
  }

  Future<void> deleteCurrentUserData() async {
    final uid = _currentUid;
    if (uid.isEmpty) {
      return;
    }

    final currentUser = await getCurrentUser();
    if (currentUser == null) {
      return;
    }

    final groupQuery = await _groups.where('memberIds', arrayContains: uid).get();
    for (final groupDoc in groupQuery.docs) {
      final group = GroupModel.fromDocument(groupDoc);
      if (group.isArchived) {
        continue;
      }

      await _assertNoOutstandingBalance(group, uid);
      final activeOtherMembers =
          group.members.where((member) => member.uid != uid && member.status == 'active').toList();
      final nextMembers = group.members.where((member) => member.uid != uid).toList();

      if (group.createdBy == uid && activeOtherMembers.isNotEmpty) {
        await _groups.doc(group.id).set(
          {
            'createdBy': activeOtherMembers.first.uid,
            'memberIds': nextMembers.map((member) => member.uid).toList(),
            'members': nextMembers.map((member) => member.toMap()).toList(),
            'pendingMemberEmails': group.pendingMemberEmails
                .where((email) => email.trim().toLowerCase() != currentUser.email.trim().toLowerCase())
                .toList(),
            'updatedAt': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
      } else if (group.createdBy == uid) {
        await _groups.doc(group.id).set(
          {
            'isArchived': true,
            'archivedBy': uid,
            'archivedAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
      } else {
        await _groups.doc(group.id).set(
          {
            'memberIds': nextMembers.map((member) => member.uid).toList(),
            'members': nextMembers.map((member) => member.toMap()).toList(),
            'pendingMemberEmails': group.pendingMemberEmails
                .where((email) => email.trim().toLowerCase() != currentUser.email.trim().toLowerCase())
                .toList(),
            'updatedAt': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
      }
    }

    final inviteQuery = await _invites.where('email', isEqualTo: currentUser.email).get();
    for (var index = 0; index < inviteQuery.docs.length; index += 400) {
      final batch = _firestore.batch();
      for (final doc in inviteQuery.docs.skip(index).take(400)) {
        batch.delete(doc.reference);
      }
      await batch.commit();
    }

    await _users.doc(uid).delete();
  }

  Future<List<ExpenseModel>> _fetchGroupExpenses(String groupId, {String? groupName}) async {
    final snapshot = await _groups.doc(groupId).collection('expenses').get();
    return snapshot.docs
        .map((doc) => ExpenseModel.fromDocument(doc, fallbackGroupId: groupId, fallbackGroupName: groupName))
        .where((expense) => !expense.isDeleted)
        .toList();
  }

  Future<List<SettlementModel>> _fetchGroupSettlements(String groupId) async {
    final snapshot = await _groups.doc(groupId).collection('settlements').get();
    return snapshot.docs.map(SettlementModel.fromDocument).toList();
  }

  Future<void> _addActivity(ActivityModel activity) async {
    await _activities.add(activity.toMap());
  }

  Future<List<GroupMember>> _resolveMembersByEmail(List<String> emails) async {
    final resolved = <GroupMember>[];

    for (final rawEmail in emails) {
      final email = rawEmail.trim().toLowerCase();
      if (email.isEmpty) {
        continue;
      }

      final query = await _users.where('email', isEqualTo: email).limit(1).get();
      if (query.docs.isNotEmpty) {
        final user = AppUserModel.fromDocument(query.docs.first);
        resolved.add(
          GroupMember(
            uid: user.uid,
            name: user.name,
            email: user.email,
            status: 'active',
          ),
        );
      } else {
        resolved.add(
          GroupMember(
            uid: 'pending_${_slugify(email)}',
            name: _displayNameFromEmail(email),
            email: email,
            status: 'pending',
          ),
        );
      }
    }

    return resolved;
  }

  Future<void> _replacePendingInviteWithRealUser({
    required String groupId,
    required String email,
    required AppUserModel currentUser,
  }) async {
    final groupRef = _groups.doc(groupId);

    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(groupRef);
      final group = GroupModel.fromDocument(snapshot);
      final membersById = <String, GroupMember>{};

      for (final member in group.members) {
        final isPendingMatch = member.status == 'pending' && member.email.trim().toLowerCase() == email;
        if (isPendingMatch) {
          membersById[currentUser.uid] = GroupMember(
            uid: currentUser.uid,
            name: currentUser.name,
            email: currentUser.email,
            status: 'active',
          );
        } else {
          membersById[member.uid] = member;
        }
      }

      membersById[currentUser.uid] ??= GroupMember(
        uid: currentUser.uid,
        name: currentUser.name,
        email: currentUser.email,
        status: 'active',
      );

      final remainingPendingEmails = group.pendingMemberEmails
          .where((pendingEmail) => pendingEmail.trim().toLowerCase() != email)
          .toList();

      transaction.update(groupRef, {
        'memberIds': membersById.keys.toList(),
        'members': membersById.values.map((member) => member.toMap()).toList(),
        'pendingMemberEmails': remainingPendingEmails,
      });
      transaction.set(
        _users.doc(currentUser.uid),
        {'groups': FieldValue.arrayUnion([groupId])},
        SetOptions(merge: true),
      );
      transaction.set(
        _invites.doc('${groupId}_${_slugify(email)}'),
        {
          'groupId': groupId,
          'email': email,
          'status': 'accepted',
          'acceptedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    });
  }

  Future<void> _assertNoOutstandingBalance(GroupModel group, String memberUid) async {
    final expenses = await _fetchGroupExpenses(group.id, groupName: group.name);
    final settlements = await _fetchGroupSettlements(group.id);
    final balance = computeGroupBalance(
      currentUserId: memberUid,
      expenses: expenses,
      settlements: settlements,
    );

    if (balance.totalYouOwe > 0.01 || balance.totalOweYou > 0.01) {
      throw Exception('Member has unsettled balances in this group');
    }
  }

  Future<String> _generateUniqueGroupCode() async {
    for (var attempt = 0; attempt < 10; attempt++) {
      final code = _generateGroupCode();
      final existing = await _groups.where('code', isEqualTo: code).limit(1).get();
      if (existing.docs.isEmpty) {
        return code;
      }
    }

    throw Exception('Unable to generate a unique group code');
  }

  String _generateGroupCode() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ1234567890';
    final random = Random();
    return String.fromCharCodes(
      Iterable.generate(
        6,
        (_) => chars.codeUnitAt(random.nextInt(chars.length)),
      ),
    );
  }

  String _slugify(String value) {
    return value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');
  }

  String _displayNameFromEmail(String email) {
    final localPart = email.split('@').first;
    if (localPart.isEmpty) {
      return 'Pending User';
    }

    final words = localPart
        .split(RegExp(r'[._-]+'))
        .where((part) => part.isNotEmpty)
        .map((part) => '${part.substring(0, 1).toUpperCase()}${part.substring(1)}')
        .toList();

    return words.isEmpty ? 'Pending User' : words.join(' ');
  }
}
