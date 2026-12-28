import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../Aprovel/providers.dart';
import '../logic/home_controller.dart';
import '../../shell/main_shell.dart';
import '../../../core/theme/app_typography.dart';
import '../../../routes/app_routes.dart';

class HomeView extends StatefulWidget {
  const HomeView({Key? key}) : super(key: key);

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  final HomeController controller = Get.isRegistered<HomeController>()
      ? Get.find<HomeController>()
      : Get.put(HomeController());

  String _userName = '';
  String _userRole = '';
  String _userDept = '';

  @override
  void initState() {
    super.initState();
    _loadUserInfo();
  }

  Future<void> _loadUserInfo() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _userName = prefs.getString('userName') ?? '';
      _userRole = prefs.getString('userRole') ?? '';
      _userDept = prefs.getString('userDepartment') ?? '';
    });
    controller.fetchDashboardStats();
  }

  String get _greeting {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  void _switchToInbox({
    String? department,
    double? minAmount,
    DateTime? fromDate,
    DateTime? toDate,
  }) {
    if (Get.isRegistered<POApprovalController>()) {
      final approvalCtrl = Get.find<POApprovalController>();
      if (department != null ||
          minAmount != null ||
          fromDate != null ||
          toDate != null) {
        approvalCtrl.setFilters(
          department: department,
          minAmt: minAmount,
          startDate: fromDate,
          endDate: toDate,
        );
      } else {
        approvalCtrl.clearFilters();
      }
    }
    final shellState = context.findAncestorStateOfType<MainShellState>();
    shellState?.switchTab(1);
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: const Color(0xFFAC945C),
      onRefresh: _loadUserInfo,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildGreetingBanner(),
            const SizedBox(height: 20),
            _buildStatsSection(),
            const SizedBox(height: 16),
            _buildQuickActionsSection(),
            const SizedBox(height: 20),
            _buildDepartmentBreakdown(),
            const SizedBox(height: 20),
            _buildTopPendingSection(),
            const SizedBox(height: 20),
            _buildUrgentBanner(),
            const SizedBox(height: 100),
          ],
        ),
      ),
    );
  }

  // ─── Greeting Banner ──────────────────────────────────────────────────────────

  IconData get _greetingIcon {
    final h = DateTime.now().hour;
    if (h < 12) return Icons.wb_sunny_rounded;
    if (h < 17) return Icons.light_mode_rounded;
    return Icons.nights_stay_rounded;
  }

  Widget _buildGreetingBanner() {
    return Obx(() {
      final pendingCount = controller.pendingApprovalsCount.value;
      final totalAmount = controller.totalAmount.value;
      final isBusy = controller.isLoadingStats.value;

      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
        child: _GreetingDynamicIsland(
          greeting: _greeting,
          userName: _userName.isEmpty ? 'User' : _userName,
          userRole: _userRole,
          userDept: _userDept,
          greetingIcon: _greetingIcon,
          pendingCount: pendingCount,
          totalAmount: totalAmount,
          isBusy: isBusy,
          onInbox: () => _switchToInbox(),
          onSync: () => controller.fetchDashboardStats(),
          onLogout: () {
            context.findAncestorStateOfType<MainShellState>()?.logout();
          },
        ),
      );
    });
  }

  // ─── Stats ─────────────────────────────────────────────────────────────────────

  Widget _buildStatsSection() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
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
                    'Overview',
                    style: getAppleStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF1E293B),
                    ),
                  ),
                  Obx(() {
                    final updated = controller.lastUpdated.value;
                    if (updated == null) return const SizedBox.shrink();
                    return Text(
                      'Updated ${DateFormat('hh:mm a').format(updated)}',
                      style: getAppleStyle(
                        fontSize: 11,
                        color: Colors.grey.shade500,
                      ),
                    );
                  }),
                ],
              ),
              Obx(() => controller.isLoadingStats.value
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Color(0xFFAC945C)))
                  : IconButton(
                      icon: const Icon(Icons.refresh_rounded,
                          color: Color(0xFFAC945C), size: 22),
                      onPressed: controller.fetchDashboardStats,
                      tooltip: 'Refresh',
                    )),
            ],
          ),
          const SizedBox(height: 12),
          Obx(() {
            if (controller.isLoadingStats.value) {
              return _buildShimmerStats();
            }
            return Row(
              children: [
                Expanded(
                  child: _buildStatCard(
                    label: 'Pending Approvals',
                    value: '${controller.pendingApprovalsCount.value}',
                    icon: Icons.pending_actions_rounded,
                    iconColor: const Color(0xFFD97706),
                    bgColor: const Color(0xFFFEF3C7),
                    onTap: _switchToInbox,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildStatCard(
                    label: 'Total Pending (₹)',
                    value: _formatAmount(controller.totalAmount.value),
                    icon: Icons.account_balance_wallet_rounded,
                    iconColor: const Color(0xFF059669),
                    bgColor: const Color(0xFFD1FAE5),
                    onTap: _switchToInbox,
                  ),
                ),
              ],
            );
          }),
        ],
      ),
    );
  }

  Widget _buildStatCard({
    required String label,
    required String value,
    required IconData icon,
    required Color iconColor,
    required Color bgColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
          border: Border.all(color: Colors.grey.shade100),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: iconColor, size: 22),
            ),
            const SizedBox(height: 14),
            Text(
              value,
              style: getAppleStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: getAppleStyle(
                fontSize: 12,
                color: Colors.grey.shade600,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── Quick Actions ────────────────────────────────────────────────────────────

  Widget _buildQuickActionsSection() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _quickFilterChip(
              icon: Icons.inbox_rounded,
              label: 'All Pending',
              onTap: () => _switchToInbox(),
            ),
            const SizedBox(width: 8),
            _quickFilterChip(
              icon: Icons.trending_up_rounded,
              label: 'High Value (> ₹1L)',
              onTap: () => _switchToInbox(minAmount: 100000),
            ),
            const SizedBox(width: 8),
            _quickFilterChip(
              icon: Icons.date_range_rounded,
              label: 'Last 7 Days',
              onTap: () => _switchToInbox(
                fromDate: today.subtract(const Duration(days: 7)),
                toDate: today,
              ),
            ),
            const SizedBox(width: 8),
            _quickFilterChip(
              icon: Icons.history_rounded,
              label: 'History & Rejected',
              onTap: () {
                final shellState =
                    context.findAncestorStateOfType<MainShellState>();
                shellState?.switchTab(2);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _quickFilterChip({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return ActionChip(
      avatar: Icon(icon, size: 16, color: const Color(0xFFAC945C)),
      label: Text(
        label,
        style: getAppleStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: const Color(0xFF1E293B),
        ),
      ),
      backgroundColor: Colors.white,
      side: BorderSide(color: Colors.grey.shade200),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      onPressed: onTap,
    );
  }

  // ─── Department Breakdown ─────────────────────────────────────────────────────

  Widget _buildDepartmentBreakdown() {
    return Obx(() {
      if (controller.departmentStats.isEmpty) {
        return const SizedBox.shrink();
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'Pending by Department',
              style: getAppleStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF1E293B),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 92,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: controller.departmentStats.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final dept = controller.departmentStats[index];
                return GestureDetector(
                  onTap: () => _switchToInbox(
                    department: dept.name == 'General' ? '' : dept.name,
                  ),
                  child: Container(
                    width: 150,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.grey.shade200),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.03),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          dept.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: getAppleStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF475569),
                          ),
                        ),
                        Text(
                          _formatAmount(dept.totalAmount),
                          style: getAppleStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF0F172A),
                          ),
                        ),
                        Text(
                          '${dept.count} voucher${dept.count > 1 ? 's' : ''}',
                          style: getAppleStyle(
                            fontSize: 11,
                            color: const Color(0xFFAC945C),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      );
    });
  }

  // ─── Top Pending Vouchers ─────────────────────────────────────────────────────

  Widget _buildTopPendingSection() {
    return Obx(() {
      if (controller.topPendingVouchers.isEmpty) {
        return const SizedBox.shrink();
      }
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Highest Value Pending',
                  style: getAppleStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF1E293B),
                  ),
                ),
                TextButton(
                  onPressed: () => _switchToInbox(),
                  child: Text(
                    'View All',
                    style: getAppleStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFFAC945C),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ...controller.topPendingVouchers.map((v) {
              final amt = double.tryParse(
                      v.amount?.replaceAll(',', '') ?? '0') ??
                  0.0;
              return GestureDetector(
                onTap: () => Get.toNamed(
                  AppRoutes.voucherDetails,
                  arguments: {
                    'voucherId': v.voucherId ?? '',
                    'voucherAmount': amt,
                  },
                ),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              v.ledgerName ?? 'Unknown Ledger',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: getAppleStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              [
                                if ((v.voucherNumber ?? '').isNotEmpty)
                                  '#${v.voucherNumber}',
                                if ((v.department ?? '').trim().isNotEmpty)
                                  v.department!.trim(),
                              ].join(' · '),
                              style: getAppleStyle(
                                fontSize: 11.5,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        _formatAmount(amt),
                        style: getAppleStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF059669),
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.chevron_right_rounded,
                          size: 18, color: Color(0xFFAC945C)),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      );
    });
  }

  // ─── Urgent Banner ────────────────────────────────────────────────────────────

  Widget _buildUrgentBanner() {
    return Obx(() {
      final pending = controller.pendingApprovalsCount.value;
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: GestureDetector(
          onTap: pending > 0 ? _switchToInbox : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: pending > 0
                  ? const LinearGradient(
                      colors: [Color(0xFFDC2626), Color(0xFFB91C1C)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    )
                  : const LinearGradient(
                      colors: [Color(0xFF059669), Color(0xFF047857)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: (pending > 0
                          ? const Color(0xFFDC2626)
                          : const Color(0xFF059669))
                      .withOpacity(0.25),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    pending > 0
                        ? Icons.notifications_active_rounded
                        : Icons.check_circle_rounded,
                    color: Colors.white,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        pending > 0
                            ? '$pending voucher${pending > 1 ? 's' : ''} awaiting your approval'
                            : 'All caught up!',
                        style: getAppleStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        pending > 0
                            ? 'Tap to open Inbox and review'
                            : 'No pending approvals right now.',
                        style: getAppleStyle(
                          fontSize: 12.5,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),
                if (pending > 0)
                  const Icon(Icons.arrow_forward_ios_rounded,
                      color: Colors.white70, size: 16),
              ],
            ),
          ),
        ),
      );
    });
  }

  // ─── Helpers ─────────────────────────────────────────────────────────────────

  String _formatAmount(double amount) {
    if (amount >= 10000000)
      return '₹${(amount / 10000000).toStringAsFixed(1)}Cr';
    if (amount >= 100000) return '₹${(amount / 100000).toStringAsFixed(1)}L';
    if (amount >= 1000) return '₹${(amount / 1000).toStringAsFixed(1)}K';
    return '₹${amount.toStringAsFixed(0)}';
  }

  Widget _buildShimmerStats() {
    return Row(
      children: [
        Expanded(child: _shimmerBox(110)),
        const SizedBox(width: 12),
        Expanded(child: _shimmerBox(110)),
      ],
    );
  }

  Widget _shimmerBox(double height) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: Colors.grey.shade200,
        borderRadius: BorderRadius.circular(20),
      ),
    );
  }
}

class _GreetingDynamicIsland extends StatefulWidget {
  final String greeting;
  final String userName;
  final String userRole;
  final String userDept;
  final IconData greetingIcon;
  final int pendingCount;
  final double totalAmount;
  final bool isBusy;
  final VoidCallback onInbox;
  final VoidCallback onSync;
  final VoidCallback onLogout;

  const _GreetingDynamicIsland({
    required this.greeting,
    required this.userName,
    required this.userRole,
    required this.userDept,
    required this.greetingIcon,
    required this.pendingCount,
    required this.totalAmount,
    required this.isBusy,
    required this.onInbox,
    required this.onSync,
    required this.onLogout,
  });

  @override
  State<_GreetingDynamicIsland> createState() => _GreetingDynamicIslandState();
}

class _GreetingDynamicIslandState extends State<_GreetingDynamicIsland>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _anim;
  bool _isExpanded = true;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
      value: 1.0,
    );
    _anim = CurvedAnimation(
      parent: _ctrl,
      curve: Curves.easeOutQuart,
      reverseCurve: Curves.easeInOutQuart,
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _toggle() {
    HapticFeedback.selectionClick();
    setState(() => _isExpanded = !_isExpanded);
    if (_isExpanded) {
      _ctrl.forward();
    } else {
      _ctrl.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    final todayStr = DateFormat('EEE, dd MMM').format(DateTime.now());
    return LayoutBuilder(
      builder: (context, constraints) {
        final expandedWidth = constraints.maxWidth;
        const compactWidth = 256.0;
        const compactHeight = 46.0;
        const expandedHeight = 164.0;

        return Center(
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: _anim,
              builder: (context, _) {
                final t = _anim.value;
                final width = lerpDouble(compactWidth, expandedWidth, t)!;
                final height = lerpDouble(compactHeight, expandedHeight, t)!;
                final radius = lerpDouble(28.0, 26.0, t)!;
                final compactOpacity = (1.0 - t * 2.6).clamp(0.0, 1.0);
                final expandedOpacity = ((t - 0.30) / 0.70).clamp(0.0, 1.0);
                final expandedScale = lerpDouble(0.94, 1.0, expandedOpacity)!;
                final logoutPillSize = lerpDouble(compactHeight, 0.0, t)!;
                final logoutGap = lerpDouble(10.0, 0.0, t)!;

                return Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    GestureDetector(
                      onTap: _toggle,
                      child: Container(
                        width: width,
                        height: height,
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F172A),
                          borderRadius: BorderRadius.circular(radius),
                          border: Border.all(
                            color: const Color(0xFFAC945C)
                                .withValues(alpha: 0.35),
                            width: 1,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.18),
                              blurRadius: lerpDouble(12, 24, t)!,
                              offset: Offset(0, lerpDouble(4, 10, t)!),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(radius),
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              if (compactOpacity > 0)
                                Opacity(
                                  opacity: compactOpacity,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12),
                                    child: _buildCompact(),
                                  ),
                                ),
                              if (expandedOpacity > 0)
                                Opacity(
                                  opacity: expandedOpacity,
                                  child: Transform.scale(
                                    scale: expandedScale,
                                    child: OverflowBox(
                                      maxWidth: expandedWidth,
                                      minWidth: expandedWidth,
                                      maxHeight: expandedHeight,
                                      minHeight: expandedHeight,
                                      child: Padding(
                                        padding: const EdgeInsets.all(16),
                                        child: _buildExpanded(todayStr),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (logoutPillSize > 1) ...[
                      SizedBox(width: logoutGap),
                      Opacity(
                        opacity: compactOpacity,
                        child: GestureDetector(
                          onTap: widget.onLogout,
                          child: Tooltip(
                            message: 'Logout',
                            child: Container(
                              width: logoutPillSize,
                              height: compactHeight,
                              decoration: BoxDecoration(
                                color: const Color(0xFF0F172A),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: const Color(0xFFAC945C)
                                      .withValues(alpha: 0.35),
                                  width: 1,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color:
                                        Colors.black.withValues(alpha: 0.18),
                                    blurRadius: 12,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: const Center(
                                child: Icon(
                                  Icons.logout_rounded,
                                  color: Colors.redAccent,
                                  size: 19,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _buildCompact() {
    return Row(
      children: [
        Container(
          width: 26,
          height: 26,
          padding: const EdgeInsets.all(3.5),
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
          ),
          child: Image.asset('assets/logo.png', fit: BoxFit.contain),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            widget.userName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: getAppleStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ),
        const SizedBox(width: 8),
        if (widget.isBusy)
          const SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Color(0xFFAC945C),
            ),
          )
        else if (widget.pendingCount > 0)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0xFFAC945C).withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '${widget.pendingCount}',
              style: const TextStyle(
                color: Color(0xFFFCD34D),
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          )
        else
          const Icon(
            Icons.check_circle_rounded,
            size: 16,
            color: Color(0xFF34D399),
          ),
      ],
    );
  }

  Widget _buildExpanded(String todayStr) {
    final roleDept = [widget.userRole, widget.userDept]
        .where((s) => s.isNotEmpty)
        .join(' · ');

    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 38,
              height: 38,
              padding: const EdgeInsets.all(5),
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              child: Image.asset('assets/logo.png', fit: BoxFit.contain),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        todayStr.toUpperCase(),
                        style: getAppleStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFFD4B97A),
                        ),
                      ),
                      if (roleDept.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              roleDept,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: getAppleStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: Colors.white70,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${widget.greeting},',
                    style: getAppleStyle(
                      fontSize: 12.5,
                      color: Colors.white60,
                    ),
                  ),
                  Text(
                    widget.userName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: getAppleStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            _BreathingGreetingIcon(icon: widget.greetingIcon),
          ],
        ),
        Row(
          children: [
            Expanded(
              child: _islandBtn(
                icon: Icons.inbox_rounded,
                label: 'Inbox (${widget.pendingCount})',
                onTap: widget.onInbox,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _islandBtn(
                icon: widget.isBusy
                    ? Icons.hourglass_top_rounded
                    : Icons.refresh_rounded,
                label: 'Sync',
                onTap: widget.onSync,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _islandBtn(
                icon: Icons.logout_rounded,
                label: 'Logout',
                isDanger: true,
                onTap: widget.onLogout,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _islandBtn({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool isDanger = false,
  }) {
    final color = isDanger ? const Color(0xFFF87171) : Colors.white;
    return Material(
      color: isDanger
          ? const Color(0xFFEF4444).withValues(alpha: 0.16)
          : Colors.white.withValues(alpha: 0.10),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 15, color: color),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: getAppleStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BreathingGreetingIcon extends StatefulWidget {
  final IconData icon;

  const _BreathingGreetingIcon({required this.icon});

  @override
  State<_BreathingGreetingIcon> createState() => _BreathingGreetingIconState();
}

class _BreathingGreetingIconState extends State<_BreathingGreetingIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, child) {
        final scale = 0.96 + (_ctrl.value * 0.08);
        return Transform.scale(
          scale: scale,
          child: child,
        );
      },
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFFAC945C).withValues(alpha: 0.28),
              const Color(0xFFAC945C).withValues(alpha: 0.10),
            ],
          ),
          border: Border.all(
            color: const Color(0xFFAC945C).withValues(alpha: 0.45),
          ),
        ),
        child: Icon(
          widget.icon,
          color: const Color(0xFFD4B97A),
          size: 24,
        ),
      ),
    );
  }
}
