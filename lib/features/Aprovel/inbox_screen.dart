import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';

import '../../core/models/payment_model/Voucher.dart';
import '../../core/utils/app_toast.dart';
import '../../core/utils/date_utils.dart';
import '../../core/theme/app_typography.dart';
import '../../routes/app_routes.dart';
import '../Report/po_details_report_provider.dart';
import '../home/logic/home_controller.dart';
import '../shell/main_shell.dart';
import 'po_approval_screen.dart';
import 'providers.dart';

/// Exported alias used by MainShell
class InboxTab extends StatelessWidget {
  const InboxTab({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) => const InboxScreen();
}

class InboxScreen extends StatefulWidget {
  const InboxScreen({Key? key}) : super(key: key);

  @override
  State<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends State<InboxScreen> {
  late final POApprovalController controller;
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    controller = Get.isRegistered<POApprovalController>()
        ? Get.find<POApprovalController>()
        : Get.put(POApprovalController());
    _searchController.addListener(() {
      controller.searchController.text = _searchController.text;
    });
  }

  @override
  void dispose() {
    _searchFocusNode.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusScope.of(context).unfocus(),
      child: Column(
        children: [
          _buildCompactHeader(),
          _buildActiveFilterChips(),
          Expanded(
            child: _PendingList(controller: controller),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
      child: Row(
        children: [
          // Minimal Search Input
          Expanded(
            child: SizedBox(
              height: 38,
              child: TextField(
                controller: _searchController,
                focusNode: _searchFocusNode,
                onTapOutside: (_) => _searchFocusNode.unfocus(),
                style: getAppleStyle(fontSize: 13, color: const Color(0xFF1E293B)),
                decoration: InputDecoration(
                  hintText: 'Search...',
                  hintStyle: getAppleStyle(fontSize: 12.5, color: Colors.grey.shade500),
                  prefixIcon: const Icon(Icons.search, color: Color(0xFFAC945C), size: 18),
                  prefixIconConstraints: const BoxConstraints(minWidth: 32),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? GestureDetector(
                          onTap: () {
                            _searchController.clear();
                            controller.searchController.clear();
                          },
                          child: const Icon(Icons.clear, size: 16, color: Colors.grey),
                        )
                      : null,
                  suffixIconConstraints: const BoxConstraints(minWidth: 30),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: Colors.grey.shade200),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: Colors.grey.shade200),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: Color(0xFFAC945C), width: 1.2),
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),

          // Sort Button
          Obx(() {
            final isCustomSort =
                controller.sortOption.value != InboxSortOption.newestFirst;
            return SizedBox(
              height: 38,
              width: 38,
              child: PopupMenuButton<InboxSortOption>(
                tooltip: 'Sort',
                padding: EdgeInsets.zero,
                initialValue: controller.sortOption.value,
                onSelected: controller.setSortOption,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                itemBuilder: (context) => InboxSortOption.values
                    .map(
                      (opt) => PopupMenuItem<InboxSortOption>(
                        value: opt,
                        child: Row(
                          children: [
                            Icon(
                              controller.sortOption.value == opt
                                  ? Icons.radio_button_checked
                                  : Icons.radio_button_off,
                              size: 16,
                              color: controller.sortOption.value == opt
                                  ? const Color(0xFFAC945C)
                                  : Colors.grey,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              opt.label,
                              style: getAppleStyle(
                                fontSize: 13,
                                fontWeight: controller.sortOption.value == opt
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(),
                child: Container(
                  decoration: BoxDecoration(
                    color: isCustomSort
                        ? const Color(0xFFAC945C).withOpacity(0.15)
                        : Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isCustomSort
                          ? const Color(0xFFAC945C)
                          : Colors.grey.shade200,
                    ),
                  ),
                  child: Icon(
                    Icons.swap_vert_rounded,
                    size: 18,
                    color: isCustomSort
                        ? const Color(0xFFAC945C)
                        : Colors.grey.shade700,
                  ),
                ),
              ),
            );
          }),
          const SizedBox(width: 6),

          // Filter Button with active-count badge
          Obx(() {
            final activeCount = controller.activeFilterCount;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                SizedBox(
                  height: 38,
                  width: 38,
                  child: Material(
                    color: activeCount > 0
                        ? const Color(0xFFAC945C).withOpacity(0.15)
                        : Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: _openFilterSheet,
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: activeCount > 0
                                ? const Color(0xFFAC945C)
                                : Colors.grey.shade200,
                          ),
                        ),
                        child: Icon(
                          Icons.tune_rounded,
                          size: 18,
                          color: activeCount > 0
                              ? const Color(0xFFAC945C)
                              : Colors.grey.shade700,
                        ),
                      ),
                    ),
                  ),
                ),
                if (activeCount > 0)
                  Positioned(
                    right: -4,
                    top: -4,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        color: Color(0xFFAC945C),
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '$activeCount',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
              ],
            );
          }),
          const SizedBox(width: 6),
          SizedBox(
            height: 38,
            width: 38,
            child: Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () =>
                    context.findAncestorStateOfType<MainShellState>()?.logout(),
                child: Tooltip(
                  message: 'Logout',
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: const Icon(
                      Icons.logout_rounded,
                      size: 18,
                      color: Colors.redAccent,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  bool _isRejected(Voucher v) {
    return [
      v.level1, v.level2_1, v.level2_2, v.level2_3,
      v.level3, v.level4, v.level5, v.level6, v.level7,
    ].any((l) => (l?.toLowerCase() ?? '').contains('rejected'));
  }

  Widget _buildActiveFilterChips() {
    return Obx(() {
      final hasSort =
          controller.sortOption.value != InboxSortOption.newestFirst;
      if (controller.activeFilterCount == 0 && !hasSort) {
        return const SizedBox.shrink();
      }
      final chips = <Widget>[];
      if (hasSort) {
        chips.add(_filterChip(
          label: 'Sort: ${controller.sortOption.value.label}',
          onRemove: () =>
              controller.setSortOption(InboxSortOption.newestFirst),
        ));
      }
      if (controller.selectedDepartment.value.isNotEmpty) {
        chips.add(_filterChip(
          label: 'Dept: ${controller.selectedDepartment.value}',
          onRemove: () => controller.setFilters(
            department: '',
            minAmt: controller.minAmount.value,
            maxAmt: controller.maxAmount.value,
            startDate: controller.fromDate.value,
            endDate: controller.toDate.value,
          ),
        ));
      }
      if (controller.minAmount.value != null ||
          controller.maxAmount.value != null) {
        final minStr = controller.minAmount.value != null
            ? '₹${controller.minAmount.value!.toStringAsFixed(0)}'
            : '₹0';
        final maxStr = controller.maxAmount.value != null
            ? '₹${controller.maxAmount.value!.toStringAsFixed(0)}'
            : '∞';
        chips.add(_filterChip(
          label: 'Amt: $minStr – $maxStr',
          onRemove: () => controller.setFilters(
            department: controller.selectedDepartment.value,
            minAmt: null,
            maxAmt: null,
            startDate: controller.fromDate.value,
            endDate: controller.toDate.value,
          ),
        ));
      }
      if (controller.fromDate.value != null || controller.toDate.value != null) {
        final fmt = DateFormat('dd MMM');
        final fromStr = controller.fromDate.value != null
            ? fmt.format(controller.fromDate.value!)
            : '...';
        final toStr = controller.toDate.value != null
            ? fmt.format(controller.toDate.value!)
            : '...';
        chips.add(_filterChip(
          label: 'Date: $fromStr – $toStr',
          onRemove: () => controller.setFilters(
            department: controller.selectedDepartment.value,
            minAmt: controller.minAmount.value,
            maxAmt: controller.maxAmount.value,
            startDate: null,
            endDate: null,
          ),
        ));
      }
      chips.add(
        GestureDetector(
          onTap: controller.clearFilters,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Text(
              'Clear all',
              style: getAppleStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: Colors.red.shade600,
              ),
            ),
          ),
        ),
      );

      return SizedBox(
        height: 36,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          children: chips
              .map((c) => Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Center(child: c),
                  ))
              .toList(),
        ),
      );
    });
  }

  Widget _filterChip({required String label, required VoidCallback onRemove}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFAC945C).withOpacity(0.14),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFAC945C).withOpacity(0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: getAppleStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF7A6340),
            ),
          ),
          const SizedBox(width: 4),
          GestureDetector(
            onTap: onRemove,
            child: const Icon(Icons.close, size: 13, color: Color(0xFF7A6340)),
          ),
        ],
      ),
    );
  }

  Future<void> _openFilterSheet() async {
    _searchFocusNode.unfocus();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _InboxFilterSheet(controller: controller),
    );
  }
}

// ─── Pending List ────────────────────────────────────────────────────────────

class _PendingList extends StatelessWidget {
  final POApprovalController controller;
  const _PendingList({required this.controller});

  bool _isRejected(Voucher v) => [
        v.level1, v.level2_1, v.level2_2, v.level2_3,
        v.level3, v.level4, v.level5, v.level6, v.level7,
      ].any((l) => (l?.toLowerCase() ?? '').contains('rejected'));

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (controller.isInitialLoad.value && controller.filteredData.isEmpty) {
        return _buildShimmer();
      }

      final pending = controller.filteredData
          .where((v) => !_isRejected(v))
          .toList();

      if (pending.isEmpty) {
        return _buildEmptyState(
          icon: Icons.check_circle_outline_rounded,
          color: const Color(0xFF059669),
          title: controller.activeFilterCount > 0
              ? 'No matching vouchers'
              : 'All caught up!',
          subtitle: controller.activeFilterCount > 0
              ? 'Try adjusting or clearing your filters.'
              : 'No pending approvals for you right now.',
        );
      }

      final visiblePending =
          pending.take(controller.displayLimit.value).toList();
      final hasMore = visiblePending.length < pending.length;

      return Stack(
        children: [
          Column(
            children: [
              _buildCompactSelectAllBar(context, pending),
              Expanded(
                child: RefreshIndicator(
                  color: const Color(0xFFAC945C),
                  onRefresh: controller.refreshData,
                  child: ListView.builder(
                    controller: controller.scrollController,
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 110),
                    itemCount: visiblePending.length + 1,
                    itemBuilder: (ctx, i) {
                      if (i >= visiblePending.length) {
                        return _PaginationFooter(
                          shown: visiblePending.length,
                          total: pending.length,
                          hasMore: hasMore,
                          onLoadMore: controller.loadNextPage,
                        );
                      }
                      final voucher = visiblePending[i];
                      final globalIndex =
                          controller.filteredData.indexOf(voucher);
                      return _PendingVoucherCard(
                        voucher: voucher,
                        index: globalIndex,
                        controller: controller,
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
          Positioned(
            right: 18,
            bottom: 84 + MediaQuery.of(context).padding.bottom,
            child: _buildFloatingActionBar(context, pending),
          ),
        ],
      );
    });
  }

  Widget _buildCompactSelectAllBar(BuildContext context, List<Voucher> pending) {
    return Obx(() {
      final selectedCount = controller.selectedItems.length;
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
        child: Row(
          children: [
            GestureDetector(
              onTap: () => controller.toggleSelectAll(),
              behavior: HitTestBehavior.opaque,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: 20,
                    width: 20,
                    child: Checkbox(
                      value: controller.isAllSelected,
                      onChanged: (_) => controller.toggleSelectAll(),
                      activeColor: const Color(0xFFAC945C),
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Select All',
                    style: GoogleFonts.publicSans(
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                        color: const Color(0xFF475569)),
                  ),
                ],
              ),
            ),
            const Spacer(),
            if (selectedCount > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFAC945C).withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$selectedCount selected',
                  style: GoogleFonts.publicSans(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF8E6500)),
                ),
              ),
          ],
        ),
      );
    });
  }

  Widget _buildFloatingActionBar(BuildContext context, List<Voucher> pending) {
    return Obx(() {
      final selected = controller.selectedItems.length;
      if (selected == 0) return const SizedBox.shrink();
      return AnimatedScale(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutBack,
        scale: selected > 0 ? 1.0 : 0.0,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _FloatingIconActionButton(
              tooltip: 'Approve ($selected)',
              icon: Icons.check_rounded,
              color: const Color(0xFF10B981),
              onTap: () => _showActionDialog(context, true, controller),
            ),
            const SizedBox(height: 10),
            _FloatingIconActionButton(
              tooltip: 'Reject ($selected)',
              icon: Icons.close_rounded,
              color: const Color(0xFFEF4444),
              onTap: () => _showActionDialog(context, false, controller),
            ),
          ],
        ),
      );
    });
  }

  Future<void> _showActionDialog(
      BuildContext context, bool isApprove, POApprovalController controller) async {
    final remarksCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(children: [
          Icon(isApprove ? Icons.check_circle_outline : Icons.highlight_off,
              color: isApprove ? const Color(0xFF059669) : Colors.red),
          const SizedBox(width: 10),
          Text(isApprove ? 'Approve Vouchers' : 'Reject Vouchers',
              style: GoogleFonts.publicSans(
                  fontWeight: FontWeight.bold, fontSize: 18)),
        ]),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              isApprove
                  ? 'Approve all selected vouchers? You can add a common note below (optional).'
                  : 'Reject all selected vouchers? You can add a common note below (optional).',
              style: GoogleFonts.publicSans(fontSize: 14),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: remarksCtrl,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: isApprove
                    ? 'Common Note (optional)'
                    : 'Common Rejection Reason (optional)',
                hintText: 'Applied to all selected; leave blank for default',
                helperText: 'Leave empty to send the default status.',
                helperMaxLines: 2,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10)),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(
                    color: isApprove ? const Color(0xFF059669) : Colors.red,
                    width: 1.5,
                  ),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('Cancel',
                  style: GoogleFonts.publicSans(color: Colors.grey[700]))),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor:
                  isApprove ? const Color(0xFF059669) : Colors.red,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            child: Text('Confirm',
                style: GoogleFonts.publicSans(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final selectedVouchers = controller.filteredData
          .where((v) =>
              v.voucherId != null &&
              controller.selectedItems.contains(v.voucherId))
          .toList();

      if (selectedVouchers.isEmpty) return;

      showDialog(
        context: Get.context!,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          content: Row(children: [
            const CircularProgressIndicator(color: Color(0xFFAC945C)),
            const SizedBox(width: 16),
            Text('Processing...', style: GoogleFonts.publicSans()),
          ]),
        ),
      );

      final commonNote = remarksCtrl.text.trim();
      int successCount = 0;
      for (final v in selectedVouchers) {
        final result = await controller.approveVoucherWithResult(
          v,
          isApprove,
          remarks: commonNote.isEmpty ? null : commonNote,
        );
        if (result.status == ApprovalStatus.approved ||
            result.status == ApprovalStatus.pushedToTally ||
            result.status == ApprovalStatus.rejected) {
          successCount++;
        }
      }

      // Refresh other controllers to keep dashboard & history in sync
      if (Get.isRegistered<HomeController>()) {
        Get.find<HomeController>().fetchDashboardStats();
      }
      if (Get.isRegistered<PaymentVoucherController>()) {
        Get.find<PaymentVoucherController>().refreshVouchers();
      }

      Navigator.of(Get.context!).pop();
      if (successCount > 0) {
        final msg =
            '$successCount voucher(s) ${isApprove ? 'approved' : 'rejected'} successfully.';
        if (isApprove) {
          AppToast.success(msg);
        } else {
          AppToast.error(msg);
        }
      }
    }
  }

  Widget _buildShimmer() {
    return Shimmer.fromColors(
      baseColor: Colors.grey.shade200,
      highlightColor: Colors.grey.shade100,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: 6,
        itemBuilder: (_, __) => Container(
          height: 90,
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(
      {required IconData icon,
      required Color color,
      required String title,
      required String subtitle}) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 64, color: color.withOpacity(0.6)),
          const SizedBox(height: 16),
          Text(title,
              style: GoogleFonts.publicSans(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF1E293B))),
          const SizedBox(height: 6),
          Text(subtitle,
              style:
                  GoogleFonts.publicSans(fontSize: 13, color: Colors.grey.shade600),
              textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

// ─── Pending Voucher Card ─────────────────────────────────────────────────────

class _PendingVoucherCard extends StatelessWidget {
  final Voucher voucher;
  final int index;
  final POApprovalController controller;

  const _PendingVoucherCard({
    required this.voucher,
    required this.index,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final isSelected = controller.isVoucherSelected(voucher);
      final amount = controller.parseAmount(voucher.amount);

      return GestureDetector(
        onLongPress: () {
          FocusScope.of(context).unfocus();
          controller.toggleItemSelection(voucher.voucherId ?? '');
        },
        onTap: () {
          FocusScope.of(context).unfocus();
          Get.toNamed(
            AppRoutes.voucherDetails,
            arguments: {
              'voucherId': voucher.voucherId ?? '',
              'voucherAmount': amount,
            },
          );
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: isSelected
                ? const Color(0xFFFEF3C7)
                : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected
                  ? const Color(0xFFAC945C)
                  : Colors.grey.shade200,
              width: isSelected ? 2 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.04),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Checkbox
                GestureDetector(
                  onTap: () =>
                      controller.toggleItemSelection(voucher.voucherId ?? ''),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: isSelected
                          ? const Color(0xFFAC945C)
                          : Colors.white,
                      border: Border.all(
                        color: isSelected
                            ? const Color(0xFFAC945C)
                            : Colors.grey.shade400,
                        width: 2,
                      ),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: isSelected
                        ? const Icon(Icons.check,
                            color: Colors.white, size: 16)
                        : null,
                  ),
                ),
                const SizedBox(width: 14),
                // Content
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Voucher #${voucher.voucherNumber ?? 'N/A'}',
                              style: getAppleStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                                color: const Color(0xFF0F172A),
                              ),
                            ),
                          ),
                          Text(
                            DateUtilsHelper.formatDate(voucher.date ?? ''),
                            style: getAppleStyle(
                              fontSize: 11.5,
                              color: Colors.grey.shade500,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              voucher.ledgerName ?? 'Unknown Payee',
                              style: getAppleStyle(
                                fontSize: 13.5,
                                color: Colors.grey.shade700,
                                fontWeight: FontWeight.w400,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (voucher.department != null &&
                              voucher.department!.trim().isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFAC945C).withOpacity(0.12),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                    color: const Color(0xFFAC945C)
                                        .withOpacity(0.3)),
                              ),
                              child: Text(
                                voucher.department!.trim(),
                                style: getAppleStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF8A6E40),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFFD1FAE5),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '₹${_formatIndian(amount)}',
                              style: GoogleFonts.publicSans(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFF065F46),
                              ),
                            ),
                          ),
                          const Spacer(),
                          const Icon(Icons.chevron_right_rounded,
                              color: Color(0xFFAC945C), size: 20),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }

  String _formatIndian(double amount) {
    final formatter = NumberFormat.currency(
      symbol: '',
      decimalDigits: 0,
      locale: 'en_IN',
    );
    return formatter.format(amount).trim();
  }
}

// ─── Rejected List ────────────────────────────────────────────────────────────

class _RejectedList extends StatelessWidget {
  final POApprovalController controller;
  const _RejectedList({required this.controller});

  bool _isRejected(Voucher v) => [
        v.level1, v.level2_1, v.level2_2, v.level2_3,
        v.level3, v.level4, v.level5, v.level6, v.level7,
      ].any((l) => (l?.toLowerCase() ?? '').contains('rejected'));

  String _getRejectionReason(Voucher v) {
    final levels = [
      v.level1, v.level2_1, v.level2_2, v.level2_3,
      v.level3, v.level4, v.level5, v.level6, v.level7,
    ];
    for (final l in levels) {
      if ((l?.toLowerCase() ?? '').contains('rejected')) {
        // Extract reason if present
        final reasonMatch = RegExp(r'\(Reason: (.+?)\)', caseSensitive: false)
            .firstMatch(l ?? '');
        if (reasonMatch != null) return reasonMatch.group(1) ?? '';
        return l ?? '';
      }
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (controller.isInitialLoad.value && controller.filteredData.isEmpty) {
        return const Center(
            child: CircularProgressIndicator(color: Color(0xFFAC945C)));
      }

      final rejected = controller.filteredData
          .where((v) => _isRejected(v))
          .toList();

      if (rejected.isEmpty) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.thumb_up_outlined,
                  size: 64, color: Colors.grey.shade300),
              const SizedBox(height: 16),
              Text('No rejected vouchers',
                  style: GoogleFonts.publicSans(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF1E293B))),
              const SizedBox(height: 6),
              Text('Vouchers rejected by you will appear here.',
                  style: GoogleFonts.publicSans(
                      fontSize: 13, color: Colors.grey.shade500),
                  textAlign: TextAlign.center),
            ],
          ),
        );
      }

      final visibleRejected =
          rejected.take(controller.displayLimit.value).toList();
      final hasMore = visibleRejected.length < rejected.length;

      return ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        itemCount: visibleRejected.length + 1,
        itemBuilder: (ctx, i) {
          if (i >= visibleRejected.length) {
            return _PaginationFooter(
              shown: visibleRejected.length,
              total: rejected.length,
              hasMore: hasMore,
              onLoadMore: controller.loadNextPage,
            );
          }
          final v = visibleRejected[i];
          final reason = _getRejectionReason(v);
          final amount = controller.parseAmount(v.amount);
          return GestureDetector(
            onTap: () => Get.toNamed(
              AppRoutes.voucherDetails,
              arguments: {
                'voucherId': v.voucherId ?? '',
                'voucherAmount': amount,
              },
            ),
            child: Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.red.shade100),
                boxShadow: [
                  BoxShadow(
                    color: Colors.red.withOpacity(0.04),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.cancel_rounded,
                            color: Colors.red, size: 18),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Voucher #${v.voucherNumber ?? 'N/A'}',
                              style: GoogleFonts.publicSans(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  color: const Color(0xFF0F172A)),
                            ),
                            Text(
                              v.ledgerName ?? 'Unknown Payee',
                              style: GoogleFonts.publicSans(
                                  fontSize: 12,
                                  color: Colors.grey.shade600),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '₹${_formatIndian(amount)}',
                            style: GoogleFonts.publicSans(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: const Color(0xFF0F172A),
                            ),
                          ),
                          Text(
                            DateUtilsHelper.formatDate(v.date ?? ''),
                            style: GoogleFonts.publicSans(
                                fontSize: 11, color: Colors.grey.shade500),
                          ),
                        ],
                      ),
                    ],
                  ),
                  if (reason.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.red.shade100),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.info_outline,
                              color: Colors.red, size: 15),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              reason,
                              style: GoogleFonts.publicSans(
                                fontSize: 12,
                                color: Colors.red.shade800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        'Tap to view details →',
                        style: GoogleFonts.publicSans(
                          fontSize: 11,
                          color: Colors.grey.shade400,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      );
    });
  }

  String _formatIndian(double amount) {
    final formatter =
        NumberFormat.currency(symbol: '', decimalDigits: 0, locale: 'en_IN');
    return formatter.format(amount).trim();
  }
}

// ─── Action Button ─────────────────────────────────────────────────────────────

class _FloatingIconActionButton extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _FloatingIconActionButton({
    required this.tooltip,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Ink(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.18),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Center(
              child: Icon(icon, color: Colors.white, size: 22),
            ),
          ),
        ),
      ),
    );
  }
}

class _PaginationFooter extends StatelessWidget {
  final int shown;
  final int total;
  final bool hasMore;
  final VoidCallback onLoadMore;

  const _PaginationFooter({
    required this.shown,
    required this.total,
    required this.hasMore,
    required this.onLoadMore,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        children: [
          Text(
            'Showing $shown of $total',
            style: getAppleStyle(
              fontSize: 12,
              color: Colors.grey.shade600,
              fontWeight: FontWeight.w500,
            ),
          ),
          if (hasMore) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: onLoadMore,
              icon: const Icon(Icons.expand_more_rounded, size: 18),
              label: const Text('Load More'),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFAC945C),
                side: const BorderSide(color: Color(0xFFAC945C)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _InboxFilterSheet extends StatefulWidget {
  final POApprovalController controller;

  const _InboxFilterSheet({required this.controller});

  @override
  State<_InboxFilterSheet> createState() => _InboxFilterSheetState();
}

class _InboxFilterSheetState extends State<_InboxFilterSheet> {
  late String _department;
  late TextEditingController _minCtrl;
  late TextEditingController _maxCtrl;
  DateTime? _fromDate;
  DateTime? _toDate;

  @override
  void initState() {
    super.initState();
    _department = widget.controller.selectedDepartment.value;
    _minCtrl = TextEditingController(
      text: widget.controller.minAmount.value?.toStringAsFixed(0) ?? '',
    );
    _maxCtrl = TextEditingController(
      text: widget.controller.maxAmount.value?.toStringAsFixed(0) ?? '',
    );
    _fromDate = widget.controller.fromDate.value;
    _toDate = widget.controller.toDate.value;
  }

  @override
  void dispose() {
    _minCtrl.dispose();
    _maxCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDateRange() async {
    final now = DateTime.now();
    final initialRange = (_fromDate != null && _toDate != null)
        ? DateTimeRange(start: _fromDate!, end: _toDate!)
        : DateTimeRange(
            start: now.subtract(const Duration(days: 30)),
            end: now,
          );
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 2),
      initialDateRange: initialRange,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFFAC945C),
              onPrimary: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        _fromDate = picked.start;
        _toDate = picked.end;
      });
    }
  }

  void _setAmountPreset(double? min, double? max) {
    setState(() {
      _minCtrl.text = min?.toStringAsFixed(0) ?? '';
      _maxCtrl.text = max?.toStringAsFixed(0) ?? '';
    });
  }

  void _setDatePreset(int daysBack) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    setState(() {
      _fromDate = today.subtract(Duration(days: daysBack));
      _toDate = today;
    });
  }

  void _apply() {
    final minVal = double.tryParse(_minCtrl.text.trim());
    final maxVal = double.tryParse(_maxCtrl.text.trim());
    widget.controller.setFilters(
      department: _department,
      minAmt: minVal,
      maxAmt: maxVal,
      startDate: _fromDate,
      endDate: _toDate,
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final departments = widget.controller.availableDepartments;
    final dateFmt = DateFormat('dd MMM yyyy');

    return Padding(
      padding: EdgeInsets.fromLTRB(
        18,
        16,
        18,
        18 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Filter Vouchers',
                  style: getAppleStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF0F172A),
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () {
                    setState(() {
                      _department = '';
                      _minCtrl.clear();
                      _maxCtrl.clear();
                      _fromDate = null;
                      _toDate = null;
                    });
                  },
                  child: const Text('Reset'),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Department
            Text(
              'Department',
              style: getAppleStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF334155),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                ChoiceChip(
                  label: const Text('All'),
                  selected: _department.isEmpty,
                  selectedColor: const Color(0xFFAC945C).withOpacity(0.22),
                  onSelected: (_) => setState(() => _department = ''),
                ),
                ...departments.map(
                  (d) => ChoiceChip(
                    label: Text(d),
                    selected: _department == d,
                    selectedColor: const Color(0xFFAC945C).withOpacity(0.22),
                    onSelected: (_) => setState(() {
                      _department = _department == d ? '' : d;
                    }),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Amount Range
            Text(
              'Amount Range (₹)',
              style: getAppleStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF334155),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _minCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Min ₹',
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _maxCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Max ₹',
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                ActionChip(
                  label: const Text('< ₹10K'),
                  onPressed: () => _setAmountPreset(null, 10000),
                ),
                ActionChip(
                  label: const Text('₹10K – ₹1L'),
                  onPressed: () => _setAmountPreset(10000, 100000),
                ),
                ActionChip(
                  label: const Text('₹1L – ₹10L'),
                  onPressed: () => _setAmountPreset(100000, 1000000),
                ),
                ActionChip(
                  label: const Text('> ₹10L'),
                  onPressed: () => _setAmountPreset(1000000, null),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Date Range
            Text(
              'Date Range',
              style: getAppleStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF334155),
              ),
            ),
            const SizedBox(height: 8),
            InkWell(
              onTap: _pickDateRange,
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.grey.shade400),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.date_range_rounded,
                        size: 18, color: Color(0xFFAC945C)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        (_fromDate != null || _toDate != null)
                            ? '${_fromDate != null ? dateFmt.format(_fromDate!) : '...'}  →  ${_toDate != null ? dateFmt.format(_toDate!) : '...'}'
                            : 'Select start & end date',
                        style: getAppleStyle(
                          fontSize: 13,
                          color: (_fromDate != null || _toDate != null)
                              ? const Color(0xFF0F172A)
                              : Colors.grey.shade600,
                        ),
                      ),
                    ),
                    if (_fromDate != null || _toDate != null)
                      GestureDetector(
                        onTap: () => setState(() {
                          _fromDate = null;
                          _toDate = null;
                        }),
                        child: const Icon(Icons.close, size: 16),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                ActionChip(
                  label: const Text('Today'),
                  onPressed: () => _setDatePreset(0),
                ),
                ActionChip(
                  label: const Text('Last 7 Days'),
                  onPressed: () => _setDatePreset(7),
                ),
                ActionChip(
                  label: const Text('Last 30 Days'),
                  onPressed: () => _setDatePreset(30),
                ),
              ],
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton(
                onPressed: _apply,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFAC945C),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Apply Filters',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
