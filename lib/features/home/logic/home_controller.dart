import 'dart:async';
import 'package:get/get.dart';
import '../../../core/models/payment_model/Voucher.dart';
import '../../Aprovel/providers.dart';

class DepartmentSummary {
  final String name;
  final int count;
  final double totalAmount;

  const DepartmentSummary({
    required this.name,
    required this.count,
    required this.totalAmount,
  });
}

class HomeController extends GetxController {
  // Dashboard Metrics
  var pendingApprovalsCount = 0.obs;
  var rejectedCount = 0.obs;
  var totalAmount = 0.0.obs;
  var isLoadingStats = false.obs;
  var lastUpdated = Rxn<DateTime>();

  final RxList<DepartmentSummary> departmentStats = <DepartmentSummary>[].obs;
  final RxList<Voucher> topPendingVouchers = <Voucher>[].obs;

  @override
  void onInit() {
    super.onInit();
    fetchDashboardStats();
  }

  bool _isRejected(Voucher v) {
    return [
      v.level1,
      v.level2_1,
      v.level2_2,
      v.level2_3,
      v.level3,
      v.level4,
      v.level5,
      v.level6,
      v.level7,
    ].any((l) => (l?.toLowerCase() ?? '').contains('rejected'));
  }

  Future<void> fetchDashboardStats() async {
    if (isLoadingStats.value) return;
    try {
      isLoadingStats.value = true;
      final approvalController = Get.isRegistered<POApprovalController>()
          ? Get.find<POApprovalController>()
          : Get.put(POApprovalController());

      await approvalController.loadUserRole();
      final vouchers = await approvalController.fetchVoucherData(1);

      final pending = vouchers.where((v) => !_isRejected(v)).toList();
      final rejected = vouchers.where(_isRejected).toList();

      pendingApprovalsCount.value = pending.length;
      rejectedCount.value = rejected.length;

      double sum = 0.0;
      final Map<String, List<double>> deptAmounts = {};

      for (final v in pending) {
        final amt = approvalController.parseAmount(v.amount);
        sum += amt;
        final dept = (v.department?.trim().isNotEmpty ?? false)
            ? v.department!.trim()
            : 'General';
        deptAmounts.putIfAbsent(dept, () => []).add(amt);
      }
      totalAmount.value = sum;

      final summaries = deptAmounts.entries
          .map((e) => DepartmentSummary(
                name: e.key,
                count: e.value.length,
                totalAmount: e.value.fold(0.0, (a, b) => a + b),
              ))
          .toList()
        ..sort((a, b) => b.totalAmount.compareTo(a.totalAmount));
      departmentStats.assignAll(summaries);

      final sortedPending = List<Voucher>.from(pending)
        ..sort((a, b) => approvalController
            .parseAmount(b.amount)
            .compareTo(approvalController.parseAmount(a.amount)));
      topPendingVouchers.assignAll(sortedPending.take(3).toList());

      lastUpdated.value = DateTime.now();
    } catch (e) {
      print('Error fetching dashboard stats: $e');
    } finally {
      isLoadingStats.value = false;
    }
  }
}
