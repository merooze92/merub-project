import 'dart:ui' show ImageFilter;
import '../theme/interactive.dart';
import 'outfit_screen.dart';
import 'notification_settings.dart';
import '../services/ai_assistant_service.dart';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/life_sync_models.dart';
import '../services/weather_service.dart';
import '../services/reminders.dart';
import '../state/app_controller.dart';
import '../theme/lifesync_theme.dart';
import '../utils/currency.dart';
import '../widgets/life_sync_ui.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    required this.controller,
    this.onCreateTask,
    required this.onOpenTasks,
    required this.onOpenWardrobe,
    required this.onOpenBudget,
    required this.onOpenLostFound,
    required this.onOpenProfile,
    required this.onOpenTravel,
    super.key,
  });

  final AppController controller;
  final VoidCallback onOpenTasks;
  final VoidCallback onOpenWardrobe;
  final VoidCallback onOpenBudget;
  final VoidCallback onOpenLostFound;
  final VoidCallback onOpenProfile;
  final VoidCallback onOpenTravel;

  final VoidCallback? onCreateTask;

  void _showReminders(BuildContext context) {
    String filter = 'All';
    showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (sheet) => SafeArea(
            child: FractionallySizedBox(
                heightFactor: .86,
                child: StatefulBuilder(
                    builder: (sheet, update) => AnimatedBuilder(
                        animation: controller,
                        builder: (sheet, _) {
                          final now = DateTime.now();
                          final pending = controller.tasks.where(
                              (t) => !t.isCompleted && t.dueAt.isBefore(now));
                          final upcoming = planReminders(now, controller.tasks,
                              controller.events, controller.outfits,
                              settings: controller.notificationSettings);
                          final records = controller.notifications
                              .where((n) =>
                                  filter == 'All' ||
                                  filter == 'Unread' && !n.isRead ||
                                  filter == 'Tasks' && n.type == 'Task' ||
                                  filter == 'Lifestyle' &&
                                      n.id.startsWith('smart/') ||
                                  filter == 'Finance' && n.type == 'Finance')
                              .toList()
                            ..sort(
                                (a, b) => b.createdAt.compareTo(a.createdAt));
                          Future<void> change(LifeNotification n,
                              {bool? read, bool? dismiss}) async {
                            try {
                              await controller.changeNotification(n.id,
                                  read: read, dismissed: dismiss);
                            } catch (_) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                        content: Text(
                                            'Could not update this reminder.')));
                              }
                            }
                          }

                          void go(String action) {
                            Navigator.pop(sheet);
                            if (action.startsWith('style:')) {
                              final item = controller.clothing
                                  .where((c) => c.id == action.substring(6))
                                  .firstOrNull;
                              if (item != null) {
                                Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                        builder: (_) => OutfitScreen(
                                            item, controller.clothing, false,
                                            service: GeminiAssistantService(
                                                weather: () =>
                                                    controller.weather))));
                              } else {
                                onOpenWardrobe();
                              }
                            } else if (action == 'wardrobe') {
                              onOpenWardrobe();
                            } else if (action == 'travel') {
                              onOpenTravel();
                            } else if (action == 'finance') {
                              onOpenBudget();
                            } else if (action == 'create') {
                              (onCreateTask ?? onOpenTasks)();
                            } else {
                              onOpenTasks();
                            }
                          }

                          Widget card(LifeNotification n) {
                            final smart = n.id.startsWith('smart/');
                            final action =
                                n.type == 'Finance' ? 'finance' : n.action;
                            final label = action.startsWith('style:')
                                ? 'Try This Outfit'
                                : switch (action) {
                                    'wardrobe' => 'View Wardrobe',
                                    'travel' => 'Plan a Trip',
                                    'finance' => 'View finances',
                                    'create' => 'Create a Task',
                                    _ => 'View Schedule'
                                  };
                            return FadeSlideIn(
                                key: ValueKey(n.id),
                                child: LifeCard(
                                    color: smart
                                        ? context.tones.primaryContainer
                                        : context.tones.surface,
                                    margin: const EdgeInsets.only(bottom: 10),
                                    child: Padding(
                                        padding: const EdgeInsets.all(14),
                                        child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(children: [
                                                Badge(
                                                    isLabelVisible: !n.isRead,
                                                    child: Icon(
                                                        smart
                                                            ? Icons.auto_awesome
                                                            : Icons
                                                                .event_available_outlined,
                                                        color: context
                                                            .tones.primary)),
                                                const SizedBox(width: 12),
                                                Expanded(
                                                    child: Text(
                                                        '${n.type} · ${DateFormat.MMMd().add_jm().format(n.createdAt)}',
                                                        style: Theme.of(sheet)
                                                            .textTheme
                                                            .bodySmall)),
                                                if (!n.isRead ||
                                                    n.type != 'Finance')
                                                  IconButton(
                                                      tooltip: n.isRead
                                                          ? 'Mark unread'
                                                          : 'Mark read',
                                                      onPressed: () => change(n,
                                                          read: !n.isRead),
                                                      icon: Icon(n.isRead
                                                          ? Icons
                                                              .mark_email_unread_outlined
                                                          : Icons.done)),
                                                if (n.type != 'Finance')
                                                  IconButton(
                                                      tooltip: 'Dismiss',
                                                      onPressed: () => change(n,
                                                          dismiss: true),
                                                      icon: const Icon(
                                                          Icons.close))
                                              ]),
                                              Text(n.title,
                                                  style: Theme.of(sheet)
                                                      .textTheme
                                                      .titleMedium),
                                              const SizedBox(height: 6),
                                              Text(n.message),
                                              if (action.startsWith('style:'))
                                                const Text(
                                                    'Uses AI to match wardrobe photos.',
                                                    style: TextStyle(
                                                        fontSize: 12)),
                                              TextButton.icon(
                                                  onPressed: () {
                                                    if (!n.isRead) {
                                                      change(n, read: true);
                                                    }
                                                    go(action);
                                                  },
                                                  icon: const Icon(
                                                      Icons.arrow_forward,
                                                      size: 16),
                                                  label: Text(label))
                                            ]))));
                          }

                          return ListView(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 16),
                              children: [
                                StudioHeader(
                                    'Reminders',
                                    controller.notificationSettings.enabled
                                        ? 'Your schedule, outfit ideas and updates.'
                                        : 'Reminders are off. Review your history or turn them on in settings.',
                                    icon: Icons.notifications_none),
                                TextButton.icon(
                                    onPressed: () {
                                      Navigator.pop(sheet);
                                      Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                              builder: (_) =>
                                                  ReminderPreferences(
                                                      controller)));
                                    },
                                    icon: const Icon(Icons.tune),
                                    label: const Text('Notification settings')),
                                SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    child: Row(children: [
                                      for (final value in [
                                        'All',
                                        'Unread',
                                        'Tasks',
                                        'Lifestyle',
                                        'Finance',
                                        'Upcoming'
                                      ])
                                        Padding(
                                            padding:
                                                const EdgeInsets.only(right: 6),
                                            child: ChoiceChip(
                                                label: Text(value),
                                                selected: value == filter,
                                                showCheckmark: false,
                                                onSelected: (_) => update(
                                                    () => filter = value)))
                                    ])),
                                const SizedBox(height: 12),
                                if (filter != 'Upcoming') ...[
                                  if (records.isEmpty)
                                    const Padding(
                                        padding: EdgeInsets.all(20),
                                        child: Text('No updates here yet.',
                                            textAlign: TextAlign.center)),
                                  for (final n in records) card(n)
                                ],
                                if (filter == 'Upcoming' ||
                                    filter == 'All') ...[
                                  Text('Schedule',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleLarge),
                                  if (pending.isEmpty && upcoming.isEmpty)
                                    const ListTile(
                                        title: Text('No scheduled reminders.')),
                                  for (final t in pending)
                                    ListTile(
                                        leading: const Icon(Icons.schedule),
                                        title: Text(t.title),
                                        subtitle: Text(
                                            'Overdue · ${DateFormat.MMMd().add_jm().format(t.dueAt)}'),
                                        onTap: () => go('tasks')),
                                  for (final r in upcoming)
                                    ListTile(
                                        leading:
                                            const Icon(Icons.event_outlined),
                                        title: Text(r.body),
                                        subtitle: Text(
                                            '${r.title} · ${DateFormat.MMMd().add_jm().format(r.time)}'),
                                        onTap: () => go(r.action))
                                ]
                              ]);
                        })))));
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final now = DateTime.now();
        final pending = controller.tasks
            .where((task) => !task.isCompleted)
            .toList()
          ..sort((a, b) => a.dueAt.compareTo(b.dueAt));
        final upcomingEvents = controller.events
            .where((event) => event.startsAt.isAfter(now))
            .toList()
          ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
        final outfit = controller.outfits.where((item) {
          final date = item.plannedDate;
          return date != null &&
              date.year == now.year &&
              date.month == now.month &&
              date.day == now.day;
        }).firstOrNull;
        final income = _sumType('Income');
        final expenses = _sumType('Expense');
        final activeTrip = controller.trips
            .where((trip) => trip.status == 'Active')
            .firstOrNull;
        final activeLostItems = controller.lostFoundItems
            .where((item) => item.type == 'Lost' && item.status == 'Active')
            .length;
        final name = controller.userDisplayName;
        final hour = now.hour;
        final greeting = hour < 12
            ? 'Good morning'
            : hour < 17
                ? 'Good afternoon'
                : 'Good evening';

        return Scaffold(
          appBar: AppBar(
            title: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: const Color(0xff08786f),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.auto_awesome,
                      color: Colors.white, size: 19),
                ),
                const SizedBox(width: 10),
                const Flexible(
                    child: Text('LifeSync', overflow: TextOverflow.ellipsis)),
              ],
            ),
            actions: [
              if (MediaQuery.sizeOf(context).width < 980)
                const AppearanceMenu(),
              if (controller.isAuthenticated)
                IconButton(
                    tooltip: 'Reminder center',
                    onPressed: () => _showReminders(context),
                    icon: Badge(
                        isLabelVisible:
                            pending.any((t) => t.dueAt.isBefore(now)) ||
                                controller.notifications.any((n) => !n.isRead),
                        child: const Icon(Icons.notifications_none_rounded))),
              if (MediaQuery.sizeOf(context).width < 460)
                IconButton(
                    tooltip: 'Profile',
                    onPressed: onOpenProfile,
                    icon: const Icon(Icons.account_circle_outlined))
              else
                TextButton.icon(
                  onPressed: onOpenProfile,
                  icon: const Icon(Icons.account_circle_outlined),
                  label: ConstrainedBox(
                      constraints: BoxConstraints(
                          maxWidth: MediaQuery.sizeOf(context).width * .28),
                      child: Text(
                          controller.isAuthenticated
                              ? controller.userDisplayName ?? 'Profile'
                              : 'Guest',
                          overflow: TextOverflow.ellipsis)),
                ),
              const SizedBox(width: 10),
            ],
          ),
          body: LayoutBuilder(
            builder: (context, constraints) {
              final horizontalPadding =
                  constraints.maxWidth < 600 ? 16.0 : 24.0;
              final width = (constraints.maxWidth - horizontalPadding * 2)
                  .clamp(0, 1200)
                  .toDouble();
              const gap = 16.0;
              final cardWidth = width < 720 ? width : (width - gap) / 2;
              return SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  horizontal:
                      constraints.maxWidth < 600 ? 16 : horizontalPadding,
                  vertical: 18,
                ),
                child: Center(
                  child: SizedBox(
                    width: width,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FadeSlideIn(
                          child: _WelcomeBanner(
                            title: name == null ? greeting : '$greeting, $name',
                            date: DateFormat('EEEE, MMMM d').format(now),
                            pending: pending.length,
                            total: controller.tasks.length,
                            balance: formatRupees(controller.financialBalance),
                          ),
                        ),
                        const SizedBox(height: 18),
                        _DashboardWeather(controller),
                        const SizedBox(height: 28),
                        const SectionHeading(
                          eyebrow: 'Your personal overview',
                          title: 'Your day at a glance',
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: gap,
                          runSpacing: gap,
                          children: [
                            SizedBox(
                              width: cardWidth,
                              child: _TasksCard(
                                tasks: pending,
                                events: upcomingEvents,
                                onOpen: onOpenTasks,
                              ),
                            ),
                            SizedBox(
                              width: cardWidth,
                              child: _OutfitCard(
                                outfit: outfit,
                                clothing: controller.clothing,
                                onOpen: onOpenWardrobe,
                              ),
                            ),
                            SizedBox(
                              width: cardWidth,
                              child: _BudgetCard(
                                balance: controller.financialBalance,
                                income: income,
                                expenses: expenses,
                                limit: controller.budgetSettings.monthlyBudget,
                                onOpen: onOpenBudget,
                              ),
                            ),
                            SizedBox(
                              width: cardWidth,
                              child: _TravelCard(
                                activeTrip: activeTrip,
                                onOpen: onOpenTravel,
                              ),
                            ),
                            SizedBox(
                              width: cardWidth,
                              child: _AlertsCard(
                                notifications: controller.notifications,
                                urgentTasks: pending
                                    .where((task) =>
                                        task.priority == 'High' &&
                                        task.dueAt.isBefore(
                                          now.add(const Duration(days: 1)),
                                        ))
                                    .length,
                                lostItems: activeLostItems,
                                onOpenTasks: onOpenTasks,
                                onOpenLostFound: onOpenLostFound,
                              ),
                            ),
                            SizedBox(
                              width: cardWidth,
                              child: _QuickLinks(
                                onTasks: onOpenTasks,
                                onWardrobe: onOpenWardrobe,
                                onBudget: onOpenBudget,
                                onLostFound: onOpenLostFound,
                                onTravel: onOpenTravel,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 28),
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
      .where((entry) =>
          entry.type == type &&
          DateUtils.isSameMonth(entry.date, DateTime.now()))
      .fold(0, (sum, entry) => sum + entry.amount);
}

class _WelcomeBanner extends StatelessWidget {
  const _WelcomeBanner({
    required this.title,
    required this.date,
    required this.pending,
    required this.total,
    required this.balance,
  });

  final String title;
  final String date;
  final int pending, total;
  final String balance;

  @override
  Widget build(BuildContext context) {
    return GradientPanel(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final stats = Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _HeroStat(
                icon: Icons.check_circle_outline,
                label: 'To do',
                completion: total == 0 ? null : (total - pending) / total,
                value: '$pending',
              ),
              _HeroStat(
                icon: Icons.account_balance_wallet_outlined,
                label: 'Balance',
                value: balance,
              ),
            ],
          );
          return constraints.maxWidth < 520
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _headline(context),
                    const SizedBox(height: 22),
                    stats,
                  ],
                )
              : Row(
                  children: [
                    Expanded(child: _headline(context)),
                    const SizedBox(width: 20),
                    Flexible(child: stats),
                  ],
                );
        },
      ),
    );
  }

  Widget _headline(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            date.toUpperCase(),
            style: const TextStyle(
              color: Color(0xFFCEDBCF),
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            title,
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  color: Colors.white,
                  fontSize: 30,
                ),
          ),
          const SizedBox(height: 6),
          Text(
            'Make space for what matters today.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.78),
              fontSize: 13,
            ),
          ),
        ],
      );
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({
    this.completion,
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;
  final double? completion;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
        borderRadius: BorderRadius.circular(17),
        child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
            child: Container(
              constraints: const BoxConstraints(minWidth: 118),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(17),
                border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (completion == null)
                    Icon(icon, size: 24, color: const Color(0xffa7f3e8))
                  else
                    SizedBox.square(
                        dimension: 24,
                        child: TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0, end: completion!),
                            duration: MediaQuery.disableAnimationsOf(context)
                                ? Duration.zero
                                : const Duration(milliseconds: 550),
                            curve: Curves.easeOutCubic,
                            builder: (_, value, __) =>
                                CircularProgressIndicator(
                                    value: value,
                                    semanticsLabel: 'Tasks completed',
                                    semanticsValue:
                                        '${(completion! * 100).round()}%',
                                    color: const Color(0xff40e0d0),
                                    backgroundColor: Colors.white24,
                                    strokeWidth: 3,
                                    strokeCap: StrokeCap.round))),
                  const SizedBox(height: 10),
                  Text(value,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w700)),
                  Text(label,
                      style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.7),
                          fontSize: 11)),
                ],
              ),
            )));
  }
}

class _DashboardWeather extends StatefulWidget {
  const _DashboardWeather(this.controller);
  final AppController controller;

  @override
  State<_DashboardWeather> createState() => _DashboardWeatherState();
}

class _DashboardWeatherState extends State<_DashboardWeather> {
  final _service = const WeatherService();
  WeatherSnapshot? _weather;
  String? _location;
  String? _error;
  bool _loading = false;

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final position = await _service.getCurrentPosition();
      final weather = await _service.getWeather(
        latitude: position.latitude,
        longitude: position.longitude,
      );
      String location;
      try {
        location = await _service.getLocationName(
          latitude: position.latitude,
          longitude: position.longitude,
        );
      } catch (_) {
        location =
            '${position.latitude.toStringAsFixed(2)}, ${position.longitude.toStringAsFixed(2)}';
      }
      if (!mounted) return;
      widget.controller.cacheWeather(weather);
      setState(() {
        _weather = weather;
        _location = location;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final weather = _weather;
    final colorScheme = Theme.of(context).colorScheme;
    return LifeCard(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: weather == null
            ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  _weatherIcon(Icons.location_searching, colorScheme.primary),
                  const SizedBox(width: 14),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text(
                            _error == null
                                ? 'Local weather'
                                : 'Weather could not be loaded',
                            style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 4),
                        Text(
                            _error ??
                                'Allow location access to see live conditions and a helpful suggestion.',
                            style: Theme.of(context).textTheme.bodySmall),
                      ])),
                ]),
                const SizedBox(height: 12),
                FilledButton.tonal(
                    onPressed: _loading ? null : _load,
                    child: _loading
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : Text(_error == null ? 'Check weather' : 'Try again')),
              ])
            : LayoutBuilder(
                builder: (context, constraints) {
                  final content = Row(
                    children: [
                      _weatherIcon(
                        _weatherIconFor(weather.weatherCode),
                        colorScheme.primary,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _location ?? 'Current location',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${weather.condition}  ·  ${weather.suggestion}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 14),
                      Text(
                        '${weather.temperature.round()}°',
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                    ],
                  );
                  if (constraints.maxWidth < 520) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        content,
                        const SizedBox(height: 12),
                        Text(
                          'Humidity ${weather.humidity}%   ·   Wind ${weather.windSpeed.round()} km/h   ·   High ${weather.dailyHigh.round()}° / Low ${weather.dailyLow.round()}°',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    );
                  }
                  return Column(
                    children: [
                      content,
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          'Humidity ${weather.humidity}%   ·   Wind ${weather.windSpeed.round()} km/h   ·   High ${weather.dailyHigh.round()}° / Low ${weather.dailyLow.round()}°',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  );
                },
              ),
      ),
    );
  }

  Widget _weatherIcon(IconData icon, Color color) => Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          color: context.tones.tertiaryContainer,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: color, size: 25),
      );

  IconData _weatherIconFor(int code) {
    if (code == 0) return Icons.wb_sunny_outlined;
    if (code <= 3) return Icons.cloud_queue;
    if (code >= 45 && code <= 48) return Icons.foggy;
    if (code >= 51 && code <= 82) return Icons.umbrella_outlined;
    if (code >= 95) return Icons.thunderstorm_outlined;
    return Icons.cloud_outlined;
  }
}

class _TasksCard extends StatelessWidget {
  const _TasksCard({
    required this.tasks,
    required this.events,
    required this.onOpen,
  });

  final List<LifeTask> tasks;
  final List<LifeEvent> events;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return _DashboardCard(
      icon: Icons.checklist_rounded,
      title: 'Tasks & Schedule',
      action: 'View all',
      onAction: onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (tasks.isEmpty && events.isEmpty)
            const _EmptyHint(
              icon: Icons.event_available_outlined,
              text: 'Your schedule is clear. Enjoy the breathing room.',
            ),
          ...tasks.take(3).map((task) {
            final overdue = task.dueAt.isBefore(DateTime.now());
            return _PreviewRow(
              icon: task.isCompleted
                  ? Icons.check_circle
                  : Icons.radio_button_unchecked,
              color: task.priority == 'High'
                  ? context.tones.error
                  : context.tones.secondary,
              title: task.title,
              subtitle:
                  '${task.category}  ·  ${DateFormat('EEE, h:mm a').format(task.dueAt)}',
              trailing: overdue
                  ? StatusPill(
                      label: 'Overdue',
                      color: context.tones.error,
                    )
                  : null,
            );
          }),
          ...events.take(2).map(
                (event) => _PreviewRow(
                  icon: Icons.event_outlined,
                  color: context.tones.tertiary,
                  title: event.title,
                  subtitle:
                      '${event.location.isEmpty ? event.category : event.location}  ·  ${DateFormat('EEE, h:mm a').format(event.startsAt)}',
                ),
              ),
        ],
      ),
    );
  }
}

class _OutfitCard extends StatelessWidget {
  const _OutfitCard({
    required this.outfit,
    required this.clothing,
    required this.onOpen,
  });

  final Outfit? outfit;
  final List<ClothingItem> clothing;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final planned = outfit;
    final items = planned == null
        ? <ClothingItem>[]
        : clothing.where((item) => planned.itemIds.contains(item.id)).toList();
    return _DashboardCard(
      icon: Icons.checkroom_rounded,
      title: "Today's Outfit",
      action: 'Wardrobe',
      onAction: onOpen,
      child: planned == null
          ? _EmptyHint(
              icon: Icons.style_outlined,
              text: 'No outfit planned for today.',
              action: TextButton(
                onPressed: onOpen,
                child: const Text('Plan an outfit'),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(planned.name,
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                StatusPill(
                  label: planned.occasion,
                  color: context.tones.secondary,
                ),
                if (items.isEmpty) ...[
                  const SizedBox(height: 12),
                  const _EmptyHint(
                    icon: Icons.checkroom_outlined,
                    text: 'No wardrobe pieces are linked to this outfit yet.',
                  ),
                ] else ...[
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 134,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: items.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 10),
                      itemBuilder: (context, index) {
                        final item = items[index];
                        return _OutfitItem(item: item);
                      },
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}

class _OutfitItem extends StatelessWidget {
  const _OutfitItem({required this.item});

  final ClothingItem item;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 106,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Container(
                width: double.infinity,
                color: context.tones.surfaceContainerLowest,
                child: item.referenceImageBase64.isEmpty
                    ? Icon(
                        Icons.checkroom_outlined,
                        color: Color(item.colorValue),
                        size: 30,
                      )
                    : Image.memory(
                        base64Decode(item.referenceImageBase64),
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Icon(
                          Icons.broken_image_outlined,
                          color: context.tones.onSurfaceVariant,
                        ),
                      ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(item.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelMedium),
          Text(item.category,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _BudgetCard extends StatelessWidget {
  final double balance;
  const _BudgetCard({
    required this.balance,
    required this.income,
    required this.expenses,
    required this.limit,
    required this.onOpen,
  });

  final double income;
  final double expenses;
  final double limit;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final progress = limit <= 0 ? 0.0 : (expenses / limit).clamp(0.0, 1.0);
    return _DashboardCard(
      icon: Icons.account_balance_wallet_outlined,
      title: 'Budget overview',
      action: 'Details',
      onAction: onOpen,
      child: Column(
        children: [
          Row(
            children: [
              _BudgetValue(
                  title: 'Income',
                  value: income,
                  color: context.tones.secondary),
              _BudgetValue(
                  title: 'Spent', value: expenses, color: context.tones.error),
              _BudgetValue(
                  title: 'Balance',
                  value: balance,
                  color: context.tones.primary),
            ],
          ),
          const SizedBox(height: 18),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              minHeight: 8,
              value: progress,
              backgroundColor: context.tones.primaryContainer,
              color:
                  progress >= 1 ? context.tones.error : context.tones.secondary,
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              limit > 0
                  ? '${(expenses / limit * 100).round()}% of monthly limit used'
                  : 'Add a monthly limit in Budget to track progress.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

class _BudgetValue extends StatelessWidget {
  const _BudgetValue({
    required this.title,
    required this.value,
    required this.color,
  });

  final String title;
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 5),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                formatRupees(value),
                style: TextStyle(
                    color: color, fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      );
}

class _TravelCard extends StatelessWidget {
  const _TravelCard({
    required this.activeTrip,
    required this.onOpen,
  });

  final TravelTrip? activeTrip;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final trip = activeTrip;
    return _DashboardCard(
      icon: Icons.route_outlined,
      title: 'Travel',
      action: 'Open travel',
      onAction: onOpen,
      child: trip == null
          ? _EmptyHint(
              icon: Icons.explore_outlined,
              text: 'No active trip. Plan a route when you are ready to go.',
              action: TextButton(
                onPressed: onOpen,
                child: const Text('Plan a journey'),
              ),
            )
          : Row(
              children: [
                Icon(Icons.navigation, color: context.tones.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(trip.destination.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium),
                      Text(
                        trip.distanceMeters == null
                            ? 'Trip in progress'
                            : '${(trip.distanceMeters! / 1000).toStringAsFixed(1)} km planned',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                StatusPill(
                  label: 'Active',
                  color: context.tones.secondary,
                ),
              ],
            ),
    );
  }
}

class _AlertsCard extends StatelessWidget {
  const _AlertsCard({
    required this.notifications,
    required this.urgentTasks,
    required this.lostItems,
    required this.onOpenTasks,
    required this.onOpenLostFound,
  });

  final List<LifeNotification> notifications;
  final int urgentTasks;
  final int lostItems;
  final VoidCallback onOpenTasks;
  final VoidCallback onOpenLostFound;

  @override
  Widget build(BuildContext context) {
    final unread = notifications.where((item) => !item.isRead).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return _DashboardCard(
      icon: Icons.notifications_none_rounded,
      title: 'Smart reminders',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (unread.isEmpty && urgentTasks == 0 && lostItems == 0)
            const _EmptyHint(
              icon: Icons.notifications_off_outlined,
              text: 'You are all caught up. New reminders will appear here.',
            ),
          ...unread.take(2).map(
                (notification) => _PreviewRow(
                  icon: Icons.notifications_active_outlined,
                  color: context.tones.tertiary,
                  title: notification.title,
                  subtitle: notification.message,
                ),
              ),
          if (urgentTasks > 0)
            _PreviewRow(
              icon: Icons.priority_high_rounded,
              color: context.tones.error,
              title:
                  '$urgentTasks high-priority task${urgentTasks == 1 ? '' : 's'} due soon',
              subtitle: 'Review your deadlines',
              onTap: onOpenTasks,
            ),
          if (lostItems > 0)
            _PreviewRow(
              icon: Icons.search,
              color: context.tones.tertiary,
              title:
                  '$lostItems unresolved lost item${lostItems == 1 ? '' : 's'}',
              subtitle: 'Check your belongings tracker',
              onTap: onOpenLostFound,
            ),
        ],
      ),
    );
  }
}

class _QuickLinks extends StatelessWidget {
  const _QuickLinks({
    required this.onTasks,
    required this.onWardrobe,
    required this.onBudget,
    required this.onLostFound,
    required this.onTravel,
  });

  final VoidCallback onTasks;
  final VoidCallback onWardrobe;
  final VoidCallback onBudget;
  final VoidCallback onLostFound;
  final VoidCallback onTravel;

  @override
  Widget build(BuildContext context) => _DashboardCard(
        icon: Icons.bolt_rounded,
        title: 'Quick access',
        child: Wrap(
          spacing: 9,
          runSpacing: 9,
          children: [
            _QuickLink(icon: Icons.checklist, label: 'Tasks', onTap: onTasks),
            _QuickLink(
                icon: Icons.checkroom, label: 'Wardrobe', onTap: onWardrobe),
            _QuickLink(icon: Icons.wallet, label: 'Budget', onTap: onBudget),
            _QuickLink(
                icon: Icons.search, label: 'Belongings', onTap: onLostFound),
            _QuickLink(icon: Icons.route, label: 'Travel', onTap: onTravel),
          ],
        ),
      );
}

class _QuickLink extends StatelessWidget {
  const _QuickLink({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ActionChip(
        avatar: Icon(icon, size: 16, color: context.tones.primary),
        label: Text(label),
        onPressed: onTap,
      );
}

class _DashboardCard extends StatelessWidget {
  const _DashboardCard({
    required this.icon,
    required this.title,
    required this.child,
    this.action,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final Widget child;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => LifeCard(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: context.tones.primaryContainer,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, size: 17, color: context.tones.primary),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(title,
                        style: Theme.of(context).textTheme.titleMedium),
                  ),
                  if (action != null)
                    TextButton(
                      onPressed: onAction,
                      child: Text(action!),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              child,
            ],
          ),
        ),
      );
}

class _PreviewRow extends StatelessWidget {
  const _PreviewRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Row(
            children: [
              Icon(icon, size: 19, color: color),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelLarge),
                    const SizedBox(height: 2),
                    Text(subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 8),
                trailing!,
              ],
            ],
          ),
        ),
      );
}

class _EmptyHint extends StatelessWidget {
  const _EmptyHint({
    required this.icon,
    required this.text,
    this.action,
  });

  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: context.tones.onSurfaceVariant),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(text, style: Theme.of(context).textTheme.bodyMedium),
                if (action != null) action!,
              ],
            ),
          ),
        ],
      );
}
