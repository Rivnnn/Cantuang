import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:catat_uang/data/services/encrypted_backup_service.dart';
import 'package:catat_uang/domain/entities/csv_import_result.dart';
import 'package:catat_uang/presentation/providers/csv_provider.dart';
import 'package:catat_uang/presentation/providers/encrypted_backup_provider.dart';
import 'package:catat_uang/presentation/providers/home_widget_provider.dart';
import 'package:catat_uang/presentation/providers/security_provider.dart';
import 'package:catat_uang/presentation/providers/streak_and_reminder_provider.dart';
import 'package:catat_uang/presentation/widgets/encrypted_backup_dialogs.dart';
import 'package:catat_uang/presentation/widgets/pin_setup_sheet.dart';
import 'package:catat_uang/presentation/widgets/recurring_transaction_sheet.dart';
import 'package:catat_uang/presentation/widgets/top_toast_notification.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _showImportFromFileSheet(
    BuildContext context,
    WidgetRef ref,
    CsvSyncState csvState,
  ) async {
    await ref.read(csvSyncProvider.notifier).refreshAvailableFiles();
    if (!context.mounted) return;

    final pathController = TextEditingController();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetCtx) {
        final files = ref.read(csvSyncProvider).availableFiles;
        return Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            0,
            16,
            MediaQuery.of(sheetCtx).viewInsets.bottom + 16,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pilih Berkas CSV untuk Diimpor',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 8),
                if (files.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'Belum ada file ekspor CSV tersimpan di folder aplikasi. Anda dapat memasukkan path file lokasi tersimpan.',
                      style: TextStyle(fontSize: 13),
                    ),
                  )
                else ...[
                  const Text(
                    'Berkas CSV di Folder Aplikasi:',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  ...files.map((file) {
                    final fileName = file.path.split(RegExp(r'[/\\]')).last;
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.description_outlined),
                      title: Text(fileName),
                      subtitle: Text(
                        file.path,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11),
                      ),
                      trailing: const Icon(Icons.file_upload_outlined),
                      onTap: () async {
                        Navigator.pop(sheetCtx);
                        await ref
                            .read(csvSyncProvider.notifier)
                            .importFromFilePath(file.path);
                      },
                    );
                  }),
                ],
                const Divider(height: 24),
                TextField(
                  controller: pathController,
                  decoration: const InputDecoration(
                    labelText: 'Atau masukkan path file .csv',
                    hintText: '/storage/emulated/0/Download/cantuang.csv',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () async {
                      final customPath = pathController.text.trim();
                      if (customPath.isEmpty) return;
                      Navigator.pop(sheetCtx);
                      await ref
                          .read(csvSyncProvider.notifier)
                          .importFromFilePath(customPath);
                    },
                    icon: const Icon(Icons.upload_file, size: 18),
                    label: const Text('Impor File CSV'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    pathController.dispose();
  }

  Future<void> _pickReminderTime(
    BuildContext context,
    WidgetRef ref,
    int currentHour,
    int currentMinute,
  ) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: currentHour, minute: currentMinute),
    );
    if (picked != null) {
      await ref.read(reminderSettingsProvider.notifier).updateTime(
            hour: picked.hour,
            minute: picked.minute,
          );
      if (context.mounted) {
        final formatted =
            '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
        TopToast.showSuccess(context, 'Jam pengingat malam diatur ke $formatted');
      }
    }
  }

  Future<void> _openPinSheet(
    BuildContext context,
    PinSheetMode mode,
  ) async {
    final feedback = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => PinSetupSheet(mode: mode),
    );
    if (feedback != null && context.mounted) {
      TopToast.showSuccess(context, feedback);
    }
  }

  Future<void> _openCreateEncryptedBackup(BuildContext context) async {
    final summary = await showDialog<EncryptedBackupSummary?>(
      context: context,
      builder: (_) => const CreateEncryptedBackupDialog(),
    );
    if (summary != null && context.mounted) {
      TopToast.showSuccess(
        context,
        'Cadangan terenkripsi disimpan (${summary.totalRecords} data)',
      );
    }
  }

  Future<void> _openRestoreEncryptedBackup(BuildContext context) async {
    final summary = await showModalBottomSheet<EncryptedRestoreSummary?>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const RestoreEncryptedBackupSheet(),
    );
    if (summary != null && context.mounted) {
      TopToast.showSuccess(
        context,
        'Pemulihan berhasil: ${summary.restoredRecords} data dipulihkan',
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final csvState = ref.watch(csvSyncProvider);
    final notifier = ref.read(csvSyncProvider.notifier);
    final reminderAsync = ref.watch(reminderSettingsProvider);
    final securityState = ref.watch(appSecurityProvider);
    final backupState = ref.watch(encryptedBackupProvider);
    final maskWidgetAsync = ref.watch(homeWidgetMaskProvider);
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pengaturan'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Kartu 1: Kebiasaan & Pengingat Malam
          Text(
            'Kebiasaan & Pengingat',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 8),
          reminderAsync.when(
            loading: () => const Card(
              child: ListTile(
                leading: Icon(Icons.notifications_outlined),
                title: Text('Memuat pengaturan pengingat...'),
              ),
            ),
            error: (e, _) => Card(
              child: ListTile(
                leading: const Icon(Icons.notifications_off_outlined),
                title: const Text('Pengingat Malam'),
                subtitle: Text('Gagal memuat: $e'),
              ),
            ),
            data: (reminder) {
              return Card(
                child: Column(
                  children: [
                    SwitchListTile(
                      secondary:
                          const Icon(Icons.notifications_active_outlined),
                      title: const Text(
                        'Pengingat Malam Harian',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        reminder.isEnabled
                            ? 'Aktif setiap hari pukul ${reminder.formattedTime}'
                            : 'Nonaktif (default pukul 20:00)',
                      ),
                      value: reminder.isEnabled,
                      onChanged: (val) async {
                        await ref
                            .read(reminderSettingsProvider.notifier)
                            .setEnabled(val);
                        if (context.mounted) {
                          TopToast.showSuccess(
                            context,
                            val
                                ? 'Pengingat malam diaktifkan (${reminder.formattedTime})'
                                : 'Pengingat malam dinonaktifkan',
                          );
                        }
                      },
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.access_time),
                      title: const Text('Jam Pengingat'),
                      subtitle: const Text(
                        'Pilih waktu pengingat harian untuk mencatat transaksi.',
                      ),
                      trailing: FilledButton.tonal(
                        onPressed: () => _pickReminderTime(
                          context,
                          ref,
                          reminder.hour,
                          reminder.minute,
                        ),
                        child: Text(reminder.formattedTime),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),

          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.repeat_outlined),
              title: const Text(
                'Transaksi Berulang & Tagihan',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                  'Kelola langganan atau pengeluaran rutin otomatis.'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  showDragHandle: true,
                  builder: (_) => const RecurringTransactionSheet(),
                );
              },
            ),
          ),

          const SizedBox(height: 20),

          // Kartu 2: Keamanan & Enkripsi PIN
          Text(
            'Keamanan & Enkripsi Data',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: colorScheme.primaryContainer,
                    child: Icon(
                      Icons.verified_user_outlined,
                      color: colorScheme.onPrimaryContainer,
                    ),
                  ),
                  title: const Text(
                    'Enkripsi Database SQLCipher',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    securityState.isDatabaseEncrypted
                        ? 'Aktif (AES-256) • Kunci terlindungi di Android Keystore.'
                        : 'Siap melindungi database lokal pada perangkat.',
                  ),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary: const Icon(Icons.pin_outlined),
                  title: const Text(
                    'Kunci PIN Aplikasi (4-6 Digit)',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    securityState.isPinEnabled
                        ? 'Aktif (${securityState.pinLength} digit) • Mengunci Cantuang saat dibuka.'
                        : 'Nonaktif • Ketuk untuk membuat PIN pelindung.',
                  ),
                  value: securityState.isPinEnabled,
                  onChanged: (enable) {
                    if (enable) {
                      _openPinSheet(context, PinSheetMode.create);
                    } else {
                      _openPinSheet(context, PinSheetMode.disable);
                    }
                  },
                ),
                if (securityState.isPinEnabled) ...[
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.password_outlined),
                    title: const Text('Ubah PIN'),
                    subtitle: const Text('Ganti kombinasi PIN 4-6 digit Anda.'),
                    trailing: OutlinedButton(
                      onPressed: () =>
                          _openPinSheet(context, PinSheetMode.change),
                      child: const Text('Ubah'),
                    ),
                  ),
                ],
                const Divider(height: 1),
                SwitchListTile(
                  secondary: const Icon(Icons.fingerprint),
                  title: const Text(
                    'Buka dengan Sidik Jari / Biometrik',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Gunakan pemindai biometrik perangkat saat membuka Cantuang.',
                  ),
                  value: securityState.isBiometricEnabled,
                  onChanged: (val) async {
                    await ref
                        .read(appSecurityProvider.notifier)
                        .setBiometricEnabled(val);
                    if (context.mounted) {
                      TopToast.showSuccess(
                        context,
                        val
                            ? 'Otentikasi biometrik diaktifkan'
                            : 'Otentikasi biometrik dinonaktifkan',
                      );
                    }
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Kartu 3: Cadangan Data & Ekspor CSV
          Text(
            'Cadangan Data & Backup',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.shield_outlined,
                          size: 20, color: colorScheme.primary),
                      const SizedBox(width: 8),
                      Text(
                        'Cadangan Terenkripsi (.bak)',
                        style:
                            Theme.of(context).textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Kemas seluruh data (sumber dana, kategori, transaksi, dan target) ke satu berkas terenkripsi kata sandi.',
                    style: TextStyle(fontSize: 12.5),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: backupState.isBusy
                              ? null
                              : () => _openCreateEncryptedBackup(context),
                          icon: const Icon(
                            Icons.enhanced_encryption_outlined,
                            size: 18,
                          ),
                          label: const Text('Buat Cadangan'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: backupState.isBusy
                              ? null
                              : () => _openRestoreEncryptedBackup(context),
                          icon: const Icon(Icons.restore_outlined, size: 18),
                          label: const Text('Pulihkan'),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  Row(
                    children: [
                      Icon(Icons.table_chart_outlined,
                          size: 20, color: colorScheme.secondary),
                      const SizedBox(width: 8),
                      Text(
                        'Ekspor & Impor Transaksi CSV',
                        style:
                            Theme.of(context).textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Ekspor transaksi aktif ke berkas CSV atau impor dari file cadangan sebelumnya.',
                    style: TextStyle(fontSize: 12.5),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: csvState.isProcessing
                              ? null
                              : () async {
                                  final ok = await notifier
                                      .exportActiveTransactions();
                                  if (ok && context.mounted) {
                                    TopToast.showSuccess(
                                      context,
                                      'Ekspor CSV berhasil disimpan',
                                    );
                                  }
                                },
                          icon: const Icon(Icons.download_outlined, size: 18),
                          label: const Text('Ekspor CSV'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: csvState.isProcessing
                              ? null
                              : () => _showImportFromFileSheet(
                                    context,
                                    ref,
                                    csvState,
                                  ),
                          icon: const Icon(Icons.upload_outlined, size: 18),
                          label: const Text('Impor CSV'),
                        ),
                      ),
                    ],
                  ),
                  if (csvState.isProcessing) ...[
                    const SizedBox(height: 12),
                    const LinearProgressIndicator(),
                  ],
                ],
              ),
            ),
          ),

          if (csvState.lastImportResult != null) ...[
            const SizedBox(height: 12),
            _ImportSummaryCard(result: csvState.lastImportResult!),
          ],

          const SizedBox(height: 20),

          // Kartu 4: Widget Layar Utama Android
          Text(
            'Widget Layar Utama',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.visibility_off_outlined),
                  title: const Text(
                    'Sembunyikan Nominal Saldo di Widget',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Menampilkan "Rp ••••••" pada layar utama demi privasi.',
                  ),
                  value: maskWidgetAsync.valueOrNull ?? false,
                  onChanged: (mask) async {
                    await ref
                        .read(homeWidgetMaskProvider.notifier)
                        .setMaskBalance(mask);
                    if (context.mounted) {
                      TopToast.showSuccess(
                        context,
                        mask
                            ? 'Saldo widget disembunyikan'
                            : 'Saldo widget ditampilkan',
                      );
                    }
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.widgets_outlined),
                  title: const Text('Sinkronkan Widget Layar Utama'),
                  subtitle: const Text(
                    'Perbarui data widget layar utama Android Anda.',
                  ),
                  trailing: OutlinedButton(
                    onPressed: () async {
                      final synced = await ref
                          .read(homeWidgetSyncControllerProvider)
                          .syncNow();
                      if (context.mounted) {
                        if (synced) {
                          TopToast.showSuccess(
                            context,
                            'Data widget layar utama diperbarui',
                          );
                        } else {
                          TopToast.showError(
                            context,
                            'Data saldo belum siap untuk disinkronkan',
                          );
                        }
                      }
                    },
                    child: const Text('Perbarui'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ImportSummaryCard extends StatelessWidget {
  final CsvImportResult result;

  const _ImportSummaryCard({required this.result});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Ringkasan Hasil Impor CSV',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                _StatBadge(
                  label: 'Berhasil',
                  count: result.importedCount,
                  color: colorScheme.primary,
                ),
                const SizedBox(width: 8),
                _StatBadge(
                  label: 'Dilewati',
                  count: result.skippedCount,
                  color: colorScheme.tertiary,
                ),
                const SizedBox(width: 8),
                _StatBadge(
                  label: 'Gagal',
                  count: result.failedCount,
                  color: colorScheme.error,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatBadge extends StatelessWidget {
  final String label;
  final int count;
  final Color color;

  const _StatBadge({
    required this.label,
    required this.count,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Column(
          children: [
            Text(
              '$count',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
