import 'package:catat_uang/core/utils/rupiah_formatter.dart';
import 'package:catat_uang/domain/entities/budget_models.dart';
import 'package:catat_uang/domain/entities/goal_entity.dart';

class GoalBudgetCalculator {
  const GoalBudgetCalculator();

  /// Menghitung sisa bulan kalender antara [hariIni] dan [tenggat].
  /// Sesuai Aturan Bisnis #7 PRD: sisa bulan minimal bernilai 1.
  int hitungSisaBulan({
    required DateTime tenggat,
    required DateTime hariIni,
  }) {
    final monthDiff =
        (tenggat.year - hariIni.year) * 12 + (tenggat.month - hariIni.month);
    return monthDiff < 1 ? 1 : monthDiff;
  }

  /// Aturan Bisnis #7:
  /// Kebutuhan tabungan per bulan = (target - terkumpul) / sisa bulan sampai tenggat,
  /// dibulatkan ke atas ke Rupiah terdekat. Sisa bulan minimal 1.
  /// Mengembalikan 0 jika target sudah tercapai atau terlampaui.
  int kebutuhanTabunganBulanan({
    required int target,
    required int terkumpul,
    required DateTime tenggat,
    required DateTime hariIni,
  }) {
    final sisaTarget = target - terkumpul;
    if (sisaTarget <= 0) {
      return 0;
    }

    final sisaBulan = hitungSisaBulan(
      tenggat: tenggat,
      hariIni: hariIni,
    );

    // Pembagian bulat dengan pembulatan ke atas (ceiling integer division) tanpa double
    return (sisaTarget + sisaBulan - 1) ~/ sisaBulan;
  }

  /// Aturan Bisnis #8:
  /// Persen tabungan sebuah tujuan = (kebutuhan per bulan / pemasukan acuan bulanan) * 100.
  /// Mengembalikan 0 jika pemasukan acuan <= 0 atau kebutuhan <= 0.
  int persenDariPemasukan({
    required int kebutuhan,
    required int pemasukanAcuan,
  }) {
    if (kebutuhan <= 0 || pemasukanAcuan <= 0) {
      return 0;
    }

    // Pembulatan ke bilangan bulat persen terdekat menggunakan integer murni
    return ((kebutuhan * 100) + (pemasukanAcuan ~/ 2)) ~/ pemasukanAcuan;
  }

  /// Aturan Bisnis #10:
  /// Mengurutkan tujuan tabungan dengan prioritas:
  /// 1. Dana darurat (`isEmergencyFund == true`) di urutan paling pertama.
  /// 2. Tenggat terdekat (`deadline` paling awal).
  /// 3. Nilai `priority` terkecil (jika tenggat sama).
  List<GoalEntity> urutkanPrioritasTujuan(List<GoalEntity> daftarTujuan) {
    final sorted = List<GoalEntity>.from(daftarTujuan);
    sorted.sort((a, b) {
      if (a.isEmergencyFund != b.isEmergencyFund) {
        return a.isEmergencyFund ? -1 : 1;
      }
      final deadlineCompare = a.deadline.compareTo(b.deadline);
      if (deadlineCompare != 0) {
        return deadlineCompare;
      }
      final priorityCompare = a.priority.compareTo(b.priority);
      if (priorityCompare != 0) {
        return priorityCompare;
      }
      return a.id.compareTo(b.id);
    });
    return sorted;
  }

  /// Menentukan status pencapaian tujuan: `tercapai`, `onTrack`, atau `tertinggal`.
  GoalProgressStatus evaluasiStatusTujuan({
    required GoalEntity goal,
    required DateTime hariIni,
  }) {
    if (goal.collectedAmount >= goal.targetAmount) {
      return GoalProgressStatus.tercapai;
    }

    final todayDate = DateTime(hariIni.year, hariIni.month, hariIni.day);
    final deadlineDate =
    DateTime(goal.deadline.year, goal.deadline.month, goal.deadline.day);
    final createdDate =
    DateTime(goal.createdAt.year, goal.createdAt.month, goal.createdAt.day);

    if (todayDate.isAfter(deadlineDate)) {
      return GoalProgressStatus.tertinggal;
    }

    final totalDays = deadlineDate.difference(createdDate).inDays;
    final elapsedDays = todayDate.difference(createdDate).inDays;

    if (totalDays <= 0 || elapsedDays <= 0) {
      return GoalProgressStatus.onTrack;
    }

    // Perbandingan proporsi (collected / target >= elapsed / total) memakai BigInt
    // agar bebas dari double dan aman terhadap integer overflow.
    final lhs =
        BigInt.from(goal.collectedAmount) * BigInt.from(totalDays);
    final rhs =
        BigInt.from(goal.targetAmount) * BigInt.from(elapsedDays);

    return lhs >= rhs
        ? GoalProgressStatus.onTrack
        : GoalProgressStatus.tertinggal;
  }

  /// Aturan Bisnis #9 & #10:
  /// Mengevaluasi kelayakan total kebutuhan tabungan bulanan terhadap sisa dana
  /// setelah pos Kebutuhan, mengurutkan prioritas tujuan, serta menghasilkan
  /// peringatan dan 3 opsi saran saat kebutuhan tabungan melebihi kapasitas.
  FeasibilityResult cekKelayakan({
    required List<GoalEntity> daftarTujuan,
    required int pemasukanAcuan,
    required int persenKebutuhan,
    DateTime? hariIni,
  }) {
    final currentDate = hariIni ?? DateTime.now();
    final safeIncome = pemasukanAcuan < 0 ? 0 : pemasukanAcuan;
    final safeNeedsPercent = persenKebutuhan.clamp(0, 100);

    final sortedGoals = urutkanPrioritasTujuan(daftarTujuan);
    final plans = <GoalMonthlyPlan>[];
    int totalNeeded = 0;

    for (final goal in sortedGoals) {
      final monthly = kebutuhanTabunganBulanan(
        target: goal.targetAmount,
        terkumpul: goal.collectedAmount,
        tenggat: goal.deadline,
        hariIni: currentDate,
      );
      final percent = persenDariPemasukan(
        kebutuhan: monthly,
        pemasukanAcuan: safeIncome,
      );
      final remainingMonths = hitungSisaBulan(
        tenggat: goal.deadline,
        hariIni: currentDate,
      );
      final status = evaluasiStatusTujuan(
        goal: goal,
        hariIni: currentDate,
      );

      totalNeeded += monthly;
      plans.add(
        GoalMonthlyPlan(
          goal: goal,
          monthlyNeeded: monthly,
          incomePercent: percent,
          remainingMonths: remainingMonths,
          status: status,
        ),
      );
    }

    final needsAmount = ((safeIncome * safeNeedsPercent) + 50) ~/ 100;
    final rawRemaining = safeIncome - needsAmount;
    final remainingAfterNeeds = rawRemaining > 0 ? rawRemaining : 0;

    if (totalNeeded == 0) {
      return FeasibilityResult(
        isFeasible: true,
        totalMonthlySavingsNeeded: 0,
        needsBudgetAmount: needsAmount,
        remainingAfterNeeds: remainingAfterNeeds,
        deficitAmount: 0,
        prioritizedPlans: plans,
      );
    }

    if (safeIncome == 0) {
      return FeasibilityResult(
        isFeasible: false,
        totalMonthlySavingsNeeded: totalNeeded,
        needsBudgetAmount: 0,
        remainingAfterNeeds: 0,
        deficitAmount: totalNeeded,
        prioritizedPlans: plans,
        warningMessage:
        'Pemasukan acuan bulanan belum diisi (Rp0), sehingga kebutuhan tabungan ${RupiahFormatter.format(totalNeeded)}/bulan belum dapat dialokasikan.',
        suggestions: _buildSuggestions(
          deficit: totalNeeded,
          remainingAfterNeeds: 0,
          totalNeeded: totalNeeded,
        ),
      );
    }

    if (totalNeeded > remainingAfterNeeds) {
      final deficit = totalNeeded - remainingAfterNeeds;
      return FeasibilityResult(
        isFeasible: false,
        totalMonthlySavingsNeeded: totalNeeded,
        needsBudgetAmount: needsAmount,
        remainingAfterNeeds: remainingAfterNeeds,
        deficitAmount: deficit,
        prioritizedPlans: plans,
        warningMessage:
        'Total kebutuhan tabungan (${RupiahFormatter.format(totalNeeded)}/bulan) melebihi sisa pemasukan setelah pos Kebutuhan (${RupiahFormatter.format(remainingAfterNeeds)}/bulan) sebesar ${RupiahFormatter.format(deficit)}.',
        suggestions: _buildSuggestions(
          deficit: deficit,
          remainingAfterNeeds: remainingAfterNeeds,
          totalNeeded: totalNeeded,
        ),
      );
    }

    return FeasibilityResult(
      isFeasible: true,
      totalMonthlySavingsNeeded: totalNeeded,
      needsBudgetAmount: needsAmount,
      remainingAfterNeeds: remainingAfterNeeds,
      deficitAmount: 0,
      prioritizedPlans: plans,
    );
  }

  List<FeasibilitySuggestionOption> _buildSuggestions({
    required int deficit,
    required int remainingAfterNeeds,
    required int totalNeeded,
  }) {
    final deficitFormatted = RupiahFormatter.format(deficit);
    final capacityFormatted = RupiahFormatter.format(remainingAfterNeeds);

    return <FeasibilitySuggestionOption>[
      FeasibilitySuggestionOption(
        type: FeasibilityOptionType.extendDeadline,
        title: 'Perpanjang tenggat',
        description:
        'Mundurkan tanggal target tujuan non-darurat agar cicilan tabungan bulanan turun hingga maksimal $capacityFormatted/bulan.',
      ),
      FeasibilitySuggestionOption(
        type: FeasibilityOptionType.lowerTarget,
        title: 'Turunkan target',
        description:
        'Sesuaikan nominal target tabungan pada tujuan berprioritas lebih rendah untuk mengurangi beban sebesar $deficitFormatted/bulan.',
      ),
      FeasibilitySuggestionOption(
        type: FeasibilityOptionType.reduceWants,
        title: 'Kurangi pos Keinginan',
        description:
        'Alihkan alokasi anggaran dari pos Keinginan ke pos Tabungan minimal sebesar $deficitFormatted/bulan.',
      ),
    ];
  }
}