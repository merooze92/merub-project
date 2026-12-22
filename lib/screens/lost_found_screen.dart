import '../theme/lifesync_theme.dart';
import '../theme/interactive.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/life_sync_models.dart';
import '../state/app_controller.dart';
import '../utils/local_id.dart';
import '../widgets/auth_required_prompt.dart';
import '../widgets/dispose_text_controllers.dart';

class LostFoundScreen extends StatefulWidget {
  const LostFoundScreen({
    required this.controller,
    required this.authAccess,
    super.key,
  });

  final AppController controller;
  final AuthRequiredPrompt authAccess;

  @override
  State<LostFoundScreen> createState() => _LostFoundScreenState();
}

class _LostFoundScreenState extends State<LostFoundScreen> {
  static const _categories = [
    'Electronics',
    'Clothing',
    'Documents',
    'Keys',
    'Bag',
    'Other',
  ];
  static const _filters = ['All', 'Lost', 'Found', 'Resolved'];

  String _selectedFilter = 'All';
  String _searchQuery = '';

  Future<void> _showItemDialog({LostFoundItem? existing}) async {
    final canEdit = await widget.authAccess.requireAuthentication(
      context,
      feature: existing == null
          ? 'record lost or found items'
          : 'edit lost and found items',
    );
    if (!mounted || !canEdit) return;

    final formKey = GlobalKey<FormState>();
    final titleController = TextEditingController(text: existing?.title ?? '');
    final descriptionController =
        TextEditingController(text: existing?.description ?? '');
    final locationController =
        TextEditingController(text: existing?.location ?? '');
    var type = existing?.type ?? 'Lost';
    var category = existing?.category ?? _categories.last;
    var date = existing?.date ?? DateTime.now();
    var saving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => DisposeTextControllers(
          controllers: [
            titleController,
            descriptionController,
            locationController,
          ],
          child: AlertDialog(
            title: Text(existing == null ? 'Record an item' : 'Edit item'),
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
                          labelText: 'Item name',
                          prefixIcon: Icon(Icons.inventory_2_outlined),
                        ),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                                ? 'Enter the item name.'
                                : null,
                      ),
                      const SizedBox(height: 8),
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(
                            value: 'Lost',
                            label: Text('Lost'),
                            icon: Icon(Icons.search),
                          ),
                          ButtonSegment(
                            value: 'Found',
                            label: Text('Found'),
                            icon: Icon(Icons.check_circle_outline),
                          ),
                        ],
                        selected: {type},
                        onSelectionChanged: (selection) =>
                            setDialogState(() => type = selection.first),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: category,
                        decoration:
                            const InputDecoration(labelText: 'Category'),
                        items: _categories
                            .map((value) => DropdownMenuItem(
                                  value: value,
                                  child: Text(value),
                                ))
                            .toList(),
                        onChanged: (value) {
                          if (value != null) {
                            setDialogState(() => category = value);
                          }
                        },
                      ),
                      TextFormField(
                        controller: locationController,
                        maxLength: 120,
                        decoration: const InputDecoration(
                          labelText: 'Location (optional)',
                          prefixIcon: Icon(Icons.place_outlined),
                        ),
                      ),
                      TextFormField(
                        controller: descriptionController,
                        maxLength: 400,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Details (optional)',
                          prefixIcon: Icon(Icons.notes),
                        ),
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.calendar_today),
                          label: Text(DateFormat('MMM d, yyyy').format(date)),
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: dialogContext,
                              initialDate: date,
                              firstDate: DateTime(2000),
                              lastDate: DateTime.now()
                                  .add(const Duration(days: 3650)),
                            );
                            if (picked != null) {
                              setDialogState(() {
                                date = DateTime(
                                    picked.year, picked.month, picked.day);
                              });
                            }
                          },
                        ),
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
                          feature: 'save lost and found items',
                        );
                        if (!dialogContext.mounted || !canSave) return;
                        setDialogState(() => saving = true);
                        final item = LostFoundItem(
                          id: existing?.id ?? createLocalId(),
                          title: titleController.text.trim(),
                          type: type,
                          status: existing?.status ?? 'Active',
                          date: date,
                          description: descriptionController.text.trim(),
                          location: locationController.text.trim(),
                          category: category,
                        );
                        try {
                          if (existing == null) {
                            await widget.controller.addLostFoundItem(item);
                          } else {
                            await widget.controller.updateLostFoundItem(item);
                          }
                          if (dialogContext.mounted) {
                            Navigator.pop(dialogContext);
                          }
                          _showMessage(
                            existing == null
                                ? '$type item recorded.'
                                : 'Item updated.',
                          );
                        } catch (error) {
                          if (dialogContext.mounted) {
                            setDialogState(() => saving = false);
                            ScaffoldMessenger.of(dialogContext).showSnackBar(
                              SnackBar(
                                content: Text('Could not save item: $error'),
                              ),
                            );
                          }
                        }
                      },
                child: Text(saving ? 'Saving…' : 'Save item'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _updateStatus(LostFoundItem item) async {
    final canUpdate = await widget.authAccess.requireAuthentication(
      context,
      feature: 'resolve or reopen lost and found items',
    );
    if (!mounted || !canUpdate) return;
    final updated = LostFoundItem(
      id: item.id,
      title: item.title,
      type: item.type,
      status: item.status == 'Resolved' ? 'Active' : 'Resolved',
      date: item.date,
      description: item.description,
      location: item.location,
      category: item.category,
    );
    try {
      await widget.controller.updateLostFoundItem(updated);
      _showMessage(
        updated.status == 'Resolved'
            ? 'Item marked resolved.'
            : 'Item reopened.',
      );
    } catch (error) {
      _showMessage('Could not update item: $error');
    }
  }

  Future<void> _deleteItem(LostFoundItem item) async {
    final canDelete = await widget.authAccess.requireAuthentication(
      context,
      feature: 'delete lost and found items',
    );
    if (!mounted || !canDelete) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete item?'),
        content: Text('“${item.title}” will be removed from your tracker.'),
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
      await widget.controller.deleteLostFoundItem(item.id);
      _showMessage('Item deleted.');
    } catch (error) {
      _showMessage('Could not delete item: $error');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final items = widget.controller.lostFoundItems.where((item) {
          final matchesFilter = switch (_selectedFilter) {
            'Lost' => item.type == 'Lost' && item.status == 'Active',
            'Found' => item.type == 'Found' && item.status == 'Active',
            'Resolved' => item.status == 'Resolved',
            _ => true,
          };
          final query = _searchQuery.trim().toLowerCase();
          final matchesSearch = query.isEmpty ||
              item.title.toLowerCase().contains(query) ||
              item.description.toLowerCase().contains(query) ||
              item.location.toLowerCase().contains(query);
          return matchesFilter && matchesSearch;
        }).toList()
          ..sort((a, b) => b.date.compareTo(a.date));

        return Scaffold(
          appBar: AppBar(title: const Text('Lost & Found')),
          body: Column(
            children: [
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: TextField(
                  decoration: InputDecoration(
                    hintText: 'Search name, details, or location',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchQuery.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            icon: const Icon(Icons.clear),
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
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: FilterChip(
                        label: Text(filter),
                        selected: _selectedFilter == filter,
                        onSelected: (_) =>
                            setState(() => _selectedFilter = filter),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: items.isEmpty
                    ? _emptyState(
                        hasItems: widget.controller.lostFoundItems.isNotEmpty,
                        onAdd: _showItemDialog,
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        itemCount: items.length,
                        itemBuilder: (context, index) =>
                            _itemCard(items[index]),
                      ),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            heroTag: 'lost-found-add',
            onPressed: _showItemDialog,
            icon: const Icon(Icons.add),
            label: const Text('Record item'),
          ),
        );
      },
    );
  }

  Widget _itemCard(LostFoundItem item) {
    final isLost = item.type == 'Lost';
    final color = item.status == 'Resolved'
        ? context.tones.primary
        : isLost
            ? context.tones.tertiary
            : context.tones.secondary;
    return LifeCard(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              backgroundColor: color.withValues(alpha: 0.1),
              child: Icon(
                item.status == 'Resolved'
                    ? Icons.check_circle_outline
                    : isLost
                        ? Icons.search
                        : Icons.inventory_2_outlined,
                color: color,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      _tag(item.type, color),
                      _tag(
                          item.status,
                          item.status == 'Resolved'
                              ? context.tones.primary
                              : context.tones.onSurfaceVariant),
                      _tag(item.category, context.tones.onSurfaceVariant),
                    ],
                  ),
                  if (item.location.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Location: ${item.location}',
                      style: TextStyle(
                          fontSize: 12, color: context.tones.onSurfaceVariant),
                    ),
                  ],
                  if (item.description.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      item.description,
                      style: TextStyle(
                          fontSize: 12, color: context.tones.onSurfaceVariant),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Text(
                    DateFormat('MMM d, yyyy').format(item.date),
                    style: TextStyle(
                        fontSize: 11, color: context.tones.onSurfaceVariant),
                  ),
                  Wrap(
                    spacing: 4,
                    children: [
                      TextButton.icon(
                        onPressed: () => _updateStatus(item),
                        icon: Icon(
                          item.status == 'Resolved'
                              ? Icons.undo
                              : Icons.check_circle_outline,
                          size: 16,
                        ),
                        label: Text(
                          item.status == 'Resolved' ? 'Reopen' : 'Resolve',
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => _showItemDialog(existing: item),
                        icon: const Icon(Icons.edit, size: 16),
                        label: const Text('Edit'),
                      ),
                      TextButton.icon(
                        onPressed: () => _deleteItem(item),
                        icon: const Icon(
                          Icons.delete_outline,
                          size: 16,
                          color: Colors.red,
                        ),
                        label: const Text(
                          'Delete',
                          style: TextStyle(color: Colors.red),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tag(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _emptyState({
    required bool hasItems,
    required VoidCallback onAdd,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.manage_search,
                size: 64, color: context.tones.onSurfaceVariant),
            const SizedBox(height: 12),
            Text(
              hasItems ? 'No matching items' : 'Nothing reported yet',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              hasItems
                  ? 'Try another search or filter.'
                  : 'Record a lost or found item to keep track of it.',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 12, color: context.tones.onSurfaceVariant),
            ),
            if (!hasItems) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: onAdd,
                icon: const Icon(Icons.add),
                label: const Text('Record item'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
