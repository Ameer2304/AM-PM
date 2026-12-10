import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/onboarding/domain/demo_data.dart';
import 'package:am_pm/features/onboarding/presentation/onboarding_wizard_view.dart';
import 'package:am_pm/features/reminders/presentation/notifiers/reminder_settings_notifier.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/routine/presentation/notifiers/routine_config_notifier.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/skin_product_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeStore implements KeyValueStore {
  final Map<String, dynamic> data = {};

  @override
  dynamic getRaw(String key) => data[key];

  @override
  Iterable<dynamic> get keys => data.keys.toList();

  @override
  Future<void> putRaw(String key, dynamic value) async {
    data[key] = value;
  }

  @override
  Future<void> deleteRaw(String key) async {
    data.remove(key);
  }
}

class _FakeNotificationService extends LocalNotificationService {
  @override
  Future<void> cancelNotificationById(int id) async {}

  @override
  Future<bool> requestNotificationPermission() async => true;
}

Widget _buildHost(_FakeStore store, ProviderContainer container) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: ElevatedButton(
            onPressed: () {
              Navigator.of(context).push<bool>(
                MaterialPageRoute(
                  builder: (_) => const OnboardingWizardView(),
                ),
              );
            },
            child: const Text('Open wizard'),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('OnboardingWizardView completes with preset, reminders, and demo shelf', (tester) async {
    final store = _FakeStore();
    final container = ProviderContainer(
      overrides: [
        sessionManagerProvider.overrideWithValue(SessionManager(store: store)),
        notificationServiceProvider.overrideWithValue(_FakeNotificationService()),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(_buildHost(store, container));
    await tester.tap(find.text('Open wizard'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Beginner'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Enable Morning & Night reminders'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Morning:'), findsOneWidget);
    expect(find.textContaining('Night:'), findsOneWidget);

    await tester.ensureVisible(
      find.text('Load sample demo shelf (6 products)'),
    );
    await tester.tap(find.text('Load sample demo shelf (6 products)'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Get started'));
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();

    expect(find.text('Open wizard'), findsOneWidget);
    expect(store.data[onboardingCompletedStorageKey], isTrue);
    expect(store.data[demoModeActiveStorageKey], isTrue);
    expect(
      experienceLevelFor(container.read(routineConfigProvider)),
      ExperienceLevel.beginner,
    );
    expect(container.read(reminderSettingsProvider).morningEnabled, isTrue);
    expect(container.read(reminderSettingsProvider).nightEnabled, isTrue);
    expect(container.read(skinCareProductProvider).length, 6);
  });

  testWidgets('OnboardingWizardView Skip marks complete without loading demo data', (tester) async {
    final store = _FakeStore();
    final container = ProviderContainer(
      overrides: [
        sessionManagerProvider.overrideWithValue(SessionManager(store: store)),
        notificationServiceProvider.overrideWithValue(_FakeNotificationService()),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(_buildHost(store, container));
    await tester.tap(find.text('Open wizard'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    expect(find.text('Open wizard'), findsOneWidget);
    expect(store.data[onboardingCompletedStorageKey], isTrue);
    expect(store.data[demoModeActiveStorageKey], isNull);
    expect(container.read(skinCareProductProvider), isEmpty);
  });

  testWidgets('OnboardingWizardView Back button pops without marking complete', (tester) async {
    final store = _FakeStore();
    final container = ProviderContainer(
      overrides: [
        sessionManagerProvider.overrideWithValue(SessionManager(store: store)),
        notificationServiceProvider.overrideWithValue(_FakeNotificationService()),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(_buildHost(store, container));
    await tester.tap(find.text('Open wizard'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    expect(find.text('Open wizard'), findsOneWidget);
    expect(store.data[onboardingCompletedStorageKey], isNull);
  });
}
