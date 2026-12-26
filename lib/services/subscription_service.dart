import 'dart:async';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'supabase_service.dart';

/// One plan the user can buy, priced by Razorpay itself so the paywall can
/// never show a number the checkout will not charge.
class BillingPlan {
  const BillingPlan({
    required this.key,
    required this.amountPaise,
    required this.currency,
  });

  /// 'monthly' or 'yearly'.
  final String key;
  final int amountPaise;
  final String currency;

  bool get isYearly => key == 'yearly';
  double get amount => amountPaise / 100;

  String get price {
    final a = amount;
    final s =
        a == a.roundToDouble() ? a.toStringAsFixed(0) : a.toStringAsFixed(2);
    return currency == 'INR' ? '₹$s' : '$s $currency';
  }

  String get priceWithPeriod => isYearly ? '$price / year' : '$price / month';

  factory BillingPlan.fromJson(Map<dynamic, dynamic> j) => BillingPlan(
        key: j['key'].toString(),
        amountPaise: (j['amount'] as num?)?.toInt() ?? 0,
        currency: (j['currency'] ?? 'INR').toString(),
      );
}

/// What the signed-in account has, as the server sees it.
class ProStatus {
  const ProStatus({
    this.isPro = false,
    this.planKey,
    this.status,
    this.periodEnd,
    this.willRenew = false,
  });

  static const free = ProStatus();

  final bool isPro;
  final String? planKey;
  final String? status;

  /// End of the period already paid for (renewal date, or when Pro lapses).
  final DateTime? periodEnd;
  final bool willRenew;

  bool get isYearly => planKey == 'yearly';
}

class BillingException implements Exception {
  BillingException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// The user closed the checkout without paying.
class CheckoutCancelled implements Exception {}

/// Proteinix Pro, billed through Razorpay Subscriptions.
///
/// Nothing secret lives here. The Razorpay key secret stays in the `billing`
/// edge function; Pro is a row the server writes (from payment verification
/// and Razorpay's webhook) and the app only reads. A patched app can therefore
/// show a paywall differently but cannot make itself Pro.
class SubscriptionService {
  SubscriptionService._();
  static final SubscriptionService instance = SubscriptionService._();

  ProStatus? _cached;
  DateTime? _cachedAt;
  String? _cachedFor;

  static const _ttl = Duration(seconds: 30);

  /// Forget what we knew when the account changes.
  void logIn(String supabaseUserId) => _forget();
  void logOut() => _forget();

  void _forget() {
    _cached = null;
    _cachedAt = null;
    _cachedFor = null;
  }

  Future<Map<String, dynamic>> _call(Map<String, dynamic> body) async {
    try {
      final res =
          await SupabaseService.client.functions.invoke('billing', body: body);
      final data = res.data;
      return data is Map
          ? Map<String, dynamic>.from(data)
          : <String, dynamic>{};
    } on FunctionException catch (e) {
      final d = e.details;
      final code = d is Map ? d['error']?.toString() : null;
      final msg = d is Map ? d['message']?.toString() : null;
      if (code == 'billing_not_configured' || code == 'no_plans') {
        throw BillingException(
            'Pro is not available yet. Please try again later.');
      }
      if (code == 'already_subscribed') {
        throw BillingException('You already have Pro on this account.');
      }
      throw BillingException((msg != null && msg.isNotEmpty)
          ? msg
          : 'Something went wrong. Please try again.');
    }
  }

  /// The account's plan, cached for a few seconds so a screen that asks twice
  /// does not hit the network twice. [force] skips the cache.
  Future<ProStatus> status({bool force = false}) async {
    final uid = SupabaseService.currentUserId;
    if (uid == null) return ProStatus.free;
    final fresh = _cached != null &&
        _cachedFor == uid &&
        _cachedAt != null &&
        DateTime.now().difference(_cachedAt!) < _ttl;
    if (!force && fresh) return _cached!;

    try {
      final client = SupabaseService.client;
      final pro = await client.rpc('is_pro');
      final row = await client
          .from('subscriptions')
          .select()
          .eq('user_id', uid)
          .maybeSingle();
      final status = ProStatus(
        isPro: pro == true,
        planKey: row?['plan_key'] as String?,
        status: row?['status'] as String?,
        periodEnd:
            DateTime.tryParse('${row?['current_period_end'] ?? ''}')?.toLocal(),
        willRenew: row != null &&
            row['status'] == 'active' &&
            row['cancel_at_period_end'] != true,
      );
      _cached = status;
      _cachedAt = DateTime.now();
      _cachedFor = uid;
      return status;
    } catch (_) {
      // Offline: keep what we last knew rather than locking a paying user out.
      return _cached ?? ProStatus.free;
    }
  }

  Future<bool> isEntitled() async => (await status()).isPro;

  /// The plans on offer, with Razorpay's own prices. Throws when billing is
  /// not set up or the device is offline.
  Future<List<BillingPlan>> plans() async {
    final data = await _call({'action': 'plans'});
    final list = (data['plans'] as List? ?? const [])
        .map((e) => BillingPlan.fromJson(e as Map))
        .toList();
    if (list.isEmpty) throw BillingException('No plans available.');
    return list;
  }

  /// Opens Razorpay checkout for [plan]. Returns true once the server has
  /// verified the payment and the account is Pro. Throws [CheckoutCancelled]
  /// if the user backs out, [BillingException] for anything else.
  Future<bool> subscribe(BillingPlan plan, {String? email}) async {
    final sub = await _call({'action': 'subscribe', 'plan': plan.key});
    final subId = sub['subscription_id']?.toString();
    final keyId = sub['key_id']?.toString();
    if (subId == null || keyId == null) {
      throw BillingException('Could not start checkout. Please try again.');
    }

    final done = Completer<PaymentSuccessResponse>();
    final razorpay = Razorpay();
    razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, (PaymentSuccessResponse r) {
      if (!done.isCompleted) done.complete(r);
    });
    razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, (PaymentFailureResponse r) {
      if (done.isCompleted) return;
      if (r.code == Razorpay.PAYMENT_CANCELLED) {
        done.completeError(CheckoutCancelled());
      } else {
        done.completeError(BillingException(
            (r.message != null && r.message!.isNotEmpty)
                ? r.message!
                : 'The payment did not go through.'));
      }
    });
    razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, (ExternalWalletResponse _) {});

    try {
      razorpay.open({
        'key': keyId,
        'subscription_id': subId,
        'name': 'Proteinix Pro',
        'description': plan.isYearly ? 'Yearly plan' : 'Monthly plan',
        if (email != null && email.isNotEmpty) 'prefill': {'email': email},
        'theme': {'color': '#0F3D2E'},
        'retry': {'enabled': true, 'max_count': 2},
      });
      final paid = await done.future;

      final verified = await _call({
        'action': 'verify',
        'payment_id': paid.paymentId,
        'subscription_id': subId,
        'signature': paid.signature,
      });
      _forget();
      return verified['pro'] == true;
    } finally {
      razorpay.clear();
    }
  }

  /// Re-reads the subscription from Razorpay (a payment made on another phone,
  /// or one the webhook has not delivered yet).
  Future<ProStatus> restore() async {
    await _call({'action': 'sync'});
    return status(force: true);
  }

  /// Stops renewal. Pro stays until the period already paid for ends.
  Future<void> cancel() async {
    await _call({'action': 'cancel'});
    _forget();
  }
}
