import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/life_sync_models.dart';
import '../state/app_controller.dart';
import '../utils/currency.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    required this.controller,
    required this.onOpenTasks,
    required this.onOpenWardrobe,
    required this.onOpenBudget,
    required this.onOpenLostFound,
    required this.onOpenProfile,
    super.key,
  });

  static const Color primaryGreen = Color(0xFF1B4332);
  static const Color accentGreen = Color(0xFF2D6A4F);
  static const Color lightGreen = Color(0xFF52B788);
  static const Color warmGold = Color(0xFFB5832E);
  static const Color softGreenBg = Color(0xFFE8F5E9);
  static const Color softGoldBg = Color(0xFFFFF9E6);

  final AppController controller;
  final VoidCallback onOpenTasks;
  final VoidCallback onOpenWardrobe;
  final VoidCallback onOpenBudget;
  final VoidCallback onOpenLostFound;
  final VoidCallback onOpenProfile;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final now = DateTime.now();
        final pendingTasks = controller.tasks
            .where((task) => !task.isCompleted)
            .toList()
          ..sort((a, b) => a.dueAt.compareTo(b.dueAt));
        final todaysOutfit = controller.outfits.where((outfit) {
          final date = outfit.plannedDate;
          return date != null &&
              date.year == now.year &&
              date.month == now.month &&
              date.day == now.day;
        }).firstOrNull;
        final income = _sumType('Income');
        final expenses = _sumType('Expense');
        final lostCount = controller.lostFoundItems
            .where((item) => item.type == 'Lost' && item.status == 'Active')
            .length;
        final foundCount = controller.lostFoundItems
            .where((item) => item.type == 'Found' && item.status == 'Active')
            .length;
        final resolvedCount = controller.lostFoundItems
            .where((item) => item.status == 'Resolved')
            .length;
        final displayName = controller.userDisplayName;
        final isAuthenticated = controller.authenticatedUser != null;
        final greeting = _greeting(DateTime.now().hour);

        return Scaffold(
          appBar: AppBar(
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: primaryGreen,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.sync, color: Colors.white, size: 20),
                ),
                const SizedBox(width: 10),
                const Text('LifeSync'),
              ],
            ),
            actions: [
              TextButton.icon(
                onPressed: onOpenProfile,
                icon: const Icon(Icons.person_outline),
                label: Text(
                  isAuthenticated ? displayName ?? 'Profile' : 'Guest',
                ),
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: LayoutBuilder(
            builder: (context, constraints) {
              final contentWidth =
                  constraints.maxWidth > 900 ? 860.0 : constraints.maxWidth;
              return SingleChildScrollView(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                child: Center(
                  child: SizedBox(
                    width: contentWidth,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          displayName == null
                              ? greeting
                              : '$greeting, $displayName',
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: primaryGreen,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          DateFormat('EEEE, MMMM d, yyyy').format(now),
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.grey.shade600,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 18),
                        _heroBanner(
                          pendingTasks.length,
                          formatRupees(income - expenses),
                          controller.lostFoundItems
                              .where((item) => item.status == 'Active')
                              .length,
                          onOpenTasks,
                          onOpenBudget,
                          onOpenLostFound,
                        ),
                        const SizedBox(height: 24),
                        _sectionHeader(
                          Icons.task_alt,
                          'Tasks & Schedule',
                          '${pendingTasks.length} pending',
                          onOpenTasks,
                        ),
                        const SizedBox(height: 8),
                        if (pendingTasks.isEmpty)
                          _emptyCard(
                            icon: Icons.task_alt,
                            message:
                                'No pending tasks. Add one when you need it.',
                            onTap: onOpenTasks,
                          )
                        else
                          ...pendingTasks.take(3).map(
                                (task) => _taskTile(task, onOpenTasks),
                              ),
                        const SizedBox(height: 24),
                        _sectionHeader(
                          Icons.checkroom,
                          "Today's Planned Outfit",
                          '',
                          onOpenWardrobe,
                        ),
                        const SizedBox(height: 8),
                        _outfitCard(todaysOutfit, onOpenWardrobe),
                        const SizedBox(height: 24),
                        _sectionHeader(
                          Icons.account_balance_wallet,
                          'Financial Overview',
                          '',
                          onOpenBudget,
                        ),
                        const SizedBox(height: 8),
                        _budgetCard(income, expenses, onOpenBudget),
                        const SizedBox(height: 24),
                        _sectionHeader(
                          Icons.manage_search,
                          'Lost & Found Tracker',
                          '',
                          onOpenLostFound,
                        ),
                        const SizedBox(height: 8),
                        _lostFoundCard(
                          lostCount,
                          foundCount,
                          resolvedCount,
                          onOpenLostFound,
                        ),
                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  double _sumType(String type) => controller.budgetEntries
      .where((entry) => entry.type == type)
      .fold(0, (sum, entry) => sum + entry.amount);

  String _greeting(int hour) {
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  Widget _heroBanner(
    int pendingTasks,
    String remaining,
    int activeItems,
    VoidCallback openTasks,
    VoidCallback openBudget,
    VoidCallback openLostFound,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: primaryGreen,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Your day at a glance',
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Tasks, wardrobe, budget and lost & found.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.85),
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              _bannerStat(
                  Icons.checklist, '$pendingTasks', 'Pending', openTasks),
              const SizedBox(width: 8),
              _bannerStat(Icons.account_balance_wallet, remaining, 'Balance',
                  openBudget),
              const SizedBox(width: 8),
              _bannerStat(
                  Icons.search, '$activeItems', 'Active items', openLostFound),
            ],
          ),
        ],
      ),
    );
  }

  Widget _bannerStat(
    IconData icon,
    String value,
    String title,
    VoidCallback onTap,
  ) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            children: [
              Icon(icon, color: Colors.white, size: 16),
              const SizedBox(height: 4),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
              Text(
                title,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.75),
                  fontSize: 10,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionHeader(
    IconData icon,
    String title,
    String badge,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            Icon(icon, color: primaryGreen, size: 20),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                title,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
            if (badge.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: softGreenBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  badge,
                  style: const TextStyle(
                    fontSize: 11,
                    color: primaryGreen,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right, size: 18),
          ],
        ),
      ),
    );
  }

  Widget _emptyCard({
    required IconData icon,
    required String message,
    required VoidCallback onTap,
  }) {
    return Card(
      child: ListTile(
        onTap: onTap,
        leading: Icon(icon, color: lightGreen),
        title: Text(message, style: const TextStyle(fontSize: 13)),
        trailing: const Icon(Icons.add_circle_outline),
      ),
    );
  }

  Widget _taskTile(LifeTask task, VoidCallback onTap) {
    final priorityColor = switch (task.priority) {
      'High' => Colors.red,
      'Low' => Colors.green,
      _ => Colors.orange,
    };
    return Card(
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        leading: Icon(
          task.isCompleted ? Icons.check_circle : Icons.radio_button_unchecked,
          color: task.isCompleted ? lightGreen : Colors.grey.shade400,
        ),
        title: Text(
          task.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          '${task.category} • ${DateFormat('MMM d, h:mm a').format(task.dueAt)}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Text(
          task.priority,
          style: TextStyle(
            color: priorityColor,
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  Widget _outfitCard(Outfit? outfit, VoidCallback onTap) {
    if (outfit == null) {
      return _emptyCard(
        icon: Icons.checkroom,
        message: 'No outfit planned for today.',
        onTap: onTap,
      );
    }
    final items = controller.clothing
        .where((item) => outfit.itemIds.contains(item.id))
        .toList();
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                outfit.name,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: primaryGreen,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Occasion: ${outfit.occasion}',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
              ),
              if (items.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: items.map(_outfitPiece).toList(),
                ),
              ] else ...[
                const SizedBox(height: 8),
                const Text('No clothing pieces selected.'),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _outfitPiece(ClothingItem item) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 10,
            height: 10,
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
  }

  Widget _budgetCard(double income, double expenses, VoidCallback onTap) {
    final balance = income - expenses;
    final progress = income == 0 ? 0.0 : (expenses / income).clamp(0.0, 1.0);
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(
                children: [
                  _budgetColumn(
                      'Income', formatRupees(income), Colors.green.shade700),
                  _verticalDivider(),
                  _budgetColumn(
                      'Expenses', formatRupees(expenses), Colors.red.shade700),
                  _verticalDivider(),
                  _budgetColumn('Balance', formatRupees(balance), primaryGreen),
                ],
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: progress,
                  backgroundColor: const Color(0xFFE0E0E0),
                  color: accentGreen,
                  minHeight: 8,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                income == 0
                    ? 'Add income and expenses to see your spending overview.'
                    : '${(progress * 100).toStringAsFixed(1)}% of recorded income spent',
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _budgetColumn(String title, String value, Color color) {
    return Expanded(
      child: Column(
        children: [
          Text(
            title,
            style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _verticalDivider() =>
      Container(width: 1, height: 40, color: Colors.grey.shade300);

  Widget _lostFoundCard(
    int lost,
    int found,
    int resolved,
    VoidCallback onTap,
  ) {
    return Card(
      child: ListTile(
        onTap: onTap,
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.amber.shade100,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.help_outline, color: Colors.brown, size: 26),
        ),
        title: Text('$lost Lost • $found Found'),
        subtitle: Text('$resolved items resolved'),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }
}
