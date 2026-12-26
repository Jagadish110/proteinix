import 'package:flutter_test/flutter_test.dart';
import 'package:proteinix/services/subscription_service.dart';

void main() {
  group('BillingPlan', () {
    test('formats rupees from paise, without trailing zeros', () {
      const yearly =
          BillingPlan(key: 'yearly', amountPaise: 39900, currency: 'INR');
      expect(yearly.price, '₹399');
      expect(yearly.priceWithPeriod, '₹399 / year');
      expect(yearly.isYearly, isTrue);
    });

    test('keeps paise when there are some', () {
      const monthly =
          BillingPlan(key: 'monthly', amountPaise: 4950, currency: 'INR');
      expect(monthly.price, '₹49.50');
      expect(monthly.priceWithPeriod, '₹49.50 / month');
    });

    test('reads the billing function response', () {
      final p = BillingPlan.fromJson({
        'key': 'monthly',
        'amount': 4900,
        'currency': 'INR',
        'plan_id': 'plan_x'
      });
      expect(p.amountPaise, 4900);
      expect(p.key, 'monthly');
    });
  });

  test('an account with no subscription is Free', () {
    expect(ProStatus.free.isPro, isFalse);
    expect(ProStatus.free.willRenew, isFalse);
  });
}
