// ============================================================
//  SCREEN 3 — WARDROBE MANAGER
//  Standalone screen: No navigation to other screens.
//  Clothing catalog + Outfit planner in two tabs.
// ============================================================

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

// ── Inline Models ──
class _ClothingItem {
  String id;
  String name;
  String category;
  String colorName;
  int colorValue;
  String season;
  String notes;

  _ClothingItem({
    required this.id,
    required this.name,
    required this.category,
    this.colorName = 'Blue',
    this.colorValue = 0xFF1976D2,
    this.season = 'All Season',
    this.notes = '',
  });
}

class _Outfit {
  String id;
  String name;
  String occasion;
  List<String> itemIds;
  DateTime? plannedDate;
  String notes;

  _Outfit({
    required this.id,
    required this.name,
    this.occasion = 'Daily Use',
    this.itemIds = const [],
    this.plannedDate,
    this.notes = '',
  });
}

class WardrobeScreen extends StatefulWidget {
  const WardrobeScreen({super.key});

  @override
  State<WardrobeScreen> createState() => _WardrobeScreenState();
}

class _WardrobeScreenState extends State<WardrobeScreen> with SingleTickerProviderStateMixin {
  static const Color primaryGreen = Color(0xFF1B4332);
  static const Color lightGreen = Color(0xFF52B788);
  static const Color warmGold = Color(0xFFB5832E);
  static const Color softGreenBg = Color(0xFFE8F5E9);
  static const Color softGoldBg = Color(0xFFFFF9E6);

  late TabController _tabController;
  String _selectedCategory = 'All';

  final List<String> _catFilters = ['All', 'Tops', 'Bottoms', 'Outerwear', 'Shoes', 'Traditional', 'Accessories'];
  final List<String> _categories = ['Tops', 'Bottoms', 'Outerwear', 'Shoes', 'Traditional', 'Accessories'];
  final List<String> _seasons = ['All Season', 'Summer', 'Winter', 'Spring/Autumn'];
  final List<String> _occasions = ['Daily Use', 'University', 'Work', 'Formal', 'Events', 'Sports'];

  final List<Map<String, dynamic>> _colorPresets = [
    {'name': 'Emerald', 'color': 0xFF1B4332},
    {'name': 'Navy Blue', 'color': 0xFF1976D2},
    {'name': 'Black', 'color': 0xFF212121},
    {'name': 'Charcoal', 'color': 0xFF455A64},
    {'name': 'White', 'color': 0xFFECEFF1},
    {'name': 'Beige', 'color': 0xFFD7CCC8},
    {'name': 'Maroon', 'color': 0xFF880E4F},
    {'name': 'Olive', 'color': 0xFF558B2F},
    {'name': 'Gold', 'color': 0xFFB5832E},
  ];

  // ── Sample Data ──
  final List<_ClothingItem> _clothes = [
    _ClothingItem(id: 'c1', name: 'Emerald Green Blazer', category: 'Outerwear', colorName: 'Emerald', colorValue: 0xFF1B4332, season: 'All Season', notes: 'Great for formal meetings.'),
    _ClothingItem(id: 'c2', name: 'Crisp White Oxford Shirt', category: 'Tops', colorName: 'White', colorValue: 0xFFECEFF1, season: 'All Season', notes: 'Classic staple.'),
    _ClothingItem(id: 'c3', name: 'Charcoal Tailored Trousers', category: 'Bottoms', colorName: 'Charcoal', colorValue: 0xFF455A64, season: 'All Season', notes: 'Comfortable stretch fabric.'),
    _ClothingItem(id: 'c4', name: 'Classic Black Loafers', category: 'Shoes', colorName: 'Black', colorValue: 0xFF212121, season: 'All Season', notes: 'Formal leather shoes.'),
    _ClothingItem(id: 'c5', name: 'Cozy Sage Knit Sweater', category: 'Tops', colorName: 'Olive', colorValue: 0xFF558B2F, season: 'Winter', notes: 'Comfortable for chilly mornings.'),
    _ClothingItem(id: 'c6', name: 'Classic Denim Jeans', category: 'Bottoms', colorName: 'Navy Blue', colorValue: 0xFF1976D2, season: 'All Season', notes: 'Casual daily wear.'),
    _ClothingItem(id: 'c7', name: 'Minimalist White Sneakers', category: 'Shoes', colorName: 'White', colorValue: 0xFFECEFF1, season: 'Summer', notes: 'Breathable and lightweight.'),
  ];

  final List<_Outfit> _outfits = [
    _Outfit(id: 'o1', name: 'Presentation & Formal Day', occasion: 'University', itemIds: ['c1', 'c2', 'c3', 'c4'], plannedDate: DateTime.now(), notes: 'Clean professional look.'),
    _Outfit(id: 'o2', name: 'Relaxed Daily Casual', occasion: 'Daily Use', itemIds: ['c5', 'c6', 'c7'], plannedDate: DateTime.now().add(const Duration(days: 1)), notes: 'Comfortable everyday combo.'),
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  List<_ClothingItem> _itemsForOutfit(_Outfit o) => _clothes.where((c) => o.itemIds.contains(c.id)).toList();

  // ── Add Clothing Dialog ──
  void _showAddClothingDialog({_ClothingItem? existing}) {
    final isEdit = existing != null;
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');
    String selCat = existing?.category ?? 'Tops';
    String selSeason = existing?.season ?? 'All Season';
    int selColorVal = existing?.colorValue ?? _colorPresets.first['color'] as int;
    String selColorName = existing?.colorName ?? _colorPresets.first['name'] as String;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Text(isEdit ? 'Edit Clothing' : 'Add Clothing Item', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: primaryGreen)),
                    IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                  ]),
                  const SizedBox(height: 12),
                  TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Item Name *', hintText: 'e.g. Navy Casual Blazer', prefixIcon: Icon(Icons.checkroom))),
                  const SizedBox(height: 16),
                  const Text('Category', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 6, runSpacing: 6, children: _categories.map((c) {
                    final sel = selCat == c;
                    return ChoiceChip(label: Text(c), selected: sel, selectedColor: primaryGreen.withValues(alpha: 0.15), labelStyle: TextStyle(color: sel ? primaryGreen : Colors.black87, fontWeight: sel ? FontWeight.bold : FontWeight.normal, fontSize: 12), onSelected: (v) { if (v) setD(() => selCat = c); });
                  }).toList()),
                  const SizedBox(height: 16),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    const Text('Color Palette', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                    Text(selColorName, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: warmGold)),
                  ]),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 44,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _colorPresets.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (_, i) {
                        final item = _colorPresets[i];
                        final cv = item['color'] as int;
                        final isSel = selColorVal == cv;
                        return GestureDetector(
                          onTap: () => setD(() { selColorVal = cv; selColorName = item['name'] as String; }),
                          child: Container(
                            width: 40, height: 40,
                            decoration: BoxDecoration(
                              color: Color(cv), shape: BoxShape.circle,
                              border: Border.all(color: isSel ? warmGold : Colors.grey.shade300, width: isSel ? 3 : 1),
                              boxShadow: isSel ? [BoxShadow(color: Color(cv).withValues(alpha: 0.4), blurRadius: 8, offset: const Offset(0, 2))] : null,
                            ),
                            child: isSel ? Icon(Icons.check, size: 20, color: Color(cv).computeLuminance() > 0.5 ? Colors.black : Colors.white) : null,
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text('Season', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 6, children: _seasons.map((s) {
                    final sel = selSeason == s;
                    return ChoiceChip(label: Text(s), selected: sel, selectedColor: lightGreen.withValues(alpha: 0.2), onSelected: (v) { if (v) setD(() => selSeason = s); });
                  }).toList()),
                  const SizedBox(height: 12),
                  TextField(controller: notesCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Notes (optional)', prefixIcon: Icon(Icons.style))),
                  const SizedBox(height: 22),
                  SizedBox(
                    width: double.infinity, height: 48,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: primaryGreen, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                      onPressed: () {
                        if (nameCtrl.text.trim().isEmpty) return;
                        setState(() {
                          if (isEdit) {
                            existing.name = nameCtrl.text.trim(); existing.category = selCat; existing.colorName = selColorName; existing.colorValue = selColorVal; existing.season = selSeason; existing.notes = notesCtrl.text.trim();
                          } else {
                            _clothes.insert(0, _ClothingItem(id: DateTime.now().millisecondsSinceEpoch.toString(), name: nameCtrl.text.trim(), category: selCat, colorName: selColorName, colorValue: selColorVal, season: selSeason, notes: notesCtrl.text.trim()));
                          }
                        });
                        Navigator.pop(ctx);
                      },
                      child: Text(isEdit ? 'Save Changes' : 'Add to Wardrobe', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ── Create Outfit Dialog ──
  void _showCreateOutfitDialog({_Outfit? existing}) {
    final isEdit = existing != null;
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');
    String selOccasion = existing?.occasion ?? 'Daily Use';
    List<String> selItemIds = existing != null ? List<String>.from(existing.itemIds) : [];
    DateTime? plannedDate = existing?.plannedDate ?? DateTime.now();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.85),
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Text(isEdit ? 'Edit Outfit' : 'Plan New Outfit', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: primaryGreen)),
                    IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                  ]),
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const SizedBox(height: 12),
                        TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Outfit Name *', prefixIcon: Icon(Icons.dry_cleaning))),
                        const SizedBox(height: 16),
                        const Text('Occasion', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                        const SizedBox(height: 8),
                        Wrap(spacing: 6, children: _occasions.map((o) {
                          final sel = selOccasion == o;
                          return ChoiceChip(label: Text(o), selected: sel, selectedColor: primaryGreen.withValues(alpha: 0.15), labelStyle: TextStyle(color: sel ? primaryGreen : Colors.black87, fontWeight: sel ? FontWeight.bold : FontWeight.normal, fontSize: 12), onSelected: (v) { if (v) setD(() => selOccasion = o); });
                        }).toList()),
                        const SizedBox(height: 16),
                        InkWell(
                          onTap: () async {
                            final picked = await showDatePicker(context: ctx, initialDate: plannedDate ?? DateTime.now(), firstDate: DateTime.now().subtract(const Duration(days: 30)), lastDate: DateTime.now().add(const Duration(days: 365)));
                            if (picked != null) setD(() => plannedDate = picked);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            decoration: BoxDecoration(border: Border.all(color: Colors.grey.shade300), borderRadius: BorderRadius.circular(12)),
                            child: Row(children: [
                              const Icon(Icons.calendar_month, color: primaryGreen, size: 18),
                              const SizedBox(width: 10),
                              Text(plannedDate != null ? DateFormat('EEEE, MMM dd, yyyy').format(plannedDate!) : 'No date', style: TextStyle(color: plannedDate != null ? Colors.black87 : Colors.grey)),
                            ]),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                          const Text('Select Pieces *', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                          Text('${selItemIds.length} selected', style: const TextStyle(fontSize: 12, color: primaryGreen, fontWeight: FontWeight.bold)),
                        ]),
                        const SizedBox(height: 8),
                        ...List.generate(_clothes.length, (i) {
                          final item = _clothes[i];
                          final isSel = selItemIds.contains(item.id);
                          return CheckboxListTile(
                            dense: true, contentPadding: EdgeInsets.zero, activeColor: primaryGreen,
                            title: Row(children: [
                              Container(width: 14, height: 14, decoration: BoxDecoration(color: Color(item.colorValue), shape: BoxShape.circle)),
                              const SizedBox(width: 8),
                              Expanded(child: Text(item.name, style: TextStyle(fontWeight: isSel ? FontWeight.w600 : FontWeight.normal))),
                            ]),
                            subtitle: Text('${item.category} • ${item.colorName}'),
                            value: isSel,
                            onChanged: (v) => setD(() { v == true ? selItemIds.add(item.id) : selItemIds.remove(item.id); }),
                          );
                        }),
                        const SizedBox(height: 12),
                        TextField(controller: notesCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Outfit Notes (optional)', prefixIcon: Icon(Icons.note_alt_outlined))),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity, height: 48,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: primaryGreen, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                      onPressed: () {
                        if (nameCtrl.text.trim().isEmpty || selItemIds.isEmpty) return;
                        setState(() {
                          if (isEdit) {
                            existing.name = nameCtrl.text.trim(); existing.occasion = selOccasion; existing.itemIds = selItemIds; existing.plannedDate = plannedDate; existing.notes = notesCtrl.text.trim();
                          } else {
                            _outfits.insert(0, _Outfit(id: DateTime.now().millisecondsSinceEpoch.toString(), name: nameCtrl.text.trim(), occasion: selOccasion, itemIds: List.from(selItemIds), plannedDate: plannedDate, notes: notesCtrl.text.trim()));
                          }
                        });
                        Navigator.pop(ctx);
                      },
                      child: Text(isEdit ? 'Save Outfit' : 'Save Outfit Combination', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Wardrobe & Outfits'),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: primaryGreen,
          labelColor: primaryGreen,
          unselectedLabelColor: Colors.grey,
          labelStyle: const TextStyle(fontWeight: FontWeight.bold),
          tabs: [
            Tab(icon: const Icon(Icons.checkroom), text: 'Clothes (${_clothes.length})'),
            Tab(icon: const Icon(Icons.dry_cleaning), text: 'Outfits (${_outfits.length})'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [_buildClothesTab(), _buildOutfitsTab()],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          if (_tabController.index == 0) _showAddClothingDialog();
          else _showCreateOutfitDialog();
        },
        icon: Icon(_tabController.index == 0 ? Icons.add : Icons.style),
        label: Text(_tabController.index == 0 ? 'Add Clothing' : 'Plan Outfit'),
      ),
    );
  }

  // ── Clothes Tab ──
  Widget _buildClothesTab() {
    final filtered = _clothes.where((c) => _selectedCategory == 'All' || c.category == _selectedCategory).toList();

    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(children: _catFilters.map((c) {
            final sel = _selectedCategory == c;
            return Padding(
              padding: const EdgeInsets.only(right: 6),
              child: FilterChip(label: Text(c), selected: sel, selectedColor: primaryGreen.withValues(alpha: 0.15), labelStyle: TextStyle(color: sel ? primaryGreen : Colors.black87, fontWeight: sel ? FontWeight.bold : FontWeight.normal, fontSize: 12), onSelected: (_) => setState(() => _selectedCategory = c)),
            );
          }).toList()),
        ),
        Expanded(
          child: filtered.isEmpty
              ? Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.checkroom_outlined, size: 64, color: Colors.grey.shade400), const SizedBox(height: 12), Text('No items in this category', style: TextStyle(fontSize: 15, color: Colors.grey.shade700))]))
              : GridView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, childAspectRatio: 0.85, crossAxisSpacing: 12, mainAxisSpacing: 12),
                  itemCount: filtered.length,
                  itemBuilder: (_, i) {
                    final item = filtered[i];
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                            Container(
                              width: 38, height: 38,
                              decoration: BoxDecoration(color: Color(item.colorValue), shape: BoxShape.circle, boxShadow: [BoxShadow(color: Color(item.colorValue).withValues(alpha: 0.3), blurRadius: 6, offset: const Offset(0, 2))]),
                              child: Icon(Icons.checkroom, size: 20, color: Color(item.colorValue).computeLuminance() > 0.5 ? Colors.black87 : Colors.white),
                            ),
                            PopupMenuButton<String>(
                              padding: EdgeInsets.zero, icon: const Icon(Icons.more_vert, size: 18),
                              onSelected: (v) {
                                if (v == 'edit') _showAddClothingDialog(existing: item);
                                if (v == 'delete') setState(() => _clothes.removeWhere((c) => c.id == item.id));
                              },
                              itemBuilder: (_) => [
                                const PopupMenuItem(value: 'edit', child: Row(children: [Icon(Icons.edit, size: 18), SizedBox(width: 8), Text('Edit')])),
                                const PopupMenuItem(value: 'delete', child: Row(children: [Icon(Icons.delete, color: Colors.red, size: 18), SizedBox(width: 8), Text('Delete', style: TextStyle(color: Colors.red))])),
                              ],
                            ),
                          ]),
                          const Spacer(),
                          Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          const SizedBox(height: 2),
                          Text(item.category, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                          const SizedBox(height: 6),
                          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                            Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), decoration: BoxDecoration(color: softGreenBg, borderRadius: BorderRadius.circular(6)), child: Text(item.colorName, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: primaryGreen))),
                            Text(item.season, style: TextStyle(fontSize: 10, color: Colors.grey.shade500)),
                          ]),
                        ]),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  // ── Outfits Tab ──
  Widget _buildOutfitsTab() {
    if (_outfits.isEmpty) {
      return Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.style_outlined, size: 64, color: Colors.grey.shade400), const SizedBox(height: 12), Text('No outfits created yet', style: TextStyle(fontSize: 16, color: Colors.grey.shade700))]));
    }
    final now = DateTime.now();
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      itemCount: _outfits.length,
      itemBuilder: (_, i) {
        final o = _outfits[i];
        final items = _itemsForOutfit(o);
        final isToday = o.plannedDate != null && o.plannedDate!.year == now.year && o.plannedDate!.month == now.month && o.plannedDate!.day == now.day;

        return Card(
          margin: const EdgeInsets.symmetric(vertical: 8),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(o.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: primaryGreen)),
                  const SizedBox(height: 2),
                  Row(children: [
                    Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(6)), child: Text(o.occasion, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.grey.shade800))),
                    if (o.plannedDate != null) ...[const SizedBox(width: 8), Icon(Icons.event, size: 12, color: Colors.grey.shade600), const SizedBox(width: 4), Text(DateFormat('MMM dd').format(o.plannedDate!), style: TextStyle(fontSize: 11, color: Colors.grey.shade600))],
                  ]),
                ])),
                if (isToday) Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(color: softGoldBg, borderRadius: BorderRadius.circular(10), border: Border.all(color: warmGold.withValues(alpha: 0.5))),
                  child: const Row(children: [Icon(Icons.star, color: warmGold, size: 14), SizedBox(width: 4), Text('Today', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: warmGold))]),
                ),
              ]),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 6, children: items.map((c) => Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(10)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [Container(width: 8, height: 8, decoration: BoxDecoration(color: Color(c.colorValue), shape: BoxShape.circle)), const SizedBox(width: 6), Text('${c.name} (${c.category})', style: const TextStyle(fontSize: 12))]),
              )).toList()),
              if (o.notes.isNotEmpty) ...[const SizedBox(height: 8), Text('Notes: ${o.notes}', style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: Colors.grey.shade600))],
              const SizedBox(height: 8),
              Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                TextButton.icon(icon: const Icon(Icons.edit, size: 16), label: const Text('Edit', style: TextStyle(fontSize: 12)), onPressed: () => _showCreateOutfitDialog(existing: o)),
                TextButton.icon(icon: const Icon(Icons.delete_outline, size: 16, color: Colors.red), label: const Text('Delete', style: TextStyle(fontSize: 12, color: Colors.red)), onPressed: () => setState(() => _outfits.removeWhere((x) => x.id == o.id))),
              ]),
            ]),
          ),
        );
      },
    );
  }
}
