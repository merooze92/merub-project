import 'outfit_screen.dart';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/life_sync_models.dart';
import '../state/app_controller.dart';
import '../utils/local_id.dart';
import '../widgets/auth_required_prompt.dart';
import '../widgets/clothing_image_preview.dart';
import '../widgets/dispose_text_controllers.dart';

class WardrobeScreen extends StatefulWidget {
  const WardrobeScreen({
    required this.controller,
    required this.authAccess,
    super.key,
  });

  final AppController controller;
  final AuthRequiredPrompt authAccess;

  @override
  State<WardrobeScreen> createState() => _WardrobeScreenState();
}

class _WardrobeScreenState extends State<WardrobeScreen>
    with SingleTickerProviderStateMixin {
  static const Color primaryGreen = Color(0xFF1B4332);
  static const Color warmGold = Color(0xFFB5832E);
  static const Color softGreenBg = Color(0xFFE8F5E9);
  static const Color softGoldBg = Color(0xFFFFF9E6);

  static const _categories = [
    'Tops',
    'Bottoms',
    'Outerwear',
    'Shoes',
    'Traditional',
    'Accessories',
  ];
  static const _categoryFilters = ['All', ..._categories];
  static const _seasons = ['All Season', 'Summer', 'Winter', 'Spring/Autumn'];
  static const _occasions = [
    'Daily Use',
    'University',
    'Work',
    'Formal',
    'Events',
    'Sports',
  ];
  static const _colorPresets = <(String, int)>[
    ('Emerald', 0xFF1B4332),
    ('Navy Blue', 0xFF1976D2),
    ('Black', 0xFF212121),
    ('Charcoal', 0xFF455A64),
    ('White', 0xFFECEFF1),
    ('Beige', 0xFFD7CCC8),
    ('Maroon', 0xFF880E4F),
    ('Olive', 0xFF558B2F),
    ('Gold', 0xFFB5832E),
  ];

  late final TabController _tabController;
  String _selectedCategory = 'All';
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this)
      ..addListener(_handleTabChange);
  }

  void _handleTabChange() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _tabController
      ..removeListener(_handleTabChange)
      ..dispose();
    super.dispose();
  }

  Future<void> _showClothingDialog({ClothingItem? existing}) async {
    final canEdit = await widget.authAccess.requireAuthentication(
      context,
      feature: existing == null ? 'add clothing' : 'edit clothing',
    );
    if (!mounted || !canEdit) return;

    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController(text: existing?.name ?? '');
    final notesController = TextEditingController(text: existing?.notes ?? '');
    var category = existing?.category ?? _categories.first;
    var season = existing?.season ?? _seasons.first;
    var selectedColorName = existing?.colorName ?? _colorPresets.first.$1;
    var selectedColorValue = existing?.colorValue ?? _colorPresets.first.$2;
    var referenceImageBase64 = existing?.referenceImageBase64 ?? '';
    var saving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => DisposeTextControllers(
          controllers: [nameController, notesController],
          child: AlertDialog(
            title:
                Text(existing == null ? 'Add Clothing Item' : 'Edit Clothing'),
            content: SizedBox(
              width: 460,
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextFormField(
                        controller: nameController,
                        autofocus: true,
                        maxLength: 80,
                        decoration: const InputDecoration(
                          labelText: 'Item name',
                          prefixIcon: Icon(Icons.checkroom),
                        ),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                                ? 'Enter an item name.'
                                : null,
                      ),
                      const SizedBox(height: 8),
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
                      const SizedBox(height: 12),
                      const Text(
                        'Color',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: _colorPresets.map((preset) {
                          final isSelected = selectedColorValue == preset.$2;
                          return Tooltip(
                            message: preset.$1,
                            child: InkWell(
                              onTap: () => setDialogState(() {
                                selectedColorName = preset.$1;
                                selectedColorValue = preset.$2;
                              }),
                              customBorder: const CircleBorder(),
                              child: Container(
                                margin: const EdgeInsets.only(top: 8),
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: Color(preset.$2),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: isSelected ? warmGold : Colors.grey,
                                    width: isSelected ? 3 : 1,
                                  ),
                                ),
                                child: isSelected
                                    ? Icon(
                                        Icons.check,
                                        size: 18,
                                        color: Color(preset.$2)
                                                    .computeLuminance() >
                                                0.5
                                            ? Colors.black
                                            : Colors.white,
                                      )
                                    : null,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          selectedColorName,
                          style: TextStyle(
                            color: Colors.grey.shade700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: season,
                        decoration: const InputDecoration(labelText: 'Season'),
                        items: _seasons
                            .map((value) => DropdownMenuItem(
                                  value: value,
                                  child: Text(value),
                                ))
                            .toList(),
                        onChanged: (value) {
                          if (value != null) {
                            setDialogState(() => season = value);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: notesController,
                        maxLength: 300,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Notes (optional)',
                          prefixIcon: Icon(Icons.notes),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final result = await FilePicker.pickFiles(
                              type: FileType.custom,
                              allowedExtensions: [
                                'jpg',
                                'jpeg',
                                'png',
                                'webp',
                              ],
                              dialogTitle: 'Choose a clothing image',
                            );
                            if (result.isEmpty) return;
                            final bytes = await result.first.readAsBytes();
                            if (bytes.length > 10 * 1024 * 1024) {
                              if (dialogContext.mounted) {
                                ScaffoldMessenger.of(dialogContext)
                                    .showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Please choose an image smaller than 10 MB.',
                                    ),
                                  ),
                                );
                              }
                              return;
                            }
                            setDialogState(() {
                              referenceImageBase64 = base64Encode(bytes);
                            });
                          },
                          icon: const Icon(Icons.upload_outlined),
                          label: const Text('Upload Clothing Image'),
                        ),
                      ),
                      if (referenceImageBase64.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            color: Colors.white,
                            child: Image.memory(
                              base64Decode(referenceImageBase64),
                              height: 180,
                              width: double.infinity,
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: () => setDialogState(() {
                              referenceImageBase64 = '';
                            }),
                            icon: const Icon(Icons.delete_outline, size: 16),
                            label: const Text('Remove image'),
                          ),
                        ),
                      ],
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
                          feature: 'save clothing',
                        );
                        if (!dialogContext.mounted || !canSave) return;
                        setDialogState(() => saving = true);
                        final item = ClothingItem(
                          id: existing?.id ?? createLocalId(),
                          name: nameController.text.trim(),
                          category: category,
                          colorName: selectedColorName,
                          colorValue: selectedColorValue,
                          season: season,
                          notes: notesController.text.trim(),
                          referenceImageBase64: referenceImageBase64,
                        );
                        try {
                          if (existing == null) {
                            await widget.controller.addClothing(item);
                          } else {
                            await widget.controller.updateClothing(item);
                          }
                          if (dialogContext.mounted) {
                            Navigator.pop(dialogContext);
                          }
                          _showMessage(
                            existing == null
                                ? 'Clothing item added.'
                                : 'Clothing item updated.',
                          );
                        } catch (error) {
                          if (dialogContext.mounted) {
                            setDialogState(() => saving = false);
                            ScaffoldMessenger.of(dialogContext).showSnackBar(
                              SnackBar(
                                content:
                                    Text('Could not save clothing: $error'),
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

  Future<void> _showOutfitDialog({Outfit? existing}) async {
    final canEdit = await widget.authAccess.requireAuthentication(
      context,
      feature: existing == null ? 'plan outfits' : 'edit outfits',
    );
    if (!mounted || !canEdit) return;

    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController(text: existing?.name ?? '');
    final notesController = TextEditingController(text: existing?.notes ?? '');
    var occasion = existing?.occasion ?? _occasions.first;
    var plannedDate = existing?.plannedDate ?? DateTime.now();
    final selectedIds = <String>{...?existing?.itemIds};
    var saving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => DisposeTextControllers(
          controllers: [nameController, notesController],
          child: AlertDialog(
            title: Text(existing == null ? 'Plan an Outfit' : 'Edit Outfit'),
            content: SizedBox(
              width: 500,
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: nameController,
                      autofocus: true,
                      maxLength: 80,
                      decoration: const InputDecoration(
                        labelText: 'Outfit name',
                        prefixIcon: Icon(Icons.dry_cleaning),
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                              ? 'Enter an outfit name.'
                              : null,
                    ),
                    DropdownButtonFormField<String>(
                      initialValue: occasion,
                      decoration: const InputDecoration(labelText: 'Occasion'),
                      items: _occasions
                          .map((value) => DropdownMenuItem(
                                value: value,
                                child: Text(value),
                              ))
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() => occasion = value);
                        }
                      },
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.calendar_month),
                        label: Text(
                            DateFormat('EEE, MMM d, yyyy').format(plannedDate)),
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: dialogContext,
                            initialDate: plannedDate,
                            firstDate: DateTime(2000),
                            lastDate:
                                DateTime.now().add(const Duration(days: 3650)),
                          );
                          if (picked != null) {
                            setDialogState(() {
                              plannedDate = DateTime(
                                  picked.year, picked.month, picked.day);
                            });
                          }
                        },
                      ),
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Select clothing (${selectedIds.length} selected)',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Flexible(
                      child: widget.controller.clothing.isEmpty
                          ? const Padding(
                              padding: EdgeInsets.all(16),
                              child: Text(
                                'Add clothing items before planning an outfit.',
                                textAlign: TextAlign.center,
                              ),
                            )
                          : ListView(
                              shrinkWrap: true,
                              children: widget.controller.clothing.map((item) {
                                return CheckboxListTile(
                                  contentPadding: EdgeInsets.zero,
                                  dense: true,
                                  value: selectedIds.contains(item.id),
                                  activeColor: primaryGreen,
                                  title: Text(item.name),
                                  subtitle: Text(
                                      '${item.category} • ${item.colorName}'),
                                  secondary: CircleAvatar(
                                    radius: 10,
                                    backgroundColor: Color(item.colorValue),
                                  ),
                                  onChanged: (checked) {
                                    setDialogState(() {
                                      if (checked == true) {
                                        selectedIds.add(item.id);
                                      } else {
                                        selectedIds.remove(item.id);
                                      }
                                    });
                                  },
                                );
                              }).toList(),
                            ),
                    ),
                    TextFormField(
                      controller: notesController,
                      maxLength: 300,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Notes (optional)',
                        prefixIcon: Icon(Icons.notes),
                      ),
                    ),
                  ],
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
                        if (selectedIds.isEmpty) {
                          ScaffoldMessenger.of(dialogContext).showSnackBar(
                            const SnackBar(
                              content:
                                  Text('Select at least one clothing item.'),
                            ),
                          );
                          return;
                        }
                        final canSave =
                            await widget.authAccess.requireAuthentication(
                          dialogContext,
                          feature: 'save outfits',
                        );
                        if (!dialogContext.mounted || !canSave) return;
                        setDialogState(() => saving = true);
                        final outfit = Outfit(
                          id: existing?.id ?? createLocalId(),
                          name: nameController.text.trim(),
                          occasion: occasion,
                          itemIds: selectedIds.toList(),
                          plannedDate: plannedDate,
                          notes: notesController.text.trim(),
                        );
                        try {
                          if (existing == null) {
                            await widget.controller.addOutfit(outfit);
                          } else {
                            await widget.controller.updateOutfit(outfit);
                          }
                          if (dialogContext.mounted) {
                            Navigator.pop(dialogContext);
                          }
                          _showMessage(
                            existing == null
                                ? 'Outfit planned.'
                                : 'Outfit updated.',
                          );
                        } catch (error) {
                          if (dialogContext.mounted) {
                            setDialogState(() => saving = false);
                            ScaffoldMessenger.of(dialogContext).showSnackBar(
                              SnackBar(
                                content: Text('Could not save outfit: $error'),
                              ),
                            );
                          }
                        }
                      },
                child: Text(saving ? 'Saving…' : 'Save outfit'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _deleteClothing(ClothingItem item) async {
    final canDelete = await widget.authAccess.requireAuthentication(
      context,
      feature: 'delete clothing',
    );
    if (!mounted || !canDelete) return;
    final usedByOutfit = widget.controller.outfits
        .any((outfit) => outfit.itemIds.contains(item.id));
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete clothing item?'),
        content: Text(
          usedByOutfit
              ? '“${item.name}” will be removed from your wardrobe and any outfits that use it.'
              : '“${item.name}” will be removed from your wardrobe.',
        ),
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
      await widget.controller.deleteClothing(item.id);
      _showMessage('Clothing item deleted.');
    } catch (error) {
      _showMessage('Could not delete clothing item: $error');
    }
  }

  Future<void> _deleteOutfit(Outfit outfit) async {
    final canDelete = await widget.authAccess.requireAuthentication(
      context,
      feature: 'delete outfits',
    );
    if (!mounted || !canDelete) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete outfit?'),
        content: Text('“${outfit.name}” will be removed.'),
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
      await widget.controller.deleteOutfit(outfit.id);
      _showMessage('Outfit deleted.');
    } catch (error) {
      _showMessage('Could not delete outfit: $error');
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
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          title: const Text('Wardrobe & Outfits'),
          bottom: TabBar(
            controller: _tabController,
            indicatorColor: primaryGreen,
            labelColor: primaryGreen,
            unselectedLabelColor: Colors.grey,
            tabs: [
              Tab(text: 'Clothes (${widget.controller.clothing.length})'),
              Tab(text: 'Outfits (${widget.controller.outfits.length})'),
            ],
          ),
        ),
        body: TabBarView(
          controller: _tabController,
          children: [_buildClothingTab(), _buildOutfitsTab()],
        ),
        floatingActionButton: FloatingActionButton.extended(
          heroTag: 'wardrobe-add',
          onPressed: _tabController.index == 0
              ? _showClothingDialog
              : _showOutfitDialog,
          icon: const Icon(Icons.add),
          label: Text(
            _tabController.index == 0 ? 'Add Clothing' : 'Plan Outfit',
          ),
        ),
      ),
    );
  }

  Widget _buildClothingTab() {
    final filtered = widget.controller.clothing.where((item) {
      final matchesCategory =
          _selectedCategory == 'All' || item.category == _selectedCategory;
      final query = _searchQuery.trim().toLowerCase();
      final matchesSearch = query.isEmpty ||
          item.name.toLowerCase().contains(query) ||
          item.notes.toLowerCase().contains(query);
      return matchesCategory && matchesSearch;
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
          child: TextField(
            decoration: InputDecoration(
              hintText: 'Search your wardrobe',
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
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: _categoryFilters.map((category) {
              return Padding(
                padding: const EdgeInsets.only(right: 6),
                child: FilterChip(
                  label: Text(category),
                  selected: _selectedCategory == category,
                  selectedColor: primaryGreen.withValues(alpha: 0.15),
                  onSelected: (_) =>
                      setState(() => _selectedCategory = category),
                ),
              );
            }).toList(),
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? _emptyState(
                  icon: Icons.checkroom_outlined,
                  title: widget.controller.clothing.isEmpty
                      ? 'Your wardrobe is empty'
                      : 'No matching clothing',
                  message: widget.controller.clothing.isEmpty
                      ? 'Add clothing pieces to start planning outfits.'
                      : 'Try a different search or category.',
                  showAddButton: widget.controller.clothing.isEmpty,
                  onAdd: _showClothingDialog,
                )
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final columns = constraints.maxWidth >= 900
                        ? 4
                        : constraints.maxWidth >= 600
                            ? 3
                            : 2;
                    return GridView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount:
                            constraints.maxWidth < 355 ? 1 : columns,
                        mainAxisExtent: 275 +
                            (MediaQuery.textScalerOf(context).scale(14) - 14) *
                                6,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                      ),
                      itemCount: filtered.length,
                      itemBuilder: (context, index) =>
                          _clothingCard(filtered[index]),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _action(ClothingItem item, String action) async {
    if (action == 'edit') _showClothingDialog(existing: item);
    if (action == 'delete') _deleteClothing(item);
    if (action == 'owned' || action == 'creative') {
      final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
                  icon: const Icon(Icons.auto_awesome_outlined),
                  title: const Text('Style with Gemini'),
                  content: Text(action == 'owned'
                      ? 'Gemini will analyze your wardrobe photos and clothing details to match pieces you own. Only continue with photos you’re comfortable sharing.'
                      : 'Gemini will analyze this photo and its clothing details to suggest new pieces and colors.'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Cancel')),
                    FilledButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Create look'))
                  ]));
      if (!mounted || confirmed != true) return;
      Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => OutfitScreen(
                  item, widget.controller.clothing, action == 'creative')));
    }
  }

  void _openClothingImage(List<ClothingItem> images, int index) {
    if (index < 0 || index >= images.length) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => ClothingImagePreview(
          images: images,
          initialIndex: index,
          onAction: _action,
        ),
      ),
    );
  }

  Widget _clothingCard(ClothingItem item) {
    final color = Color(item.colorValue);
    final images = widget.controller.clothing
        .where((clothing) => clothing.referenceImageBase64.isNotEmpty)
        .toList();
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 136,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Material(
                    color: Colors.white,
                    child: InkWell(
                      key: ValueKey('clothing-image-${item.id}'),
                      onTap: item.referenceImageBase64.isEmpty
                          ? null
                          : () => _openClothingImage(
                                images,
                                images
                                    .indexWhere((image) => image.id == item.id),
                              ),
                      child: item.referenceImageBase64.isEmpty
                          ? Icon(
                              Icons.checkroom,
                              size: 36,
                              color: color.computeLuminance() > 0.5
                                  ? Colors.black87
                                  : color,
                            )
                          : Image.memory(
                              base64Decode(item.referenceImageBase64),
                              fit: BoxFit.contain,
                              errorBuilder: (context, error, stackTrace) =>
                                  const Icon(Icons.broken_image_outlined),
                            ),
                    ),
                  ),
                  Positioned(
                    top: 0,
                    right: 0,
                    child: PopupMenuButton<String>(
                      tooltip: 'Clothing options',
                      onSelected: (action) => _action(item, action),
                      itemBuilder: (_) => clothingActions(item),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              item.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
            const SizedBox(height: 3),
            Text(
              item.category,
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                _tag(item.colorName, softGreenBg, primaryGreen),
                _tag(item.season, Colors.grey.shade100, Colors.black87),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _tag(String label, Color background, Color foreground) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: foreground,
        ),
      ),
    );
  }

  Widget _buildOutfitsTab() {
    final outfits = [...widget.controller.outfits]..sort((a, b) {
        final aDate = a.plannedDate ?? DateTime(9999);
        final bDate = b.plannedDate ?? DateTime(9999);
        return aDate.compareTo(bDate);
      });
    if (outfits.isEmpty) {
      return _emptyState(
        icon: Icons.style_outlined,
        title: 'No outfits planned',
        message: widget.controller.clothing.isEmpty
            ? 'Add clothing items first, then combine them into an outfit.'
            : 'Create an outfit by choosing pieces from your wardrobe.',
        showAddButton: widget.controller.clothing.isNotEmpty,
        onAdd: _showOutfitDialog,
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      itemCount: outfits.length,
      itemBuilder: (context, index) => _outfitCard(outfits[index]),
    );
  }

  Widget _outfitCard(Outfit outfit) {
    final items = widget.controller.clothing
        .where((item) => outfit.itemIds.contains(item.id))
        .toList();
    final date = outfit.plannedDate;
    final now = DateTime.now();
    final isToday = date != null &&
        date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    outfit.name,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: primaryGreen,
                    ),
                  ),
                ),
                if (isToday)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: softGoldBg,
                      borderRadius: BorderRadius.circular(10),
                      border:
                          Border.all(color: warmGold.withValues(alpha: 0.5)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.star, color: warmGold, size: 14),
                        SizedBox(width: 4),
                        Text(
                          'Today',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: warmGold,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _tag(outfit.occasion, Colors.grey.shade100, Colors.black87),
                if (date != null)
                  Text(
                    DateFormat('EEE, MMM d, yyyy').format(date),
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (items.isEmpty)
              const Text('No clothing pieces in this outfit.')
            else
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: items.map((item) {
                  return Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: Color(item.colorValue),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${item.name} (${item.category})',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            if (outfit.notes.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                outfit.notes,
                style: TextStyle(
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                  color: Colors.grey.shade700,
                ),
              ),
            ],
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: Wrap(
                children: [
                  TextButton.icon(
                    icon: const Icon(Icons.edit, size: 16),
                    label: const Text('Edit'),
                    onPressed: () => _showOutfitDialog(existing: outfit),
                  ),
                  TextButton.icon(
                    icon: const Icon(Icons.delete_outline,
                        size: 16, color: Colors.red),
                    label: const Text('Delete'),
                    onPressed: () => _deleteOutfit(outfit),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyState({
    required IconData icon,
    required String title,
    required String message,
    required bool showAddButton,
    required VoidCallback onAdd,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 64, color: Colors.grey.shade400),
            const SizedBox(height: 12),
            Text(
              title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
            ),
            if (showAddButton) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: onAdd,
                icon: const Icon(Icons.add),
                label: const Text('Get started'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
