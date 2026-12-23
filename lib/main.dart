import 'widgets/companion.dart';
import 'theme/interactive.dart';
import 'services/finance_service.dart';
import 'screens/finance_settings.dart';
import 'services/reminders.dart';
import 'package:flutter/foundation.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';

import 'firebase_options.dart';
import 'screens/ai_assistant_screen.dart';
import 'screens/budget_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/lost_found_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/task_screen.dart';
import 'screens/travel_screen.dart';
import 'screens/wardrobe_screen.dart';
import 'services/auth_service.dart';
import 'services/data_store.dart';
import 'state/app_controller.dart';
import 'theme/lifesync_theme.dart';
import 'widgets/auth_required_prompt.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS
        ? null
        : DefaultFirebaseOptions.currentPlatform,
  );

  runApp(const LifeSyncApp());
}

class LifeSyncApp extends StatefulWidget {
  const LifeSyncApp({this.authService, super.key});

  final AuthService? authService;

  @override
  State<LifeSyncApp> createState() => _LifeSyncAppState();
}

class _LifeSyncAppState extends State<LifeSyncApp> {
  late final AuthService _authService;
  late Future<AppController> _controllerFuture;
  final _companion = ValueNotifier<CompanionSession?>(null);
  @override
  void dispose() {
    _companion.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();

    _authService = widget.authService ??
        (Firebase.apps.isEmpty
            ? const UnconfiguredFirebaseAuthService()
            : FirebaseAuthService());

    _controllerFuture = _loadController();
  }

  Future<AppController> _loadController() async {
    if (Firebase.apps.isEmpty) {
      final store = await LocalDataStore.create();
      return AppController.load(store);
    }

    final store = FirestoreDataStore();
    return AppController.load(store);
  }

  @override
  Widget build(BuildContext context) {
    return Appearance(
        builder: (mode) => MaterialApp(
              title: 'LifeSync',
              debugShowCheckedModeBanner: false,
              theme: LifeSyncTheme.light,
              darkTheme: LifeSyncTheme.dark,
              themeMode: mode,
              themeAnimationDuration: motion,
              builder: (_, child) => LifeBackdrop(
                  child: CompanionFrame(session: _companion, child: child!)),
              home: FutureBuilder<AppController>(
                future: _controllerFuture,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return _StartupErrorScreen(
                      error: snapshot.error!,
                      onRetry: () {
                        setState(() {
                          _controllerFuture = _loadController();
                        });
                      },
                    );
                  }

                  if (!snapshot.hasData) {
                    return const Scaffold(
                      body: Center(
                        child: CircularProgressIndicator(),
                      ),
                    );
                  }

                  return _AuthGate(
                    companion: _companion,
                    controller: snapshot.data!,
                    authService: _authService,
                  );
                },
              ),
            ));
  }
}

class _AuthGate extends StatefulWidget {
  final ValueNotifier<CompanionSession?> companion;
  const _AuthGate({
    required this.companion,
    required this.controller,
    required this.authService,
  });

  final AppController controller;
  final AuthService authService;

  @override
  State<_AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<_AuthGate> {
  StreamSubscription<LifeSyncAuthUser?>? _authSubscription;

  late final AuthRequiredPrompt _authAccess;

  Reminders? _reminders;
  SuggestionCoordinator? _suggestions;
  Object? _authError;
  bool _hasAuthState = false;

  @override
  void initState() {
    super.initState();

    _authAccess = AuthRequiredPrompt(
      authService: widget.authService,
      controller: widget.controller,
    );

    _listenForAuthChanges();
    if (Firebase.apps.isNotEmpty) {
      (_suggestions = SuggestionCoordinator(widget.controller)).start();
    }
    if (Reminders.supported && Firebase.apps.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) (_reminders = Reminders(widget.controller)).start(context);
      });
    }
  }

  void _listenForAuthChanges() {
    unawaited(_authSubscription?.cancel());

    _hasAuthState = false;
    _authError = null;

    _authSubscription = widget.authService.authStateChanges.listen(
      (user) async {
        if (!mounted) return;
        try {
          final oldId = widget.controller.authenticatedUser?.id;
          if (oldId != null && oldId != user?.id) {
            widget.companion.value = null;
            Navigator.of(context).popUntil((route) => route.isFirst);
          }
          await widget.controller.setAuthenticatedUser(user);
          if (!mounted || widget.controller.authenticatedUser?.id != user?.id) {
            return;
          }

          setState(() {
            _hasAuthState = true;
            _authError = null;
          });
        } catch (error) {
          if (mounted) widget.companion.value = null;
          await widget.controller.setAuthenticatedUser(null);

          if (!mounted) return;

          setState(() {
            _authError = error;
            _hasAuthState = true;
          });
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        widget.companion.value = null;
        unawaited(widget.controller.setAuthenticatedUser(null));

        if (!mounted) return;

        setState(() {
          _authError = error;
          _hasAuthState = true;
        });
      },
    );
  }

  @override
  void dispose() {
    _suggestions?.dispose();
    _reminders?.dispose();
    widget.controller.dispose();
    unawaited(_authSubscription?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_authError != null) {
      return _AuthStateErrorScreen(
        onRetry: _listenForAuthChanges,
        onContinueAsGuest: () {
          widget.companion.value = null;
          unawaited(widget.controller.setAuthenticatedUser(null));

          setState(() {
            _authError = null;
            _hasAuthState = true;
          });
        },
      );
    }

    if (!_hasAuthState) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    return _AppShell(
      companion: widget.companion,
      key: ValueKey(widget.controller.authenticatedUser?.id),
      controller: widget.controller,
      authService: widget.authService,
      authAccess: _authAccess,
    );
  }
}

class _AppShell extends StatefulWidget {
  final ValueNotifier<CompanionSession?> companion;
  const _AppShell({
    required this.companion,
    super.key,
    required this.controller,
    required this.authService,
    required this.authAccess,
  });

  final AppController controller;
  final AuthService authService;
  final AuthRequiredPrompt authAccess;

  @override
  State<_AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<_AppShell> {
  static const _destinations = [
    NavigationDestination(
      icon: Icon(Icons.home_outlined),
      selectedIcon: Icon(Icons.home),
      label: 'Home',
    ),
    NavigationDestination(
      icon: Icon(Icons.checklist_outlined),
      selectedIcon: Icon(Icons.checklist),
      label: 'Tasks',
    ),
    NavigationDestination(
      icon: Icon(Icons.checkroom_outlined),
      selectedIcon: Icon(Icons.checkroom),
      label: 'Wardrobe',
    ),
    NavigationDestination(
      icon: Icon(Icons.account_balance_wallet_outlined),
      selectedIcon: Icon(Icons.account_balance_wallet),
      label: 'Budget',
    ),
    NavigationDestination(
      icon: Icon(Icons.search_outlined),
      selectedIcon: Icon(Icons.search),
      label: 'Lost & Found',
    ),
    NavigationDestination(
      icon: Icon(Icons.navigation_outlined),
      selectedIcon: Icon(Icons.navigation),
      label: 'Travel',
    ),
    NavigationDestination(
      icon: Icon(Icons.auto_awesome_outlined),
      selectedIcon: Icon(Icons.auto_awesome),
      label: 'AI',
    ),
    NavigationDestination(
      icon: Icon(Icons.person_outline),
      selectedIcon: Icon(Icons.person),
      label: 'Profile',
    ),
  ];

  final _taskKey = GlobalKey<TaskScreenState>();
  void _routeReminder() {
    final action = Reminders.opened.value;
    if (!mounted || action == null || !widget.controller.isAuthenticated) {
      return;
    }
    Reminders.opened.value = null;
    if (action == 'create') {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _taskKey.currentState?.createTask());
    }
    _selectTab(action == 'travel'
        ? 5
        : action == 'wardrobe' || action.startsWith('style:')
            ? 2
            : action == 'finance'
                ? 3
                : 1);
  }

  late final List<Widget> _screens = [
    DashboardScreen(
      controller: widget.controller,
      onOpenTasks: () => _selectTab(1),
      onCreateTask: () {
        _selectTab(1);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _taskKey.currentState?.createTask();
        });
      },
      onOpenWardrobe: () => _selectTab(2),
      onOpenBudget: () => _selectTab(3),
      onOpenLostFound: () => _selectTab(4),
      onOpenTravel: () => _selectTab(5),
      onOpenProfile: () => _selectTab(7),
    ),
    TaskScreen(
      key: _taskKey,
      controller: widget.controller,
      authAccess: widget.authAccess,
    ),
    WardrobeScreen(
      controller: widget.controller,
      authAccess: widget.authAccess,
    ),
    BudgetScreen(
      controller: widget.controller,
      authAccess: widget.authAccess,
    ),
    LostFoundScreen(
      controller: widget.controller,
      authAccess: widget.authAccess,
    ),
    TravelScreen(
      controller: widget.controller,
      authAccess: widget.authAccess,
    ),
    AiAssistantScreen(
      controller: widget.controller,
      authAccess: widget.authAccess,
    ),
    ProfileScreen(
      onSaved: () => _selectTab(0),
      controller: widget.controller,
      authService: widget.authService,
      authAccess: widget.authAccess,
    ),
  ];

  late int _selectedIndex =
      widget.controller.isAuthenticated && widget.controller.profile == null
          ? 7
          : 0;

  bool _sharing = false;
  bool get _android =>
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android &&
      Firebase.apps.isNotEmpty;
  @override
  void initState() {
    super.initState();
    Reminders.opened.addListener(_routeReminder);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _routeReminder();
      _updateCompanion();
    });
    if (_android) {
      financeChannel.setMethodCallHandler((_) async {
        await _sharedAlert();
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _sharedAlert();
      });
    }
  }

  Future<void> _sharedAlert() async {
    if (_sharing || widget.controller.finance == null) return;
    if (await financeChannel.invokeMethod<bool>('hasShare') != true ||
        !mounted ||
        _sharing) {
      return;
    }
    _sharing = true;
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) =>
                FinanceSettings(widget.controller.finance!, shared: true)));
    _sharing = false;
  }

  @override
  void dispose() {
    Reminders.opened.removeListener(_routeReminder);
    if (_android) financeChannel.setMethodCallHandler(null);
    super.dispose();
  }

  void _selectTab(int index) {
    setState(() {
      _selectedIndex = index;
    });
    _updateCompanion();
  }

  void _updateCompanion() {
    final controller = widget.controller;
    widget.companion.value = controller.isAuthenticated && _selectedIndex <= 1
        ? (controller: controller, home: _selectedIndex == 0)
        : null;
  }

  Widget _section() {
    final controller = widget.controller;
    final user = controller.authenticatedUser;
    final scene = CompanionScene.values[_selectedIndex];
    final hasCompanion = user != null &&
        const {
          CompanionScene.wardrobe,
          CompanionScene.budget,
          CompanionScene.detective,
          CompanionScene.travel,
        }.contains(scene);
    final travel = scene == CompanionScene.travel;
    final size = Companion.sceneSize(context, scene);
    return Stack(fit: StackFit.expand, children: [
      PageStack(index: _selectedIndex, children: [
        for (final (index, screen) in _screens.indexed)
          Padding(
            padding: !hasCompanion || index != _selectedIndex
                ? EdgeInsets.zero
                : travel
                    ? EdgeInsets.only(bottom: size)
                    : EdgeInsets.only(left: size - 6),
            child: screen,
          ),
      ]),
      if (hasCompanion && MediaQuery.viewInsetsOf(context).bottom == 0)
        SafeArea(
            child: ListenableBuilder(
                listenable: controller,
                builder: (_, __) => Companion(
                    key: ValueKey(user.id),
                    scene: scene,
                    name: controller.userDisplayName,
                    gender: controller.profile?.gender ?? '',
                    userId: user.id))),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wideLayout = constraints.maxWidth >= 980;
        if (!wideLayout) {
          return Scaffold(
            body: _section(),
            bottomNavigationBar: NavigationBar(
              selectedIndex: _selectedIndex,
              labelBehavior:
                  NavigationDestinationLabelBehavior.onlyShowSelected,
              destinations: _destinations,
              onDestinationSelected: _selectTab,
            ),
          );
        }

        return Scaffold(
          body: Row(
            children: [
              NavigationRail(
                scrollable: true,
                selectedIndex: _selectedIndex,
                onDestinationSelected: _selectTab,
                labelType: NavigationRailLabelType.all,
                groupAlignment: -0.82,
                trailing: const AppearanceMenu(),
                leading: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 24, 12, 28),
                  child: Column(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: const Color(0xff08786f),
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: const Icon(
                          Icons.auto_awesome,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'LIFESYNC',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: context.tones.primary,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.1,
                            ),
                      ),
                    ],
                  ),
                ),
                destinations: _destinations
                    .map(
                      (destination) => NavigationRailDestination(
                        icon: destination.icon,
                        selectedIcon: destination.selectedIcon,
                        label: Text(destination.label),
                      ),
                    )
                    .toList(),
              ),
              const VerticalDivider(width: 1),
              Expanded(
                child: _section(),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AuthStateErrorScreen extends StatelessWidget {
  const _AuthStateErrorScreen({
    required this.onRetry,
    required this.onContinueAsGuest,
  });

  final VoidCallback onRetry;
  final VoidCallback onContinueAsGuest;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline,
                size: 48,
                color: Colors.red,
              ),
              const SizedBox(height: 12),
              const Text(
                'LifeSync could not verify your sign-in.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Check your connection and retry, or continue browsing as a guest. Account-only actions remain unavailable until authentication is verified.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Try again'),
              ),
              TextButton(
                onPressed: onContinueAsGuest,
                child: const Text('Continue browsing as guest'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StartupErrorScreen extends StatelessWidget {
  const _StartupErrorScreen({
    required this.error,
    required this.onRetry,
  });

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline,
                size: 48,
                color: Colors.red,
              ),
              const SizedBox(height: 12),
              const Text(
                'LifeSync could not load your saved data.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text('$error', textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Try again'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
