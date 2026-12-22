import '../theme/interactive.dart';
import 'package:flutter/material.dart';
import '../state/app_controller.dart';
import '../services/reminders.dart';
import '../widgets/life_sync_ui.dart';

class ReminderPreferences extends StatefulWidget {
  const ReminderPreferences(this.controller, {super.key});
  final AppController controller;
  @override
  State<ReminderPreferences> createState() => _ReminderPreferencesState();
}

class _ReminderPreferencesState extends State<ReminderPreferences> {
  late final fields = widget.controller.notificationSettings.toJson();
  static const intervals = [6, 12, 24, 48, 72];
  bool saving = false;
  String? error;
  Widget toggle(
          String key, String title, String detail) =>
      SwitchListTile.adaptive(
          title: Text(title),
          subtitle: Text(detail),
          value: fields[key],
          onChanged:
              saving ? null : (value) => setState(() => fields[key] = value));
  Widget hour(String key, String label) => Expanded(
      child: DropdownButtonFormField<int>(
          initialValue: fields[key],
          isExpanded: true,
          decoration: InputDecoration(labelText: label),
          items: [
            for (int i = 0; i < 24; i++)
              DropdownMenuItem(
                  value: i, child: Text('${i.toString().padLeft(2, '0')}:00'))
          ],
          onChanged: (v) => fields[key] = v));
  Future<void> save() async {
    final c = widget.controller;
    final uid = c.authenticatedUser?.id;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      if (fields['weather'] && c.weather == null) {
        try {
          final weather = await currentWeather();
          if (!mounted || c.authenticatedUser?.id != uid) return;
          c.cacheWeather(weather);
        } catch (_) {
          fields['weather'] = false;
          if (mounted) {
            setState(() => error =
                'Weather unavailable. Allow location or check your connection. Save again without weather, or enable it to retry.');
          }
          return;
        }
      }
      if (!mounted || uid == null || uid != c.authenticatedUser?.id) return;
      await c
          .saveNotificationSettings(c.notificationSettings.withChanges(fields));
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Could not save preferences. Please retry.');
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Notification settings')),
      body: SafeArea(
          child: Center(
              child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: ListView(padding: const EdgeInsets.all(16), children: [
                    const StudioHeader('Your daily rhythm',
                        'Choose which reminders reach you and when. Equal quiet hours allow alerts all day.',
                        icon: Icons.notifications_none),
                    const SizedBox(height: 16),
                    LifeCard(
                        child: Column(children: [
                      toggle('enabled', 'Reminders',
                          'Master switch for alerts and smart suggestions'),
                      toggle('tasks', 'Tasks & schedule',
                          'Upcoming, due, overdue and completed tasks, plus events'),
                      toggle('planned', 'Outfit reminders',
                          'On the morning of a planned outfit'),
                      toggle('summary', 'Morning summary',
                          'At 8 am on days with scheduled work'),
                    ])),
                    const SizedBox(height: 18),
                    Text('Lifestyle suggestions',
                        style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 10),
                    LifeCard(
                        child: Column(children: [
                      toggle('wardrobe', 'Wardrobe',
                          'Fresh combinations based on outfit plans'),
                      toggle('weather', 'Weather & style',
                          'On save, request location for local conditions from Open-Meteo. AI receives conditions only.'),
                      toggle('travel', 'Travel',
                          'Weekend openings and trip preparation'),
                      toggle('productivity', 'Productivity',
                          'Busy weeks, progress and free time'),
                      toggle('ai', 'Personalize with AI',
                          'Send saved activity summaries and preferences to Gemini or the optional Groq fallback.'),
                    ])),
                    const SizedBox(height: 16),
                    TextFormField(
                        initialValue: fields['preferences'],
                        maxLength: 250,
                        maxLines: 3,
                        decoration: const InputDecoration(
                            labelText: 'Style preferences & interests',
                            hintText: 'Modest formal styles, hiking, reading…'),
                        onChanged: (v) => fields['preferences'] = v.trim()),
                    LifeCard(
                        child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Minimum time between suggestions',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium),
                                  Text("${fields['interval']} hours",
                                      style: TextStyle(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .primary)),
                                  Slider(
                                      value: intervals
                                          .indexOf(fields['interval'])
                                          .clamp(0, intervals.length - 1)
                                          .toDouble(),
                                      max: (intervals.length - 1).toDouble(),
                                      divisions: intervals.length - 1,
                                      label: "${fields['interval']} hours",
                                      semanticFormatterCallback: (v) =>
                                          '${intervals[v.round()]} hours',
                                      onChanged: saving
                                          ? null
                                          : (v) => setState(() =>
                                              fields['interval'] =
                                                  intervals[v.round()])),
                                ]))),
                    const SizedBox(height: 16),
                    Row(children: [
                      hour('quietStart', 'Quiet from'),
                      const SizedBox(width: 10),
                      hour('quietEnd', 'Quiet until')
                    ]),
                    const SizedBox(height: 16),
                    if (error != null)
                      Text(error!,
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.error)),
                    if (saving) const LinearProgressIndicator(),
                    FilledButton(
                        onPressed: saving ? null : save,
                        child: const Text('Save preferences'))
                  ])))));
}
