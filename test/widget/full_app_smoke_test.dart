import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:catat_uang/data/database/app_database.dart';
import 'package:catat_uang/data/services/reminder_notification_service.dart';
import 'package:catat_uang/presentation/providers/database_provider.dart';
import 'package:catat_uang/presentation/providers/security_provider.dart';
import 'package:catat_uang/presentation/providers/streak_and_reminder_provider.dart';
import 'package:catat_uang/presentation/screens/home_summary_screen.dart';
import 'package:catat_uang/presentation/screens/pin_lock_screen.dart';
import 'package:catat_uang/presentation/screens/reports_screen.dart';
import 'package:catat_uang/presentation/screens/settings_screen.dart';
import 'package:catat_uang/presentation/screens/sources_screen.dart';

class _FakeSecurityNotifier extends AppSecurityNotifier {
  final AppSecurityState initialState;
  final String validPin;

  _FakeSecurityNotifier({
    required this.initialState,
    this.validPin = '1234',
  });

  @override
  AppSecurityState build() => initialState;

  @override
  Future<bool> unlockWithPin(String inputPin) async {
    if (inputPin == validPin) {
      state = state.copyWith(isLocked: false, clearError: true);
      return true;
    }
    state = state.copyWith(errorMessage: 'PIN salah.');
    return false;
  }
}

class _FakeReminderNotifier extends ReminderSettingsNotifier {
  @override
  Future<ReminderSettings> build() async {
    return const ReminderSettings.defaultSettings();
  }
}

void main() {
  group('Smoke Test Antarmuka CatatUang', () {
    testWidgets(
        'Menampilkan Beranda Ringkasan, Sumber Dana, Laporan, dan Pengaturan tanpa error',
            (tester) async {
          final db = AppDatabase(NativeDatabase.memory());

          final bcaId = await db.fundingSourceDao.insertSource(
            FundingSourcesCompanion.insert(
              name: 'Bank BCA',
              type: 'bank',
              mode: 'detail',
              initialBalance: const Value(3500000),
            ),
          );
          final categories = await db.categoryDao.getAllCategories();
          final makanId =
              categories.firstWhere((c) => c.name == 'Makan & Minum').id;

          await db.transactionDao.insertTransaction(
            TransactionsCompanion.insert(
              date: DateTime.now(),
              amount: 45000,
              kind: 'expense',
              sourceId: bcaId,
              categoryId: Value(makanId),
              note: const Value('Makan siang'),
            ),
          );

          final overrides = [
            appDatabaseProvider.overrideWithValue(db),
            appSecurityProvider.overrideWith(
                  () => _FakeSecurityNotifier(
                initialState: const AppSecurityState(
                  isInitialized: true,
                  isPinEnabled: false,
                  isLocked: false,
                  isDatabaseEncrypted: true,
                ),
              ),
            ),
            reminderSettingsProvider.overrideWith(_FakeReminderNotifier.new),
          ];

          // 1. Uji Beranda Ringkasan
          await tester.pumpWidget(
            ProviderScope(
              overrides: overrides,
              child: const MaterialApp(home: HomeSummaryScreen()),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('Total Uang'), findsOneWidget);
          expect(find.text('Bank BCA'), findsOneWidget);
          expect(find.textContaining('Streak Pencatatan: 1 Hari'), findsOneWidget);

          // 2. Uji Layar Sumber Dana & Tombol Rekonsiliasi
          await tester.pumpWidget(
            ProviderScope(
              overrides: overrides,
              child: const MaterialApp(home: SourcesScreen()),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('Total Uang Aktif'), findsOneWidget);
          expect(find.text('Rekonsiliasi'), findsOneWidget);

          // 3. Uji Layar Laporan Bulanan
          await tester.pumpWidget(
            ProviderScope(
              overrides: overrides,
              child: const MaterialApp(home: ReportsScreen()),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('Arus Kas Bersih'), findsOneWidget);
          expect(find.text('Pengeluaran per Kategori'), findsOneWidget);

          // 4. Uji Layar Pengaturan
          await tester.pumpWidget(
            ProviderScope(
              overrides: overrides,
              child: const MaterialApp(home: SettingsScreen()),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('Pengingat Malam Harian'), findsOneWidget);
          expect(find.text('Enkripsi Database SQLCipher'), findsOneWidget);

          await tester.runAsync(() async {
            await db.close();
          });
        });

    testWidgets('PinLockScreen menolak PIN salah dan membuka kunci saat PIN benar',
            (tester) async {
          final fakeSecurity = _FakeSecurityNotifier(
            initialState: const AppSecurityState(
              isInitialized: true,
              isPinEnabled: true,
              isLocked: true,
              pinLength: 4,
            ),
            validPin: '2580',
          );

          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                appSecurityProvider.overrideWith(() => fakeSecurity),
              ],
              child: const MaterialApp(home: PinLockScreen()),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('CatatUang Terkunci'), findsOneWidget);

          // Masukkan PIN salah: 1111
          for (final digit in ['1', '1', '1', '1']) {
            await tester.tap(find.text(digit));
            await tester.pump();
          }
          await tester.pumpAndSettle();

          expect(find.text('PIN salah.'), findsOneWidget);
          expect(fakeSecurity.state.isLocked, isTrue);

          // Masukkan PIN benar: 2580
          for (final digit in ['2', '5', '8', '0']) {
            await tester.tap(find.text(digit));
            await tester.pump();
          }
          await tester.pumpAndSettle();

          expect(fakeSecurity.state.isLocked, isFalse);
        });
  });
}