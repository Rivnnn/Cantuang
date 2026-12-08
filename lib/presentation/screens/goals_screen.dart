import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:catat_uang/core/utils/rupiah_formatter.dart';
import 'package:catat_uang/domain/entities/budget_models.dart';
import 'package:catat_uang/domain/entities/goal_entity.dart';
import 'package:catat_uang/presentation/providers/goal_budget_provider.dart';
import 'package:catat_uang/presentation/widgets/budget_config_sheet.dart';
import 'package:catat_uang/presentation/widgets/goal_allocate_dialog.dart';
import 'package:catat_uang/presentation/widgets/goal_form_sheet.dart';
import 'package:catat_uang/presentation/widgets/top_toast_notification.dart';

class GoalsScreen extends ConsumerWidget {
  const GoalsScreen({super.key});

  Future<void> _openBudgetConfig(
    BuildContext context,
    GoalBudgetOverview overview,
  ) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => BudgetConfigSheet(
        month: overview.month,
        bundle: overview.planBundle,
      ),
    );
    if (saved == true && context.mounted) {
      TopToast.showSuccess(context, 'Rencana anggaran diperbarui');
    }
  }

  Future<void> _openGoalForm(
    BuildContext context, {
    GoalEntity? existing,
  }) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => GoalFormSheet(existingGoal: existing),
    );
    if (saved == true && context.mounted) {
      TopToast.showSuccess(
        context,
        existing == null
            ? 'Tujuan tabungan ditambahkan'
            : 'Tujuan tabungan diperbarui',
      );
    }
  }

  Future<void> _confirmDeleteGoal(
    BuildContext context,
    WidgetRef ref,
    GoalEntity goal,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Hapus Tujuan Tabungan?'),
        content: Text(
          'Tujuan "${goal.name}" akan dihapus permanen dari daftar target. Riwayat pemotongan saldo di dompet tetap tersimpan di Riwayat.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(goalBudgetActionsProvider).deleteGoal(goal.id);
      if (context.mounted) {
        TopToast.showDelete(context, 'Tujuan "${goal.name}" telah dihapus');
      }
    }
  }

  Future<void> _openAllocateDialog(
    BuildContext context,
    GoalMonthlyPlan plan,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => GoalAllocateDialog(
        goal: plan.goal,
        suggestedMonthly: plan.monthlyNeeded,
      ),
    );
    if (ok == true && context.mounted) {
      TopToast.showSuccess(
        context,
        'Alokasi ke ${plan.goal.name} berhasil dicatat',
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overviewAsync = ref.watch(goalBudgetOverviewProvider);
    final colorScheme = Theme.of(context).colorScheme;

    return overviewAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) =>
          Center(child: Text('Gagal memuat tujuan & anggaran: $err')),
      data: (overview) {
        final feasibility = overview.feasibility;
        final monthLabel = DateFormat('MMMM yyyy').format(overview.month);

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            // Bagian 1: Anggaran Bulanan 50/30/20 & Peringatan 80%
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Anggaran $monthLabel',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            Text(
                              'Pemasukan acuan: ${RupiahFormatter.format(overview.planBundle.plan.incomeReference)}',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                            ),
                          ],
                        ),
                        FilledButton.tonalIcon(
                          onPressed: () =>
                              _openBudgetConfig(context, overview),
                          icon: const Icon(Icons.tune, size: 18),
                          label: const Text('Atur'),
                        ),
                      ],
                    ),
                    const Divider(height: 20),
                    if (overview.planBundle.plan.incomeReference == 0)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          'Atur pemasukan acuan bulanan Anda untuk mengaktifkan pembagian pos 50/30/20 dan persentase target tabungan.',
                          style: TextStyle(
                            fontSize: 13,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ...overview.budgetGroups.map((pos) {
                      final barColor = pos.isOverBudget
                          ? colorScheme.error
                          : pos.isWarning80
                              ? Colors.orange.shade700
                              : colorScheme.primary;

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment:
                                  MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  '${pos.label} (${pos.percent}%)',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  '${RupiahFormatter.format(pos.spentAmount)} / ${RupiahFormatter.format(pos.allocatedAmount)}',
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                minHeight: 8,
                                value:
                                    (pos.usagePercent.clamp(0, 100)) / 100,
                                color: barColor,
                                backgroundColor:
                                    colorScheme.surfaceContainerHighest,
                              ),
                            ),
                            if (pos.isWarning80) ...[
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Icon(
                                    Icons.warning_amber_rounded,
                                    size: 16,
                                    color: barColor,
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      pos.isOverBudget
                                          ? 'Melebihi anggaran (${pos.usagePercent}%)!'
                                          : 'Peringatan: pemakaian pos ${pos.label} sudah mencapai ${pos.usagePercent}% (>= 80%).',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: barColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),

            // Bagian 2: Peringatan Kelayakan Tabungan
            if (!feasibility.isFeasible &&
                feasibility.warningMessage != null) ...[
              const SizedBox(height: 12),
              Card(
                color: colorScheme.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.error_outline,
                            color: colorScheme.onErrorContainer,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Peringatan Kelayakan Tabungan',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: colorScheme.onErrorContainer,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        feasibility.warningMessage!,
                        style: TextStyle(
                          fontSize: 13,
                          color: colorScheme.onErrorContainer,
                        ),
                      ),
                      if (feasibility.suggestions.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(
                          'Opsi Penyesuaian yang Disarankan:',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: colorScheme.onErrorContainer,
                          ),
                        ),
                        const SizedBox(height: 4),
                        ...feasibility.suggestions.map(
                          (opt) => Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              '• ${opt.title}: ${opt.description}',
                              style: TextStyle(
                                fontSize: 12,
                                color: colorScheme.onErrorContainer,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],

            const SizedBox(height: 16),

            // Bagian 3: Header & Daftar Tujuan Tabungan
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Tujuan Tabungan (${feasibility.prioritizedPlans.length})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: () => _openGoalForm(context),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Tujuan'),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    'Total: ${RupiahFormatter.format(feasibility.totalMonthlySavingsNeeded)}/bln',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            if (feasibility.prioritizedPlans.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      const Text(
                        'Belum ada tujuan tabungan. Buat target Dana Darurat atau impian Anda.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: () => _openGoalForm(context),
                        icon: const Icon(Icons.add),
                        label: const Text('Buat Tujuan Pertama'),
                      ),
                    ],
                  ),
                ),
              )
            else
              ...feasibility.prioritizedPlans.map((plan) {
                final goal = plan.goal;
                final statusLabel = switch (plan.status) {
                  GoalProgressStatus.tercapai => 'Tercapai',
                  GoalProgressStatus.onTrack => 'On Track',
                  GoalProgressStatus.tertinggal => 'Tertinggal',
                };
                final statusColor = switch (plan.status) {
                  GoalProgressStatus.tercapai => colorScheme.primary,
                  GoalProgressStatus.onTrack => colorScheme.primary,
                  GoalProgressStatus.tertinggal => colorScheme.error,
                };

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      if (goal.isEmergencyFund)
                                        Container(
                                          margin:
                                              const EdgeInsets.only(right: 6),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: colorScheme
                                                .tertiaryContainer,
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            'Dana Darurat',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              color: colorScheme
                                                  .onTertiaryContainer,
                                            ),
                                          ),
                                        ),
                                      Expanded(
                                        child: Text(
                                          goal.name,
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium
                                              ?.copyWith(
                                                fontWeight: FontWeight.bold,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Tenggat: ${DateFormat('dd MMM yyyy').format(goal.deadline)} (${plan.remainingMonths} bln)',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                          color: colorScheme.onSurfaceVariant,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: statusColor.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                statusLabel,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: statusColor,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Ubah Tujuan',
                              icon: const Icon(Icons.edit_outlined, size: 20),
                              onPressed: () =>
                                  _openGoalForm(context, existing: goal),
                            ),
                            IconButton(
                              tooltip: 'Hapus Tujuan',
                              icon: Icon(
                                Icons.delete_outline,
                                size: 20,
                                color: colorScheme.error,
                              ),
                              onPressed: () =>
                                  _confirmDeleteGoal(context, ref, goal),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${RupiahFormatter.format(goal.collectedAmount)} / ${RupiahFormatter.format(goal.targetAmount)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              '${goal.progressPercent}%',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: statusColor,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            minHeight: 8,
                            value: (goal.progressPercent.clamp(0, 100)) / 100,
                            color: statusColor,
                            backgroundColor:
                                colorScheme.surfaceContainerHighest,
                          ),
                        ),
                        const Divider(height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Kebutuhan: ${RupiahFormatter.format(plan.monthlyNeeded)}/bln',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                    ),
                                  ),
                                  Text(
                                    'Porsi pemasukan: ${plan.incomePercent}%',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (!goal.isCompleted)
                              FilledButton.tonalIcon(
                                onPressed: () =>
                                    _openAllocateDialog(context, plan),
                                icon: const Icon(Icons.add, size: 18),
                                label: const Text('Tabung'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
        );
      },
    );
  }
}
