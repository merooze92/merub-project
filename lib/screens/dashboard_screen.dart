// ============================================================
//  SCREEN 1 — MY DAY DASHBOARD
//  Standalone screen: No navigation to other screens.
//  Shows a summary overview of all LifeSync modules.
// ============================================================

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  // ── Brand Colors ──
  static const Color primaryGreen = Color(0xFF1B4332);
  static const Color accentGreen = Color(0xFF2D6A4F);
  static const Color lightGreen = Color(0xFF52B788);
  static const Color warmGold = Color(0xFFB5832E);
  static const Color softGreenBg = Color(0xFFE8F5E9);
  static const Color softGoldBg = Color(0xFFFFF9E6);

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good Morning';
    if (hour < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final dateStr = DateFormat('EEEE, MMMM d, yyyy').format(now);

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
            RichText(
              text: const TextSpan(
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.5),
                children: [
                  TextSpan(text: 'Life', style: TextStyle(color: primaryGreen)),
                  TextSpan(text: 'Sync', style: TextStyle(color: warmGold)),
                ],
              ),
            ),
          ],
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 12),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: softGreenBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.person_pin, color: primaryGreen, size: 26),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Greeting ──
            Text(
              '${_getGreeting()} 👋',
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: primaryGreen,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              dateStr,
              style: TextStyle(fontSize: 13, color: Colors.grey.shade600, fontWeight: FontWeight.w500),
            ),

            const SizedBox(height: 18),

            // ── Hero Banner ──
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [primaryGreen, accentGreen],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(22),
                boxShadow: [
                  BoxShadow(
                    color: primaryGreen.withValues(alpha: 0.3),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.flash_on, color: warmGold, size: 14),
                        SizedBox(width: 4),
                        Text(
                          'MY DAY OVERVIEW',
                          style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Your Personal Command Center',
                    style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Tasks, wardrobe, budget, and belongings — all organized in one place.',
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 12),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      _bannerStat(Icons.checklist, '3 Pending', 'Tasks'),
                      const SizedBox(width: 8),
                      _bannerStat(Icons.account_balance_wallet, '\$24,000', 'Budget'),
                      const SizedBox(width: 8),
                      _bannerStat(Icons.search, '1 Active', 'Lost/Found'),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // ── Section: Tasks Summary ──
            _sectionHeader(Icons.task_alt, 'Tasks & Schedule', '3 pending'),
            const SizedBox(height: 8),
            _taskTile('Submit Mobile App Dev Proposal', 'Study', 'High', true),
            _taskTile('Review Budget & Monthly Expenses', 'Personal', 'Medium', false),
            _taskTile('Plan Wardrobe for Presentation', 'Study', 'High', false),

            const SizedBox(height: 24),

            // ── Section: Today's Outfit ──
            _sectionHeader(Icons.checkroom, "Today's Planned Outfit", ''),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Presentation & Formal Day', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: primaryGreen)),
                            Text('Occasion: University', style: TextStyle(fontSize: 12, color: Colors.grey)),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: softGoldBg,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: warmGold.withValues(alpha: 0.4)),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.star, color: warmGold, size: 14),
                              SizedBox(width: 4),
                              Text('Today', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: warmGold)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _outfitPiece('Emerald Green Blazer', 'Outerwear', 0xFF1B4332),
                        _outfitPiece('Crisp White Shirt', 'Tops', 0xFFF0F4F8),
                        _outfitPiece('Charcoal Trousers', 'Bottoms', 0xFF37474F),
                        _outfitPiece('Black Loafers', 'Shoes', 0xFF212121),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            // ── Section: Financial Overview ──
            _sectionHeader(Icons.account_balance_wallet, 'Financial Overview', ''),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _budgetCol('Total Income', '\$35,000', Colors.green.shade700),
                        Container(width: 1, height: 40, color: Colors.grey.shade300),
                        _budgetCol('Total Expenses', '\$11,000', Colors.red.shade700),
                        Container(width: 1, height: 40, color: Colors.grey.shade300),
                        _budgetCol('Remaining', '\$24,000', primaryGreen),
                      ],
                    ),
                    const SizedBox(height: 14),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: const LinearProgressIndicator(
                        value: 0.314,
                        backgroundColor: Color(0xFFE0E0E0),
                        color: accentGreen,
                        minHeight: 8,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('31.4% of budget spent', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                        Text('5 entries', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            // ── Section: Lost & Found ──
            _sectionHeader(Icons.manage_search, 'Lost & Found Tracker', ''),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: Colors.amber.shade100, borderRadius: BorderRadius.circular(12)),
                      child: const Icon(Icons.help_outline, color: Colors.brown, size: 26),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('1 Lost Item • 0 Found Items', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          const SizedBox(height: 2),
                          Text('2 items successfully resolved/returned', style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 30),
            Center(
              child: Text(
                'LifeSync v1.0 — Your Personal Manager',
                style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  // ── Helper Widgets ──

  Widget _bannerStat(IconData icon, String value, String title) {
    return Expanded(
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
            Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
            Text(title, style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 10)),
          ],
        ),
      ),
    );
  }

  Widget _sectionHeader(IconData icon, String title, String badge) {
    return Row(
      children: [
        Icon(icon, color: primaryGreen, size: 20),
        const SizedBox(width: 6),
        Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        if (badge.isNotEmpty) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(color: softGreenBg, borderRadius: BorderRadius.circular(10)),
            child: Text(badge, style: const TextStyle(fontSize: 11, color: primaryGreen, fontWeight: FontWeight.bold)),
          ),
        ],
      ],
    );
  }

  Widget _taskTile(String title, String category, String priority, bool done) {
    Color pColor = priority == 'High' ? Colors.red : priority == 'Medium' ? Colors.orange : Colors.green;
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        leading: Icon(
          done ? Icons.check_circle : Icons.radio_button_unchecked,
          color: done ? lightGreen : Colors.grey.shade400,
        ),
        title: Text(
          title,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            decoration: done ? TextDecoration.lineThrough : null,
            color: done ? Colors.grey : null,
          ),
        ),
        subtitle: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(6)),
              child: Text(category, style: TextStyle(fontSize: 10, color: Colors.grey.shade700)),
            ),
          ],
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(color: pColor.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(6)),
          child: Text(priority, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: pColor)),
        ),
      ),
    );
  }

  Widget _outfitPiece(String name, String category, int colorVal) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(10)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 10, height: 10, decoration: BoxDecoration(color: Color(colorVal), shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text('$name ($category)', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }

  Widget _budgetCol(String title, String val, Color color) {
    return Column(
      children: [
        Text(title, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
        const SizedBox(height: 4),
        Text(val, style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: color)),
      ],
    );
  }
}
