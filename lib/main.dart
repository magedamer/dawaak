import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/providers.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/widgets.dart';
import 'features/favorites/favorites_screen.dart';
import 'features/home/home_screen.dart';
import 'features/medicines/browse_screen.dart';
import 'features/my_medications/medications_screen.dart';
import 'features/reminders/notification_service.dart';
import 'features/reminders/reminder_actions.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/settings/more_screen.dart';

void main() => runApp(const ProviderScope(child: DawaakApp()));

class DawaakApp extends ConsumerWidget {
  const DawaakApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final boot = ref.watch(databasesProvider);
    // While the databases reopen after an update the old handles are closed.
    final mode = boot.hasValue && !boot.isLoading ? ref.watch(themeProvider) : ThemeMode.system;
    return MaterialApp(
      title: 'دواك',
      debugShowCheckedModeBanner: false,
      theme: appTheme(Brightness.light),
      darkTheme: appTheme(Brightness.dark),
      themeMode: mode,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      // The gate sits inside MaterialApp so pushed routes only exist after boot.
      home: boot.when(
        skipLoadingOnRefresh: false,
        data: (_) => const _Root(),
        loading: () => const _Splash(),
        error: (e, _) => Scaffold(
          body: EmptyState(
            icon: Icons.error_outline,
            title: 'تعذر فتح قاعدة البيانات',
            message: 'تأكد من وجود مساحة كافية ثم أعد المحاولة.\n$e',
            action: FilledButton(
                onPressed: () => ref.invalidate(databasesProvider), child: const Text('إعادة المحاولة')),
          ),
        ),
      ),
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Image.asset('assets/icons/logo.png', width: 120),
            const SizedBox(height: 16),
            const Text('دواك', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800)),
            const SizedBox(height: 24),
            const SizedBox(width: 140, child: LinearProgressIndicator()),
          ]),
        ),
      );
}

class _Root extends ConsumerStatefulWidget {
  const _Root();

  @override
  ConsumerState<_Root> createState() => _RootState();
}

class _RootState extends ConsumerState<_Root> with WidgetsBindingObserver {
  final _notifications = NotificationService.instance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _notifications.tapped.addListener(_handleTap);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _reschedule();
      _handleTap();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _notifications.tapped.removeListener(_handleTap);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _reschedule();
  }

  Future<void> _reschedule() async {
    if (!mounted) return;
    try {
      await _notifications.sync(ref.read(storeProvider));
    } catch (e) {
      debugPrint('reminder sync failed: $e');
    }
  }

  void _handleTap() {
    final payload = _notifications.tapped.value;
    if (payload == null || !mounted) return;
    _notifications.tapped.value = null;
    final parts = payload.split('|');
    final id = int.tryParse(parts.first);
    if (id != null) {
      showDoseActions(context, ref, id, parts.length > 1 && parts[1].isNotEmpty ? parts[1] : null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userProvider);
    if (user.setting('onboarded') == null) {
      return OnboardingScreen(onDone: () => setState(() => user.setSetting('onboarded', '1')));
    }
    final tab = ref.watch(tabProvider);
    return PopScope(
      canPop: tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) ref.read(tabProvider.notifier).go(0);
      },
      child: Scaffold(
        body: IndexedStack(index: tab, children: const [
          HomeScreen(),
          BrowseScreen(),
          MedicationsScreen(),
          FavoritesScreen(),
          MoreScreen(),
        ]),
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: ref.read(tabProvider.notifier).go,
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'الرئيسية'),
            NavigationDestination(
                icon: Icon(Icons.medication_outlined), selectedIcon: Icon(Icons.medication), label: 'الأدوية'),
            NavigationDestination(icon: Icon(Icons.alarm_outlined), selectedIcon: Icon(Icons.alarm), label: 'أدويتي'),
            NavigationDestination(icon: Icon(Icons.favorite_border), selectedIcon: Icon(Icons.favorite), label: 'المفضلة'),
            NavigationDestination(icon: Icon(Icons.more_horiz), label: 'المزيد'),
          ],
        ),
      ),
    );
  }
}
