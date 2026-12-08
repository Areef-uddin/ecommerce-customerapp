import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/routes/app_routes.dart';
import '../controllers/orders_controller.dart';
import '../models/order_model.dart';

class ReturnRefundView extends StatelessWidget {
  const ReturnRefundView({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.put(OrdersController());

    int orderId = 0;
    if (Get.arguments is OrderModel) {
      final ord = Get.arguments as OrderModel;
      orderId = ord.id;
      if (controller.currentOrder.value?.id != ord.id) {
        controller.resetReturnWizard();
      }
      controller.currentOrder.value = ord;
    } else if (Get.arguments is int && (Get.arguments as int) > 0) {
      orderId = Get.arguments as int;
    } else if (Get.parameters['id'] != null &&
        int.tryParse(Get.parameters['id']!) != null) {
      orderId = int.parse(Get.parameters['id']!);
    } else if (controller.currentOrder.value != null) {
      orderId = controller.currentOrder.value!.id;
    }

    if (orderId == 0) {
      final returnOrder =
          controller.orders.firstWhereOrNull((o) => o.returns.isNotEmpty) ??
          controller.orders.firstWhereOrNull((o) => o.returnEligible) ??
          (controller.orders.isNotEmpty ? controller.orders.first : null);
      if (returnOrder != null) {
        orderId = returnOrder.id;
        controller.currentOrder.value = returnOrder;
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          await controller.fetchOrders();
          final loaded =
              controller.orders.firstWhereOrNull((o) => o.returns.isNotEmpty) ??
              controller.orders.firstWhereOrNull((o) => o.returnEligible) ??
              (controller.orders.isNotEmpty ? controller.orders.first : null);
          if (loaded != null) {
            controller.currentOrder.value = loaded;
          }
        });
      }
    }

    if (orderId > 0 &&
        (controller.currentOrder.value == null ||
            controller.currentOrder.value!.id != orderId)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        controller.fetchOrderDetail(orderId, silent: true);
      });
    }

    // Ensure a valid unreturned item is preselected
    if (controller.currentOrder.value != null) {
      final ord = controller.currentOrder.value!;
      final activeIds = ord.returns
          .where((r) => r.status != 'Rejected' && r.status != 'Cancelled')
          .map((r) => r.orderItemId)
          .toSet();
      if (controller.selectedReturnItemId.value == null ||
          activeIds.contains(controller.selectedReturnItemId.value)) {
        final nextItem = ord.items.firstWhereOrNull(
          (i) => !activeIds.contains(i.id),
        );
        controller.selectedReturnItemId.value = nextItem?.id;
      }
      if (controller.pickupDate.value.isEmpty) {
        controller.pickupDate.value = DateFormat(
          'EEE, dd MMM yyyy',
        ).format(DateTime.now().add(const Duration(days: 1)));
      }
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () {
            if (Navigator.canPop(context)) {
              Get.back();
            } else {
              Get.offNamed(AppRoutes.myOrders);
            }
          },
        ),
        title: const Text(
          'Returns & Refunds',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 18,
            color: AppColors.textPrimary,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh Status',
            icon: const Icon(Icons.refresh, color: AppColors.primary),
            onPressed: () {
              final id = controller.currentOrder.value?.id ?? orderId;
              if (id > 0) {
                controller.fetchOrderDetail(id);
                controller.fetchOrders(silent: true);
              }
            },
          ),
        ],
      ),
      body: Obx(() {
        final order = controller.currentOrder.value;

        if (controller.isLoading.value && order == null) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          );
        }

        if (order == null) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.inventory_2_outlined,
                    size: 56,
                    color: AppColors.textMuted,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Order not found',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Could not locate details for this return request.',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 18),
                  ElevatedButton(
                    onPressed: () => Get.offNamed(AppRoutes.myOrders),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Back to My Orders'),
                  ),
                ],
              ),
            ),
          );
        }

        final returnedItemIds = order.returns
            .where((r) => r.status != 'Rejected' && r.status != 'Cancelled')
            .map((r) => r.orderItemId)
            .toSet();
        final hasUnreturnedItems = order.items.any(
          (item) => !returnedItemIds.contains(item.id),
        );
        final statusLower = order.orderStatus.toLowerCase();
        final isCancelled = statusLower == 'cancelled';
        final isDelivered = statusLower == 'delivered';
        final isWindowClosed = isDelivered && !order.returnEligible;
        final showReturnForm =
            !isCancelled &&
            !isWindowClosed &&
            (order.returns.isEmpty || hasUnreturnedItems);

        return SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (order.returns.isNotEmpty) ...[
                    _buildReturnHubSummary(order),
                    const SizedBox(height: 18),
                    ...order.returns.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final returnRequest = entry.value;
                      return Padding(
                        padding: EdgeInsets.only(
                          bottom: idx == order.returns.length - 1 && !showReturnForm
                              ? 0
                              : 24,
                        ),
                        child: _buildReturnFlowTracker(
                          context,
                          order,
                          controller,
                          returnRequest,
                        ),
                      );
                    }),
                  ],
                  if (order.returns.isEmpty && isCancelled)
                    _buildCancelledRefundFlow(context, order)
                  else if (order.returns.isEmpty && isWindowClosed)
                    _buildReturnWindowClosedView(context, order)
                  else if (showReturnForm) ...[
                    if (order.returns.isNotEmpty) ...[
                      const Divider(height: 36, color: Color(0xFFE2E8F0)),
                      const Padding(
                        padding: EdgeInsets.only(bottom: 14),
                        child: Text(
                          'Return Another Item',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                    _buildReturnWizard(context, order, controller),
                  ],
                  const SizedBox(height: 24),
                  _buildPolicyAndHelpCard(),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }

  // -------------------------------------------------------------
  // SUMMARY HEADER FOR ORDERS WITH RETURNS
  // -------------------------------------------------------------
  Widget _buildReturnHubSummary(OrderModel order) {
    final activeCount = order.returns
        .where(
          (r) =>
              r.status != 'Refund Processed' &&
              r.status != 'Rejected' &&
              r.status != 'Cancelled',
        )
        .length;
    final pendingRefundCount = order.returns
        .where((r) => r.status == 'Refund Pending')
        .length;
    final completedCount = order.returns
        .where((r) => r.status == 'Refund Processed')
        .length;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          _buildStatTile(
            'Active',
            '$activeCount',
            const Color(0xFF2563EB),
            const Color(0xFFEFF6FF),
          ),
          const SizedBox(width: 10),
          _buildStatTile(
            'Pending',
            '$pendingRefundCount',
            const Color(0xFFD97706),
            const Color(0xFFFFFBEB),
          ),
          const SizedBox(width: 10),
          _buildStatTile(
            'Completed',
            '$completedCount',
            const Color(0xFF15803D),
            const Color(0xFFF0FDF4),
          ),
        ],
      ),
    );
  }

  Widget _buildStatTile(String label, String count, Color color, Color bg) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              count,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // -------------------------------------------------------------
  // VIEW A: LIVE RETURN & REFUND TRACKER
  // -------------------------------------------------------------
  Widget _buildReturnFlowTracker(
    BuildContext context,
    OrderModel order,
    OrdersController controller,
    ReturnRequestModel returnRequest,
  ) {
    final status = returnRequest.status;
    final isComplete = status == 'Refund Processed';
    final isRejected = status == 'Rejected';
    final isCancelled = status == 'Cancelled';
    final canCancel = status == 'Initiated' || status == 'Pickup Scheduled';

    Color themeColor = const Color(0xFFD97706);
    Color bgColor = const Color(0xFFFFFBEB);
    IconData statusIcon = Icons.autorenew;

    if (isComplete) {
      themeColor = const Color(0xFF15803D);
      bgColor = const Color(0xFFF0FDF4);
      statusIcon = Icons.verified;
    } else if (isRejected || isCancelled) {
      themeColor = isRejected ? const Color(0xFFDC2626) : const Color(0xFF64748B);
      bgColor = isRejected ? const Color(0xFFFEF2F2) : const Color(0xFFF8FAFC);
      statusIcon = Icons.cancel;
    } else if (status == 'Pickup Received' || status == 'Refund Pending') {
      themeColor = const Color(0xFF2563EB);
      bgColor = const Color(0xFFEFF6FF);
      statusIcon = Icons.inventory_2_outlined;
    }

    final item = order.items.firstWhereOrNull(
      (i) => i.id == returnRequest.orderItemId,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Status Banner Card
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: themeColor.withValues(alpha: 0.3)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x06000000),
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: themeColor.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(statusIcon, color: themeColor, size: 24),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${returnRequest.resolutionType} #RR${returnRequest.id} • $status',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: themeColor,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Order ${order.orderNumber} • ${returnRequest.resolutionType} • ${returnRequest.pickupType}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w600,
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
                      color: themeColor,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '₹${returnRequest.refundAmount.toStringAsFixed(0)}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: themeColor.withValues(alpha: 0.2)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, size: 16, color: themeColor),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        returnRequest.timeline.isNotEmpty
                            ? returnRequest.timeline.last.note
                            : 'Return request is under review by StyleHub team.',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 2. Returned Item Card
        if (item != null) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.network(
                    item.imageUrl,
                    width: 65,
                    height: 70,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      width: 65,
                      height: 70,
                      color: AppColors.primaryLight,
                      child: const Icon(Icons.shopping_bag_outlined),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.productName,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Size: ${item.size} • Color: ${item.color} • Qty: ${item.quantity}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Reason: ${returnRequest.reason}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                      if (returnRequest.issueDescription.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          returnRequest.issueDescription,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Text(
                  '₹${(item.price * item.quantity).toInt()}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],

        // 3. Return & Refund Progression Stepper Flow
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.timeline, color: AppColors.primary, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    returnRequest.resolutionType == 'Exchange'
                        ? 'Exchange Tracking'
                        : returnRequest.resolutionType == 'Replacement'
                            ? 'Replacement Tracking'
                            : returnRequest.resolutionType == 'Store Credit'
                                ? 'Return & Store Credit Tracking'
                                : 'Return & Refund Tracking',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                'Follow each step from pickup to refund completion',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              const Divider(height: 24, color: Color(0xFFF1F5F9)),
              _buildReturnFlowStages(returnRequest, order),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 4. Refund Details Card
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Refund & Pickup Details',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              _buildRefundRow('Return Request ID', '#RR${returnRequest.id}'),
              const SizedBox(height: 8),
              _buildRefundRow(
                'Resolution',
                returnRequest.resolutionType,
                isBold: true,
              ),
              const SizedBox(height: 8),
              _buildRefundRow(
                'Refund Amount',
                '₹${returnRequest.refundAmount.toStringAsFixed(2)}',
                isBold: true,
                highlight: true,
              ),
              const SizedBox(height: 8),
              _buildRefundRow(
                'Refund Target',
                returnRequest.refundAccountDetails.isNotEmpty
                    ? '${returnRequest.refundMethod} (${returnRequest.refundAccountDetails})'
                    : returnRequest.refundMethod,
              ),
              if (returnRequest.pickupDate.isNotEmpty) ...[
                const SizedBox(height: 8),
                _buildRefundRow(
                  'Pickup Schedule',
                  returnRequest.pickupTimeSlot.isNotEmpty
                      ? '${returnRequest.pickupDate} • ${returnRequest.pickupTimeSlot}'
                      : returnRequest.pickupDate,
                ),
              ],
              if (returnRequest.pickupAddress.isNotEmpty) ...[
                const SizedBox(height: 8),
                _buildRefundRow('Pickup Address', returnRequest.pickupAddress),
              ],
              if (returnRequest.gatewayRefundId.isNotEmpty) ...[
                const SizedBox(height: 8),
                _buildRefundRow(
                  'Transaction / Refund ID',
                  returnRequest.gatewayRefundId,
                ),
              ],
              const SizedBox(height: 8),
              _buildRefundRow('Order Payment Status', order.paymentStatus),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.shield_outlined,
                      size: 16,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isComplete
                            ? 'Refund has been completed. Check your bank, UPI, or wallet for confirmation.'
                            : isCancelled
                                ? 'This return request was cancelled.'
                                : 'Once item pickup & quality check are verified, your refund is processed within 3–5 business days.',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => controller.downloadInvoice(order.id),
                  icon: const Icon(Icons.download_outlined, size: 16),
                  label: const Text(
                    'Download Invoice / Receipt',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: const BorderSide(color: AppColors.primary),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 5. Action Buttons
        if (canCancel) ...[
          Obx(
            () => SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: controller.isCancellingReturn.value
                    ? null
                    : () {
                        Get.defaultDialog(
                          title: 'Cancel this return request?',
                          middleText:
                              'Are you sure you want to cancel Return #RR${returnRequest.id}? You can submit a new request later if needed.',
                          textConfirm: 'Yes, Cancel Return',
                          textCancel: 'Keep Return',
                          confirmTextColor: Colors.white,
                          buttonColor: const Color(0xFFDC2626),
                          onConfirm: () async {
                            Get.back();
                            await controller.cancelReturn(
                              order.id,
                              returnRequest.id,
                            );
                          },
                        );
                      },
                icon: const Icon(Icons.cancel_outlined, size: 16),
                label: controller.isCancellingReturn.value
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text(
                        'Cancel Return Request',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFDC2626),
                  side: const BorderSide(color: Color(0xFFFCA5A5)),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],

        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () =>
                    Get.toNamed(AppRoutes.orderDetails, arguments: order),
                icon: const Icon(Icons.receipt_long, size: 16),
                label: const Text('Order Details'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => Get.offNamed(AppRoutes.myOrders),
                icon: const Icon(Icons.shopping_bag_outlined, size: 16),
                label: const Text('My Orders'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF0F172A),
                  side: const BorderSide(color: Color(0xFFCBD5E1)),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // -------------------------------------------------------------
  // RETURN FLOW STAGES STEPPER
  // -------------------------------------------------------------
  Widget _buildReturnFlowStages(ReturnRequestModel request, OrderModel order) {
    final status = request.status;
    final isRejected = status == 'Rejected';
    final isCancelled = status == 'Cancelled';

    int currentStageIdx = 0;
    if (status == 'Pickup Scheduled') currentStageIdx = 1;
    if (status == 'Pickup Received') currentStageIdx = 2;
    if (status == 'Refund Pending') currentStageIdx = 2;
    if (status == 'Refund Processed') currentStageIdx = 3;

    final isExchange = request.resolutionType == 'Exchange';
    final isReplacement = request.resolutionType == 'Replacement';
    final isStoreCredit = request.resolutionType == 'Store Credit';
    final resLabel = request.resolutionType;

    final stages = [
      {
        'title': '$resLabel Requested',
        'desc': '$resLabel request submitted by customer.',
        'detail': 'Reason: ${request.reason}',
        'date': request.createdAt.length >= 10
            ? request.createdAt.substring(0, 10)
            : (request.createdAt.isNotEmpty ? request.createdAt : 'Submitted'),
        'statuses': 'Initiated',
      },
      {
        'title': 'Pickup Scheduled',
        'desc': 'StyleHub logistics scheduled courier pickup.',
        'detail': request.pickupDate.isNotEmpty
            ? '${request.pickupType} • ${request.pickupDate}'
            : 'Type: ${request.pickupType}',
        'date': status != 'Initiated' ? 'Scheduled' : 'Pending scheduling',
        'statuses': 'Pickup Scheduled',
      },
      {
        'title': 'Pickup Received & Quality Check',
        'desc': 'Item received at hub and quality check completed.',
        'detail': 'Inspection: Verified items against return policy',
        'date': (status == 'Pickup Received' ||
                status == 'Refund Pending' ||
                status == 'Refund Processed')
            ? 'Received & Verified'
            : 'Pending pickup',
        'statuses': 'Pickup Received',
      },
      {
        'title': isExchange
            ? 'Exchange Processed'
            : isReplacement
                ? 'Replacement Processed'
                : isStoreCredit
                    ? 'Store Credit Added'
                    : 'Refund Completed',
        'desc': (isExchange || isReplacement)
            ? '$resLabel approved and queued for dispatch.'
            : 'Amount of ₹${request.refundAmount.toStringAsFixed(2)} processed.',
        'detail': (isExchange || isReplacement)
            ? 'Resolution: $resLabel'
            : 'Via ${request.refundMethod}',
        'date': status == 'Refund Processed'
            ? 'Completed'
            : status == 'Refund Pending'
                ? 'Processing'
                : 'Pending inspection',
        'statuses': 'Refund Pending,Refund Processed',
      },
    ];

    if (isRejected || isCancelled) {
      stages.add({
        'title': isRejected ? 'Return Rejected' : 'Return Cancelled',
        'desc': isRejected
            ? 'Return request could not be processed.'
            : 'Return request was cancelled by customer.',
        'detail': isRejected
            ? 'Contact customer support for more information.'
            : 'You can submit a new request if eligible.',
        'date': 'Closed',
        'statuses': isRejected ? 'Rejected' : 'Cancelled',
      });
    }

    return Column(
      children: List.generate(stages.length, (idx) {
        final stage = stages[idx];
        final isLast = idx == stages.length - 1;

        bool isDone = false;
        bool isActive = false;

        if ((isRejected || isCancelled) && idx == stages.length - 1) {
          isDone = true;
          isActive = true;
        } else if (!isRejected && !isCancelled) {
          isDone = currentStageIdx >= idx;
          isActive = currentStageIdx == idx;
        }

        final stageStatuses = (stage['statuses'] ?? '').split(',');
        String? timelineNote;
        for (final ev in request.timeline) {
          if (stageStatuses.contains(ev.status)) {
            timelineNote = ev.note;
          }
        }

        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: (isRejected || isCancelled) &&
                              idx == stages.length - 1
                          ? (isRejected
                              ? const Color(0xFFDC2626)
                              : const Color(0xFF64748B))
                          : isDone
                              ? const Color(0xFF15803D)
                              : (isActive
                                  ? AppColors.primary
                                  : const Color(0xFFE2E8F0)),
                      border: Border.all(
                        color: isActive ? Colors.white : Colors.transparent,
                        width: 2,
                      ),
                    ),
                    child: Center(
                      child: (isRejected || isCancelled) &&
                              idx == stages.length - 1
                          ? const Icon(Icons.close, color: Colors.white, size: 14)
                          : isDone
                              ? const Icon(
                                  Icons.check,
                                  color: Colors.white,
                                  size: 14,
                                )
                              : Text(
                                  '${idx + 1}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                    ),
                  ),
                  if (!isLast)
                    Expanded(
                      child: Container(
                        width: 2,
                        color: isDone && currentStageIdx > idx
                            ? const Color(0xFF15803D)
                            : const Color(0xFFE2E8F0),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(bottom: isLast ? 0 : 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              stage['title']!,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: isDone || isActive
                                    ? AppColors.textPrimary
                                    : AppColors.textMuted,
                              ),
                            ),
                          ),
                          Text(
                            stage['date']!,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: isDone
                                  ? const Color(0xFF15803D)
                                  : AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        timelineNote ?? stage['desc']!,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        stage['detail']!,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }

  Widget _buildRefundRow(
    String label,
    String value, {
    bool isBold = false,
    bool highlight = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            color: isBold ? AppColors.textPrimary : AppColors.textSecondary,
            fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: highlight ? 15 : 13,
              fontWeight:
                  isBold || highlight ? FontWeight.w800 : FontWeight.w600,
              color: highlight ? AppColors.primary : AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }

  // -------------------------------------------------------------
  // VIEW B: 4-STEP GUIDED RETURN & REFUND WIZARD
  // -------------------------------------------------------------
  Widget _buildReturnWizard(
    BuildContext context,
    OrderModel order,
    OrdersController controller,
  ) {
    final reasons = [
      {
        'title': 'Damaged product',
        'subtitle': 'Item received in damaged condition',
        'icon': Icons.broken_image_outlined,
      },
      {
        'title': 'Defective item',
        'subtitle': 'Item is not working or stitched properly',
        'icon': Icons.report_problem_outlined,
      },
      {
        'title': 'Wrong product received',
        'subtitle': 'Different item or color than ordered',
        'icon': Icons.swap_horiz_rounded,
      },
      {
        'title': 'Size / Fit issue',
        'subtitle': 'Does not fit as expected',
        'icon': Icons.straighten_outlined,
      },
      {
        'title': 'Quality not as expected',
        'subtitle': 'Not satisfied with fabric or finish',
        'icon': Icons.star_border_rounded,
      },
      {
        'title': 'Other',
        'subtitle': 'Any other reason',
        'icon': Icons.edit_note_rounded,
      },
    ];

    return Obx(() {
      final step = controller.returnStep.value;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildWizardProgressBar(step, controller),
          const SizedBox(height: 20),
          if (step == 0)
            _buildWizardStep1ItemAndReason(order, controller, reasons)
          else if (step == 1)
            _buildWizardStep2ResolutionAndRefund(order, controller)
          else if (step == 2)
            _buildWizardStep3PickupAndSchedule(order, controller)
          else
            _buildWizardStep4Confirm(order, controller),
        ],
      );
    });
  }

  Widget _buildWizardProgressBar(int step, OrdersController controller) {
    const labels = ['Item & Reason', 'Resolution', 'Pickup', 'Confirm'];
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: List.generate(labels.length, (idx) {
          final isActive = idx == step;
          final isDone = idx < step;
          return Expanded(
            child: GestureDetector(
              onTap: idx < step ? () => controller.returnStep.value = idx : null,
              child: Column(
                children: [
                  Row(
                    children: [
                      if (idx > 0)
                        Expanded(
                          child: Container(
                            height: 2,
                            color: isDone || isActive
                                ? AppColors.primary
                                : const Color(0xFFE2E8F0),
                          ),
                        ),
                      Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isDone || isActive
                              ? AppColors.primary
                              : const Color(0xFFF1F5F9),
                        ),
                        child: Center(
                          child: isDone
                              ? const Icon(
                                  Icons.check,
                                  size: 14,
                                  color: Colors.white,
                                )
                              : Text(
                                  '${idx + 1}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: isActive
                                        ? Colors.white
                                        : AppColors.textSecondary,
                                  ),
                                ),
                        ),
                      ),
                      if (idx < labels.length - 1)
                        Expanded(
                          child: Container(
                            height: 2,
                            color: isDone
                                ? AppColors.primary
                                : const Color(0xFFE2E8F0),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    labels[idx],
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
                      color: isActive
                          ? AppColors.primary
                          : AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildWizardStep1ItemAndReason(
    OrderModel order,
    OrdersController controller,
    List<Map<String, dynamic>> reasons,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildStepHeader(
          '1',
          'Select Item(s) to Return',
          'Order ${order.orderNumber}',
        ),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.primary.withValues(alpha: 0.45)),
            borderRadius: BorderRadius.circular(14),
            color: Colors.white,
          ),
          child: Column(
            children: order.items.map((item) {
              final alreadyReturned = order.returns.any(
                (r) =>
                    r.orderItemId == item.id &&
                    r.status != 'Rejected' &&
                    r.status != 'Cancelled',
              );
              return Obx(() {
                final selected =
                    !alreadyReturned &&
                    controller.selectedReturnItemId.value == item.id;
                return InkWell(
                  onTap: alreadyReturned
                      ? null
                      : () => controller.selectedReturnItemId.value = item.id,
                  child: Opacity(
                    opacity: alreadyReturned ? 0.55 : 1.0,
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: selected
                            ? AppColors.primaryLight
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            alreadyReturned
                                ? Icons.check_circle_outline
                                : selected
                                    ? Icons.check_circle
                                    : Icons.radio_button_unchecked,
                            color: alreadyReturned
                                ? AppColors.textMuted
                                : selected
                                    ? AppColors.primary
                                    : AppColors.textMuted,
                            size: 22,
                          ),
                          const SizedBox(width: 12),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.network(
                              item.imageUrl,
                              width: 50,
                              height: 54,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Container(
                                width: 50,
                                height: 54,
                                color: AppColors.primaryLight,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.productName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                  ),
                                ),
                                Text(
                                  '₹${(item.price * item.quantity).toStringAsFixed(0)} • Qty: ${item.quantity} • Size: ${item.size}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                if (alreadyReturned)
                                  const Text(
                                    'Return already requested',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primary,
                                    ),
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
            }).toList(),
          ),
        ),
        const SizedBox(height: 22),
        _buildStepHeader(
          '2',
          'Select Return Reason',
          'Tell us why you want to return this item',
        ),
        Obx(
          () => Column(
            children: [
              ...reasons.map((r) {
                final title = r['title'] as String;
                final subtitle = r['subtitle'] as String;
                final icon = r['icon'] as IconData;
                final isSel = controller.selectedReason.value == title;
                return GestureDetector(
                  onTap: () => controller.selectedReason.value = title,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isSel ? AppColors.primaryLight : Colors.white,
                      border: Border.all(
                        color: isSel ? AppColors.primary : AppColors.border,
                        width: isSel ? 1.5 : 1,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          icon,
                          size: 20,
                          color: isSel
                              ? AppColors.primary
                              : AppColors.textSecondary,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight:
                                      isSel ? FontWeight.w800 : FontWeight.w600,
                                ),
                              ),
                              Text(
                                subtitle,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          isSel
                              ? Icons.radio_button_checked
                              : Icons.radio_button_off,
                          size: 20,
                          color: isSel ? AppColors.primary : AppColors.textMuted,
                        ),
                      ],
                    ),
                  ),
                );
              }),
              if (controller.selectedReason.value == 'Other') ...[
                const SizedBox(height: 4),
                TextField(
                  maxLength: 200,
                  maxLines: 2,
                  onChanged: (val) => controller.customReason.value = val,
                  decoration: _inputDecoration(
                    'Enter your return reason...',
                  ),
                ),
              ],
              const SizedBox(height: 8),
              const Text(
                'Describe the issue (optional)',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                maxLength: 500,
                maxLines: 3,
                onChanged: (val) => controller.issueDescription.value = val,
                decoration: _inputDecoration(
                  'Share any extra details (e.g. visible stain, wrong size tag)...',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: () {
              if (controller.selectedReturnItemId.value == null) {
                Get.snackbar(
                  'Choose an item',
                  'Select an eligible item to continue.',
                );
                return;
              }
              if (controller.selectedReason.value == 'Other' &&
                  controller.customReason.value.trim().isEmpty) {
                Get.snackbar(
                  'Enter reason',
                  'Please describe your reason for return.',
                );
                return;
              }
              controller.returnStep.value = 1;
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'Continue',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildWizardStep2ResolutionAndRefund(
    OrderModel order,
    OrdersController controller,
  ) {
    const resolutions = [
      {
        'title': 'Refund',
        'subtitle': 'Get your money back for this item',
        'icon': Icons.currency_rupee_rounded,
      },
      {
        'title': 'Replacement',
        'subtitle': 'Get the same item again',
        'icon': Icons.autorenew_rounded,
      },
      {
        'title': 'Exchange',
        'subtitle': 'Change to a different size or colour',
        'icon': Icons.swap_calls_rounded,
      },
      {
        'title': 'Store Credit',
        'subtitle': 'Instant wallet balance for future orders',
        'icon': Icons.account_balance_wallet_outlined,
      },
    ];

    final isCod =
        order.paymentMethod == 'Cash on Delivery' ||
        order.paymentMethod == 'COD';

    return Obx(
      () => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildStepHeader(
            '2',
            'Choose Resolution',
            'How would you like to proceed?',
          ),
          ...resolutions.map((res) {
            final title = res['title'] as String;
            final subtitle = res['subtitle'] as String;
            final icon = res['icon'] as IconData;
            final isSel = controller.resolutionType.value == title;
            return GestureDetector(
              onTap: () => controller.resolutionType.value = title,
              child: Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isSel ? AppColors.primaryLight : Colors.white,
                  border: Border.all(
                    color: isSel ? AppColors.primary : AppColors.border,
                    width: isSel ? 1.5 : 1,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      icon,
                      size: 20,
                      color: isSel
                          ? AppColors.primary
                          : AppColors.textSecondary,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight:
                                  isSel ? FontWeight.w800 : FontWeight.w600,
                            ),
                          ),
                          Text(
                            subtitle,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      isSel
                          ? Icons.radio_button_checked
                          : Icons.radio_button_off,
                      size: 20,
                      color: isSel ? AppColors.primary : AppColors.textMuted,
                    ),
                  ],
                ),
              ),
            );
          }),
          if (controller.resolutionType.value == 'Refund') ...[
            const SizedBox(height: 18),
            _buildStepHeader(
              '₹',
              'Select Refund Method',
              'Choose where you want to receive the refund',
            ),
            if (!isCod)
              _buildRefundMethodTile(
                controller,
                title: 'Original Payment Method',
                subtitle: 'Refund to your ${order.paymentMethod} account',
                icon: Icons.credit_card_outlined,
              ),
            _buildRefundMethodTile(
              controller,
              title: 'UPI',
              subtitle: 'Fast refund directly to your UPI ID',
              icon: Icons.qr_code_2_rounded,
            ),
            if (controller.refundMethod.value == 'UPI') ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: TextField(
                  onChanged: (v) => controller.upiId.value = v,
                  decoration: _inputDecoration('Enter UPI ID (e.g. name@upi)'),
                ),
              ),
            ],
            _buildRefundMethodTile(
              controller,
              title: 'Bank Account',
              subtitle: 'NEFT / IMPS transfer to your bank account',
              icon: Icons.account_balance_outlined,
            ),
            if (controller.refundMethod.value == 'Bank Account') ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: TextField(
                  onChanged: (v) => controller.bankAccountName.value = v,
                  decoration: _inputDecoration('Account Holder Name'),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: TextField(
                  keyboardType: TextInputType.number,
                  onChanged: (v) => controller.bankAccountNumber.value = v,
                  decoration: _inputDecoration('Bank Account Number'),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: TextField(
                  onChanged: (v) => controller.bankIfsc.value = v,
                  decoration: _inputDecoration('IFSC Code (e.g. SBIN0001234)'),
                ),
              ),
            ],
          ],
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => controller.returnStep.value = 0,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('Back'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: ElevatedButton(
                  onPressed: () {
                    if (controller.resolutionType.value == 'Refund') {
                      if (controller.refundMethod.value == 'UPI' &&
                          (!controller.upiId.value.contains('@') ||
                              controller.upiId.value.trim().isEmpty)) {
                        Get.snackbar(
                          'Enter UPI ID',
                          'Please enter a valid UPI ID.',
                        );
                        return;
                      }
                      if (controller.refundMethod.value == 'Bank Account' &&
                          (controller.bankAccountNumber.value.trim().isEmpty ||
                              controller.bankIfsc.value.trim().isEmpty)) {
                        Get.snackbar(
                          'Enter bank details',
                          'Account number and IFSC are required.',
                        );
                        return;
                      }
                    }
                    controller.returnStep.value = 2;
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Continue',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRefundMethodTile(
    OrdersController controller, {
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    final isSel = controller.refundMethod.value == title;
    return GestureDetector(
      onTap: () => controller.refundMethod.value = title,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSel ? AppColors.primaryLight : Colors.white,
          border: Border.all(
            color: isSel ? AppColors.primary : AppColors.border,
            width: isSel ? 1.5 : 1,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 20,
              color: isSel ? AppColors.primary : AppColors.textSecondary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: isSel ? FontWeight.w800 : FontWeight.w600,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              isSel ? Icons.radio_button_checked : Icons.radio_button_off,
              size: 20,
              color: isSel ? AppColors.primary : AppColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWizardStep3PickupAndSchedule(
    OrderModel order,
    OrdersController controller,
  ) {
    final upcomingDates = List.generate(
      4,
      (i) => DateFormat('EEE, dd MMM yyyy').format(
        DateTime.now().add(Duration(days: i + 1)),
      ),
    );
    const timeSlots = [
      '10:00 AM - 1:00 PM',
      '1:00 PM - 4:00 PM',
      '4:00 PM - 7:00 PM',
    ];

    return Obx(
      () => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildStepHeader(
            '3',
            'Pickup or Drop-off',
            'Choose how you want to return the item',
          ),
          Row(
            children: ['Pickup', 'Drop at Store'].map((mode) {
              final isSel = controller.pickupType.value == mode;
              final label = mode == 'Pickup' ? 'Home Pickup' : 'Drop at Store';
              return Expanded(
                child: GestureDetector(
                  onTap: () => controller.pickupType.value = mode,
                  child: Container(
                    margin: EdgeInsets.only(right: mode == 'Pickup' ? 10 : 0),
                    padding: const EdgeInsets.symmetric(
                      vertical: 16,
                      horizontal: 12,
                    ),
                    decoration: BoxDecoration(
                      color: isSel ? AppColors.primaryLight : Colors.white,
                      border: Border.all(
                        color: isSel ? AppColors.primary : AppColors.border,
                        width: isSel ? 1.5 : 1,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          mode == 'Pickup'
                              ? Icons.local_shipping_outlined
                              : Icons.storefront_outlined,
                          color: isSel
                              ? AppColors.primary
                              : AppColors.textSecondary,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          label,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: isSel
                                ? AppColors.primary
                                : AppColors.textPrimary,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 18),
          if (controller.pickupType.value == 'Pickup') ...[
            const Text(
              'Pickup Address',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            GestureDetector(
              onTap: () => controller.useCustomPickupAddress.value = false,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: !controller.useCustomPickupAddress.value
                      ? AppColors.primaryLight
                      : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: !controller.useCustomPickupAddress.value
                        ? AppColors.primary
                        : AppColors.border,
                    width: !controller.useCustomPickupAddress.value ? 1.5 : 1,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      !controller.useCustomPickupAddress.value
                          ? Icons.radio_button_checked
                          : Icons.radio_button_off,
                      size: 20,
                      color: !controller.useCustomPickupAddress.value
                          ? AppColors.primary
                          : AppColors.textMuted,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Same as Delivery Address (${order.addressType})',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${order.customerName} • ${order.deliveryAddress}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () => controller.useCustomPickupAddress.value = true,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: controller.useCustomPickupAddress.value
                      ? AppColors.primaryLight
                      : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: controller.useCustomPickupAddress.value
                        ? AppColors.primary
                        : AppColors.border,
                    width: controller.useCustomPickupAddress.value ? 1.5 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      controller.useCustomPickupAddress.value
                          ? Icons.radio_button_checked
                          : Icons.radio_button_off,
                      size: 20,
                      color: controller.useCustomPickupAddress.value
                          ? AppColors.primary
                          : AppColors.textMuted,
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Enter a different / manual pickup address',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (controller.useCustomPickupAddress.value) ...[
              const SizedBox(height: 10),
              TextField(
                maxLines: 3,
                maxLength: 300,
                onChanged: (v) => controller.customPickupAddress.value = v,
                decoration: _inputDecoration(
                  'Enter full pickup address (House/Flat, Street, City, Pincode, Phone)...',
                ),
              ),
            ],
            const SizedBox(height: 16),
            const Text(
              'Pickup Date',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: upcomingDates.map((d) {
                final isSel = controller.pickupDate.value == d;
                return ChoiceChip(
                  label: Text(d),
                  selected: isSel,
                  selectedColor: AppColors.primaryLight,
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: isSel ? AppColors.primary : AppColors.textPrimary,
                  ),
                  onSelected: (_) => controller.pickupDate.value = d,
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            const Text(
              'Preferred Time Slot',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: timeSlots.map((slot) {
                final isSel = controller.pickupTimeSlot.value == slot;
                return ChoiceChip(
                  label: Text(slot),
                  selected: isSel,
                  selectedColor: AppColors.primaryLight,
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: isSel ? AppColors.primary : AppColors.textPrimary,
                  ),
                  onSelected: (_) => controller.pickupTimeSlot.value = slot,
                );
              }).toList(),
            ),
          ] else ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: const Text(
                'Bring your item in original packaging to any StyleHub partner drop-off desk within 7 days. Instant drop verification available!',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                  height: 1.4,
                ),
              ),
            ),
          ],
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => controller.returnStep.value = 1,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('Back'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: ElevatedButton(
                  onPressed: () {
                    if (controller.pickupType.value == 'Pickup' &&
                        controller.useCustomPickupAddress.value &&
                        controller.customPickupAddress.value.trim().isEmpty) {
                      Get.snackbar(
                        'Enter pickup address',
                        'Please enter the manual pickup address to continue.',
                      );
                      return;
                    }
                    controller.returnStep.value = 3;
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Review Request',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildWizardStep4Confirm(
    OrderModel order,
    OrdersController controller,
  ) {
    final item = order.items.firstWhereOrNull(
      (i) => i.id == controller.selectedReturnItemId.value,
    );
    final subtotal = item == null ? 0.0 : item.price * item.quantity;
    final estimated = order.itemTotal <= 0
        ? subtotal
        : (subtotal - (order.discountAmount * subtotal / order.itemTotal))
            .clamp(0.0, subtotal);

    final reasonText = controller.selectedReason.value == 'Other'
        ? controller.customReason.value.trim()
        : controller.selectedReason.value;

    return Obx(
      () => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildStepHeader(
            '4',
            'Confirm Return Request',
            'Please review your return details before submitting',
          ),
          if (item != null)
            Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(
                      item.imageUrl,
                      width: 56,
                      height: 60,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        width: 56,
                        height: 60,
                        color: AppColors.primaryLight,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.productName,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          'Qty: ${item.quantity} • Size: ${item.size}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '₹${subtotal.toStringAsFixed(0)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
            ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                _buildRefundRow('Return Reason', reasonText, isBold: true),
                if (controller.issueDescription.value.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _buildRefundRow(
                    'Issue Note',
                    controller.issueDescription.value.trim(),
                  ),
                ],
                const SizedBox(height: 8),
                _buildRefundRow(
                  'Resolution',
                  controller.resolutionType.value,
                  isBold: true,
                ),
                if (controller.resolutionType.value == 'Refund') ...[
                  const SizedBox(height: 8),
                  _buildRefundRow('Refund Method', controller.refundMethod.value),
                ],
                const SizedBox(height: 8),
                _buildRefundRow(
                  'Return Mode',
                  controller.pickupType.value == 'Pickup'
                      ? 'Home Pickup (${controller.pickupDate.value} • ${controller.pickupTimeSlot.value})'
                      : 'Drop at Store',
                ),
                if (controller.pickupType.value == 'Pickup') ...[
                  const SizedBox(height: 8),
                  _buildRefundRow(
                    'Pickup Address',
                    controller.useCustomPickupAddress.value
                        ? controller.customPickupAddress.value.trim()
                        : order.deliveryAddress,
                  ),
                ],
                const Divider(height: 22),
                _buildRefundRow(
                  'Estimated Refund',
                  '₹${estimated.toStringAsFixed(2)}',
                  isBold: true,
                  highlight: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: controller.isSubmittingReturn.value
                      ? null
                      : () => controller.returnStep.value = 2,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('Back'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: ElevatedButton(
                  onPressed: controller.isSubmittingReturn.value
                      ? null
                      : () => controller.initiateReturn(order.id),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: controller.isSubmittingReturn.value
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Text(
                          'Confirm Return Request',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 13, color: AppColors.textMuted),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
    );
  }

  // -------------------------------------------------------------
  // VIEW C: CANCELLED ORDER REFUND FLOW
  // -------------------------------------------------------------
  Widget _buildCancelledRefundFlow(BuildContext context, OrderModel order) {
    final isRefunded = order.paymentStatus == 'Refunded';
    final isRefundPending = order.paymentStatus == 'Refund Pending';
    final hasRefund = isRefunded || isRefundPending;

    final themeColor = isRefunded
        ? const Color(0xFF15803D)
        : isRefundPending
            ? const Color(0xFFD97706)
            : const Color(0xFF64748B);
    final bgColor = isRefunded
        ? const Color(0xFFF0FDF4)
        : isRefundPending
            ? const Color(0xFFFFFBEB)
            : const Color(0xFFF8FAFC);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: themeColor.withValues(alpha: 0.3)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: themeColor.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isRefunded
                      ? Icons.verified
                      : isRefundPending
                          ? Icons.autorenew
                          : Icons.cancel_outlined,
                  color: themeColor,
                  size: 24,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isRefunded
                          ? 'Refund Processed'
                          : isRefundPending
                              ? 'Refund Pending'
                              : 'Order Cancelled',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: themeColor,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      hasRefund
                          ? '₹${order.totalAmount.toStringAsFixed(2)} • ${order.paymentMethod}'
                          : 'Order ${order.orderNumber} • No online payment was collected',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Refund Summary',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              _buildRefundRow('Order Number', order.orderNumber, isBold: true),
              const SizedBox(height: 8),
              _buildRefundRow(
                'Order Amount',
                '₹${order.totalAmount.toStringAsFixed(2)}',
                highlight: hasRefund,
                isBold: true,
              ),
              const SizedBox(height: 8),
              _buildRefundRow('Payment Method', order.paymentMethod),
              const SizedBox(height: 8),
              _buildRefundRow('Payment Status', order.paymentStatus),
              const SizedBox(height: 12),
              Text(
                isRefunded
                    ? 'Your refund has been credited back to your ${order.paymentMethod} account.'
                    : isRefundPending
                        ? 'Your refund has been initiated and will reflect in your ${order.paymentMethod} within 3–5 business days.'
                        : 'This order was cancelled before payment collection, so no refund is required.',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // -------------------------------------------------------------
  // VIEW D: DELIVERED ORDER OUTSIDE 7-DAY RETURN WINDOW
  // -------------------------------------------------------------
  Widget _buildReturnWindowClosedView(BuildContext context, OrderModel order) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7ED),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFED7AA)),
      ),
      child: const Row(
        children: [
          Icon(Icons.info_outline, color: Color(0xFF9A3412)),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'This order is outside the 7-day return window. New returns can only be requested within 7 days of delivery.',
              style: TextStyle(
                fontSize: 13,
                color: Color(0xFF9A3412),
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------
  // RETURN POLICY & HELP CENTER CARD
  // -------------------------------------------------------------
  Widget _buildPolicyAndHelpCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.policy_outlined, color: AppColors.primary, size: 18),
              SizedBox(width: 8),
              Text(
                'Return Policy & Help Center',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            '• 7-day easy return & exchange window from delivery.\n'
            '• Doorstep pickup or drop-off at partner store.\n'
            '• Refunds credited within 3–5 business days after quality check.',
            style: TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => Get.toNamed('/help-support'),
              icon: const Icon(Icons.support_agent, size: 16),
              label: const Text('Need more help? Chat with Support'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepHeader(String number, String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: const BoxDecoration(
              color: AppColors.primary,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                number,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
