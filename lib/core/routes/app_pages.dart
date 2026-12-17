import 'package:get/get.dart';
import 'app_routes.dart';
import 'auth_middleware.dart';
import '../../features/auth/views/splash_view.dart';
import '../../features/auth/views/onboarding_view.dart';
import '../../features/auth/views/login_view.dart';
import '../../features/auth/views/forgot_password_view.dart';
import '../../features/auth/views/otp_verification_view.dart';
import '../../features/home/views/main_navigation_view.dart';
import '../../features/category/views/category_view.dart';
import '../../features/product/views/product_list_view.dart';
import '../../features/product/views/product_detail_view.dart';
import '../../features/cart/views/cart_view.dart';
import '../../features/checkout/views/address_selection_view.dart';
import '../../features/checkout/views/payment_method_view.dart';
import '../../features/checkout/views/order_placed_view.dart';
import '../../features/orders/views/order_tracking_view.dart';
import '../../features/orders/views/my_orders_view.dart';
import '../../features/orders/views/order_details_view.dart';
import '../../features/orders/views/return_refund_view.dart';
import '../../features/wishlist/views/wishlist_view.dart';
import '../../features/profile/views/profile_view.dart';
import '../../features/wallet/views/wallet_view.dart';
import '../../features/support/views/help_support_view.dart';
import '../../features/notifications/views/notifications_view.dart';
import '../../features/virtual_tryon/views/virtual_tryon_view.dart';
import '../../features/referral/views/referral_history_view.dart';
import '../../features/support/views/policy_page_view.dart';

class AppPages {
  static const initial = AppRoutes.splash;

  static final routes = [
    GetPage(name: AppRoutes.splash, page: () => const SplashView()),
    GetPage(name: AppRoutes.onboarding, page: () => const OnboardingView()),
    GetPage(name: AppRoutes.login, page: () => const LoginView()),
    GetPage(name: AppRoutes.register, page: () => const LoginView()),
    GetPage(name: '/register', page: () => const LoginView()),
    GetPage(name: AppRoutes.forgotPassword, page: () => const ForgotPasswordView()),
    GetPage(name: AppRoutes.otp, page: () => const OtpVerificationView()),
    GetPage(name: AppRoutes.home, page: () => const MainNavigationView(), middlewares: [AuthMiddleware()]),
    GetPage(name: AppRoutes.category, page: () => const CategoryView(), middlewares: [AuthMiddleware()]),
    GetPage(name: AppRoutes.products, page: () => const ProductListView(), middlewares: [AuthMiddleware()]),
    GetPage(name: AppRoutes.productDetail, page: () => const ProductDetailView(), middlewares: [AuthMiddleware()]),
    GetPage(name: AppRoutes.productSlug, page: () => const ProductDetailView(), middlewares: [AuthMiddleware()]),
    GetPage(name: AppRoutes.cart, page: () => const CartView(), middlewares: [AuthMiddleware()]),
    GetPage(name: AppRoutes.checkoutAddress, page: () => const AddressSelectionView(), middlewares: [AuthMiddleware()]),
    GetPage(name: AppRoutes.checkoutPayment, page: () => const PaymentMethodView(), middlewares: [AuthMiddleware()]),
    GetPage(name: AppRoutes.orderPlaced, page: () => const OrderPlacedView(), middlewares: [AuthMiddleware()]),
    GetPage(name: AppRoutes.orderTracking, page: () => const OrderTrackingView(), middlewares: [AuthMiddleware()]),
    GetPage(name: AppRoutes.myOrders, page: () => const MyOrdersView(), middlewares: [AuthMiddleware()]),
    GetPage(name: AppRoutes.orderDetails, page: () => const OrderDetailsView(), middlewares: [AuthMiddleware()]),
    GetPage(name: AppRoutes.returnRefund, page: () => const ReturnRefundView(), middlewares: [AuthMiddleware()]),
    GetPage(name: AppRoutes.wishlist, page: () => const WishlistView(), middlewares: [AuthMiddleware()]),
    GetPage(name: AppRoutes.profile, page: () => const ProfileView(), middlewares: [AuthMiddleware()]),
    GetPage(name: AppRoutes.wallet, page: () => const WalletView(), middlewares: [AuthMiddleware()]),
    GetPage(name: AppRoutes.helpSupport, page: () => const HelpSupportView(), middlewares: [AuthMiddleware()]),
    GetPage(name: AppRoutes.notifications, page: () => const NotificationsView(), middlewares: [AuthMiddleware()]),
    GetPage(name: AppRoutes.virtualTryOn, page: () => const VirtualTryOnView(), middlewares: [AuthMiddleware()]),
    GetPage(name: AppRoutes.referralHistory, page: () => const ReferralHistoryView(), middlewares: [AuthMiddleware()]),
    GetPage(name: AppRoutes.policyPage, page: () => const PolicyPageView(), middlewares: [AuthMiddleware()]),
  ];
}
