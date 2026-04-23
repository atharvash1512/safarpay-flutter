import 'package:flutter/material.dart';
import 'package:myapp/services/firestore_service.dart';

class CreateGroupPage extends StatefulWidget {
  const CreateGroupPage({Key? key}) : super(key: key);

  @override
  State<CreateGroupPage> createState() => _CreateGroupPageState();
}

class _CreateGroupPageState extends State<CreateGroupPage> {
  final Color primaryPurple = const Color(0xFF982598);
  final Color softPink = const Color(0xFFE491C9);
  final Color lightBg = const Color(0xFFF1E9E9);
  final TextEditingController _groupNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final FirestoreService _service = FirestoreService();

  List<String> selectedMembers = [];
  List<String> invitedEmails = [];
  bool _isCreating = false;

  final List<Map<String, String>> friends = List.generate(
    8,
    (index) => {
      'name': 'Friend ${index + 1}',
      'avatar': 'https://i.pravatar.cc/150?img=${index + 20}'
    },
  );

  void _toggleMember(String name) {
    setState(() {
      if (selectedMembers.contains(name)) {
        selectedMembers.remove(name);
      } else {
        selectedMembers.add(name);
      }
    });
  }

  void _addEmailInvite() {
    final email = _emailController.text.trim().toLowerCase();
    if (email.isEmpty) {
      return;
    }

    if (!email.contains('@')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid email')),
      );
      return;
    }

    setState(() {
      if (!invitedEmails.contains(email)) {
        invitedEmails.add(email);
      }
      _emailController.clear();
    });
  }

  Future<void> _createGroup() async {
    if (_groupNameController.text.isEmpty || (selectedMembers.isEmpty && invitedEmails.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter group name and add members')),
      );
      return;
    }

    setState(() {
      _isCreating = true;
    });

    try {
      final group = await _service.createGroup(
        name: _groupNameController.text.trim(),
        invitedNames: selectedMembers,
        invitedEmails: invitedEmails,
      );

      if (!mounted) {
        return;
      }

      Navigator.pushReplacementNamed(context, '/settlement', arguments: group);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to create group: $e')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isCreating = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: lightBg,
      appBar: AppBar(
        title: const Text('Create Group'),
        backgroundColor: primaryPurple,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: ListView(
          children: [
            const SizedBox(height: 10),
            Center(
              child: Stack(
                children: [
                  CircleAvatar(
                    radius: 50,
                    backgroundColor: softPink.withOpacity(0.3),
                    child: Icon(Icons.group, size: 40, color: primaryPurple),
                  ),
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: CircleAvatar(
                      radius: 16,
                      backgroundColor: primaryPurple,
                      child: const Icon(
                        Icons.camera_alt,
                        size: 16,
                        color: Colors.white,
                      ),
                    ),
                  )
                ],
              ),
            ),
            const SizedBox(height: 30),
            TextField(
              controller: _groupNameController,
              decoration: InputDecoration(
                labelText: 'Group Name',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 15),
            Text(
              'Group code will be generated automatically',
              style: const TextStyle(
                fontWeight: FontWeight.w500,
                color: Colors.grey,
              ),
            ),
            const SizedBox(height: 30),
            const Text(
              'Add Members',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 15),
            TextField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: 'Invite by Email',
                suffixIcon: IconButton(
                  icon: const Icon(Icons.add),
                  onPressed: _addEmailInvite,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onSubmitted: (_) => _addEmailInvite(),
            ),
            const SizedBox(height: 12),
            ...invitedEmails.map(
              (email) => Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ListTile(
                  leading: Icon(Icons.email_outlined, color: primaryPurple),
                  title: Text(email),
                  trailing: IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () {
                      setState(() {
                        invitedEmails.remove(email);
                      });
                    },
                  ),
                ),
              ),
            ),
            const SizedBox(height: 15),
            ...friends.map((friend) {
              final isSelected = selectedMembers.contains(friend['name']);

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundImage: NetworkImage(friend['avatar']!),
                  ),
                  title: Text(friend['name']!),
                  trailing: Checkbox(
                    value: isSelected,
                    activeColor: primaryPurple,
                    onChanged: (_) => _toggleMember(friend['name']!),
                  ),
                  onTap: () => _toggleMember(friend['name']!),
                ),
              );
            }),
            const SizedBox(height: 30),
            SizedBox(
              height: 50,
              child: ElevatedButton(
                onPressed: _isCreating ? null : _createGroup,
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryPurple,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _isCreating
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Create Group',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _groupNameController.dispose();
    _emailController.dispose();
    super.dispose();
  }
}
