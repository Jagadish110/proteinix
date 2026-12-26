import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/subscription_service.dart';

/// Whether the signed-in user currently holds Pro. Invalidate after a purchase
/// or restore so gated screens see the change immediately.
final isPremiumProvider = FutureProvider<bool>((ref) {
  return SubscriptionService.instance.isEntitled();
});

/// The account's plan, renewal date and state, for the Subscription screen.
final proStatusProvider = FutureProvider<ProStatus>((ref) {
  return SubscriptionService.instance.status(force: true);
});

/// The monthly and yearly plans with Razorpay's prices.
final billingPlansProvider = FutureProvider<List<BillingPlan>>((ref) {
  return SubscriptionService.instance.plans();
});
