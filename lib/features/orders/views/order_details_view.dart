import '../models/order_model.dart';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/routes/app_routes.dart';
import '../controllers/orders_controller.dart';

class OrderDetailsView extends StatefulWidget {
  const OrderDetailsView({super.key});

  @override
  State<OrderDetailsView> createState() => _OrderDetailsViewState();
}

class _OrderDetailsViewState extends State<OrderDetailsView> {
  final controller = Get.put(OrdersController());
  int orderId = 0;

  @override
  void initState() {
    super.initState();
    _initOrder();
  }

  void _initOrder() async {
    // 1. Check Get.arguments for OrderModel
    if (Get.arguments is OrderModel) {
      final ord = Get.arguments as OrderModel;
      orderId = ord.id;
      controller.currentOrder.value = ord;
      controller.fetchOrderDetail(orderId, silent: true);
      return;
    }

    // 2. Check Get.arguments for int id
    if (Get.arguments is int && (Get.arguments as int) > 0) {
      orderId = Get.arguments as int;
      controller.fetchOrderDetail(orderId);
      return;
    }

    // 2. Check query parameter id (e.g. ?id=2)
    final paramId = Get.parameters['id'];
    if (paramId != null && int.tryParse(paramId) != null) {
      orderId = int.parse(paramId);
      controller.fetchOrderDetail(orderId);
      return;
    }

    // 3. Check existing loaded orders in controller
    if (controller.orders.isNotEmpty) {
      orderId = controller.orders.first.id;
      controller.fetchOrderDetail(orderId);
      return;
    }

    // 4. Fallback: fetch orders and pick the user's latest order
    await controller.fetchOrders();
    if (controller.orders.isNotEmpty) {
      orderId = controller.orders.first.id;
      controller.fetchOrderDetail(orderId);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (Navigator.canPop(context)) {
              Get.back();
            } else {
              Get.offNamed(AppRoutes.myOrders);
            }
          },
        ),
        title: const Text(
          'Order Details',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        actions: [
          Obx(() {
            final ord = controller.currentOrder.value;
            if (ord == null) return const SizedBox.shrink();
            return IconButton(
              tooltip: 'Download Invoice',
              icon: const Icon(Icons.download_outlined, color: AppColors.primary),
              onPressed: () => controller.downloadInvoice(ord.id),
            );
          }),
          IconButton(
            icon: const Icon(Icons.refresh, color: AppColors.primary),
            onPressed: () {
              if (orderId > 0) controller.fetchOrderDetail(orderId);
            },
          ),
        ],
      ),
      body: Obx(() {
        if (controller.isLoading.value) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          );
        }

        final order = controller.currentOrder.value;
        if (order == null) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(32.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight.withOpacity(0.5),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.receipt_long_outlined,
                      size: 52,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Order Not Found',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'We could not locate this order. It may have been created in another session or the link is expired.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    onPressed: () => Get.offNamed(AppRoutes.myOrders),
                    icon: const Icon(Icons.list_alt_rounded),
                    label: const Text('View All My Orders'),
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: () => Get.offAllNamed(AppRoutes.home),
                    child: const Text(
                      'Continue Shopping',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        final firstItem = order.items.isNotEmpty ? order.items.first : null;
        final isReturnedOrRefunded =
            order.returns.any(
              (r) => r.status != 'Cancelled' && r.status != 'Rejected',
            ) ||
            order.paymentStatus == 'Refunded' ||
            order.paymentStatus == 'Partially Refunded' ||
            order.paymentStatus == 'Refund Pending';
        final isCancelled = order.orderStatus.toLowerCase() == 'cancelled';

        return RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () => controller.fetchOrderDetail(orderId),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(20),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 800),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Cancelled Status & Location Card
                    if (isCancelled) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        margin: const EdgeInsets.only(bottom: 18),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFFECACA)),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: const BoxDecoration(
                                color: Color(0xFFDC2626),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.cancel_outlined,
                                color: Colors.white,
                                size: 18,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Order Cancelled',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 14,
                                      color: Color(0xFF991B1B),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    order.shipment != null &&
                                            order.shipment!.currentLocation.isNotEmpty
                                        ? 'Location: ${order.shipment!.currentLocation}'
                                        : 'Cancelled by Customer',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFFB91C1C),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    // Tracking Number Quick Card (hidden for returned/refunded/cancelled orders)
                    if (!isReturnedOrRefunded && !isCancelled) ...[
                      InkWell(
                      onTap: () =>
                          Get.toNamed('/order-tracking', arguments: order.id),
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF0FDF4),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFBBF7D0)),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: const BoxDecoration(
                                color: Color(0xFF10B981),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.local_shipping,
                                color: Colors.white,
                                size: 16,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        order.trackingNumber,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13,
                                          color: Color(0xFF0F172A),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFDCFCE7),
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: const Text(
                                          'TRACKING',
                                          style: TextStyle(
                                            fontSize: 9,
                                            fontWeight: FontWeight.w800,
                                            color: Color(0xFF15803D),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Status: ${order.orderStatus} • Payment: ${order.paymentStatus}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Color(0xFF15803D),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  const Text(
                                    'Tap to view live tracking',
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: Color(0xFF15803D),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right,
                              color: Color(0xFF16A34A),
                              size: 20,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    ],

                    // Product Info Card with "Buy Again" button matching Screen 16
                    if (firstItem != null) ...[
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          border: Border.all(color: AppColors.border),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Image.network(
                                firstItem.imageUrl,
                                width: 70,
                                height: 75,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => Container(
                                  width: 70,
                                  height: 75,
                                  color: AppColors.primaryLight,
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    firstItem.productName,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '₹${firstItem.price.toInt()}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 14,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Size: ${firstItem.size} | Color: ${firstItem.color} | Qty: ${firstItem.quantity}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            OutlinedButton(
                              onPressed: () => controller.buyAgain(order.id),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                side: const BorderSide(
                                  color: AppColors.primary,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              child: Obx(
                                () => controller.isBuyingAgain.value
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Text(
                                        'Buy Again',
                                        style: TextStyle(
                                          color: AppColors.primary,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],

                    if (order.returns.isNotEmpty) ...[
                      const Text(
                        'Return & Refund Tracking',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      ...order.returns.map(
                        (returnRequest) {
                          final isComplete =
                              returnRequest.status == 'Refund Processed';
                          final isRejected =
                              returnRequest.status == 'Rejected';
                          final themeColor = isComplete
                              ? const Color(0xFF15803D)
                              : isRejected
                              ? const Color(0xFFDC2626)
                              : const Color(0xFFD97706);
                          final bgTheme = isComplete
                              ? const Color(0xFFF0FDF4)
                              : isRejected
                              ? const Color(0xFFFEF2F2)
                              : const Color(0xFFFFFBEB);

                          int stepIdx = 0;
                          if (returnRequest.status == 'Pickup Scheduled') {
                            stepIdx = 1;
                          } else if (returnRequest.status == 'Pickup Received' ||
                              returnRequest.status == 'Refund Pending') {
                            stepIdx = 2;
                          } else if (returnRequest.status == 'Refund Processed') {
                            stepIdx = 3;
                          }

                          final stepNames = ['Requested', 'Pickup', 'Received', 'Refunded'];

                          return Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: bgTheme,
                              border: Border.all(
                                color: themeColor.withValues(alpha: 0.35),
                                width: 1.5,
                              ),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      isComplete
                                          ? Icons.verified
                                          : isRejected
                                          ? Icons.cancel
                                          : Icons.autorenew,
                                      color: themeColor,
                                      size: 20,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Return Status: ',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 14,
                                              color: themeColor,
                                            ),
                                          ),
                                          Text(
                                            returnRequest.productName,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      '₹',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                        color: themeColor,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                // 4-step progress row
                                Row(
                                  children: List.generate(
                                      stepNames.length * 2 - 1, (i) {
                                    if (i.isOdd) {
                                      final lIdx = i ~/ 2;
                                      return Expanded(
                                        child: Container(
                                          height: 2,
                                          color: stepIdx > lIdx
                                              ? themeColor
                                              : const Color(0xFFCBD5E1),
                                        ),
                                      );
                                    }
                                    final sIdx = i ~/ 2;
                                    final isDone = stepIdx >= sIdx;
                                    final isCur = stepIdx == sIdx;
                                    return Column(
                                      children: [
                                        Container(
                                          width: isCur ? 14 : 10,
                                          height: isCur ? 14 : 10,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: isDone ? themeColor : Colors.white,
                                            border: Border.all(
                                              color: isDone
                                                  ? themeColor
                                                  : const Color(0xFF94A3B8),
                                              width: 2,
                                            ),
                                          ),
                                          child: isDone && !isCur
                                              ? const Icon(Icons.check,
                                                  size: 6, color: Colors.white)
                                              : null,
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          stepNames[sIdx],
                                          style: TextStyle(
                                            fontSize: 9,
                                            fontWeight: isCur
                                                ? FontWeight.w800
                                                : FontWeight.w600,
                                            color: isDone
                                                ? themeColor
                                                : AppColors.textMuted,
                                          ),
                                        ),
                                      ],
                                    );
                                  }),
                                ),
                                const SizedBox(height: 12),
                                if (returnRequest.timeline.isNotEmpty) ...[
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      returnRequest.timeline.last.note,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                ],
                                SizedBox(
                                  width: double.infinity,
                                  child: ElevatedButton.icon(
                                    onPressed: () => Get.toNamed(
                                      AppRoutes.returnRefund,
                                      arguments: order,
                                    ),
                                    icon: const Icon(Icons.open_in_new, size: 14),
                                    label: const Text('View Full Return & Refund Flow'),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: themeColor,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(vertical: 9),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 14),
                    ],
                    if ((order.returnEligible &&
                            order.items.any((item) => !order.returns.any(
                                  (r) =>
                                      r.orderItemId == item.id &&
                                      r.status != 'Rejected' &&
                                      r.status != 'Cancelled',
                                ))) ||
                        order.returns.isEmpty) ...[
                      // Return / Refund Action for every order according to its status
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF9FAFB),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    order.orderStatus.toLowerCase() == 'cancelled'
                                        ? 'Cancellation & Refund Flow'
                                        : (order.returns.isEmpty
                                            ? 'Need to return or refund an item?'
                                            : 'Need to return another item?'),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    order.orderStatus.toLowerCase() == 'cancelled'
                                        ? 'View refund status & details for this order'
                                        : (order.orderStatus.toLowerCase() == 'delivered' && !order.returnEligible)
                                            ? '7-day return window closed'
                                            : 'Select item & reason to submit return / refund request',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            ElevatedButton(
                              onPressed: () => Get.toNamed(
                                AppRoutes.returnRefund,
                                arguments: order,
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                              ),
                              child: Text(
                                order.orderStatus.toLowerCase() == 'cancelled'
                                    ? 'Refund Flow'
                                    : (order.orderStatus.toLowerCase() == 'delivered' && !order.returnEligible)
                                        ? 'View Info'
                                        : 'Return / Refund',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],

                    // Refund Banner if order is cancelled and refund is active
                    if (order.paymentStatus == 'Refund Pending' || order.paymentStatus == 'Refunded') ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        margin: const EdgeInsets.only(bottom: 18),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF0FDF4),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFF86EFAC)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.verified, color: Color(0xFF16A34A), size: 24),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    order.paymentStatus == 'Refunded' ? 'Refund Processed' : 'Refund Pending',
                                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: Color(0xFF166534)),
                                  ),
                                  Text(
                                    '₹${order.totalAmount.toStringAsFixed(2)} returned to ${order.paymentMethod}.',
                                    style: const TextStyle(fontSize: 11, color: Color(0xFF15803D)),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    // Order Cancellation Button if placed/processing and no active/completed return or refund
                    if ((order.orderStatus == 'Order Placed' || order.orderStatus == 'Processing') &&
                        !order.returns.any((r) => r.status != 'Cancelled' && r.status != 'Rejected') &&
                        order.paymentStatus != 'Refunded' &&
                        order.paymentStatus != 'Partially Refunded' &&
                        order.paymentStatus != 'Refund Pending') ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        margin: const EdgeInsets.only(bottom: 20),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFFECACA)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Cancel Order',
                                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Color(0xFF991B1B)),
                                  ),
                                  Text(
                                    order.paymentStatus == 'Paid'
                                        ? 'Full refund of ₹${order.totalAmount.toStringAsFixed(0)} will be initiated'
                                        : 'Cancel order before shipping',
                                    style: const TextStyle(fontSize: 11, color: Color(0xFFB91C1C)),
                                  ),
                                ],
                              ),
                            ),
                            OutlinedButton(
                              onPressed: () {
                                Get.defaultDialog(
                                  title: 'Cancel Order',
                                  titleStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                                  middleText: order.paymentStatus == 'Paid'
                                      ? 'Are you sure you want to cancel this order? Your full refund of ₹${order.totalAmount.toStringAsFixed(2)} will be refunded to your ${order.paymentMethod}.'
                                      : 'Are you sure you want to cancel Order #${order.orderNumber}?',
                                  textConfirm: 'Yes, Cancel',
                                  textCancel: 'Keep Order',
                                  confirmTextColor: Colors.white,
                                  buttonColor: const Color(0xFFDC2626),
                                  onConfirm: () async {
                                    Get.back();
                                    await controller.cancelOrder(order.id);
                                  },
                                );
                              },
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFFDC2626),
                                side: const BorderSide(color: Color(0xFFDC2626)),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              ),
                              child: Obx(
                                () => controller.isCancellingOrder.value
                                    ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFDC2626)))
                                    : const Text('Cancel Order', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    // Vertical Delivery Timeline (hidden when returned, refunded, or cancelled)
                    if (!isReturnedOrRefunded && !isCancelled) ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Delivery Timeline',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () => Get.toNamed(
                              AppRoutes.orderTracking,
                              arguments: order,
                            ),
                            icon: const Icon(
                              Icons.open_in_new,
                              size: 14,
                              color: AppColors.primary,
                            ),
                            label: const Text(
                              'Full Tracking',
                              style: TextStyle(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ...(() {
                        final milestones = order.shipment?.milestones ?? const [];
                        final steps = milestones.isNotEmpty
                            ? milestones
                                  .map(
                                    (m) => {
                                      'title': m.title,
                                      'subtitle': m.location.isNotEmpty
                                          ? '${m.dateFormatted} • ${m.location}'
                                          : m.dateFormatted,
                                      'done': m.isCompleted,
                                    },
                                  )
                                  .toList()
                            : order.timeline
                                  .map(
                                    (s) => {
                                      'title': s.statusStep,
                                      'subtitle': s.dateText,
                                      'done': s.isCompleted,
                                    },
                                  )
                                  .toList();
                        return List.generate(steps.length, (idx) {
                          final step = steps[idx];
                          final isLast = idx == steps.length - 1;
                          final isDone = step['done'] as bool;
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Column(
                                children: [
                                  Container(
                                    width: 16,
                                    height: 16,
                                    decoration: BoxDecoration(
                                      color: isDone
                                          ? const Color(0xFF10B981)
                                          : Colors.grey.shade300,
                                      shape: BoxShape.circle,
                                    ),
                                    child: isDone
                                        ? const Icon(
                                            Icons.check,
                                            size: 10,
                                            color: Colors.white,
                                          )
                                        : null,
                                  ),
                                  if (!isLast)
                                    Container(
                                      width: 2,
                                      height: 38,
                                      color: isDone
                                          ? const Color(0xFF10B981)
                                          : Colors.grey.shade300,
                                    ),
                                ],
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        step['title'] as String,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                          color: isDone
                                              ? AppColors.textPrimary
                                              : AppColors.textMuted,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        step['subtitle'] as String,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          );
                        });
                      })(),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () => Get.toNamed(
                                AppRoutes.orderTracking,
                                arguments: order,
                              ),
                              icon: const Icon(Icons.local_shipping_outlined),
                              label: const Text('Track Order Live'),
                            ),
                          ),
                          if (order.orderStatus.toLowerCase() != 'delivered') ...[
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () =>
                                    _showRescheduleSheet(context, order),
                                icon: const Icon(
                                  Icons.calendar_today_outlined,
                                  size: 16,
                                ),
                                label: const Text(
                                  'Reschedule',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.primary,
                                  side: const BorderSide(
                                    color: AppColors.primary,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 13,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 12),
                    ],

                    // Download Invoice Button
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () => controller.downloadInvoice(order.id),
                        icon: const Icon(Icons.download_outlined, size: 18),
                        label: const Text(
                          'Download Invoice',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primary,
                          side: const BorderSide(color: AppColors.primary),
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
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
      }),
    );
  }

  void _showRescheduleSheet(BuildContext context, OrderModel order) {
    final dates = List.generate(
      4,
      (i) => DateFormat('EEE, dd MMM').format(
        DateTime.now().add(Duration(days: i + 1)),
      ),
    );
    const slots = [
      '10:00 AM - 1:00 PM',
      '1:00 PM - 4:00 PM',
      '4:00 PM - 7:00 PM',
    ];
    final selectedDate = dates.first.obs;
    final selectedSlot = slots.first.obs;

    Get.bottomSheet(
      Container(
        padding: const EdgeInsets.all(20),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Obx(
          () => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Reschedule Delivery',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                'Current ETA: ${order.estimatedDelivery}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Select New Date',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: dates.map((d) {
                  final sel = selectedDate.value == d;
                  return ChoiceChip(
                    label: Text(d),
                    selected: sel,
                    selectedColor: AppColors.primaryLight,
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: sel ? AppColors.primary : AppColors.textPrimary,
                    ),
                    onSelected: (_) => selectedDate.value = d,
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              const Text(
                'Preferred Time Slot',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: slots.map((s) {
                  final sel = selectedSlot.value == s;
                  return ChoiceChip(
                    label: Text(s),
                    selected: sel,
                    selectedColor: AppColors.primaryLight,
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: sel ? AppColors.primary : AppColors.textPrimary,
                    ),
                    onSelected: (_) => selectedSlot.value = s,
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: controller.isReschedulingOrder.value
                      ? null
                      : () async {
                          final ok = await controller.rescheduleOrder(
                            order.id,
                            selectedDate.value,
                            selectedSlot.value,
                          );
                          if (ok && (Get.isBottomSheetOpen ?? false)) {
                            Get.back();
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: controller.isReschedulingOrder.value
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Text(
                          'Confirm Reschedule',
                          style: TextStyle(fontWeight: FontWeight.w800),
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
