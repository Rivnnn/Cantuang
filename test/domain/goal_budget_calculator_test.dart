import 'package:flutter_test/flutter_test.dart';
import 'package:catat_uang/domain/entities/budget_models.dart';
import 'package:catat_uang/domain/entities/goal_entity.dart';
import 'package:catat_uang/domain/services/goal_budget_calculator.dart';

void main() {
  const calculator = GoalBudgetCalculator();

  group('GoalBudgetCalculator - Aturan Bisnis #7, #8, #9, #10', () {
    test(
      'Kasus 1 (Contoh Wajib): target Rp12.000.000, terkumpul Rp2.000.000, 8 bulan, pemasukan Rp5.000.000 -> Rp1.250.000/bulan & 25%',
          () {
        final hariIni = DateTime(2026, 11, 25);
        final tenggat = DateTime(2027, 7, 25); // 8 bulan ke depan

        final kebutuhan = calculator.kebutuhanTabunganBulanan(
          target: 12000000,
          terkumpul: 2000000,
          tenggat: tenggat,
          hariIni: hariIni,
        );

        final persen = calculator.persenDariPemasukan(
          kebutuhan: kebutuhan,
          pemasukanAcuan: 5000000,
        );

        expect(kebutuhan, 1250000);
        expect(persen, 25);
      },
    );

    test(
      'Kasus 2: pembulatan ke atas ke Rupiah terdekat saat hasil bagi tidak bulat',
          () {
        final hariIni = DateTime(2026, 11, 1);
        final tenggat = DateTime(2027, 2, 1); // 3 bulan

        // 1.000.000 / 3 = 333.333,33... -> dibulatkan ke atas menjadi 333.334
        final kebutuhan = calculator.kebutuhanTabunganBulanan(
          target: 1000000,
          terkumpul: 0,
          tenggat: tenggat,
          hariIni: hariIni,
        );

        expect(kebutuhan, 333334);
      },
    );

    test(
      'Kasus 3: tenggat sudah lewat atau kurang dari 1 bulan menggunakan sisa bulan minimal 1',
          () {
        final hariIni = DateTime(2026, 11, 25);
        final tenggatLewat = DateTime(2026, 9, 10); // sudah lewat 2 bulan
        final tenggatBulanIni = DateTime(2026, 11, 30); // bulan yang sama

        expect(
          calculator.kebutuhanTabunganBulanan(
            target: 5000000,
            terkumpul: 2000000,
            tenggat: tenggatLewat,
            hariIni: hariIni,
          ),
          3000000,
        );

        expect(
          calculator.kebutuhanTabunganBulanan(
            target: 5000000,
            terkumpul: 2000000,
            tenggat: tenggatBulanIni,
            hariIni: hariIni,
          ),
          3000000,
        );
      },
    );

    test(
      'Kasus 4: target sudah tercapai atau terlampaui mengembalikan 0',
          () {
        final hariIni = DateTime(2026, 11, 25);
        final tenggat = DateTime(2027, 5, 25);

        // Tepat tercapai
        expect(
          calculator.kebutuhanTabunganBulanan(
            target: 10000000,
            terkumpul: 10000000,
            tenggat: tenggat,
            hariIni: hariIni,
          ),
          0,
        );

        // Terlampaui
        expect(
          calculator.kebutuhanTabunganBulanan(
            target: 10000000,
            terkumpul: 11500000,
            tenggat: tenggat,
            hariIni: hariIni,
          ),
          0,
        );
      },
    );

    test(
      'Kasus 5: pemasukan nol tidak menyebabkan error dan mengembalikan 0 persen',
          () {
        final persen = calculator.persenDariPemasukan(
          kebutuhan: 1250000,
          pemasukanAcuan: 0,
        );
        expect(persen, 0);

        final hariIni = DateTime(2026, 11, 25);
        final result = calculator.cekKelayakan(
          daftarTujuan: [
            GoalEntity(
              id: 1,
              name: 'Dana Darurat',
              targetAmount: 10000000,
              collectedAmount: 0,
              deadline: DateTime(2027, 9, 25),
              isEmergencyFund: true,
              createdAt: hariIni,
            ),
          ],
          pemasukanAcuan: 0,
          persenKebutuhan: 50,
          hariIni: hariIni,
        );

        expect(result.isFeasible, isFalse);
        expect(result.warningMessage, isNotNull);
        expect(result.suggestions.length, 3);
      },
    );

    test(
      'Kasus 6: urutan prioritas menempatkan dana darurat pertama, lalu tenggat terdekat',
          () {
        final created = DateTime(2026, 11, 1);
        final tujuanLiburan = GoalEntity(
          id: 1,
          name: 'Liburan Bali',
          targetAmount: 5000000,
          deadline: DateTime(2027, 2, 1), // 3 bulan (non-darurat)
          isEmergencyFund: false,
          createdAt: created,
        );
        final tujuanDaruratJauh = GoalEntity(
          id: 2,
          name: 'Dana Darurat 6 Bulan',
          targetAmount: 30000000,
          deadline: DateTime(2027, 11, 1), // 12 bulan (darurat)
          isEmergencyFund: true,
          createdAt: created,
        );
        final tujuanLaptop = GoalEntity(
          id: 3,
          name: 'Laptop Kerja',
          targetAmount: 15000000,
          deadline: DateTime(2027, 5, 1), // 6 bulan (non-darurat)
          isEmergencyFund: false,
          createdAt: created,
        );
        final tujuanDaruratDekat = GoalEntity(
          id: 4,
          name: 'Dana Darurat Awal',
          targetAmount: 10000000,
          deadline: DateTime(2027, 4, 1), // 5 bulan (darurat)
          isEmergencyFund: true,
          createdAt: created,
        );

        final terurut = calculator.urutkanPrioritasTujuan([
          tujuanLiburan,
          tujuanDaruratJauh,
          tujuanLaptop,
          tujuanDaruratDekat,
        ]);

        expect(terurut.map((g) => g.id).toList(), [4, 2, 1, 3]);
      },
    );

    test(
      'Kasus 7: cekKelayakan mengembalikan status layak jika total kebutuhan <= sisa setelah pos Kebutuhan',
          () {
        final hariIni = DateTime(2026, 11, 25);
        final result = calculator.cekKelayakan(
          daftarTujuan: [
            GoalEntity(
              id: 1,
              name: 'Dana Darurat',
              targetAmount: 12000000,
              collectedAmount: 2000000,
              deadline: DateTime(2027, 7, 25), // 8 bulan -> 1.250.000/bln
              isEmergencyFund: true,
              createdAt: hariIni,
            ),
          ],
          pemasukanAcuan: 5000000,
          persenKebutuhan: 50, // pos Kebutuhan = 2.500.000, sisa = 2.500.000
          hariIni: hariIni,
        );

        expect(result.isFeasible, isTrue);
        expect(result.totalMonthlySavingsNeeded, 1250000);
        expect(result.remainingAfterNeeds, 2500000);
        expect(result.deficitAmount, 0);
        expect(result.warningMessage, isNull);
        expect(result.suggestions, isEmpty);
      },
    );

    test(
      'Kasus 8: cekKelayakan menampilkan peringatan & 3 opsi saran jika melebihi sisa setelah pos Kebutuhan',
          () {
        final hariIni = DateTime(2026, 11, 25);
        final result = calculator.cekKelayakan(
          daftarTujuan: [
            GoalEntity(
              id: 1,
              name: 'Dana Darurat',
              targetAmount: 10000000,
              collectedAmount: 0,
              deadline: DateTime(2027, 4, 25), // 5 bulan -> 2.000.000/bln
              isEmergencyFund: true,
              createdAt: hariIni,
            ),
            GoalEntity(
              id: 2,
              name: 'Beli Motor',
              targetAmount: 9000000,
              collectedAmount: 0,
              deadline: DateTime(2027, 5, 25), // 6 bulan -> 1.500.000/bln
              isEmergencyFund: false,
              createdAt: hariIni,
            ),
          ],
          pemasukanAcuan: 5000000,
          persenKebutuhan: 60, // Kebutuhan = 3.000.000, sisa = 2.000.000
          hariIni: hariIni,
        );

        // Total kebutuhan tabungan = 3.500.000 vs sisa = 2.000.000 (defisit 1.500.000)
        expect(result.isFeasible, isFalse);
        expect(result.totalMonthlySavingsNeeded, 3500000);
        expect(result.remainingAfterNeeds, 2000000);
        expect(result.deficitAmount, 1500000);
        expect(result.warningMessage, isNotNull);

        final optionTypes = result.suggestions.map((s) => s.type).toSet();
        expect(
          optionTypes,
          containsAll(<FeasibilityOptionType>[
            FeasibilityOptionType.extendDeadline,
            FeasibilityOptionType.lowerTarget,
            FeasibilityOptionType.reduceWants,
          ]),
        );
      },
    );

    test(
      'Kasus 9: evaluasiStatusTujuan membedakan onTrack, tertinggal, dan tercapai',
          () {
        final created = DateTime(2026, 7, 25);
        final hariIni = DateTime(2026, 11, 25); // 4 bulan berlalu (~50%)
        final deadline = DateTime(2027, 3, 25); // total 8 bulan

        final goalOnTrack = GoalEntity(
          id: 1,
          name: 'Dana Darurat',
          targetAmount: 8000000,
          collectedAmount: 4500000, // 56.25% >= 50%
          deadline: deadline,
          isEmergencyFund: true,
          createdAt: created,
        );

        final goalBehind = GoalEntity(
          id: 2,
          name: 'Laptop',
          targetAmount: 8000000,
          collectedAmount: 2000000, // 25% < 50%
          deadline: deadline,
          isEmergencyFund: false,
          createdAt: created,
        );

        final goalDone = GoalEntity(
          id: 3,
          name: 'HP Baru',
          targetAmount: 8000000,
          collectedAmount: 8000000,
          deadline: deadline,
          isEmergencyFund: false,
          createdAt: created,
        );

        expect(
          calculator.evaluasiStatusTujuan(goal: goalOnTrack, hariIni: hariIni),
          GoalProgressStatus.onTrack,
        );
        expect(
          calculator.evaluasiStatusTujuan(goal: goalBehind, hariIni: hariIni),
          GoalProgressStatus.tertinggal,
        );
        expect(
          calculator.evaluasiStatusTujuan(goal: goalDone, hariIni: hariIni),
          GoalProgressStatus.tercapai,
        );
      },
    );
  });
}