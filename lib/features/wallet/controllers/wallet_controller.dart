import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';

class WalletTransactionModel {
  final int id;
  final String type;
  final double amount;
  final double balanceAfter;
  final String description;
  final String createdAt;

  const WalletTransactionModel({
    required this.id,
    required this.type,
    required this.amount,
    required this.balanceAfter,
    required this.description,
    required this.createdAt,
  });

  factory WalletTransactionModel.fromJson(Map<String, dynamic> json) {
    return WalletTransactionModel(
      id: int.tryParse(json['id'].toString()) ?? 0,
      type: json['transaction_type']?.toString() ?? 'credit',
      amount: double.tryParse(json['amount'].toString()) ?? 0.0,
      balanceAfter: double.tryParse(json['balance_after'].toString()) ?? 0.0,
      description: json['description']?.toString() ?? '',
      createdAt: json['created_at']?.toString() ?? '',
    );
  }
}

class WalletController extends GetxController {
  final isLoading = true.obs;
  final isToppingUp = false.obs;
  final balance = 0.0.obs;
  final transactions = <WalletTransactionModel>[].obs;
  final amountController = TextEditingController();

  @override
  void onInit() {
    super.onInit();
    fetchWallet();
  }

  @override
  void onClose() {
    amountController.dispose();
    super.onClose();
  }

  Future<void> fetchWallet({bool silent = false}) async {
    try {
      if (!silent) isLoading.value = true;
      final res = await ApiClient.get('/auth/wallet/');
      if (res.data is Map) {
        final data = Map<String, dynamic>.from(res.data as Map);
        balance.value =
            double.tryParse(data['wallet_balance']?.toString() ?? '0') ?? 0.0;
        final rawTx = (data['transactions'] as List?) ?? const [];
        transactions.value = rawTx
            .whereType<Map>()
            .map((e) => WalletTransactionModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
    } catch (e) {
      debugPrint('Error fetching wallet: $e');
    } finally {
      if (!silent) isLoading.value = false;
    }
  }

  Future<bool> topUp(double amount) async {
    if (isToppingUp.value) return false;
    if (amount <= 0) {
      Get.snackbar('Invalid amount', 'Enter an amount greater than ₹0.');
      return false;
    }
    isToppingUp.value = true;
    try {
      final res = await ApiClient.post(
        '/auth/wallet/topup/',
        data: {'amount': amount, 'note': 'Added via StyleHub Wallet'},
      );
      if (res.data is Map) {
        final data = Map<String, dynamic>.from(res.data as Map);
        balance.value =
            double.tryParse(data['wallet_balance']?.toString() ?? '0') ?? 0.0;
        final rawTx = (data['transactions'] as List?) ?? const [];
        transactions.value = rawTx
            .whereType<Map>()
            .map((e) => WalletTransactionModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
      amountController.clear();
      Get.snackbar(
        'Money Added!',
        '₹${amount.toStringAsFixed(2)} credited to your StyleHub Wallet.',
      );
      return true;
    } catch (e) {
      var msg = 'Could not add money to wallet.';
      if (e is DioException && e.response?.data is Map) {
        final detail = (e.response!.data as Map)['detail'];
        if (detail is String && detail.isNotEmpty) msg = detail;
      }
      Get.snackbar('Top-up Failed', msg);
      return false;
    } finally {
      isToppingUp.value = false;
    }
  }
}
