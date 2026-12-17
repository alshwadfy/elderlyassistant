import 'package:elderlyassistant/app/app.dart';
import 'package:elderlyassistant/app/di/rafiq_app_providers.dart';
import 'package:elderlyassistant/core/l10n/app_localizations.dart';
import 'package:elderlyassistant/core/theme/app_colors.dart';
import 'package:elderlyassistant/core/widgets/accessible_button.dart';
import 'package:elderlyassistant/core/widgets/error_view.dart';
import 'package:elderlyassistant/core/widgets/rafiq_elder_bottom_nav.dart';
import 'package:elderlyassistant/core/widgets/rafiq_frosted_widgets.dart';
import 'package:elderlyassistant/features/auth/presentation/screens/login_form_screen.dart';
import 'package:elderlyassistant/features/emergency/presentation/screens/emergency_screen.dart';
import 'package:elderlyassistant/features/family/presentation/screens/family_add_reminder_screen.dart';
import 'package:elderlyassistant/features/family/presentation/screens/family_shell_screen.dart';
import 'package:elderlyassistant/features/healthcare/domain/entities/hospital_entity.dart';
import 'package:elderlyassistant/features/healthcare/domain/entities/visit_plan_entity.dart';
import 'package:elderlyassistant/features/healthcare/domain/repositories/healthcare_repository.dart';
import 'package:elderlyassistant/features/healthcare/presentation/cubit/healthcare_cubits.dart';
import 'package:elderlyassistant/features/healthcare/presentation/screens/next_visit_screen.dart';
import 'package:elderlyassistant/features/home/presentation/screens/elder_home_screen.dart';
import 'package:elderlyassistant/features/home/presentation/screens/elder_shell_screen.dart';
import 'package:elderlyassistant/features/medications/domain/entities/reminder_entity.dart';
import 'package:elderlyassistant/features/medications/domain/repositories/medication_repository.dart';
import 'package:elderlyassistant/features/medications/presentation/cubit/medications_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

class _EmptyMedicationRepo implements MedicationRepository {
  @override
  List<ReminderEntity> get currentReminders => const [];
  @override
  Stream<List<ReminderEntity>> watchReminders() => const Stream.empty();
  @override
  Stream<String> watchSyncErrors() => const Stream.empty();
  @override
  void addReminder(ReminderEntity reminder) {}
  @override
  void deleteReminder(String reminderId) {}
  @override
  void dispose() {}
  @override
  String? logDoseByMedicationName(String? query, {String elderId = ''}) => null;
  @override
  void refillStock(String reminderId, {int addCount = 30}) {}
  @override
  void setStatus(
    String id,
    ReminderStatus s, {
    DoseLoggedBy actor = DoseLoggedBy.elder,
    String? actorName,
  }) {}
  @override
  void toggleStatus(
    String id, {
    DoseLoggedBy actor = DoseLoggedBy.elder,
    String? actorName,
  }) {}
  @override
  void updateReminder(ReminderEntity updated) {}
  @override
  void snoozeReminder(String id, {int minutes = 10}) {}
}

class _EmptyHealthcareRepo implements HealthcareRepository {
  @override
  void addHospital(HospitalEntity hospital) {}
  @override
  void updateHospital(HospitalEntity updated) {}
  @override
  void deleteHospital(String providerId) {}
  @override
  Stream<List<HospitalEntity>> watchHospitals() => const Stream.empty();
  @override
  void addVisit(VisitPlanEntity visit) {}
  @override
  void updateVisit(VisitPlanEntity updated) {}
  @override
  List<HospitalEntity> get allHospitals => const [];
  @override
  void cancelVisit(String appointmentId) {}
  @override
  List<VisitPlanEntity> get currentVisits => const [];
  @override
  void deleteVisit(String appointmentId) {}
  @override
  void dispose() {}
  @override
  List<HospitalEntity> filterHospitals({
    String specialty = 'الكل',
    String query = '',
    String? elderId,
    bool only24hEmergency = false,
  }) => const [];
  @override
  Stream<List<VisitPlanEntity>> watchVisits() => const Stream.empty();
  @override
  Stream<String> watchSyncErrors() => const Stream.empty();
}

void main() {
  testWidgets(
    'Landing screen renders 3 frosted cards and Login/Register CTAs',
    (tester) async {
      await tester.pumpWidget(
        RafiqAppProviders(
          clock: () => DateTime(2026, 10, 23, 10),
          child: const MyApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('أهلاً بك في رفيق'), findsOneWidget);
      expect(find.text('مساعد صوتي'), findsOneWidget);
      expect(find.text('تذكير الدواء'), findsOneWidget);
      expect(find.text('طمأنينة لعائلتك'), findsOneWidget);
      expect(find.text('تسجيل الدخول'), findsOneWidget);
      expect(find.text('إنشاء حساب جديد'), findsOneWidget);
    },
  );

  testWidgets(
    'LoginFormScreen v4 validates empty phone and authenticates into Elder Home',
    (tester) async {
      await tester.pumpWidget(
        const RafiqAppProviders(child: MyApp(homeOverride: LoginFormScreen())),
      );
      await tester.pumpAndSettle();

      final loginBtn = find.byType(RafiqGradientButton);

      // Negative: tapping Log In with empty phone shows v4 phone validation error
      await tester.ensureVisible(loginBtn);
      await tester.tap(loginBtn);
      await tester.pumpAndSettle();
      expect(find.text('يرجى إدخال رقم الهاتف'), findsOneWidget);

      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 520)),
      );
      await tester.pump();

      // Fill demo phone & password and log in
      await tester.ensureVisible(find.text('تعبئة بيانات التجربة السريعة'));
      await tester.tap(find.text('تعبئة بيانات التجربة السريعة'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(loginBtn);
      await tester.tap(loginBtn);
      await tester.pumpAndSettle();

      expect(find.byType(ElderShellScreen), findsOneWidget);
      expect(find.textContaining('نادية'), findsWidgets);
      expect(find.byType(RafiqElderBottomNav), findsOneWidget);
    },
  );

  testWidgets(
    'ElderHomeScreen & NextVisitScreen never crash on empty repository lists',
    (tester) async {
      final emptyMedRepo = _EmptyMedicationRepo();
      final emptyHealthRepo = _EmptyHealthcareRepo();

      await tester.pumpWidget(
        RafiqAppProviders(
          child: MultiBlocProvider(
            providers: [
              BlocProvider<MedicationsCubit>(
                create: (_) => MedicationsCubit(repository: emptyMedRepo),
              ),
              BlocProvider<VisitsCubit>(
                create: (_) => VisitsCubit(repository: emptyHealthRepo),
              ),
            ],
            child: const MaterialApp(
              locale: Locale('ar'),
              localizationsDelegates: [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              supportedLocales: AppLocalizations.supportedLocales,
              home: ElderHomeScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('كل أدوية اليوم مكتملة!'), findsOneWidget);

      await tester.pumpWidget(
        RafiqAppProviders(
          child: BlocProvider<VisitsCubit>(
            create: (_) => VisitsCubit(repository: emptyHealthRepo),
            child: const MaterialApp(
              locale: Locale('ar'),
              localizationsDelegates: [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              supportedLocales: AppLocalizations.supportedLocales,
              home: NextVisitScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('لا توجد زيارات قادمة حالياً'), findsOneWidget);
    },
  );

  testWidgets(
    'Family Portal v4 4-tab shell + Bento Medications + Add Reminder syncs to MedicationsCubit',
    (tester) async {
      await tester.pumpWidget(
        const RafiqAppProviders(
          child: MyApp(homeOverride: FamilyShellScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('أهلاً يا فاطمة حسن'), findsOneWidget);
      expect(find.text('التنبيهات'), findsOneWidget);

      // Tap Bento Medications card to switch to Tab 1 (`FamilyRemindersScreen`)
      await tester.ensureVisible(find.text('إدارة الأدوية'));
      await tester.tap(find.text('إدارة الأدوية'));
      await tester.pumpAndSettle();

      // Open FamilyAddReminderScreen and add a new medication for Hassan
      await tester.ensureVisible(find.text('إضافة دواء / تذكير'));
      await tester.tap(find.text('إضافة دواء / تذكير'));
      await tester.pumpAndSettle();
      expect(find.byType(FamilyAddReminderScreen), findsOneWidget);

      await tester.enterText(
        find.byType(TextField).first,
        'قطرة العين المسائية',
      );
      await tester.ensureVisible(find.text('حفظ الدواء'));
      await tester.tap(find.text('حفظ الدواء'));
      await tester.pumpAndSettle();

      final cubit = BlocProvider.of<MedicationsCubit>(
        tester.element(find.byType(FamilyShellScreen)),
      );
      expect(cubit.state.any((r) => r.title == 'قطرة العين المسائية'), isTrue);
    },
  );

  testWidgets('Language toggle dynamically updates UI strings from AR to EN', (
    tester,
  ) async {
    await tester.pumpWidget(
      RafiqAppProviders(
        clock: () => DateTime(2026, 10, 23, 10),
        child: const MyApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('تسجيل الدخول'), findsOneWidget);
    await tester.tap(find.text('EN'));
    await tester.pumpAndSettle();

    expect(find.text('Log In'), findsOneWidget);
    expect(find.text('Welcome to Rafiq'), findsOneWidget);
  });

  testWidgets('EmergencyScreen renders GPS map and cancels cleanly', (
    tester,
  ) async {
    await tester.pumpWidget(
      const RafiqAppProviders(child: MyApp(homeOverride: EmergencyScreen())),
    );
    await tester.pumpAndSettle();

    expect(find.text('مساعدة الطوارئ'), findsOneWidget);
    await tester.ensureVisible(find.text('أنا بخير الآن. إلغاء'));
    await tester.tap(find.text('أنا بخير الآن. إلغاء'));
    await tester.pumpAndSettle();
    expect(find.text('تم إلغاء الطوارئ بأمان'), findsWidgets);
  });

  testWidgets('Core design tokens, ErrorView & AccessibleButton contract', (
    tester,
  ) async {
    expect(AppColors.primary, const Color(0xFF1647AD));
    expect(AppColors.rafiqPrimary, const Color(0xFF3B5BDB));

    var retried = false;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ErrorView(
            message: 'Connection lost',
            onRetry: () => retried = true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retry'));
    expect(retried, isTrue);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AccessibleButton(
            label: 'Continue',
            semanticLabel: 'Continue',
            onPressed: () {},
          ),
        ),
      ),
    );
    final size = tester.getSize(find.byType(AccessibleButton));
    expect(size.height, greaterThanOrEqualTo(48));
  });
}
