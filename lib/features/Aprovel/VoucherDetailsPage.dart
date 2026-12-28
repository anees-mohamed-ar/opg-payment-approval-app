import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import '../../core/config/config_new.dart';
import '../../core/models/payment_model/Voucher.dart';
import '../../core/utils/app_toast.dart';
import '../../core/utils/payment_aprovel_status.dart';
import '../../core/theme/app_typography.dart';
import '../Report/po_details_report_provider.dart';
import '../home/logic/home_controller.dart';
import 'po_approval_screen.dart';
import 'providers.dart';

class VoucherDetailsPage extends StatefulWidget {
  final String voucherId;
  final double amount;

  VoucherDetailsPage({
    Key? key,
    required this.voucherId,
    required dynamic amount,
  })  : amount = amount is String
            ? double.tryParse(amount) ?? 0.0
            : amount is num
                ? amount.toDouble()
                : 0.0,
        super(key: key);

  @override
  _VoucherDetailsPageState createState() => _VoucherDetailsPageState();
}

class _VoucherDetailsPageState extends State<VoucherDetailsPage> {
  List<dynamic> voucherDetails = [];
  bool isLoading = true;
  String errorMessage = '';
  Map<String, dynamic> approvalData = {};
  bool isApproving = false;
  bool isRejecting = false;
  final controller = Get.find<POApprovalController>();

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  Future<void> _fetchData() async {
    setState(() {
      isLoading = true;
      errorMessage = '';
    });
    await Future.wait([_fetchVoucherDetails(), _fetchApprovalDetails()]);
    setState(() => isLoading = false);
  }

  // ─── Formatting ─────────────────────────────────────────────────────────────

  String _formatCurrency(dynamic amount) {
    if (amount == null) return '₹0.00';
    final number = amount is String
        ? double.tryParse(amount) ?? 0.0
        : amount is num
            ? amount.toDouble()
            : 0.0;
    return NumberFormat.currency(
            symbol: '₹', decimalDigits: 2, locale: 'en_IN')
        .format(number);
  }

  String _formatDate(dynamic date) {
    if (date == null) return 'N/A';
    try {
      final d = DateTime.parse(date.toString());
      return DateFormat('dd MMM yyyy').format(d);
    } catch (_) {
      return date.toString();
    }
  }

  // ─── Data Fetching ───────────────────────────────────────────────────────────

  Future<void> _fetchApprovalDetails() async {
    try {
      final response = await http.get(
        Uri.parse(
            '${Config_new.baseUrl}/opg/vouchers/payment-approve/voucher/${widget.voucherId}'),
        headers: {'Accept': 'application/json'},
      ).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = json.decode(utf8.decode(response.bodyBytes));
        setState(() => approvalData = data['data'] ?? {});
      } else {
        setState(() => approvalData = {});
      }
    } catch (_) {
      setState(() => approvalData = {});
    }
  }

  Future<void> _fetchVoucherDetails() async {
    try {
      final response = await http
          .get(Uri.parse(
              '${Config_new.baseUrl}/opg/vouchers/voucher-details/${widget.voucherId}'))
          .timeout(const Duration(seconds: 10));
      final data = json.decode(response.body);
      if (response.statusCode == 200 && data['success'] == true) {
        setState(() {
          voucherDetails = data['data'] is List ? data['data'] : [data['data']];
        });
      } else {
        setState(() {
          voucherDetails = [];
          errorMessage = data['error'] ?? 'No voucher data available';
        });
      }
    } on SocketException {
      setState(() => errorMessage = 'No internet connection');
    } on TimeoutException {
      setState(() => errorMessage = 'Request timed out');
    } catch (_) {
      setState(() => errorMessage = 'Failed to load voucher details');
    }
  }

  // ─── Approval State Checks ────────────────────────────────────────────────────

  bool _isVoucherRejected() {
    return [
      approvalData['level1'],
      approvalData['level2_1'],
      approvalData['level2_2'],
      approvalData['level2_3'],
      approvalData['level3'],
      approvalData['level4'],
      approvalData['level5'],
      approvalData['level6'],
      approvalData['level7'],
    ].any((l) => (l?.toString().toLowerCase() ?? '').contains('rejected'));
  }

  // Determines if current user is the pending approver
  bool _isCurrentUserPendingApprover() {
    if (controller.userRole.isEmpty) return false;
    return controller.filteredData
        .any((v) => v.voucherId == widget.voucherId);
  }

  // ─── Action Handlers ─────────────────────────────────────────────────────────

  Future<void> _handleAction(bool isApprove) async {
    final succeeded = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (_) => _LiquidGlassActionSheet(
        isApprove: isApprove,
        onSubmit: (remarks) => _submitAction(isApprove, remarks),
      ),
    );

    if (succeeded == true && mounted) {
      Get.back();
      if (isApprove) {
        AppToast.success('Voucher approved successfully.');
      } else {
        AppToast.error('Voucher rejected successfully.');
      }
    }
  }

  /// Executes the approval/rejection request. Returns `null` on success,
  /// or an error message string if the request failed.
  Future<String?> _submitAction(bool isApprove, String remarksText) async {
    setState(() {
      if (isApprove) {
        isApproving = true;
      } else {
        isRejecting = true;
      }
    });

    try {
      final fetchId = widget.voucherId;
      final latestVoucher = await controller.fetchVoucherById(fetchId);
      if (latestVoucher == null) {
        return 'Failed to fetch latest voucher data.';
      }
      final updatedVoucher = latestVoucher.copyWith(
        payDate: latestVoucher.payDate ??
            (voucherDetails.isNotEmpty
                ? voucherDetails.first['pay_date']?.toString()
                : null),
      );

      final result = await controller.approveVoucherWithResult(
        updatedVoucher,
        isApprove,
        remarks: isApprove ? null : remarksText,
      );

      if (result.status == ApprovalStatus.approved ||
          result.status == ApprovalStatus.pushedToTally ||
          result.status == ApprovalStatus.rejected) {
        // Refresh other controllers to keep dashboard & history in sync
        if (Get.isRegistered<HomeController>()) {
          Get.find<HomeController>().fetchDashboardStats();
        }
        if (Get.isRegistered<PaymentVoucherController>()) {
          Get.find<PaymentVoucherController>().refreshVouchers();
        }
        return null;
      }

      return 'Could not ${isApprove ? 'approve' : 'reject'} voucher. Please check server/Tally connection and swipe again.';
    } on TimeoutException {
      return 'Server timed out. Please check your network and try again.';
    } on SocketException {
      return 'Cannot reach server. Please ensure the backend is running.';
    } on http.ClientException {
      return 'Network error while connecting to server.';
    } catch (e) {
      return 'Failed to ${isApprove ? 'approve' : 'reject'}: ${e.toString()}';
    } finally {
      if (mounted) {
        setState(() {
          isApproving = false;
          isRejecting = false;
        });
      }
    }
  }

  // ─── Build ────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FA),
      appBar: AppBar(
        title: Text(
          'Voucher Details',
          style: GoogleFonts.publicSans(
              fontWeight: FontWeight.bold, fontSize: 18, color: Colors.white),
        ),
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFFAC945C), Color(0xFF8A6E40)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
        elevation: 2,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFFAC945C)))
          : RefreshIndicator(
              color: const Color(0xFFAC945C),
              onRefresh: _fetchData,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    if (_isVoucherRejected()) _buildRejectedBanner(),
                    if (voucherDetails.isNotEmpty) ..._buildVoucherCards(),
                    if (voucherDetails.isEmpty && errorMessage.isNotEmpty)
                      _buildError(),
                    const SizedBox(height: 16),
                    _buildApprovalTimeline(),
                    const SizedBox(height: 100),
                  ],
                ),
              ),
            ),
      bottomNavigationBar: _isVoucherRejected()
          ? null
          : (_isCurrentUserPendingApprover()
              ? _buildActionButtons()
              : _buildWaitingBar()),
    );
  }

  Widget _buildRejectedBanner() {
    // Find the rejection info
    final levels = {
      'level1': approvalData['level1'],
      'level2_1': approvalData['level2_1'],
      'level2_2': approvalData['level2_2'],
      'level2_3': approvalData['level2_3'],
      'level3': approvalData['level3'],
      'level4': approvalData['level4'],
      'level5': approvalData['level5'],
      'level6': approvalData['level6'],
      'level7': approvalData['level7'],
    };
    String rejectedBy = '';
    String rejectionReason = '';
    for (final e in levels.entries) {
      if ((e.value?.toString().toLowerCase() ?? '').contains('rejected')) {
        rejectedBy = e.value.toString();
        final m =
            RegExp(r'\(Reason: (.+?)\)', caseSensitive: false).firstMatch(rejectedBy);
        if (m != null) rejectionReason = m.group(1) ?? '';
        break;
      }
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.red.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.cancel_rounded, color: Colors.red, size: 20),
              const SizedBox(width: 8),
              Text(
                'This voucher has been rejected',
                style: getAppleStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: Colors.red.shade800),
              ),
            ],
          ),
          if (rejectionReason.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Reason: $rejectionReason',
              style: getAppleStyle(
                  fontSize: 13, color: Colors.red.shade700),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _buildVoucherCards() {
    final grouped = <String, List<dynamic>>{};
    for (final v in voucherDetails) {
      final id = v['master_id']?.toString() ?? 'ungrouped';
      grouped.putIfAbsent(id, () => []).add(v);
    }
    return grouped.values.map(_buildVoucherCard).toList();
  }

  Widget _buildVoucherCard(List<dynamic> vouchers) {
    final first = vouchers.first;
    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        first['party_name'] ?? 'N/A',
                        style: getAppleStyle(
                            fontWeight: FontWeight.bold, fontSize: 16),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Voucher No: ${first['pay_no'] ?? 'N/A'}  ·  ${_formatDate(first['pay_date'])}',
                        style: getAppleStyle(
                            fontSize: 12, color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('Total',
                        style: getAppleStyle(
                            fontSize: 11, color: Colors.grey.shade500)),
                    Text(
                      _formatCurrency(widget.amount),
                      style: getAppleStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: const Color(0xFF0F172A)),
                    ),
                  ],
                ),
              ],
            ),
            const Divider(height: 24),
            // Table
            _buildTable(vouchers),
            if (first['narration'] != null &&
                first['narration'].toString().isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.notes_rounded,
                        size: 16, color: Colors.grey),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        first['narration'],
                        style: getAppleStyle(
                            fontSize: 12, color: Colors.grey.shade700),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTable(List<dynamic> vouchers) {
    final headers = ['Ref Type', 'Bill Name', 'Bill Date', 'Dept', 'Amount'];
    return Column(
      children: [
        // Header row
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFFAC945C),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: headers.map((h) {
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 6, vertical: 8),
                  child: Text(
                    h,
                    style: getAppleStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w600),
                    textAlign:
                        h == 'Amount' ? TextAlign.right : TextAlign.left,
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        // Data rows
        ...vouchers.asMap().entries.map((entry) {
          final v = entry.value;
          return Container(
            color: entry.key.isEven ? Colors.white : Colors.grey.shade50,
            child: Row(
              children: [
                _tableCell(v['bill_type']?.toString() ?? 'N/A'),
                _tableCell(v['bill_name']?.toString() ?? 'N/A'),
                _tableCell(_formatDate(v['pay_date'])),
                _tableCell(v['department']?.toString() ?? 'N/A'),
                _tableCell(
                  _formatCurrency(v['bill_amount']),
                  align: TextAlign.right,
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _tableCell(String text, {TextAlign align = TextAlign.left}) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        child: Text(
          text,
          style: getAppleStyle(fontSize: 10, color: Colors.grey.shade800),
          textAlign: align,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Column(
        children: [
          const Icon(Icons.error_outline, color: Colors.red, size: 48),
          const SizedBox(height: 12),
          Text(errorMessage,
              style: GoogleFonts.publicSans(color: Colors.red, fontSize: 14)),
        ],
      ),
    );
  }

  // ─── Approval Timeline ────────────────────────────────────────────────────────

  Widget _buildApprovalTimeline() {
    if (approvalData.isEmpty) return const SizedBox.shrink();

    // Build timeline entries
    final entries = _buildTimelineEntries();
    if (entries.isEmpty) return const SizedBox.shrink();

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.timeline_rounded,
                    color: Color(0xFFAC945C), size: 22),
                const SizedBox(width: 8),
                Text(
                  'Approval Trail',
                  style: getAppleStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF0F172A)),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ...entries,
          ],
        ),
      ),
    );
  }

  List<Widget> _buildTimelineEntries() {
    const levelLabels = {
      'level1': 'HOD / SBU Head',
      'level2_1': 'Central Committee 1',
      'level2_2': 'Central Committee 2',
      'level2_3': 'Central Committee 3',
      'level3': 'M(A/cs)',
      'level4': 'HO-Operations',
      'level5': 'P(F&A)',
      'level6': 'Head-Commercial',
      'level7': 'CEO',
    };

    final orderedKeys = [
      'level1', 'level2_1', 'level2_2', 'level2_3',
      'level3', 'level4', 'level5', 'level6', 'level7',
    ];

    final entries = <Widget>[];
    for (int i = 0; i < orderedKeys.length; i++) {
      final key = orderedKeys[i];
      final raw = approvalData[key]?.toString() ?? '';
      if (raw.isEmpty || raw.toLowerCase() == 'waiting') continue;

      final isLast = i == orderedKeys.length - 1 ||
          orderedKeys
              .sublist(i + 1)
              .every((k) =>
                  (approvalData[k]?.toString() ?? '').isEmpty ||
                  approvalData[k].toString().toLowerCase() == 'waiting');

      final isApproved = raw.toLowerCase().contains('approved');
      final isRejected = raw.toLowerCase().contains('rejected');
      final isSkipped = raw.toLowerCase().contains('skipped');
      final isPushed = raw.toLowerCase().contains('pushed to tally');

      Color dotColor;
      IconData dotIcon;
      if (isPushed) {
        dotColor = Colors.deepPurple;
        dotIcon = Icons.cloud_done_rounded;
      } else if (isApproved) {
        dotColor = const Color(0xFF059669);
        dotIcon = Icons.check_rounded;
      } else if (isRejected) {
        dotColor = Colors.red;
        dotIcon = Icons.close_rounded;
      } else if (isSkipped) {
        dotColor = Colors.grey;
        dotIcon = Icons.skip_next_rounded;
      } else {
        dotColor = const Color(0xFFD97706);
        dotIcon = Icons.hourglass_top_rounded;
      }

      // Parse approver name and time
      final approvedMatch =
          RegExp(r'(approved|rejected|pushed) by (.+?) on (.+?)( \(|$)',
                  caseSensitive: false)
              .firstMatch(raw);
      String name = '';
      String time = '';
      if (approvedMatch != null) {
        name = approvedMatch.group(2) ?? '';
        time = approvedMatch.group(3) ?? '';
      }

      // Rejection reason
      final reasonMatch =
          RegExp(r'\(Reason: (.+?)\)', caseSensitive: false).firstMatch(raw);
      final reason = reasonMatch?.group(1) ?? '';

      entries.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Timeline dot + line
            Column(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: dotColor.withOpacity(0.15),
                    shape: BoxShape.circle,
                    border: Border.all(color: dotColor, width: 2),
                  ),
                  child: Icon(dotIcon, color: dotColor, size: 16),
                ),
                if (!isLast)
                  Container(
                    width: 2,
                    height: 40,
                    color: Colors.grey.shade200,
                  ),
              ],
            ),
            const SizedBox(width: 12),
            // Content
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      levelLabels[key] ?? key,
                      style: getAppleStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                          color: const Color(0xFF0F172A)),
                    ),
                    if (name.isNotEmpty)
                      Text(
                        'by $name',
                        style: getAppleStyle(
                            fontSize: 12, color: Colors.grey.shade600),
                      ),
                    if (time.isNotEmpty)
                      Text(
                        time,
                        style: getAppleStyle(
                            fontSize: 11,
                            color: Colors.grey.shade500,
                            fontStyle: FontStyle.italic),
                      ),
                    if (isSkipped && name.isEmpty)
                      Text(
                        'Skipped',
                        style: getAppleStyle(
                            fontSize: 12, color: Colors.grey),
                      ),
                    if (reason.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Reason: $reason',
                          style: getAppleStyle(
                              fontSize: 11, color: Colors.red.shade700),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }
    return entries;
  }

  // ─── Bottom Action Buttons ────────────────────────────────────────────────────

  Widget _buildActionButtons() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: isRejecting || isApproving
                  ? null
                  : () => _handleAction(false),
              icon: isRejecting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.red))
                  : const Icon(Icons.close_rounded, color: Colors.red),
              label: Text('Reject',
                  style: getAppleStyle(
                      fontSize: 14,
                      color: Colors.red,
                      fontWeight: FontWeight.w600)),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                side: const BorderSide(color: Colors.red, width: 1.5),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: ElevatedButton.icon(
              onPressed: isApproving || isRejecting
                  ? null
                  : () => _handleAction(true),
              icon: isApproving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.check_rounded, color: Colors.white),
              label: Text('Approve',
                  style: getAppleStyle(
                      fontSize: 14,
                      color: Colors.white,
                      fontWeight: FontWeight.w600)),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF059669),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                elevation: 2,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWaitingBar() {
    final voucher = Voucher(
      voucherId: widget.voucherId,
      amount: widget.amount.toString(),
      department: voucherDetails.isNotEmpty
          ? voucherDetails.first['department']?.toString()
          : null,
      level1: approvalData['level1']?.toString(),
      level2_1: approvalData['level2_1']?.toString(),
      level2_2: approvalData['level2_2']?.toString(),
      level2_3: approvalData['level2_3']?.toString(),
      level3: approvalData['level3']?.toString(),
      level4: approvalData['level4']?.toString(),
      level5: approvalData['level5']?.toString(),
      level6: approvalData['level6']?.toString(),
      level7: approvalData['level7']?.toString(),
    );

    final approvalStatus = PaymentApprovalStatus();
    final isFullyApproved = approvalStatus.isFullyApproved(voucher);

    final isPushed = approvalData['sent_to_tally'] == 1 ||
        approvalData['sent_to_tally'] == '1' ||
        isFullyApproved ||
        [
          approvalData['level1'],
          approvalData['level2_1'],
          approvalData['level2_2'],
          approvalData['level2_3'],
          approvalData['level3'],
          approvalData['level4'],
          approvalData['level5'],
          approvalData['level6'],
          approvalData['level7'],
        ].any((l) =>
            (l?.toString().toLowerCase() ?? '').contains('pushed to tally'));

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 12,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isPushed
              ? Colors.deepPurple.shade50
              : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
              color: isPushed
                  ? Colors.deepPurple.shade200
                  : Colors.grey.shade300),
        ),
        child: Row(
          children: [
            Icon(
              isPushed
                  ? Icons.cloud_done_rounded
                  : Icons.hourglass_empty_rounded,
              color: isPushed ? Colors.deepPurple : Colors.grey.shade500,
            ),
            const SizedBox(width: 10),
            Text(
              isPushed
                  ? 'Pushed to Tally — fully processed'
                  : 'Awaiting another approver at your level',
              style: getAppleStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: isPushed
                    ? Colors.deepPurple.shade700
                    : Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LiquidGlassActionSheet extends StatefulWidget {
  final bool isApprove;
  final Future<String?> Function(String remarks) onSubmit;

  const _LiquidGlassActionSheet({
    required this.isApprove,
    required this.onSubmit,
  });

  @override
  State<_LiquidGlassActionSheet> createState() =>
      _LiquidGlassActionSheetState();
}

class _LiquidGlassActionSheetState extends State<_LiquidGlassActionSheet> {
  final TextEditingController _remarksCtrl = TextEditingController();
  bool _isSubmitting = false;
  String? _errorText;

  @override
  void dispose() {
    _remarksCtrl.dispose();
    super.dispose();
  }

  Future<bool> _handleSwipeConfirm() async {
    setState(() {
      _isSubmitting = true;
      _errorText = null;
    });

    final error = await widget.onSubmit(_remarksCtrl.text.trim());
    if (!mounted) return false;

    if (error == null) {
      Navigator.of(context).pop(true);
      return true;
    } else {
      setState(() {
        _isSubmitting = false;
        _errorText = error;
      });
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent =
        widget.isApprove ? const Color(0xFF059669) : const Color(0xFFEF4444);

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
          child: Container(
            padding: EdgeInsets.fromLTRB(
              20,
              12,
              20,
              20 + MediaQuery.of(context).padding.bottom,
            ),
            decoration: BoxDecoration(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(28)),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.white.withValues(alpha: 0.84),
                  Colors.white.withValues(alpha: 0.68),
                ],
              ),
              border: Border(
                top: BorderSide(
                  color: Colors.white.withValues(alpha: 0.9),
                  width: 1.4,
                ),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4.5,
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        widget.isApprove
                            ? Icons.check_circle_outline_rounded
                            : Icons.highlight_off_rounded,
                        color: accent,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.isApprove
                                ? 'Approve Voucher'
                                : 'Reject Voucher',
                            style: getAppleStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF0F172A),
                            ),
                          ),
                          Text(
                            widget.isApprove
                                ? 'Add an optional note and swipe to confirm'
                                : 'Enter a reason and swipe to reject',
                            style: getAppleStyle(
                              fontSize: 12,
                              color: const Color(0xFF475569),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: _isSubmitting
                          ? null
                          : () => Navigator.of(context).pop(false),
                      icon: const Icon(Icons.close_rounded,
                          color: Color(0xFF64748B)),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.9),
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.04),
                        blurRadius: 10,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: TextField(
                    controller: _remarksCtrl,
                    enabled: !_isSubmitting,
                    maxLines: 3,
                    minLines: 2,
                    style: getAppleStyle(
                      fontSize: 13.5,
                      color: const Color(0xFF0F172A),
                    ),
                    decoration: InputDecoration(
                      hintText: widget.isApprove
                          ? 'Enter approval remarks (optional)...'
                          : 'Enter rejection reason (optional)...',
                      hintStyle: getAppleStyle(
                        fontSize: 13,
                        color: Colors.grey.shade500,
                      ),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.all(14),
                    ),
                  ),
                ),
                if (_errorText != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFFCA5A5)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline_rounded,
                            color: Color(0xFFDC2626), size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _errorText!,
                            style: getAppleStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFFB91C1C),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                _LiquidGlassSwipeButton(
                  label: widget.isApprove
                      ? 'Swipe to Approve'
                      : 'Swipe to Reject',
                  accentColor: accent,
                  icon: widget.isApprove
                      ? Icons.check_rounded
                      : Icons.close_rounded,
                  onConfirmed: _handleSwipeConfirm,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LiquidGlassSwipeButton extends StatefulWidget {
  final String label;
  final Color accentColor;
  final IconData icon;
  final Future<bool> Function() onConfirmed;

  const _LiquidGlassSwipeButton({
    required this.label,
    required this.accentColor,
    required this.icon,
    required this.onConfirmed,
  });

  @override
  State<_LiquidGlassSwipeButton> createState() =>
      _LiquidGlassSwipeButtonState();
}

class _LiquidGlassSwipeButtonState extends State<_LiquidGlassSwipeButton> {
  double _dragExtent = 0.0;
  bool _isLoading = false;

  @override
  Widget build(BuildContext context) {
    const double trackHeight = 62.0;
    const double thumbSize = 48.0;
    const double borderWidth = 1.3;
    const double padding = (trackHeight - thumbSize) / 2 - borderWidth;

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxDrag =
            (constraints.maxWidth - thumbSize - (padding + borderWidth) * 2)
                .clamp(1.0, 9999.0);
        final progress = (_dragExtent / maxDrag).clamp(0.0, 1.0);

        return Container(
          height: trackHeight,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(32),
            boxShadow: [
              BoxShadow(
                color: widget.accentColor.withValues(alpha: 0.18),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(32),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: Container(
                padding: const EdgeInsets.all(padding),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(32),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      widget.accentColor
                          .withValues(alpha: 0.16 + 0.20 * progress),
                      widget.accentColor
                          .withValues(alpha: 0.08 + 0.16 * progress),
                    ],
                  ),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.85),
                    width: borderWidth,
                  ),
                ),
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.centerLeft,
                  children: [
                    Center(
                      child: Opacity(
                        opacity: (1.0 - progress * 1.4).clamp(0.0, 1.0),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              widget.label,
                              style: getAppleStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: widget.accentColor,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Icon(
                              Icons.keyboard_double_arrow_right_rounded,
                              size: 18,
                              color: widget.accentColor,
                            ),
                          ],
                        ),
                      ),
                    ),
                    AnimatedPositioned(
                      duration: _dragExtent == 0 || _isLoading
                          ? const Duration(milliseconds: 220)
                          : Duration.zero,
                      curve: Curves.easeOutCubic,
                      left: _dragExtent,
                      child: GestureDetector(
                        onHorizontalDragUpdate: (details) {
                          if (_isLoading) return;
                          setState(() {
                            _dragExtent =
                                (_dragExtent + details.delta.dx).clamp(0.0, maxDrag);
                          });
                        },
                        onHorizontalDragEnd: (_) async {
                          if (_isLoading) return;
                          if (_dragExtent >= maxDrag * 0.82) {
                            setState(() {
                              _dragExtent = maxDrag;
                              _isLoading = true;
                            });
                            HapticFeedback.mediumImpact();
                            final ok = await widget.onConfirmed();
                            if (!ok && mounted) {
                              setState(() {
                                _dragExtent = 0.0;
                                _isLoading = false;
                              });
                            }
                          } else {
                            setState(() {
                              _dragExtent = 0.0;
                            });
                          }
                        },
                        child: Container(
                          width: thumbSize,
                          height: thumbSize,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                Colors.white.withValues(alpha: 0.95),
                                Colors.white.withValues(alpha: 0.78),
                              ],
                            ),
                            border: Border.all(
                              color: Colors.white,
                              width: 1.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.14),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: _isLoading
                              ? Padding(
                                  padding: const EdgeInsets.all(13),
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: widget.accentColor,
                                  ),
                                )
                              : Icon(
                                  widget.icon,
                                  color: widget.accentColor,
                                  size: 24,
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
