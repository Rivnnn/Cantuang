import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:catat_uang/core/utils/rupiah_formatter.dart';
import 'package:catat_uang/data/database/app_database.dart';
import 'package:catat_uang/domain/entities/transaction_entity.dart';
import 'package:catat_uang/presentation/providers/database_provider.dart';

class TransactionInputState {
  final int amount;
  final TransactionKind kind;
  final int? selectedSourceId;
  final int? selectedTargetSourceId;
  final int? selectedCategoryId;
  final DateTime selectedDate;
  final String note;
  final int adminFee;
  final String? receiptImagePath;
  final bool isSaving;
  final String? errorMessage;

  const TransactionInputState({
    this.amount = 0,
    this.kind = TransactionKind.expense,
    this.selectedSourceId,
    this.selectedTargetSourceId,
    this.selectedCategoryId,
    required this.selectedDate,
    this.note = '',
    this.adminFee = 0,
    this.receiptImagePath,
    this.isSaving = false,
    this.errorMessage,
  });

  int? get sourceId => selectedSourceId;
  int? get targetSourceId => selectedTargetSourceId;
  int? get categoryId => selectedCategoryId;
  DateTime get date => selectedDate;

  bool get isValid {
    if (amount <= 0) return false;
    if (selectedSourceId == null) return false;

    if (kind == TransactionKind.transfer) {
      return selectedTargetSourceId != null &&
          selectedTargetSourceId != selectedSourceId &&
          adminFee >= 0;
    }

    return selectedCategoryId != null;
  }

  TransactionInputState copyWith({
    int? amount,
    TransactionKind? kind,
    int? selectedSourceId,
    bool clearSelectedSourceId = false,
    int? selectedTargetSourceId,
    bool clearSelectedTargetSourceId = false,
    int? selectedCategoryId,
    bool clearSelectedCategoryId = false,
    DateTime? selectedDate,
    String? note,
    int? adminFee,
    String? receiptImagePath,
    bool clearReceiptImagePath = false,
    bool? isSaving,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return TransactionInputState(
      amount: amount ?? this.amount,
      kind: kind ?? this.kind,
      selectedSourceId: clearSelectedSourceId
          ? null
          : (selectedSourceId ?? this.selectedSourceId),
      selectedTargetSourceId: clearSelectedTargetSourceId
          ? null
          : (selectedTargetSourceId ?? this.selectedTargetSourceId),
      selectedCategoryId: clearSelectedCategoryId
          ? null
          : (selectedCategoryId ?? this.selectedCategoryId),
      selectedDate: selectedDate ?? this.selectedDate,
      note: note ?? this.note,
      adminFee: adminFee ?? this.adminFee,
      receiptImagePath: clearReceiptImagePath
          ? null
          : (receiptImagePath ?? this.receiptImagePath),
      isSaving: isSaving ?? this.isSaving,
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class TransactionInputNotifier extends Notifier<TransactionInputState> {
  int? _rememberedSourceId;

  @override
  TransactionInputState build() {
    final now = DateTime.now();
    return TransactionInputState(
      selectedDate: DateTime(now.year, now.month, now.day),
    );
  }

  void appendDigit(String digit) {
    final nextAmount = RupiahFormatter.appendDigits(state.amount, digit);
    state = state.copyWith(amount: nextAmount, clearErrorMessage: true);
  }

  void backspaceDigit() {
    final nextAmount = RupiahFormatter.backspace(state.amount);
    state = state.copyWith(amount: nextAmount, clearErrorMessage: true);
  }

  void clearAmount() {
    state = state.copyWith(amount: 0, clearErrorMessage: true);
  }

  void setKind(TransactionKind kind) {
    if (state.kind == kind) return;
    state = state.copyWith(
      kind: kind,
      clearSelectedCategoryId: true,
      clearSelectedTargetSourceId: kind != TransactionKind.transfer,
      adminFee: kind == TransactionKind.transfer ? state.adminFee : 0,
      clearErrorMessage: true,
    );
  }

  void setSourceId(int sourceId) {
    _rememberedSourceId = sourceId;
    final shouldClearTarget = state.selectedTargetSourceId == sourceId;
    state = state.copyWith(
      selectedSourceId: sourceId,
      clearSelectedTargetSourceId: shouldClearTarget,
      clearErrorMessage: true,
    );
  }

  void ensureDefaultSource(List<FundingSource> activeSources, int? dbLastId) {
    if (activeSources.isEmpty) return;

    final currentStillActive = state.selectedSourceId != null &&
        activeSources.any((s) => s.id == state.selectedSourceId);

    if (!currentStillActive) {
      int chosenId = activeSources.first.id;

      if (_rememberedSourceId != null &&
          activeSources.any((s) => s.id == _rememberedSourceId)) {
        chosenId = _rememberedSourceId!;
      } else if (dbLastId != null &&
          activeSources.any((s) => s.id == dbLastId)) {
        chosenId = dbLastId;
      }

      state = state.copyWith(selectedSourceId: chosenId);
    }

    if (state.kind == TransactionKind.transfer &&
        activeSources.length >= 2 &&
        (state.selectedTargetSourceId == null ||
            state.selectedTargetSourceId == state.selectedSourceId ||
            !activeSources.any((s) => s.id == state.selectedTargetSourceId))) {
      final fallbackTarget = activeSources.firstWhere(
        (s) => s.id != state.selectedSourceId,
      );
      state = state.copyWith(selectedTargetSourceId: fallbackTarget.id);
    }
  }

  void ensureDefaultCategory(List<Category> categories) {
    if (state.kind == TransactionKind.transfer || categories.isEmpty) return;

    final stillValid = state.selectedCategoryId != null &&
        categories.any((c) => c.id == state.selectedCategoryId);
    if (!stillValid) {
      state = state.copyWith(selectedCategoryId: categories.first.id);
    }
  }

  void setTargetSourceId(int targetSourceId) {
    state = state.copyWith(
      selectedTargetSourceId: targetSourceId,
      clearErrorMessage: true,
    );
  }

  void setCategoryId(int categoryId) {
    state = state.copyWith(
      selectedCategoryId: categoryId,
      clearErrorMessage: true,
    );
  }

  void setDate(DateTime date) {
    state = state.copyWith(
      selectedDate: DateTime(date.year, date.month, date.day),
      clearErrorMessage: true,
    );
  }

  void setNote(String note) {
    state = state.copyWith(note: note);
  }

  void setAdminFee(int fee) {
    state = state.copyWith(adminFee: fee < 0 ? 0 : fee);
  }

  void setReceiptImagePath(String? path) {
    state = state.copyWith(
      receiptImagePath: path,
      clearReceiptImagePath: path == null,
    );
  }

  Future<bool> saveTransaction() async {
    if (state.amount <= 0) {
      state = state.copyWith(errorMessage: 'Nominal harus lebih dari Rp0.');
      return false;
    }
    if (state.selectedSourceId == null) {
      state = state.copyWith(errorMessage: 'Pilih sumber dana terlebih dahulu.');
      return false;
    }
    if (state.kind == TransactionKind.transfer) {
      if (state.selectedTargetSourceId == null) {
        state = state.copyWith(errorMessage: 'Pilih sumber dana tujuan.');
        return false;
      }
      if (state.selectedTargetSourceId == state.selectedSourceId) {
        state = state.copyWith(
          errorMessage: 'Sumber dana asal dan tujuan tidak boleh sama.',
        );
        return false;
      }
    } else if (state.selectedCategoryId == null) {
      state = state.copyWith(errorMessage: 'Pilih kategori transaksi.');
      return false;
    }

    state = state.copyWith(isSaving: true, clearErrorMessage: true);

    try {
      final db = ref.read(appDatabaseProvider);
      final trimmedNote = state.note.trim();
      final isTransfer = state.kind == TransactionKind.transfer;

      final mainEntry = TransactionsCompanion.insert(
        date: state.selectedDate,
        amount: state.amount,
        kind: state.kind.toDbString(),
        sourceId: state.selectedSourceId!,
        targetSourceId: Value(isTransfer ? state.selectedTargetSourceId : null),
        categoryId: Value(isTransfer ? null : state.selectedCategoryId),
        note: Value(trimmedNote.isEmpty ? null : trimmedNote),
        receiptImagePath: Value(state.receiptImagePath),
      );

      TransactionsCompanion? adminFeeEntry;
      int? adminCategoryId;

      if (isTransfer && state.adminFee > 0) {
        final adminCategory = await db.categoryDao.findByNameAndKind(
          'Biaya Admin',
          'expense',
        );
        adminCategoryId = adminCategory?.id;
        adminFeeEntry = TransactionsCompanion.insert(
          date: state.selectedDate,
          amount: state.adminFee,
          kind: TransactionKind.expense.toDbString(),
          sourceId: state.selectedSourceId!,
          categoryId: Value(adminCategoryId),
          note: const Value('Biaya admin transfer'),
        );
      }

      await db.transactionDao.saveTransactionWithCategoryUsage(
        entry: mainEntry,
        categoryIdToIncrement: isTransfer ? null : state.selectedCategoryId,
        optionalAdminFeeEntry: adminFeeEntry,
        adminFeeCategoryId: adminCategoryId,
      );

      _rememberedSourceId = state.selectedSourceId;
      ref.invalidate(lastUsedSourceIdProvider);

      final now = DateTime.now();
      state = TransactionInputState(
        amount: 0,
        kind: state.kind,
        selectedSourceId: state.selectedSourceId,
        selectedTargetSourceId: state.selectedTargetSourceId,
        selectedCategoryId: state.selectedCategoryId,
        selectedDate: DateTime(now.year, now.month, now.day),
        note: '',
        adminFee: 0,
        receiptImagePath: null,
        isSaving: false,
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isSaving: false,
        errorMessage: 'Gagal menyimpan transaksi: $e',
      );
      return false;
    }
  }
}

final transactionInputProvider =
    NotifierProvider<TransactionInputNotifier, TransactionInputState>(
  TransactionInputNotifier.new,
);
