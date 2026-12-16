import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/storage/storage_service.dart';

class SplashView extends StatefulWidget {
  const SplashView({super.key});

  @override
  State<SplashView> createState() => _SplashViewState();
}

class _SplashViewState extends State<SplashView> {
  @override
  void initState() {
    super.initState();
    _navigateNext();
  }

  Future<void> _navigateNext() async {
    await Future.delayed(const Duration(milliseconds: 1000));
    
    // Check if user is arriving from a direct link / referral link / deep route
    final uri = Uri.base;
    String? referralCode = uri.queryParameters['ref'];
    final fragment = uri.fragment;
    final path = uri.path;

    if ((referralCode == null || referralCode.isEmpty) && fragment.contains('ref=')) {
      try {
        final idx = fragment.indexOf('ref=');
        referralCode = fragment.substring(idx + 4).split('&')[0];
      } catch (_) {}
    }

    final isRegisterTarget = path.contains('register') || fragment.contains('register');

    if (referralCode != null && referralCode.isNotEmpty) {
      Get.offAllNamed('/login', parameters: {'ref': referralCode});
      return;
    }

    if (isRegisterTarget) {
      Get.offAllNamed('/login');
      return;
    }

    // Check other direct web routes (only when authenticated)
    if (StorageService.isLoggedIn) {
      if (path.contains('my-orders') || fragment.contains('my-orders')) {
        Get.offAllNamed('/my-orders');
        return;
      } else if (path.contains('cart') || fragment.contains('cart')) {
        Get.offAllNamed('/cart');
        return;
      } else if (path.contains('wishlist') || fragment.contains('wishlist')) {
        Get.offAllNamed('/wishlist');
        return;
      }
    }

    if (StorageService.isLoggedIn) {
      Get.offAllNamed('/home');
    } else if (StorageService.isOnboarded) {
      Get.offAllNamed('/login');
    } else {
      Get.offAllNamed('/onboarding');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Background fashion photo matching Screen 1
          Image.network(
            'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=1200',
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => Container(color: const Color(0xFF1F2937)),
          ),
          // Dark gradient vignette
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.1),
                  Colors.black.withValues(alpha: 0.3),
                  Colors.black.withValues(alpha: 0.85),
                ],
                stops: const [0.0, 0.5, 1.0],
              ),
            ),
          ),
          // Center / Bottom brand typography
          Positioned(
            left: 24,
            right: 24,
            bottom: 80,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Text(
                  'StyleHub',
                  style: TextStyle(
                    fontFamily: 'serif',
                    fontSize: 44,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Fashion for a Better You',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w400,
                    color: Colors.white.withValues(alpha: 0.9),
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
