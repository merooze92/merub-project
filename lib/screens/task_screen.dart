// ============================================================
//  SCREEN 2 — TASK & SCHEDULE MANAGER
//  Standalone screen: No navigation to other screens.
//  Full CRUD for tasks with categories, priorities, and dates.
// ============================================================

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

// ── Inline Task Model ──
class _Task {
  String id;
  String title;
  String description;
  DateTime dueDate;
  String category;
  String priority;
  bool isCompleted;

  _Task({
    required this.id,
    required this.title,
    this.description = '',
    required this.dueDate,
    this.category = 'General',
    this.priority = 'Medium',
    this.isCompleted = false,
  });
}

class TaskScreen extends StatefulWidget {
  const TaskScreen({super.key});

  @override
  State<TaskScreen> createState() => _TaskScreenState();
}

class _TaskScreenState extends State<TaskScreen> {
  // ── Brand Colors ──
  static const Color primaryGreen = Color(0xFF1B4332);
  static const Color softGreenBg = Color(0xFFE8F5E9);

  // ── Sample Data ──
  final List<_Task> _tasks = [
    _Task(
      id: '1',
      title: 'Submit Mobile App Dev Project Proposal',
      description: 'Complete LifeSync documentation with group members.',
      dueDate: DateTime.now().add(const Duration(hours: 3)),
      category: 'Study',
      priority: 'High',
      isCompleted: true,
    ),
    _Task(
      id: '2',
      title: 'Review Budget and Monthly Expenses',
      description: 'Check grocery, transport, and bills breakdown.',
      dueDate: DateTime.now().add(const Duration(hours: 6)),
      category: 'Personal',
      priority: 'Medium',
    ),
    _Task(
      id: '3',
      title: 'Plan Wardrobe for Upcoming Presentation',
      description: 'Select formal clothes and coordinate shoes/accessories.',
      dueDate: DateTime.now().add(const Duration(days: 1)),
      category: 'Study',
      priority: 'High',
    ),
    _Task(
      id: '4',
      title: 'Pick up groceries & household essentials',
      description: 'Milk, bread, fruits, and laundry detergent.',
      dueDate: DateTime.now().add(const Duration(days: 2)),
      category: 'Household',
      priority: 'Low',
    ),
  ];

  String _selectedFilter = 'All';
  String _searchQuery = '';

  final List<String> _filters = ['All', 'Pending', 'Completed', 'Study', 'Work', 'Household', 'Personal'];
  final List<String> _categories = ['Study', 'Work', 'Household', 'Personal', 'Health', 'Deadline'];
  final List<String> _priorities = ['High', 'Medium', 'Low'];

  List<_Task> get _filteredTasks {
    return _tasks.where((t) {
      final matchSearch = t.title.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          t.description.toLowerCase().contains(_searchQuery.toLowerCase());
      if (!matchSearch) return false;
      if (_selectedFilter == 'Pending') return !t.isCompleted;
      if (_selectedFilter == 'Completed') return t.isCompleted;
      if (_selectedFilter != 'All') return t.category == _selectedFilter;
      return true;
    }).toList();
  }

  void _showAddEditDialog({_Task? existing}) {
    final isEdit = existing != null;
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    DateTime selectedDate = existing?.dueDate ?? DateTime.now().add(const Duration(hours: 2));
    TimeOfDay selectedTime = TimeOfDay.fromDateTime(selectedDate);
    String selectedCategory = existing?.category ?? 'Study';
    String selectedPriority = existing?.priority ?? 'Medium';

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return Dialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(isEdit ? 'Edit Task' : 'New Task',
                              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: primaryGreen)),
                          IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Title
                      TextField(
                        controller: titleCtrl,
                        decoration: const InputDecoration(labelText: 'Task Title *', hintText: 'e.g. Prepare Presentation', prefixIcon: Icon(Icons.check_circle_outline)),
                      ),
                      const SizedBox(height: 12),

                      // Description
                      TextField(
                        controller: descCtrl,
                        maxLines: 2,
                        decoration: const InputDecoration(labelText: 'Description (optional)', hintText: 'Add details or requirements', prefixIcon: Icon(Icons.notes)),
                      ),
                      const SizedBox(height: 16),

                      // Date & Time
                      const Text('Due Date & Time', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: () async {
                                final picked = await showDatePicker(context: ctx, initialDate: selectedDate, firstDate: DateTime.now().subtract(const Duration(days: 365)), lastDate: DateTime.now().add(const Duration(days: 365)));
                                if (picked != null) {
                                  setDialogState(() {
                                    selectedDate = DateTime(picked.year, picked.month, picked.day, selectedTime.hour, selectedTime.minute);
                                  });
                                }
                              },
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                decoration: BoxDecoration(border: Border.all(color: Colors.grey.shade300), borderRadius: BorderRadius.circular(12)),
                                child: Row(
                                  children: [
                                    const Icon(Icons.calendar_today, size: 16, color: primaryGreen),
                                    const SizedBox(width: 8),
                                    Text(DateFormat('MMM dd, yyyy').format(selectedDate)),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: InkWell(
                              onTap: () async {
                                final picked = await showTimePicker(context: ctx, initialTime: selectedTime);
                                if (picked != null) {
                                  setDialogState(() {
                                    selectedTime = picked;
                                    selectedDate = DateTime(selectedDate.year, selectedDate.month, selectedDate.day, picked.hour, picked.minute);
                                  });
                                }
                              },
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                decoration: BoxDecoration(border: Border.all(color: Colors.grey.shade300), borderRadius: BorderRadius.circular(12)),
                                child: Row(
                                  children: [
                                    const Icon(Icons.access_time, size: 16, color: primaryGreen),
                                    const SizedBox(width: 8),
                                    Text(selectedTime.format(ctx)),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Category
                      const Text('Category', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: _categories.map((cat) {
                          final sel = selectedCategory == cat;
                          return ChoiceChip(
                            label: Text(cat),
                            selected: sel,
                            selectedColor: primaryGreen.withValues(alpha: 0.15),
                            labelStyle: TextStyle(color: sel ? primaryGreen : Colors.black87, fontWeight: sel ? FontWeight.bold : FontWeight.normal, fontSize: 12),
                            onSelected: (v) { if (v) setDialogState(() => selectedCategory = cat); },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 14),

                      // Priority
                      const Text('Priority Level', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                      const SizedBox(height: 8),
                      Row(
                        children: _priorities.map((p) {
                          final sel = selectedPriority == p;
                          Color c = p == 'High' ? Colors.red : p == 'Medium' ? Colors.orange : Colors.green;
                          return Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              child: OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: sel ? c.withValues(alpha: 0.15) : null,
                                  side: BorderSide(color: sel ? c : Colors.grey.shade300, width: sel ? 2 : 1),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  padding: const EdgeInsets.symmetric(vertical: 10),
                                ),
                                onPressed: () => setDialogState(() => selectedPriority = p),
                                child: Text(p, style: TextStyle(color: sel ? c : Colors.grey.shade700, fontWeight: sel ? FontWeight.bold : FontWeight.normal, fontSize: 12)),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 22),

                      // Save Button
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(backgroundColor: primaryGreen, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                          onPressed: () {
                            if (titleCtrl.text.trim().isEmpty) return;
                            setState(() {
                              if (isEdit) {
                                existing.title = titleCtrl.text.trim();
                                existing.description = descCtrl.text.trim();
                                existing.dueDate = selectedDate;
                                existing.category = selectedCategory;
                                existing.priority = selectedPriority;
                              } else {
                                _tasks.insert(0, _Task(
                                  id: DateTime.now().millisecondsSinceEpoch.toString(),
                                  title: titleCtrl.text.trim(),
                                  description: descCtrl.text.trim(),
                                  dueDate: selectedDate,
                                  category: selectedCategory,
                                  priority: selectedPriority,
                                ));
                              }
                            });
                            Navigator.pop(ctx);
                          },
                          child: Text(isEdit ? 'Save Changes' : 'Create Task', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                        ),
                      ),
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

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredTasks;

    return Scaffold(
      appBar: AppBar(title: const Text('Tasks & Schedule')),
      body: Column(
        children: [
          // Search
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Search tasks, deadlines...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(icon: const Icon(Icons.clear), onPressed: () => setState(() => _searchQuery = ''))
                    : null,
              ),
              onChanged: (v) => setState(() => _searchQuery = v),
            ),
          ),

          // Filters
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: _filters.map((f) {
                final sel = _selectedFilter == f;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    label: Text(f),
                    selected: sel,
                    selectedColor: primaryGreen.withValues(alpha: 0.15),
                    labelStyle: TextStyle(color: sel ? primaryGreen : Colors.black87, fontWeight: sel ? FontWeight.bold : FontWeight.normal, fontSize: 12),
                    onSelected: (_) => setState(() => _selectedFilter = f),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 8),

          // Task List
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.assignment_turned_in_outlined, size: 64, color: Colors.grey.shade400),
                        const SizedBox(height: 12),
                        Text('No tasks found', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.grey.shade700)),
                        Text('Tap + to create your first task', style: TextStyle(fontSize: 12, color: Colors.grey.shade500)),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    itemCount: filtered.length,
                    itemBuilder: (_, i) => _buildTaskCard(filtered[i]),
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddEditDialog(),
        icon: const Icon(Icons.add),
        label: const Text('Add Task'),
      ),
    );
  }

  Widget _buildTaskCard(_Task task) {
    Color pColor = task.priority == 'High' ? Colors.red : task.priority == 'Medium' ? Colors.orange : Colors.green;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Checkbox(
              value: task.isCompleted,
              activeColor: primaryGreen,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
              onChanged: (_) => setState(() => task.isCompleted = !task.isCompleted),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(task.title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, decoration: task.isCompleted ? TextDecoration.lineThrough : null, color: task.isCompleted ? Colors.grey : null)),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(color: pColor.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(6), border: Border.all(color: pColor.withValues(alpha: 0.3))),
                        child: Text(task.priority, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: pColor)),
                      ),
                    ],
                  ),
                  if (task.description.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(task.description, style: TextStyle(fontSize: 12, color: task.isCompleted ? Colors.grey : Colors.grey.shade700)),
                  ],
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(color: softGreenBg, borderRadius: BorderRadius.circular(8)),
                        child: Text(task.category, style: const TextStyle(fontSize: 11, color: primaryGreen, fontWeight: FontWeight.w600)),
                      ),
                      const SizedBox(width: 10),
                      Icon(Icons.calendar_today, size: 12, color: Colors.grey.shade600),
                      const SizedBox(width: 4),
                      Text(DateFormat('MMM dd, yyyy • hh:mm a').format(task.dueDate), style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                    ],
                  ),
                ],
              ),
            ),
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert, size: 20),
              onSelected: (v) {
                if (v == 'edit') _showAddEditDialog(existing: task);
                if (v == 'delete') setState(() => _tasks.removeWhere((t) => t.id == task.id));
              },
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'edit', child: Row(children: [Icon(Icons.edit, size: 18), SizedBox(width: 8), Text('Edit')])),
                const PopupMenuItem(value: 'delete', child: Row(children: [Icon(Icons.delete, color: Colors.red, size: 18), SizedBox(width: 8), Text('Delete', style: TextStyle(color: Colors.red))])),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
