# SafarPay Database Schema

SafarPay uses Firebase Authentication for login credentials and Cloud Firestore for app data.

## Auth

- Firebase Authentication stores:
  - `email`
  - `password`
  - `uid`

Available auth backend methods:
- `signUp(...)`
- `login(...)`
- `sendPasswordResetEmail(...)`
- `changePassword(...)`

Passwords should not be stored in Firestore.

## Firestore Tables

### `users`

Document id:
- `uid`

Fields:
- `name`
- `email`
- `currency`
- `language`
- `notificationsEnabled`
- `darkMode`
- `rating`
- `photoUrl`
- `createdAt`

`photoUrl` is now intended to point to a Firebase Storage profile image.

### `groups`

Document id:
- auto-generated Firestore document id

Fields:
- `name`
- `code`
- `createdBy`
- `createdAt`
- `memberIds`
- `members`
- `pendingMemberEmails`

Example:

```json
{
  "name": "Goa Trip",
  "code": "A1B2C3",
  "createdBy": "uid_123",
  "createdAt": "timestamp",
  "memberIds": ["uid_123", "guest_rahul", "pending_friend_example_com"],
  "pendingMemberEmails": ["friend@example.com"],
  "members": [
    { "uid": "uid_123", "name": "Atharva", "email": "a@mail.com", "status": "active" },
    { "uid": "guest_rahul", "name": "Rahul", "email": "", "status": "guest" },
    { "uid": "pending_friend_example_com", "name": "Friend", "email": "friend@example.com", "status": "pending" }
  ]
}
```

`code` is the unique group id used for joining a group.
`pendingMemberEmails` is used to auto-link invited users when they later sign up or log in.

### `groups/{groupId}/expenses`

Document id:
- auto-generated Firestore document id

Fields:
- `groupId`
- `groupName`
- `title`
- `category`
- `description`
- `amount`
- `date`
- `paidById`
- `paidByName`
- `paidByAvatar`
- `participants`
- `participantIds`
- `createdAt`

This subcollection tracks every expense added to a group.

### `groups/{groupId}/settlements`

Document id:
- auto-generated Firestore document id

Fields:
- `fromUserId`
- `fromUserName`
- `toUserId`
- `toUserName`
- `amount`
- `status`
- `referenceNote`
- `paidAt`
- `createdAt`

This subcollection tracks balance-settlement records.

### `activities`

Document id:
- auto-generated Firestore document id

Fields:
- `type`
- `userId`
- `userName`
- `groupId`
- `groupName`
- `title`
- `amount`
- `details`
- `timestamp`
- `memberIds`

This collection tracks group creation, joins, expenses, and settlements.

## Backend Flow

### Create group

1. Create a document inside `groups`
2. Generate a unique `code`
3. Save creator + members
4. Add an activity record

### Add people to group

1. Read group document
2. Append new people into `members`
3. Update `memberIds`
4. If emails are provided, match registered users by `uid`
5. If email is not registered yet, store it as a pending invite

### Track expense

1. Add expense to `groups/{groupId}/expenses`
2. Save participants and payer
3. Add activity record
4. Use expenses + settlements to compute balances

### Expense APIs

Backend methods available:

- `addExpense(...)`
- `editExpense(...)`
- `deleteExpense(...)`

### Group management APIs

Backend methods available:

- `createGroup(...)`
- `joinGroupByCode(...)`
- `addPeopleToGroup(...)`
- `removeMemberFromGroup(...)`
- `leaveGroup(...)`
- `deleteGroup(...)`

### Settlement flow

Backend methods available:

- `settleGroupBalances(...)`
- `recordPayment(...)`

Settlement statuses:

- `pending`
- `paid`

This is now a tracked reconciliation flow in Firestore, but it is still not a payment gateway integration.

## Identity Flow

SafarPay now supports three member states:

- `active`: mapped to a real registered user by `uid`
- `guest`: name-only member without an account
- `pending`: invited by email, waiting for signup/login

When a pending user later signs up or logs in with the same email, the backend automatically converts the pending member entry into a real `active` member linked to that user's `uid`.

## Profile Images

Profile images should now be stored in Firebase Storage:

- path: `profile_images/{uid}.jpg`

Backend support added:

- `StorageService.uploadCurrentUserProfileImage(...)`
- `StorageService.deleteCurrentUserProfileImage(...)`
- `FirestoreService.updateCurrentUserPhotoUrl(...)`

This replaces local-only profile image handling at the backend level.

## Production Rules Review

Rules files now included:

- `firestore.rules`
- `storage.rules`

Current rule intent:

- users can only manage their own user document
- group members can read and work inside their groups
- only group creator can delete a group
- activity records are append-only
- profile image writes are restricted to the owning user and image files only
