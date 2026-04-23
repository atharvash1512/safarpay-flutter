import 'package:flutter/material.dart';
import 'package:myapp/grpmodel.dart';
import 'package:myapp/services/firestore_service.dart';

class AddExpensePage extends StatefulWidget {
  final GroupModel? preselectedGroup;
  final ExpenseModel? initialExpense;

  const AddExpensePage({Key? key, this.preselectedGroup, this.initialExpense}) : super(key: key);

  @override
  State<AddExpensePage> createState() => _AddExpensePageState();
}

class _AddExpensePageState extends State<AddExpensePage> {
  final Color primaryPurple = const Color(0xFF982598);
  final Color lightBg = const Color(0xFFF1E9E9);
  final FirestoreService _service = FirestoreService();

  String selectedCategory = 'Food';
  GroupModel? selectedGroup;
  String selectedEntity = '';

  bool splitAllMembers = true;
  List<String> selectedMembers = [];
  DateTime selectedDate = DateTime.now();
  bool _isSaving = false;

  final titleController = TextEditingController();
  final amountController = TextEditingController();
  final descriptionController = TextEditingController();

  final List<String> categories = [
    'Food',
    'Travel',
    'Rent',
    'Shopping',
    'Entertainment',
    'Other'
  ];

  @override
  void initState() {
    super.initState();
    selectedGroup = widget.preselectedGroup;
    selectedEntity = widget.preselectedGroup?.name ?? '';
    final expense = widget.initialExpense;
    if (expense != null) {
      selectedCategory = expense.category;
      titleController.text = expense.title;
      amountController.text = expense.amount.toStringAsFixed(0);
      descriptionController.text = expense.description;
      selectedDate = expense.date;
      selectedMembers = List<String>.from(expense.participants);
      splitAllMembers = false;
    }
  }

  @override
  void dispose() {
    titleController.dispose();
    amountController.dispose();
    descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<GroupModel>>(
      stream: _service.watchUserGroups(),
      builder: (context, snapshot) {
        final groups = snapshot.data ?? const <GroupModel>[];

        if (selectedGroup == null && groups.isNotEmpty) {
          selectedGroup = groups.first;
          selectedEntity = selectedGroup!.name;
          if (widget.initialExpense != null) {
            splitAllMembers = widget.initialExpense!.participants.length == selectedGroup!.memberNames.length;
          }
        }

        return Scaffold(
          backgroundColor: lightBg,
          appBar: AppBar(
            backgroundColor: primaryPurple,
            elevation: 0,
            title: Text(
              widget.initialExpense == null ? 'Add Expense' : 'Edit Expense',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
          body: Padding(
            padding: const EdgeInsets.all(20),
            child: ListView(
              children: [
                _inputField('Expense Title', 'Dinner at restaurant', controller: titleController),
                const SizedBox(height: 20),
                _inputField(
                  'Amount',
                  'Rs 0.00',
                  controller: amountController,
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 25),
                const Text('Category', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: categories.map((cat) {
                    final isSelected = selectedCategory == cat;

                    return GestureDetector(
                      onTap: () {
                        setState(() {
                          selectedCategory = cat;
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
                        decoration: BoxDecoration(
                          color: isSelected ? primaryPurple : Colors.white,
                          borderRadius: BorderRadius.circular(25),
                        ),
                        child: Text(
                          cat,
                          style: TextStyle(
                            color: isSelected ? Colors.white : Colors.black,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                if (selectedCategory == 'Other') ...[
                  const SizedBox(height: 20),
                  _inputField('Description', 'Add note', controller: descriptionController),
                ],
                const SizedBox(height: 25),
                const Text('Split Between', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 10),
                GestureDetector(
                  onTap: groups.isEmpty ? null : () => _openSelector(groups),
                  child: Container(
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(selectedEntity.isEmpty ? 'Select a group' : selectedEntity),
                        const Icon(Icons.arrow_drop_down),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                if (selectedGroup != null) ...[
                  const Text('Split With', style: TextStyle(fontWeight: FontWeight.w600)),
                  RadioListTile(
                    value: true,
                    groupValue: splitAllMembers,
                    title: const Text('All Members'),
                    onChanged: (value) {
                      setState(() {
                        splitAllMembers = true;
                      });
                    },
                  ),
                  RadioListTile(
                    value: false,
                    groupValue: splitAllMembers,
                    title: const Text('Select Members'),
                    onChanged: (value) {
                      setState(() {
                        splitAllMembers = false;
                      });
                    },
                  ),
                  if (!splitAllMembers)
                    Column(
                      children: selectedGroup!.memberNames.map((member) {
                        return CheckboxListTile(
                          value: selectedMembers.contains(member),
                          title: Text(member),
                          onChanged: (value) {
                            setState(() {
                              if (value == true) {
                                selectedMembers.add(member);
                              } else {
                                selectedMembers.remove(member);
                              }
                            });
                          },
                        );
                      }).toList(),
                    ),
                ],
                const SizedBox(height: 25),
                const Text('Date', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 10),
                GestureDetector(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: selectedDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2100),
                    );

                    if (picked != null) {
                      setState(() {
                        selectedDate = picked;
                      });
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text('${selectedDate.day}/${selectedDate.month}/${selectedDate.year}'),
                  ),
                ),
                const SizedBox(height: 35),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryPurple,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: _isSaving ? null : _saveExpense,
                  child: _isSaving
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          widget.initialExpense == null ? 'Save Expense' : 'Update Expense',
                          style: TextStyle(color: Colors.white, fontSize: 16),
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _saveExpense() async {
    if (selectedGroup == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a group first')),
      );
      return;
    }

    if (titleController.text.isEmpty || amountController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter title and amount')),
      );
      return;
    }

    final amount = double.tryParse(amountController.text);
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid amount')),
      );
      return;
    }

    final participants = splitAllMembers ? selectedGroup!.memberNames : selectedMembers;
    if (participants.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select at least one member')),
      );
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      if (widget.initialExpense == null) {
        await _service.addExpense(
          group: selectedGroup!,
          title: titleController.text.trim(),
          category: selectedCategory,
          description: selectedCategory == 'Other' ? descriptionController.text.trim() : '',
          amount: amount,
          date: selectedDate,
          participantNames: participants,
        );
      } else {
        await _service.editExpense(
          groupId: selectedGroup!.id,
          expenseId: widget.initialExpense!.id,
          title: titleController.text.trim(),
          category: selectedCategory,
          description: selectedCategory == 'Other' ? descriptionController.text.trim() : '',
          amount: amount,
          date: selectedDate,
          participantNames: participants,
        );
      }

      if (!mounted) {
        return;
      }

      Navigator.pop(context);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to save expense: $e')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  void _openSelector(List<GroupModel> groups) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(20),
          child: ListView(
            children: [
              const Text('Groups', style: TextStyle(fontWeight: FontWeight.bold)),
              ...groups.map(
                (group) => ListTile(
                  leading: const Icon(Icons.group),
                  title: Text(group.name),
                  onTap: () {
                    setState(() {
                      selectedGroup = group;
                      selectedEntity = group.name;
                      selectedMembers.clear();
                      splitAllMembers = true;
                    });
                    Navigator.pop(context);
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _inputField(
    String label,
    String hint, {
    required TextEditingController controller,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          decoration: InputDecoration(
            hintText: hint,
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        ),
      ],
    );
  }
}
