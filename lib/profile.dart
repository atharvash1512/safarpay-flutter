import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:myapp/grpmodel.dart';
import 'package:myapp/services/auth_service.dart';
import 'package:myapp/services/firestore_service.dart';
import 'package:myapp/services/storage_service.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({Key? key}) : super(key: key);

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final Color primaryPurple = const Color(0xFF982598);
  final Color lightBg = const Color(0xFFF7F2F8);
  final FirestoreService _service = FirestoreService();
  final AuthService _authService = AuthService();
  final StorageService _storageService = StorageService();

  File? _profileImage;
  bool _isUploadingImage = false;

  void _editName(AppUserModel user) {
    final controller = TextEditingController(text: user.name);

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Edit Name'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(labelText: 'Enter Name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryPurple,
            ),
            onPressed: () async {
              await _service.updateCurrentUser(name: controller.text.trim());
              if (!mounted) {
                return;
              }
              Navigator.pop(context);
            },
            child: const Text('Update', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _editRating(double rating) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Rate Safar Pay'),
        content: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(5, (index) {
            return IconButton(
              icon: Icon(
                index < rating ? Icons.star : Icons.star_border,
                color: Colors.amber,
              ),
              onPressed: () async {
                await _service.updateCurrentUser(rating: index + 1.0);
                if (!mounted) {
                  return;
                }
                Navigator.pop(context);
              },
            );
          }),
        ),
      ),
    );
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);

    if (picked != null) {
      setState(() {
        _profileImage = File(picked.path);
        _isUploadingImage = true;
      });

      try {
        final photoUrl = await _storageService.uploadCurrentUserProfileImage(_profileImage!);
        await _service.updateCurrentUserPhotoUrl(photoUrl);
        if (!mounted) {
          return;
        }
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile image updated')),
        );
      } catch (e) {
        if (!mounted) {
          return;
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to upload image: $e')),
        );
      } finally {
        if (mounted) {
          setState(() {
            _isUploadingImage = false;
          });
        }
      }
    }
  }

  void _showPasswordOptions(AppUserModel? user) {
    final userEmail = user?.email ?? '';

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
      ),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: Icon(Icons.email_outlined, color: primaryPurple),
                title: const Text('Send Password Reset Email'),
                subtitle: Text(userEmail.isEmpty ? 'No email found' : userEmail),
                onTap: userEmail.isEmpty
                    ? null
                    : () async {
                        Navigator.pop(context);
                        try {
                          await _authService.sendPasswordResetEmail(userEmail);
                          if (!mounted) {
                            return;
                          }
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Password reset email sent to $userEmail')),
                          );
                        } catch (e) {
                          if (!mounted) {
                            return;
                          }
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Failed to send reset email: $e')),
                          );
                        }
                      },
              ),
              ListTile(
                leading: Icon(Icons.lock_reset, color: primaryPurple),
                title: const Text('Change Password'),
                onTap: () {
                  Navigator.pop(context);
                  _showChangePasswordDialog();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showChangePasswordDialog() {
    final controller = TextEditingController();

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Change Password'),
        content: TextField(
          controller: controller,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'New Password'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: primaryPurple),
            onPressed: () async {
              final newPassword = controller.text.trim();
              if (newPassword.length < 6) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Password must be at least 6 characters')),
                );
                return;
              }

              try {
                await _authService.changePassword(newPassword);
                if (!mounted) {
                  return;
                }
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Password changed successfully')),
                );
              } catch (e) {
                if (!mounted) {
                  return;
                }
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Failed to change password: $e')),
                );
              }
            },
            child: const Text('Update', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showSelector({
    required String title,
    required List<String> options,
    required String selectedValue,
    required ValueChanged<String> onSelect,
  }) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: primaryPurple),
            ),
            const SizedBox(height: 15),
            ...options.map(
              (e) => ListTile(
                title: Text(e),
                trailing: e == selectedValue ? Icon(Icons.check, color: primaryPurple) : null,
                onTap: () {
                  onSelect(e);
                  Navigator.pop(context);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _logout() async {
    await _authService.logout();
    if (!mounted) {
      return;
    }
    Navigator.pushNamedAndRemoveUntil(context, '/', (route) => false);
  }

  Future<void> _deleteAccount() async {
    try {
      await _storageService.deleteCurrentUserProfileImage();
    } catch (_) {}

    try {
      await _service.deleteCurrentUserData();
      await _authService.deleteCurrentUser();
      if (!mounted) {
        return;
      }
      Navigator.pushNamedAndRemoveUntil(context, '/', (route) => false);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Delete account failed: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AppUserModel?>(
      stream: _service.watchCurrentUser(),
      builder: (context, userSnapshot) {
        final user = userSnapshot.data;

        return StreamBuilder<List<GroupModel>>(
          stream: _service.watchUserGroups(),
          builder: (context, groupsSnapshot) {
            final groups = groupsSnapshot.data ?? const <GroupModel>[];

            return FutureBuilder<ProfileSummary>(
              future: _service.buildProfileSummary(groups),
              builder: (context, summarySnapshot) {
                final summary = summarySnapshot.data ??
                    const ProfileSummary(
                      joinedGroups: 0,
                      totalExpenses: 0,
                      youOwe: 0,
                      oweToYou: 0,
                    );

                return Scaffold(
                  backgroundColor: lightBg,
                  appBar: AppBar(
                    backgroundColor: primaryPurple,
                    title: const Text('Profile'),
                  ),
                  body: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 120),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _profileHeader(user),
                        const SizedBox(height: 25),
                        _summaryCard(summary),
                        const SizedBox(height: 25),
                        _sectionTitle('Account Settings'),
                        _settingsCard([
                          _tile(
                            Icons.lock,
                            'Change Password',
                            subtitle: 'Reset or update your password',
                            onTap: () => _showPasswordOptions(user),
                          ),
                          _tile(
                            Icons.attach_money,
                            'Currency',
                            subtitle: '${_currencySymbol(user?.currency ?? 'INR')} ${user?.currency ?? 'INR'}',
                            onTap: () {
                              _showSelector(
                                title: 'Select Currency',
                                options: ['INR', 'USD', 'EUR'],
                                selectedValue: user?.currency ?? 'INR',
                                onSelect: (val) => _service.updateCurrentUser(currency: val),
                              );
                            },
                          ),
                          _tile(
                            Icons.language,
                            'Language',
                            subtitle: user?.language ?? 'English',
                            onTap: () {
                              _showSelector(
                                title: 'Select Language',
                                options: ['English', 'Hindi', 'Spanish'],
                                selectedValue: user?.language ?? 'English',
                                onSelect: (val) => _service.updateCurrentUser(language: val),
                              );
                            },
                          ),
                        ]),
                        const SizedBox(height: 25),
                        _sectionTitle('Preferences'),
                        _settingsCard([
                          SwitchListTile(
                            title: const Text('Push Notifications'),
                            value: user?.notificationsEnabled ?? true,
                            activeColor: primaryPurple,
                            onChanged: (val) => _service.updateCurrentUser(notificationsEnabled: val),
                          ),
                          SwitchListTile(
                            title: const Text('Dark Mode'),
                            value: user?.darkMode ?? false,
                            activeColor: primaryPurple,
                            onChanged: (val) => _service.updateCurrentUser(darkMode: val),
                          ),
                        ]),
                        const SizedBox(height: 25),
                        _sectionTitle('Support'),
                        _settingsCard([
                          ListTile(
                            leading: const Icon(Icons.star, color: Colors.amber),
                            title: const Text('Rate Safar Pay'),
                            subtitle: Text('${user?.rating ?? 4.0} ★'),
                            onTap: () => _editRating(user?.rating ?? 4.0),
                          ),
                          _tile(Icons.mail_outline, 'Contact Us', subtitle: 'support@safarpay.com'),
                          _tile(Icons.help_outline, 'Help & FAQs'),
                          _tile(Icons.info_outline, 'About Safar Pay'),
                        ]),
                        const SizedBox(height: 30),
                        Center(
                          child: TextButton(
                            onPressed: _logout,
                            child: Text(
                              'Logout',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                color: primaryPurple,
                              ),
                            ),
                          ),
                        ),
                        Center(
                          child: TextButton(
                            onPressed: _deleteAccount,
                            child: const Text(
                              'Delete Account',
                              style: TextStyle(fontSize: 16, color: Colors.red),
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        const Center(
                          child: Text('Safar Pay v1.0.0', style: TextStyle(fontSize: 12)),
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _profileHeader(AppUserModel? user) {
    final userName = user?.name ?? 'User Name';
    final email = user?.email ?? 'user@email.com';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Row(
        children: [
          Stack(
            children: [
              CircleAvatar(
                radius: 40,
                backgroundImage: _profileImage != null
                    ? FileImage(_profileImage!)
                    : ((user?.photoUrl.isNotEmpty ?? false)
                            ? NetworkImage(user!.photoUrl)
                            : const NetworkImage('https://i.pravatar.cc/150?img=5'))
                        as ImageProvider,
              ),
              Positioned(
                bottom: 0,
                right: 0,
                child: GestureDetector(
                  onTap: _pickImage,
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: primaryPurple,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.camera_alt, size: 16, color: Colors.white),
                  ),
                ),
              ),
              if (_isUploadingImage)
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.35),
                      shape: BoxShape.circle,
                    ),
                    child: const Center(
                      child: SizedBox(
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        userName,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                      ),
                    ),
                    GestureDetector(
                      onTap: () {
                        if (user != null) {
                          _editName(user);
                        }
                      },
                      child: Icon(Icons.edit, size: 18, color: primaryPurple),
                    )
                  ],
                ),
                const SizedBox(height: 4),
                Text(email, style: const TextStyle(color: Colors.grey)),
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _summaryCard(ProfileSummary summary) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Your Summary', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 15),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _statItem('Groups', summary.joinedGroups.toString()),
              _statItem('Total Spent', 'Rs${summary.totalExpenses.toStringAsFixed(0)}'),
            ],
          ),
          const SizedBox(height: 15),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _statItem('You Owe', 'Rs${summary.youOwe.toStringAsFixed(0)}', valueColor: Colors.red),
              _statItem('Owe To You', 'Rs${summary.oweToYou.toStringAsFixed(0)}', valueColor: Colors.green),
            ],
          ),
        ],
      ),
    );
  }

  Widget _settingsCard(List<Widget> children) {
    return Container(
      decoration: _cardDecoration(),
      child: Column(children: children),
    );
  }

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        text,
        style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: primaryPurple),
      ),
    );
  }

  Widget _tile(IconData icon, String title, {String? subtitle, VoidCallback? onTap}) {
    return ListTile(
      leading: Icon(icon, color: primaryPurple),
      title: Text(title),
      subtitle: subtitle != null ? Text(subtitle) : null,
      trailing: const Icon(Icons.arrow_forward_ios, size: 14),
      onTap: onTap,
    );
  }

  Widget _statItem(String title, String value, {Color? valueColor}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontSize: 13, color: Colors.grey)),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 16,
            color: valueColor ?? primaryPurple,
          ),
        ),
      ],
    );
  }

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.05),
          blurRadius: 6,
        )
      ],
    );
  }

  String _currencySymbol(String currency) {
    switch (currency) {
      case 'USD':
        return '\$';
      case 'EUR':
        return '€';
      default:
        return 'Rs';
    }
  }
}
