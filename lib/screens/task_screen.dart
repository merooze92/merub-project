import '../theme/lifesync_theme.dart';
import '../theme/interactive.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/life_sync_models.dart';
import '../state/app_controller.dart';
import '../utils/local_id.dart';
import '../widgets/auth_required_prompt.dart';
import '../widgets/dispose_text_controllers.dart';

class TaskScreen extends StatefulWidget {
  const TaskScreen({
    required this.controller,
    required this.authAccess,
    super.key,
  });

  final AppController controller;
  final AuthRequiredPrompt authAccess;

  @override
  State<TaskScreen> createState() => TaskScreenState();
}

class TaskScreenState extends State<TaskScreen> {
  static final _exampleTasks = <LifeTask>[
    LifeTask(
      id: 'example-1',
      title: 'Review weekly goals',
      description: 'Plan the important tasks for this week.',
      dueAt: DateTime(2026, 12, 15, 9),
      category: 'Personal',
    ),
    LifeTask(
      id: 'example-2',
      title: 'Study Flutter basics',
      description: 'Practice widgets and navigation.',
      dueAt: DateTime(2026, 12, 16, 10),
      category: 'Study',
      priority: 'High',
    ),
    LifeTask(
      id: 'example-3',
      title: 'Buy groceries',
      description: 'Get food and household items.',
      dueAt: DateTime(2026, 12, 17, 18),
      category: 'Household',
    ),
    LifeTask(
      id: 'example-4',
      title: 'Complete assignment',
      description: 'Finish and test the assignment.',
      dueAt: DateTime(2026, 12, 18, 16),
      category: 'Study',
      priority: 'High',
    ),
    LifeTask(
      id: 'example-5',
      title: 'Morning workout',
      description: 'Exercise for thirty minutes.',
      dueAt: DateTime(2026, 12, 19, 7),
      category: 'Health',
      priority: 'Low',
    ),
  ];

  static const _filters = [
    'All',
    'Pending',
    'Completed',
    'Study',
    'Work',
    'Household',
    'Personal',
    'Health',
    'Deadline',
  ];
  static const _categories = [
    'Study',
    'Work',
    'Household',
    'Personal',
    'Health',
    'Deadline',
  ];
  static const _priorities = ['High', 'Medium', 'Low'];

  String _selectedFilter = 'All';
  String _searchQuery = '';

  List<LifeTask> _filteredTasks(List<LifeTask> tasks) {
    final query = _searchQuery.trim().toLowerCase();
    return tasks.where((task) {
      final matchesSearch = query.isEmpty ||
          task.title.toLowerCase().contains(query) ||
          task.description.toLowerCase().contains(query);
      if (!matchesSearch) return false;
      if (_selectedFilter == 'Pending') return !task.isCompleted;
      if (_selectedFilter == 'Completed') return task.isCompleted;
      if (_selectedFilter != 'All') return task.category == _selectedFilter;
      return true;
    }).toList()
      ..sort((a, b) => a.dueAt.compareTo(b.dueAt));
  }

  Future<void> createTask() => _showTaskDialog();
  Future<void> _showTaskDialog({LifeTask? existing}) async {
    final canEdit = await widget.authAccess.requireAuthentication(
      context,
      feature: existing == null ? 'create tasks' : 'edit tasks',
    );
    if (!mounted || !canEdit) return;

    final formKey = GlobalKey<FormState>();
    final titleController = TextEditingController(text: existing?.title ?? '');
    final descriptionController =
        TextEditingController(text: existing?.description ?? '');
    var dueAt = existing?.dueAt ?? DateTime.now().add(const Duration(hours: 2));
    var category = existing?.category ?? _categories.first;
    var priority = existing?.priority ?? 'Medium';
    var saving = false;

    final result = await showDialog<LifeTask>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => DisposeTextControllers(
          controllers: [titleController, descriptionController],
          child: AlertDialog(
            title: Text(existing == null ? 'New Task' : 'Edit Task'),
            content: SizedBox(
              width: 440,
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextFormField(
                        controller: titleController,
                        autofocus: true,
                        maxLength: 100,
                        decoration: const InputDecoration(
                          labelText: 'Task title',
                          prefixIcon: Icon(Icons.check_circle_outline),
                        ),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                                ? 'Enter a task title.'
                                : null,
                      ),
                      TextFormField(
                        controller: descriptionController,
                        maxLength: 500,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Description (optional)',
                          prefixIcon: Icon(Icons.notes),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              icon: const Icon(Icons.calendar_today),
                              label:
                                  Text(DateFormat('MMM d, yyyy').format(dueAt)),
                              onPressed: () async {
                                final picked = await showDatePicker(
                                  context: dialogContext,
                                  initialDate: dueAt,
                                  firstDate: DateTime(2000),
                                  lastDate: DateTime.now().add(
                                    const Duration(days: 3650),
                                  ),
                                );
                                if (picked != null) {
                                  setDialogState(() {
                                    dueAt = DateTime(
                                      picked.year,
                                      picked.month,
                                      picked.day,
                                      dueAt.hour,
                                      dueAt.minute,
                                    );
                                  });
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              icon: const Icon(Icons.access_time),
                              label: Text(DateFormat('h:mm a').format(dueAt)),
                              onPressed: () async {
                                final picked = await showTimePicker(
                                  context: dialogContext,
                                  initialTime: TimeOfDay.fromDateTime(dueAt),
                                );
                                if (picked != null) {
                                  setDialogState(() {
                                    dueAt = DateTime(
                                      dueAt.year,
                                      dueAt.month,
                                      dueAt.day,
                                      picked.hour,
                                      picked.minute,
                                    );
                                  });
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: category,
                        decoration:
                            const InputDecoration(labelText: 'Category'),
                        items: _categories
                            .map((item) => DropdownMenuItem(
                                  value: item,
                                  child: Text(item),
                                ))
                            .toList(),
                        onChanged: (value) {
                          if (value != null) {
                            setDialogState(() => category = value);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: priority,
                        decoration:
                            const InputDecoration(labelText: 'Priority'),
                        items: _priorities
                            .map((item) => DropdownMenuItem(
                                  value: item,
                                  child: Text(item),
                                ))
                            .toList(),
                        onChanged: (value) {
                          if (value != null) {
                            setDialogState(() => priority = value);
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.pop(dialogContext),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: saving
                    ? null
                    : () async {
                        if (!formKey.currentState!.validate()) return;
                        final canSave =
                            await widget.authAccess.requireAuthentication(
                          dialogContext,
                          feature: 'save tasks',
                        );
                        if (!dialogContext.mounted || !canSave) return;
                        setDialogState(() => saving = true);
                        final task = LifeTask(
                          id: existing?.id ?? createLocalId(),
                          title: titleController.text.trim(),
                          description: descriptionController.text.trim(),
                          dueAt: dueAt,
                          category: category,
                          priority: priority,
                          isCompleted: existing?.isCompleted ?? false,
                        );
                        try {
                          if (dialogContext.mounted) {
                            Navigator.pop(dialogContext, task);
                          }
                        } catch (error) {
                          if (dialogContext.mounted) {
                            setDialogState(() => saving = false);
                            ScaffoldMessenger.of(dialogContext).showSnackBar(
                              SnackBar(
                                  content: Text('Could not save task: $error')),
                            );
                          }
                        }
                      },
                child: Text(saving ? 'Saving…' : 'Save task'),
              ),
            ],
          ),
        ),
      ),
    );

    if (result == null) return;
    try {
      if (existing == null) {
        await widget.controller.addTask(result);
      } else {
        await widget.controller.updateTask(result);
      }
      if (mounted) setState(() {});
      _showMessage(existing == null ? 'Task created.' : 'Task updated.');
    } catch (error) {
      _showMessage('Could not save task: $error');
    }
  }

  Future<void> _toggleTask(LifeTask task) async {
    final canEdit = await widget.authAccess.requireAuthentication(
      context,
      feature: 'change task status',
    );
    if (!mounted || !canEdit) return;
    try {
      await widget.controller.updateTask(
        task.copyWith(isCompleted: !task.isCompleted),
      );
    } catch (error) {
      _showMessage('Could not update task: $error');
    }
  }

  Future<void> _deleteTask(LifeTask task) async {
    final canDelete = await widget.authAccess.requireAuthentication(
      context,
      feature: 'delete tasks',
    );
    if (!mounted || !canDelete) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete task?'),
        content: Text('“${task.title}” will be removed from this device.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await widget.controller.deleteTask(task.id);
      if (mounted) setState(() {});
      _showMessage('Task deleted.');
    } catch (error) {
      _showMessage('Could not delete task: $error');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _loadExampleTasks() async {
    final canAdd = await widget.authAccess.requireAuthentication(
      context,
      feature: 'load example tasks',
    );
    if (!mounted || !canAdd) return;
    try {
      for (final task in _exampleTasks) {
        await widget.controller.addTask(task);
      }
      if (mounted) setState(() {});
      _showMessage('5 example tasks added.');
    } catch (error) {
      _showMessage('Could not load example tasks: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final tasks = _filteredTasks(widget.controller.tasks);
        return Scaffold(
          appBar: AppBar(title: const Text('Tasks & Schedule')),
          body: Column(
            children: [
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: TextField(
                  decoration: InputDecoration(
                    hintText: 'Search tasks and descriptions',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchQuery.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.clear),
                            tooltip: 'Clear search',
                            onPressed: () => setState(() => _searchQuery = ''),
                          ),
                  ),
                  onChanged: (value) => setState(() => _searchQuery = value),
                ),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: _filters.map((filter) {
                    final selected = _selectedFilter == filter;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: FilterChip(
                        label: Text(filter),
                        selected: selected,
                        selectedColor:
                            context.tones.primary.withValues(alpha: 0.15),
                        onSelected: (_) =>
                            setState(() => _selectedFilter = filter),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: tasks.isEmpty
                    ? _emptyState(
                        hasTasks: widget.controller.tasks.isNotEmpty,
                        onAdd: _showTaskDialog,
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                        itemCount: tasks.length,
                        itemBuilder: (context, index) =>
                            _taskCard(tasks[index]),
                      ),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            heroTag: 'task-add',
            onPressed: _showTaskDialog,
            icon: const Icon(Icons.add),
            label: const Text('Add Task'),
          ),
        );
      },
    );
  }

  Widget _emptyState({required bool hasTasks, required VoidCallback onAdd}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.assignment_turned_in_outlined,
                size: 64, color: context.tones.onSurfaceVariant),
            const SizedBox(height: 12),
            Text(
              hasTasks ? 'No matching tasks' : 'No tasks yet',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: context.tones.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              hasTasks
                  ? 'Try another search or filter.'
                  : 'Add a task to start organizing your day.',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 12, color: context.tones.onSurfaceVariant),
            ),
            if (!hasTasks) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: onAdd,
                icon: const Icon(Icons.add),
                label: const Text('Create task'),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: _loadExampleTasks,
                icon: const Icon(Icons.auto_awesome_outlined),
                label: const Text('Load 5 example tasks'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _taskCard(LifeTask task) {
    final priorityColor = switch (task.priority) {
      'High' => context.tones.error,
      'Low' => context.tones.primary,
      _ => Colors.orange,
    };
    return LifeCard(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => TaskDetailScreen(task: task),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Checkbox(
                value: task.isCompleted,
                activeColor: context.tones.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6),
                ),
                onChanged: (_) => _toggleTask(task),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Hero(
                      tag: 'task-${task.id}',
                      child: Material(
                        color: Colors.transparent,
                        child: Text(
                          task.title,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            decoration: task.isCompleted
                                ? TextDecoration.lineThrough
                                : null,
                            color: task.isCompleted
                                ? context.tones.onSurfaceVariant
                                : null,
                          ),
                        ),
                      ),
                    ),
                    if (task.description.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        task.description,
                        style: TextStyle(
                          fontSize: 12,
                          color: context.tones.onSurfaceVariant,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        _tag(task.category, context.tones.primary),
                        _tag(task.priority, priorityColor),
                        Text(
                          DateFormat('MMM d, yyyy • h:mm a').format(task.dueAt),
                          style: TextStyle(
                            fontSize: 11,
                            color: context.tones.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Task options',
                onSelected: (value) {
                  if (value == 'edit') _showTaskDialog(existing: task);
                  if (value == 'delete') _deleteTask(task);
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(
                    value: 'edit',
                    child: ListTile(
                      dense: true,
                      leading: Icon(Icons.edit),
                      title: Text('Edit'),
                    ),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: ListTile(
                      dense: true,
                      leading: Icon(Icons.delete_outline, color: Colors.red),
                      title: Text('Delete'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tag(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style:
            TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class TaskDetailScreen extends StatelessWidget {
  const TaskDetailScreen({required this.task, super.key});

  final LifeTask task;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Task Details')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: LifeCard(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Hero(
                  tag: 'task-${task.id}',
                  child: Material(
                    color: Colors.transparent,
                    child: Text(
                      task.title,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(task.description.isEmpty
                    ? 'No description'
                    : task.description),
                const SizedBox(height: 12),
                Text('Category: ${task.category}'),
                Text('Priority: ${task.priority}'),
                Text(
                    'Due: ${DateFormat('MMM d, yyyy • h:mm a').format(task.dueAt)}'),
                Text(
                    task.isCompleted ? 'Status: Completed' : 'Status: Pending'),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
