import '../widgets/companion.dart';
import '../theme/lifesync_theme.dart';
import '../theme/interactive.dart';
import '../models/life_sync_models.dart';
import 'finance_settings.dart';
import '../services/reminders.dart';
import 'package:flutter/material.dart';

import 'notification_settings.dart';
import '../services/auth_service.dart';
import '../state/app_controller.dart';
import '../widgets/auth_required_prompt.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    this.onSaved,
    required this.controller,
    required this.authService,
    required this.authAccess,
    super.key,
  });

  final VoidCallback? onSaved;
  final AppController controller;
  final AuthService authService;
  final AuthRequiredPrompt authAccess;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  late String _gender = widget.controller.profile?.gender ?? '';
  bool _savingProfile = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.controller.userDisplayName ?? '',
    );
    _emailController = TextEditingController(
      text: widget.controller.profile?.email ??
          widget.controller.authenticatedUser?.email ??
          '',
    );
  }

  Future<void> _saveReminderSetting(bool value) async {
    final canSave = await widget.authAccess.requireAuthentication(
      context,
      feature: 'change notification settings',
    );
    if (!mounted || !canSave) return;
    try {
      await widget.controller.saveNotificationSettings(
        widget.controller.notificationSettings.withChanges({'enabled': value}),
      );
      _showMessage(
        value ? 'Reminders enabled.' : 'Reminders disabled.',
      );
    } catch (error) {
      _showMessage('Could not save reminder settings: $error');
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;
    final canSave = await widget.authAccess.requireAuthentication(
      context,
      feature: 'save your profile',
    );
    if (!mounted || !canSave) return;
    setState(() => _savingProfile = true);
    try {
      await widget.controller.saveProfile(
        UserProfile(
          displayName: _nameController.text.trim(),
          email: _emailController.text.trim(),
          gender: _gender,
        ),
      );
      if (!mounted) return;
      widget.onSaved?.call();
      _showMessage('Profile saved.');
    } catch (error) {
      _showMessage('Could not save your profile: $error');
    } finally {
      if (mounted) setState(() => _savingProfile = false);
    }
  }

  Future<void> _clearLocalProfile() async {
    final canClear = await widget.authAccess.requireAuthentication(
      context,
      feature: 'clear your profile',
    );
    if (!mounted || !canClear) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear local profile?'),
        content: const Text(
          'This removes the name and email saved in your profile. '
          'Your tasks and other app data will not be deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear profile'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await widget.controller.clearProfile();
      _nameController.clear();
      _emailController.clear();
      if (mounted) setState(() => _gender = "");
      _showMessage('Local profile cleared.');
    } catch (error) {
      _showMessage('Could not clear your profile: $error');
    }
  }

  Future<void> _signOut() async {
    try {
      await widget.authService.signOut();
    } on AuthException catch (error) {
      _showMessage(error.userMessage);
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
        final authUser = widget.controller.authenticatedUser;
        final displayName = widget.controller.userDisplayName;
        return Scaffold(
          appBar: AppBar(title: const Text('Profile & Account'), actions: [
            if (MediaQuery.sizeOf(context).width < 980) const AppearanceMenu()
          ]),
          body: LayoutBuilder(
            builder: (context, constraints) {
              final width =
                  constraints.maxWidth > 700 ? 620.0 : double.infinity;
              return SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Center(
                  child: SizedBox(
                    width: width,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        LifeCard(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              children: [
                                CircleAvatar(
                                  radius: 36,
                                  backgroundColor: context.tones.primary
                                      .withValues(alpha: 0.1),
                                  child: authUser == null
                                      ? Icon(Icons.person,
                                          size: 38,
                                          color: context.tones.primary)
                                      : TickerMode.valuesOf(context).enabled
                                          ? Companion(
                                              name: displayName,
                                              gender: _gender,
                                              userId: authUser.id,
                                              scene: CompanionScene.profile)
                                          : null,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  displayName ?? 'Profile not set',
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                Text(
                                  (widget.controller.profile?.email
                                              .isNotEmpty ??
                                          false)
                                      ? widget.controller.profile!.email
                                      : authUser?.email ?? 'Not signed in',
                                  style: TextStyle(
                                      color: context.tones.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        LifeCard(
                          child: Padding(
                            padding: const EdgeInsets.all(18),
                            child: Form(
                              key: _formKey,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Local profile',
                                    style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Choose how LifeSync greets you. This profile syncs with your account.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: context.tones.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  TextFormField(
                                    controller: _nameController,
                                    maxLength: 80,
                                    textCapitalization:
                                        TextCapitalization.words,
                                    decoration: const InputDecoration(
                                      labelText: 'Display name',
                                      prefixIcon: Icon(Icons.person_outline),
                                    ),
                                    validator: (value) =>
                                        value == null || value.trim().isEmpty
                                            ? 'Enter a display name.'
                                            : null,
                                  ),
                                  TextFormField(
                                    controller: _emailController,
                                    keyboardType: TextInputType.emailAddress,
                                    decoration: const InputDecoration(
                                      labelText: 'Email (optional)',
                                      prefixIcon: Icon(Icons.email_outlined),
                                    ),
                                    validator: (value) {
                                      final email = value?.trim() ?? '';
                                      if (email.isNotEmpty &&
                                          !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                              .hasMatch(email)) {
                                        return 'Enter a valid email address.';
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: 14),
                                  DropdownButtonFormField<String>(
                                    key: ValueKey(_gender),
                                    initialValue:
                                        ['male', 'female'].contains(_gender)
                                            ? _gender
                                            : '',
                                    isExpanded: true,
                                    decoration: const InputDecoration(
                                        labelText: 'Gender (optional)',
                                        helperText:
                                            'Personalizes your companion',
                                        prefixIcon: Icon(Icons.face_rounded)),
                                    items: const [
                                      DropdownMenuItem(
                                          value: '',
                                          child: Text('Prefer not to say')),
                                      DropdownMenuItem(
                                          value: 'male', child: Text('Male')),
                                      DropdownMenuItem(
                                          value: 'female',
                                          child: Text('Female')),
                                    ],
                                    onChanged: _savingProfile
                                        ? null
                                        : (value) => setState(
                                            () => _gender = value ?? ''),
                                  ),
                                  const SizedBox(height: 16),
                                  SizedBox(
                                    width: double.infinity,
                                    child: FilledButton.icon(
                                      onPressed:
                                          _savingProfile ? null : _saveProfile,
                                      icon: _savingProfile
                                          ? const SizedBox(
                                              height: 18,
                                              width: 18,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                              ),
                                            )
                                          : const Icon(Icons.save_outlined),
                                      label: Text(
                                        _savingProfile
                                            ? 'Saving…'
                                            : 'Save local profile',
                                      ),
                                    ),
                                  ),
                                  if (widget.controller.profile != null)
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: TextButton(
                                        onPressed: _clearLocalProfile,
                                        child:
                                            const Text('Clear local profile'),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        LifeCard(
                          child: Column(children: [
                            if (widget.controller.finance != null)
                              ListTile(
                                  leading: const Icon(
                                      Icons.account_balance_wallet_outlined),
                                  title: const Text(
                                      'Financial integrations & permissions'),
                                  subtitle: const Text(
                                      'Import alerts, manage email and spending limits'),
                                  trailing: const Icon(Icons.chevron_right),
                                  onTap: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                          builder: (_) => FinanceSettings(
                                              widget.controller.finance!)))),
                            SwitchListTile(
                              secondary: const Icon(
                                  Icons.notifications_active_outlined),
                              title: const Text('Reminders'),
                              subtitle: const Text(
                                  'Deadlines, overdue tasks, events and planned outfits'),
                              value: widget
                                  .controller.notificationSettings.enabled,
                              onChanged: _saveReminderSetting,
                            ),
                            if (widget.controller.isAuthenticated)
                              ListTile(
                                  leading: const Icon(Icons.tune),
                                  title: const Text('Notification settings'),
                                  subtitle: const Text(
                                      'Lifestyle, timing and style preferences'),
                                  trailing: const Icon(Icons.chevron_right),
                                  onTap: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                          builder: (_) => ReminderPreferences(
                                              widget.controller)))),
                            if (Reminders.supported)
                              ValueListenableBuilder<String>(
                                  valueListenable: Reminders.status,
                                  builder: (_, value, __) => ListTile(
                                      title: Text(value),
                                      subtitle: const Text(
                                          'Device notification settings'),
                                      trailing: const Icon(Icons.open_in_new),
                                      onTap: Reminders.settings))
                            else
                              const ListTile(
                                  title: Text(
                                      'Device alerts are available on Android and iOS.')),
                          ]),
                        ),
                        const SizedBox(height: 16),
                        LifeCard(
                          child: Padding(
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Account',
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  authUser == null
                                      ? 'You are browsing as a guest. Sign in or create an account to save your profile.'
                                      : 'Signed in as ${authUser.email}.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: context.tones.onSurfaceVariant,
                                  ),
                                ),
                                if (authUser == null) ...[
                                  const SizedBox(height: 12),
                                  SizedBox(
                                    width: double.infinity,
                                    child: OutlinedButton.icon(
                                      onPressed: () =>
                                          widget.authAccess.openAuthentication(
                                        context,
                                      ),
                                      icon: const Icon(Icons.login),
                                      label: const Text('Sign in'),
                                    ),
                                  ),
                                  SizedBox(
                                    width: double.infinity,
                                    child: TextButton.icon(
                                      onPressed: () =>
                                          widget.authAccess.openAuthentication(
                                        context,
                                        startWithSignUp: true,
                                      ),
                                      icon: const Icon(Icons.person_add_alt_1),
                                      label: const Text('Create account'),
                                    ),
                                  ),
                                ] else ...[
                                  const SizedBox(height: 12),
                                  SizedBox(
                                    width: double.infinity,
                                    child: OutlinedButton.icon(
                                      onPressed: _signOut,
                                      icon: const Icon(Icons.logout),
                                      label: const Text('Sign out'),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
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
}
