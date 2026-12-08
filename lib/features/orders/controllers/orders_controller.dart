import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:dio/dio.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/storage/storage_service.dart';
import '../../../core/routes/app_routes.dart';
import '../../cart/controllers/cart_controller.dart';
import '../models/order_model.dart';

class OrdersController extends GetxController {
  final isLoading = true.obs;
  final allOrders = <OrderModel>[].obs;
  final orders = <OrderModel>[].obs;
  final currentOrder = Rxn<OrderModel>();
  final trackingData = Rxn<ShipmentTrackingModel>();
  final isTrackingLoading = false.obs;
  final selectedFilter = 'All'.obs;
  final hasError = false.obs;
  final errorMessage = ''.obs;
  Timer? _refreshTimer;

  // Return & Refund State
  final returnStep = 0.obs;
  final selectedReason = 'Damaged product'.obs;
  final customReason = ''.obs;
  final issueDescription = ''.obs;
  final resolutionType = 'Refund'.obs;
  final refundMethod = 'Original Payment Method'.obs;
  final upiId = ''.obs;
  final bankAccountName = ''.obs;
  final bankAccountNumber = ''.obs;
  final bankIfsc = ''.obs;
  final pickupType = 'Pickup'.obs;
  final useCustomPickupAddress = false.obs;
  final customPickupAddress = ''.obs;
  final pickupDate = ''.obs;
  final pickupTimeSlot = '10:00 AM - 1:00 PM'.obs;
  final isSubmittingReturn = false.obs;
  final isCancellingReturn = false.obs;
  final selectedReturnItemId = RxnInt();

  void resetReturnWizard() {
    returnStep.value = 0;
    selectedReason.value = 'Damaged product';
    customReason.value = '';
    issueDescription.value = '';
    resolutionType.value = 'Refund';
    refundMethod.value = 'Original Payment Method';
    upiId.value = '';
    bankAccountName.value = '';
    bankAccountNumber.value = '';
    bankIfsc.value = '';
    pickupType.value = 'Pickup';
    useCustomPickupAddress.value = false;
    customPickupAddress.value = '';
    pickupDate.value = '';
    pickupTimeSlot.value = '10:00 AM - 1:00 PM';
  }
  final isBuyingAgain = false.obs;
  final isCancellingOrder = false.obs;
  final isReschedulingOrder = false.obs;
  bool _isFetchingOrders = false;
  int _ordersRequestVersion = 0;

  @override
  void onInit() {
    super.onInit();
    final token = StorageService.getAccessToken();
    if (token != null && token.isNotEmpty) {
      fetchOrders();
    } else {
      isLoading.value = false;
    }
    // Periodic refresh every 30 seconds only when user is authenticated
    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      final t = StorageService.getAccessToken();
      if (t != null && t.isNotEmpty) {
        fetchOrders(silent: true);
        if (currentOrder.value != null) {
          fetchOrderDetail(currentOrder.value!.id, silent: true);
        }
      }
    });
  }

  @override
  void onClose() {
    _refreshTimer?.cancel();
    super.onClose();
  }

  int countForTab(String tab) {
    switch (tab.toLowerCase()) {
      case 'processing':
        return allOrders
            .where((o) => [
                  'processing',
                  'placed',
                  'order placed',
                  'confirmed',
                  'packed',
                ].contains(o.orderStatus.toLowerCase()))
            .length;
      case 'shipped':
        return allOrders
            .where((o) => [
                  'picked up',
                  'in transit',
                  'shipped',
                  'dispatched',
                  'out for delivery',
                ].contains(o.orderStatus.toLowerCase()))
            .length;
      case 'delivered':
        return allOrders
            .where((o) => o.orderStatus.toLowerCase() == 'delivered')
            .length;
      case 'returns':
      case 'return / refund':
        return allOrders.where((o) => o.returns.isNotEmpty).length;
      case 'cancelled':
        return allOrders.where((o) => o.orderStatus.toLowerCase() == 'cancelled').length;
      case 'all':
      default:
        return allOrders.length;
    }
  }

  void setFilter(String tab) {
    selectedFilter.value = tab;
    applyFilter();
  }

  void applyFilter() {
    final filter = selectedFilter.value.toLowerCase();
    List<OrderModel> filtered;
    if (filter == 'processing') {
      filtered = allOrders
          .where((o) => [
                'processing',
                'placed',
                'order placed',
                'confirmed',
                'packed',
              ].contains(o.orderStatus.toLowerCase()))
          .toList();
    } else if (filter == 'shipped') {
      filtered = allOrders
          .where((o) => [
                'picked up',
                'in transit',
                'shipped',
                'dispatched',
                'out for delivery',
              ].contains(o.orderStatus.toLowerCase()))
          .toList();
    } else if (filter == 'delivered') {
      filtered = allOrders
          .where((o) => o.orderStatus.toLowerCase() == 'delivered')
          .toList();
    } else if (filter == 'returns' || filter == 'return / refund') {
      filtered = allOrders.where((o) => o.returns.isNotEmpty).toList();
    } else if (filter == 'cancelled') {
      filtered = allOrders.where((o) => o.orderStatus.toLowerCase() == 'cancelled').toList();
    } else {
      filtered = List<OrderModel>.from(allOrders);
    }
    orders.assignAll(filtered);
  }

  Future<void> fetchOrders({bool silent = false}) async {
    if (silent && _isFetchingOrders) return;
    final requestVersion = ++_ordersRequestVersion;
    _isFetchingOrders = true;
    try {
      if (!silent) {
        isLoading.value = true;
        hasError.value = false;
      }
      
      // Fetch all orders and returns together for complete state
      final res = await ApiClient.get(ApiEndpoints.orders);
      List<dynamic> rawOrdersList = [];
      if (res.data is List) {
        rawOrdersList = res.data as List;
      } else if (res.data is Map && res.data['results'] is List) {
        rawOrdersList = res.data['results'] as List;
      } else if (res.data is Map && res.data['data'] is List) {
        rawOrdersList = res.data['data'] as List;
      }

      List<dynamic> returnRecords = const [];
      try {
        final returnResponse = await ApiClient.get(ApiEndpoints.returns);
        if (returnResponse.data is List) {
          returnRecords = returnResponse.data as List<dynamic>;
        } else if (returnResponse.data is Map && returnResponse.data['results'] is List) {
          returnRecords = returnResponse.data['results'] as List<dynamic>;
        }
      } catch (error) {
        debugPrint('Could not refresh return badges: $error');
      }

      if (requestVersion != _ordersRequestVersion) return;

      final returnsByOrder = <int, List<Map<String, dynamic>>>{};
      for (final record in returnRecords.whereType<Map>()) {
        final orderId = int.tryParse(record['order'].toString());
        if (orderId == null) continue;
        returnsByOrder.putIfAbsent(orderId, () => []).add(
          Map<String, dynamic>.from(record),
        );
      }
      final parsed = rawOrdersList.whereType<Map>().map((rawOrder) {
        final json = Map<String, dynamic>.from(rawOrder);
        final id = int.tryParse(json['id'].toString());
        final directReturns = id == null
            ? const <Map<String, dynamic>>[]
            : returnsByOrder[id] ?? const <Map<String, dynamic>>[];
        json['returns'] = directReturns.isNotEmpty
            ? directReturns
            : (json['returns'] as List?) ?? const [];
        return OrderModel.fromJson(json);
      }).toList();

      allOrders.assignAll(parsed);
      applyFilter();

      if (currentOrder.value != null) {
        final updatedCurrent = parsed.firstWhereOrNull(
          (o) => o.id == currentOrder.value!.id,
        );
        if (updatedCurrent != null) {
          currentOrder.value = updatedCurrent;
        }
      }
    } catch (e) {
      debugPrint('Error fetching orders: $e');
      if (!silent) {
        hasError.value = true;
        errorMessage.value = 'Failed to load orders. Please try again.';
      }
    } finally {
      _isFetchingOrders = false;
      isLoading.value = false;
    }
  }

  Future<void> fetchOrderDetail(int orderId, {bool silent = false}) async {
    try {
      if (!silent) {
        isLoading.value = true;
        hasError.value = false;
      }
      final res = await ApiClient.get('${ApiEndpoints.orders}$orderId/');
      final order = OrderModel.fromJson(res.data);
      final previousOrderId = currentOrder.value?.id;
      currentOrder.value = order;
      final returnedItemIds = order.returns
          .where((r) => r.status != 'Rejected' && r.status != 'Cancelled')
          .map((r) => r.orderItemId)
          .toSet();
      if (previousOrderId != order.id ||
          selectedReturnItemId.value == null ||
          returnedItemIds.contains(selectedReturnItemId.value)) {
        final nextEligibleItem = order.items.firstWhereOrNull(
          (item) => !returnedItemIds.contains(item.id),
        );
        selectedReturnItemId.value = nextEligibleItem?.id;
      }
      if (order.shipment != null) {
        trackingData.value = order.shipment;
      }
    } catch (e) {
      debugPrint('Error fetching order detail: $e');
      if (!silent) {
        hasError.value = true;
        errorMessage.value = 'Failed to load order details.';
      }
    } finally {
      if (!silent) isLoading.value = false;
    }
  }

  Future<void> fetchTrackingInfo(int orderId, {bool silent = false}) async {
    try {
      if (!silent) isTrackingLoading.value = true;
      final res = await ApiClient.get(
        '${ApiEndpoints.orders}$orderId/tracking/',
      );
      if (res.data is Map<String, dynamic>) {
        trackingData.value = ShipmentTrackingModel.fromJson(res.data);
      }
      // Also sync current order
      await fetchOrderDetail(orderId, silent: true);
    } catch (e) {
      debugPrint('Error fetching tracking info: $e');
    } finally {
      if (!silent) isTrackingLoading.value = false;
    }
  }

  Future<void> initiateReturn(int orderId) async {
    try {
      final itemId = selectedReturnItemId.value;
      if (itemId == null) {
        Get.snackbar('Choose an item', 'Select the item you want to return.');
        return;
      }
      final reasonText = selectedReason.value == 'Other'
          ? customReason.value.trim()
          : selectedReason.value;
      if (reasonText.isEmpty) {
        Get.snackbar('Enter reason', 'Please enter a reason for your return/refund.');
        return;
      }
      String accountDetails = '';
      if (resolutionType.value == 'Refund') {
        if (refundMethod.value == 'UPI') {
          if (upiId.value.trim().isEmpty || !upiId.value.contains('@')) {
            Get.snackbar('Enter UPI ID', 'Please enter a valid UPI ID (e.g. name@upi).');
            return;
          }
          accountDetails = upiId.value.trim();
        } else if (refundMethod.value == 'Bank Account') {
          if (bankAccountNumber.value.trim().isEmpty || bankIfsc.value.trim().isEmpty) {
            Get.snackbar('Enter bank details', 'Please enter your bank account number and IFSC.');
            return;
          }
          final acct = bankAccountNumber.value.trim();
          final masked = acct.length > 4 ? '****${acct.substring(acct.length - 4)}' : acct;
          accountDetails = '${bankAccountName.value.trim()} • $masked • ${bankIfsc.value.trim().toUpperCase()}';
        }
      }

      isSubmittingReturn.value = true;
      await ApiClient.post(
        ApiEndpoints.returns,
        data: {
          'order_id': orderId,
          'order_item_id': itemId,
          'reason': reasonText,
          'issue_description': issueDescription.value.trim(),
          'resolution_type': resolutionType.value,
          'refund_method': resolutionType.value == 'Refund'
              ? refundMethod.value
              : resolutionType.value,
          'refund_account_details': accountDetails,
          'pickup_type': pickupType.value,
          'pickup_address': pickupType.value == 'Pickup'
              ? (useCustomPickupAddress.value
                  ? customPickupAddress.value.trim()
                  : (currentOrder.value?.deliveryAddress ?? ''))
              : '',
          'pickup_date': pickupDate.value,
          'pickup_time_slot': pickupType.value == 'Pickup' ? pickupTimeSlot.value : '',
        },
      );

      resetReturnWizard();
      await Future.wait([
        fetchOrderDetail(orderId, silent: true),
        fetchOrders(silent: true),
      ]);
      Get.snackbar(
        'Return Request Submitted!',
        'Your request is now visible to the admin team and live updates will appear here.',
      );
    } catch (e) {
      var message = 'Failed to initiate return';
      if (e is DioException && e.response?.data is Map) {
        final data = e.response!.data as Map;
        final detail = data['detail'] ?? data['message'];
        if (detail is String && detail.isNotEmpty) message = detail;
      } else if (e is DioException && e.response?.data is String) {
        final detail = (e.response!.data as String).trim();
        if (detail.isNotEmpty) message = detail;
      } else if (e is DioException && e.response == null) {
        message = 'Could not reach the return service. Check your connection and try again.';
      } else if (e is DioException) {
        message =
            'Return request failed (HTTP ${e.response?.statusCode ?? 'unknown'}). Please refresh the order and try again.';
      }
      Get.snackbar('Return unavailable', message);
    } finally {
      isSubmittingReturn.value = false;
    }
  }

  Future<bool> cancelReturn(int orderId, int returnId) async {
    if (isCancellingReturn.value) return false;
    isCancellingReturn.value = true;
    try {
      await ApiClient.post('${ApiEndpoints.returns}$returnId/cancel_return/');
      await Future.wait([
        fetchOrderDetail(orderId, silent: true),
        fetchOrders(silent: true),
      ]);
      Get.snackbar(
        'Return Cancelled',
        'Your return request has been cancelled.',
      );
      return true;
    } catch (e) {
      var message = 'Could not cancel return request.';
      if (e is DioException && e.response?.data is Map) {
        final detail = (e.response!.data as Map)['detail'];
        if (detail is String && detail.isNotEmpty) message = detail;
      }
      Get.snackbar('Cannot Cancel', message);
      return false;
    } finally {
      isCancellingReturn.value = false;
    }
  }

  Future<void> buyAgain(int orderId) async {
    if (isBuyingAgain.value) return;
    isBuyingAgain.value = true;
    try {
      final response = await ApiClient.post(
        '${ApiEndpoints.orders}$orderId/buy_again/',
      );
      final added = int.tryParse(response.data['added_items'].toString()) ?? 0;
      final unavailable =
          (response.data['unavailable_items'] as List?) ?? const [];
      if (added == 0) {
        final detail = unavailable.isEmpty
            ? 'No available products from this order can be added again.'
            : 'These products are no longer available: ${unavailable.join(', ')}';
        Get.snackbar('Unavailable', detail);
        return;
      }

      if (Get.isRegistered<CartController>()) {
        await Get.find<CartController>().fetchCart();
      }
      final message = unavailable.isEmpty
          ? 'Items from this order are back in your bag.'
          : 'Available items were added. Some products are unavailable: ${unavailable.join(', ')}';
      Get.snackbar('Added to Bag', message);
      await Get.toNamed(AppRoutes.cart);
    } catch (e) {
      var message = 'Could not add this order to your bag. Please try again.';
      if (e is DioException && e.response?.data is Map) {
        final detail = (e.response!.data as Map)['detail'];
        if (detail is String && detail.isNotEmpty) message = detail;
      }
      Get.snackbar('Buy Again unavailable', message);
    } finally {
      isBuyingAgain.value = false;
    }
  }

  Future<bool> cancelOrder(int orderId) async {
    if (isCancellingOrder.value) return false;
    isCancellingOrder.value = true;
    try {
      final res = await ApiClient.post('${ApiEndpoints.orders}$orderId/cancel/');
      if (res.data is Map<String, dynamic>) {
        currentOrder.value = OrderModel.fromJson(res.data as Map<String, dynamic>);
      }
      await Future.wait([
        fetchOrderDetail(orderId, silent: true),
        fetchOrders(silent: true),
      ]);

      final order = currentOrder.value;
      final wasPaid = order?.paymentStatus == 'Refund Pending' || order?.paymentStatus == 'Refunded';
      final msg = wasPaid
          ? 'Order cancelled. Refund of ₹${order?.totalAmount.toStringAsFixed(0)} initiated.'
          : 'Order cancelled successfully.';

      Get.snackbar(
        'Order Cancelled',
        msg,
        backgroundColor: const Color(0xFFEF4444),
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
        duration: const Duration(seconds: 4),
      );
      return true;
    } catch (e) {
      debugPrint('Error cancelling order: $e');
      var message = 'Could not cancel order. Please contact support.';
      if (e is DioException && e.response?.data is Map) {
        final detail = (e.response!.data as Map)['detail'];
        if (detail is String && detail.isNotEmpty) message = detail;
      }
      Get.snackbar(
        'Cancellation Failed',
        message,
        backgroundColor: const Color(0xFFDC2626),
        colorText: Colors.white,
      );
      return false;
    } finally {
      isCancellingOrder.value = false;
    }
  }

  Future<void> downloadInvoice(int orderId) async {
    final token = StorageService.getAccessToken() ?? '';
    if (token.isEmpty) {
      Get.snackbar('Sign in required', 'Please sign in to download your invoice.');
      return;
    }
    final uri = Uri.parse(
      '${ApiEndpoints.baseUrl}${ApiEndpoints.orders}$orderId/invoice/?token=${Uri.encodeComponent(token)}&download=1',
    );
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched) {
      Get.snackbar('Download failed', 'Could not open invoice download.');
    }
  }

  Future<bool> rescheduleOrder(
    int orderId,
    String deliveryDate,
    String timeSlot,
  ) async {
    if (isReschedulingOrder.value) return false;
    isReschedulingOrder.value = true;
    try {
      final res = await ApiClient.post(
        '${ApiEndpoints.orders}$orderId/reschedule/',
        data: {
          'delivery_date': deliveryDate,
          'time_slot': timeSlot,
        },
      );
      if (res.data is Map<String, dynamic>) {
        currentOrder.value = OrderModel.fromJson(res.data as Map<String, dynamic>);
      } else {
        await fetchOrderDetail(orderId, silent: true);
      }
      await fetchOrders(silent: true);
      Get.snackbar(
        'Delivery Rescheduled',
        'Updated to $deliveryDate ($timeSlot).',
      );
      return true;
    } catch (e) {
      var message = 'Could not reschedule delivery.';
      if (e is DioException && e.response?.data is Map) {
        final detail = (e.response!.data as Map)['detail'];
        if (detail is String && detail.isNotEmpty) message = detail;
      }
      Get.snackbar('Reschedule Failed', message);
      return false;
    } finally {
      isReschedulingOrder.value = false;
    }
  }
}
