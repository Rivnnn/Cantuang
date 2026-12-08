import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:catat_uang/core/utils/rupiah_formatter.dart';
import 'package:catat_uang/data/database/app_database.dart';
import 'package:catat_uang/presentation/providers/funding_source_provider.dart';
import 'package:catat_uang/presentation/widgets/funding_source_form_sheet.dart';
import 'package:catat_uang/presentation/widgets/reconcile_balance_dialog.dart';
import 'package:catat_uang/presentation/widgets/top_toast_notification.dart';
import 'package:catat_uang/presentation/widgets/transfer_dialog_sheet.dart';
import 'package:catat_uang/presentation/widgets/update_balance_snapshot_dialog.dart';

class SourcesScreen extends ConsumerWidget {
  const SourcesScreen({super.key});

  IconData _typeIcon(String type) {
    switch (type) {
      case 'bank':
        return Icons.account_balance;
      case 'ewallet':
        return Icons.account_balance_wallet;
      case 'tunai':
        return Icons.payments_outlined;
      default:
        return Icons.savings_outlined;
    }
  }

  String _typeLabel(String type) {
    switch (type) {
      case 'bank':
        return 'Bank';
      case 'ewallet':
        return 'E-Wallet';
      case 'tunai':
        return 'Tunai';
      default:
        return 'Lainnya';
    }
  }

  Future<void> _openFormSheet(
    BuildContext context, {
    FundingSource? existing,
  }) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => FundingSourceFormSheet(existingSource: existing),
    );
    if (saved == true && context.mounted) {
      TopToast.showSuccess(
        context,
        existing == null
            ? 'Sumber dana ditambahkan'
            : 'Sumber dana diperbarui',
      );
    }
  }

  Future<void> _openUpdateSnapshotDialog(
    BuildContext context,
    FundingSource source,
    int currentBalance,
  ) async {
    final updated = await showDialog<bool>(
      context: context,
      builder: (_) => UpdateBalanceSnapshotDialog(
        source: source,
        currentBalance: currentBalance,
      ),
    );
    if (updated == true && context.mounted) {
      TopToast.showSuccess(context, 'Saldo ${source.name} diperbarui');
    }
  }

  Future<void> _openReconcileDialog(
    BuildContext context,
    FundingSource source,
    int recordedBalance,
  ) async {
    final diff = await showDialog<int?>(
      context: context,
      builder: (_) => ReconcileBalanceDialog(
        source: source,
        recordedBalance: recordedBalance,
      ),
    );
    if (diff != null && context.mounted) {
      final msg = diff == 0
          ? 'Saldo ${source.name} sudah sesuai'
          : 'Rekonsiliasi ${source.name} dicatat (${diff > 0 ? '+' : '-'}${RupiahFormatter.format(diff.abs())})';
      TopToast.showSuccess(context, msg);
    }
  }

  Future<void> _openTransferSheet(
    BuildContext context,
    WalletSummary summary, {
    int? initialSourceId,
  }) async {
    if (summary.activeSources.length < 2) {
      TopToast.showError(
        context,
        'Minimal diperlukan 2 sumber dana aktif untuk transfer.',
      );
      return;
    }

    final transferred = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => TransferDialogSheet(
        activeSources: summary.activeSources,
        balances: summary.balancesBySourceId,
        initialSourceId: initialSourceId,
      ),
    );

    if (transferred == true && context.mounted) {
      TopToast.showSuccess(context, 'Transfer berhasil dicatat');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summaryAsync = ref.watch(walletSummaryProvider);
    final colorScheme = Theme.of(context).colorScheme;

    return summaryAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(child: Text('Gagal memuat sumber dana: $err')),
      data: (summary) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            // Kartu Total Uang & Tombol Transfer Cepat
            Card(
              color: colorScheme.primaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Total Uang Aktif',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color: colorScheme.onPrimaryContainer,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      RupiahFormatter.format(summary.totalMoney),
                      style: Theme.of(context)
                          .textTheme
                          .headlineMedium
                          ?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: colorScheme.onPrimaryContainer,
                          ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        FilledButton.icon(
                          onPressed: summary.activeSources.length >= 2
                              ? () => _openTransferSheet(context, summary)
                              : null,
                          icon: const Icon(Icons.swap_horiz, size: 18),
                          label: const Text('Transfer'),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: () => _openFormSheet(context),
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('Tambah'),
                        ),
                      ],
                    ),
                    if (summary.activeSources.length < 2) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Butuh minimal 2 sumber dana aktif untuk fitur transfer',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: colorScheme.onPrimaryContainer
                              .withValues(alpha: 0.8),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Daftar Sumber Dana Aktif
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Sumber Dana Aktif (${summary.activeSources.length})',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                TextButton.icon(
                  onPressed: () => _openFormSheet(context),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Tambah'),
                ),
              ],
            ),
            const SizedBox(height: 8),

            if (summary.activeSources.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      const Text(
                        'Belum ada sumber dana aktif. Mulai dari menambah dompet atau rekening Anda.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: () => _openFormSheet(context),
                        icon: const Icon(Icons.add),
                        label: const Text('Tambah Sumber Dana Pertama'),
                      ),
                    ],
                  ),
                ),
              )
            else
              ...summary.activeSources.map((source) {
                final balance = summary.balanceOf(source.id);
                final isMonitor = source.mode == 'pantau';

                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: colorScheme.secondaryContainer,
                              child: Icon(
                                _typeIcon(source.type),
                                color: colorScheme.onSecondaryContainer,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    source.name,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(
                                          fontWeight: FontWeight.bold,
                                        ),
                                  ),
                                  const SizedBox(height: 2),
                                  Row(
                                    children: [
                                      Text(
                                        _typeLabel(source.type),
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              color: colorScheme
                                                  .onSurfaceVariant,
                                            ),
                                      ),
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isMonitor
                                              ? colorScheme.tertiaryContainer
                                              : colorScheme
                                                  .surfaceContainerHighest,
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          isMonitor
                                              ? 'Mode Pantau'
                                              : 'Mode Detail',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: isMonitor
                                                ? colorScheme
                                                    .onTertiaryContainer
                                                : colorScheme
                                                    .onSurfaceVariant,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Ubah Sumber Dana',
                              icon: const Icon(Icons.edit_outlined),
                              onPressed: () =>
                                  _openFormSheet(context, existing: source),
                            ),
                          ],
                        ),
                        const Divider(height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Saldo Saat Ini',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          color: colorScheme.onSurfaceVariant,
                                        ),
                                  ),
                                  Text(
                                    RupiahFormatter.format(balance),
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleLarge
                                        ?.copyWith(
                                          fontWeight: FontWeight.bold,
                                          color: balance < 0
                                              ? colorScheme.error
                                              : colorScheme.onSurface,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                            if (isMonitor)
                              FilledButton.tonalIcon(
                                onPressed: () => _openUpdateSnapshotDialog(
                                  context,
                                  source,
                                  balance,
                                ),
                                icon: const Icon(Icons.refresh, size: 18),
                                label: const Text('Perbarui saldo'),
                              )
                            else
                              Wrap(
                                spacing: 6,
                                children: [
                                  OutlinedButton.icon(
                                    onPressed: () => _openReconcileDialog(
                                      context,
                                      source,
                                      balance,
                                    ),
                                    icon: const Icon(
                                      Icons.fact_check_outlined,
                                      size: 16,
                                    ),
                                    label: const Text('Rekonsiliasi'),
                                  ),
                                  if (summary.activeSources.length >= 2)
                                    IconButton.filledTonal(
                                      tooltip: 'Transfer dari ${source.name}',
                                      onPressed: () => _openTransferSheet(
                                        context,
                                        summary,
                                        initialSourceId: source.id,
                                      ),
                                      icon: const Icon(
                                        Icons.swap_horiz,
                                        size: 20,
                                      ),
                                    ),
                                ],
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }),

            // Daftar Sumber Dana Nonaktif (jika ada)
            if (summary.inactiveSources.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                'Sumber Dana Nonaktif (${summary.inactiveSources.length})',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 8),
              ...summary.inactiveSources.map((source) {
                final balance = summary.balanceOf(source.id);
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  color: colorScheme.surfaceContainerLow,
                  child: ListTile(
                    leading: Icon(
                      _typeIcon(source.type),
                      color: colorScheme.onSurfaceVariant,
                    ),
                    title: Text(
                      source.name,
                      style: TextStyle(color: colorScheme.onSurfaceVariant),
                    ),
                    subtitle: Text(
                      '${_typeLabel(source.type)} • Nonaktif • Saldo: ${RupiahFormatter.format(balance)}',
                    ),
                    trailing: TextButton(
                      onPressed: () => ref
                          .read(fundingSourceActionsProvider)
                          .toggleSourceActive(source.id, true),
                      child: const Text('Aktifkan'),
                    ),
                    onTap: () => _openFormSheet(context, existing: source),
                  ),
                );
              }),
            ],
          ],
        );
      },
    );
  }
}
