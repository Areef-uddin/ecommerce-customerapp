import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../storage/storage_service.dart';
import 'app_routes.dart';

class AuthMiddleware extends GetMiddleware {
  @override
  int? get priority => 1;

  @override
  RouteSettings? redirect(String? route) {
    final token = StorageService.getAccessToken();
    if (token == null || token.trim().isEmpty) {
      return const RouteSettings(name: AppRoutes.login);
    }
    return null;
  }
}
