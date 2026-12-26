import 'package:shared_preferences/shared_preferences.dart';
import '../core/constants/api_keys.dart';
import '../core/utils/date_utils.dart';
import 'subscription_service.dart';
import 'supabase_service.dart';

/// A count that belongs to one calendar day and reads as zero on any other.
///
/// Stored as a single `"yyyy-MM-dd:count"` string rather than a date key and a
/// count key, so the two can never be written half-way and disagree.
class DailyCounter {
  const DailyCounter({required this.day, required this.count});

  final String day;
  final int count;

  /// The count for [today], or zero when [raw] is missing, malformed, or was
  /// written on a different day.
  static int countFor(String? raw, String today) {
    if (raw == null) return 0;
    final sep = raw.lastIndexOf(':');
    if (sep <= 0) return 0;
    if (raw.substring(0, sep) != today) return 0;
    final n = int.tryParse(raw.substring(sep + 1));
    return (n == null || n < 0) ? 0 : n;
  }

  static String encode(String today, int count) => '$today:$count';
}

/// What each plan allows.
///
/// Free: search, barcode scanning, the dashboard and [freeQuickPicks] saved
/// dishes. Every AI feature (Coach, photo, text and voice logging) is Pro.
/// Pro: everything, with the Coach at [proCoachMessagesPerDay] a day.
///
/// The Coach count is kept on the device, per account, by local calendar day.
/// It is the limit the user *sees*; it is not tamper-proof, since clearing app
/// data resets it. The hard ceiling is the `gemini-proxy` function, which
/// reads the plan from the database and applies the same Free / Pro limits
/// itself.
class PlanLimits {
  const PlanLimits._();

  static const freeCoachMessagesPerDay = 0;
  static const proCoachMessagesPerDay = 30;
  static const freeQuickPicks = 3;

  static const _coachKey = 'plan_coach_messages';

  static String _key(String base) =>
      '${base}_${SupabaseService.currentUserId ?? 'guest'}';

  static String _today() => AppDateUtils.iso(DateTime.now());

  /// Pro, or the Free / Pro split is switched off (testing).
  static Future<bool> hasProAccess() async {
    if (!ApiKeys.enforcePremium) return true;
    return SubscriptionService.instance.isEntitled();
  }

  static Future<int> coachLimit() async =>
      await hasProAccess() ? proCoachMessagesPerDay : freeCoachMessagesPerDay;

  static Future<int> _used(String base) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return DailyCounter.countFor(prefs.getString(_key(base)), _today());
    } catch (_) {
      // Unreadable storage must not lock anyone out of a feature.
      return 0;
    }
  }

  static Future<void> _increment(String base) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final today = _today();
      final used = DailyCounter.countFor(prefs.getString(_key(base)), today);
      await prefs.setString(_key(base), DailyCounter.encode(today, used + 1));
    } catch (_) {}
  }

  /// Coach messages still available today on this account's plan. Never
  /// negative.
  static Future<int> coachMessagesLeft() async {
    final left = await coachLimit() - await _used(_coachKey);
    return left < 0 ? 0 : left;
  }

  /// Call once per coach message that got a reply.
  static Future<void> recordCoachMessage() => _increment(_coachKey);
}
