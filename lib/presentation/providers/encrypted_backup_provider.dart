import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:catat_uang/data/services/encrypted_backup_service.dart';
import 'package:catat_uang/presentation/providers/database_provider.dart';

class EncryptedBackupState {
  final bool isBusy;
  final List<File> availableFiles;
  final EncryptedBackupSummary? lastBackup;
  final EncryptedRestoreSummary? lastRestore;
  final String? errorMessage;

  const EncryptedBackupState({
    this.isBusy = false,
    this.availableFiles = const [],
    this.lastBackup,
    this.lastRestore,
    this.errorMessage,
  });

  EncryptedBackupState copyWith({
    bool? isBusy,
    List<File>? availableFiles,
    EncryptedBackupSummary? lastBackup,
    EncryptedRestoreSummary? lastRestore,
    String? errorMessage,
    bool clearError = false,
  }) {
    return EncryptedBackupState(
      isBusy: isBusy ?? this.isBusy,
      availableFiles: availableFiles ?? this.availableFiles,
      lastBackup: lastBackup ?? this.lastBackup,
      lastRestore: lastRestore ?? this.lastRestore,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class EncryptedBackupNotifier extends Notifier<EncryptedBackupState> {
  EncryptedBackupService get _service =>
      EncryptedBackupService(ref.read(appDatabaseProvider));

  @override
  EncryptedBackupState build() {
    Future.microtask(refreshFiles);
    return const EncryptedBackupState();
  }

  Future<void> refreshFiles() async {
    try {
      final files = await _service.listAvailableBackupFiles();
      state = state.copyWith(availableFiles: files);
    } catch (_) {
      // Abaikan jika direktori belum terbentuk
    }
  }

  Future<EncryptedBackupSummary?> createBackup(String password) async {
    state = state.copyWith(isBusy: true, clearError: true);
    try {
      final summary = await _service.createEncryptedBackup(password: password);
      final files = await _service.listAvailableBackupFiles();
      state = state.copyWith(
        isBusy: false,
        availableFiles: files,
        lastBackup: summary,
        clearError: true,
      );
      return summary;
    } catch (e) {
      state = state.copyWith(
        isBusy: false,
        errorMessage: e.toString(),
      );
      return null;
    }
  }

  Future<EncryptedRestoreSummary?> restoreBackup({
    required String filePath,
    required String password,
  }) async {
    state = state.copyWith(isBusy: true, clearError: true);
    try {
      final summary = await _service.restoreFromEncryptedFile(
        filePath: filePath,
        password: password,
      );
      state = state.copyWith(
        isBusy: false,
        lastRestore: summary,
        clearError: true,
      );
      return summary;
    } catch (e) {
      state = state.copyWith(
        isBusy: false,
        errorMessage: e.toString(),
      );
      return null;
    }
  }
}

final encryptedBackupProvider =
NotifierProvider<EncryptedBackupNotifier, EncryptedBackupState>(
  EncryptedBackupNotifier.new,
);