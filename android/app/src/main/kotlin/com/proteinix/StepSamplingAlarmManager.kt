package com.proteinix

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import java.util.Calendar

/**
 * Takes one step-counter reading just after midnight, and a backup at 4 am.
 *
 * That is two wake-ups a day, which costs next to nothing. It is the part of
 * step counting that cannot be skipped: the hardware counter reports one total
 * since boot, so a day's steps are that total minus the total at midnight. If
 * nothing reads the counter at midnight, the day is measured from whenever the
 * app was first opened, and everything walked before that is lost — which
 * looked exactly like "steps only count after I press Start my day".
 *
 * The earlier version woke the phone every two hours, which did cost battery.
 * Nothing needs readings during the day: the counter keeps counting by itself
 * and is read whenever the app opens.
 *
 * Two alarms rather than one so that losing the first (an OEM cleaner, Doze)
 * costs nothing: the 4 am reading is still before anyone is up, and is used as
 * the day's anchor if midnight's never landed. Each fire re-books both.
 */
object StepSamplingAlarmManager {
    const val ACTION_SAMPLE = "com.proteinix.SAMPLE_STEPS"

    private const val REQ_BASE = 300

    /** Slots 0 and 1 are used; 2 and 3 only exist to clear older builds. */
    private const val OLD_SLOTS = 4

    /** (hour, minute) of each daily reading. */
    private val TIMES = listOf(0 to 3, 4 to 0)

    private fun pending(ctx: Context, slot: Int) =
        PendingIntent.getBroadcast(
            ctx,
            REQ_BASE + slot,
            Intent(ctx, StepSamplingReceiver::class.java).setAction(ACTION_SAMPLE),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

    private fun nextAt(hour: Int, minute: Int, from: Long): Long {
        val c = Calendar.getInstance().apply {
            timeInMillis = from
            set(Calendar.HOUR_OF_DAY, hour)
            set(Calendar.MINUTE, minute)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        // Already past (or about to be): tomorrow's.
        if (c.timeInMillis <= from + 60_000L) c.add(Calendar.DAY_OF_YEAR, 1)
        return c.timeInMillis
    }

    /**
     * `setAndAllowWhileIdle`, never the exact variants — see the manifest for
     * why exact alarms are deliberately not requested. Doze may delay these by
     * minutes, which is harmless at 3 am.
     */
    fun schedule(ctx: Context) {
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val now = System.currentTimeMillis()
        // Clear the two-hourly slots an older build left behind.
        for (slot in TIMES.size until OLD_SLOTS) am.cancel(pending(ctx, slot))
        TIMES.forEachIndexed { slot, (h, m) ->
            try {
                am.setAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    nextAt(h, m, now),
                    pending(ctx, slot),
                )
            } catch (e: Exception) {
                // One slot refused is survivable; the other still covers.
            }
        }
    }

    fun cancel(ctx: Context) {
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        for (slot in 0 until OLD_SLOTS) am.cancel(pending(ctx, slot))
    }
}
