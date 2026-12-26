# Billing (Razorpay Subscriptions)

Proteinix Pro is sold through Razorpay. Two edge functions and one table:

| Piece | What it does |
|---|---|
| `billing` | Called by the app (signed in). `plans` lists prices, `subscribe` starts checkout, `verify` checks the payment signature, `sync` refreshes from Razorpay, `cancel` stops renewal. |
| `billing-webhook` | Called by Razorpay. Keeps Pro correct when the app is closed (renewals, failed payments, cancellations). |
| `public.subscriptions` | One row per user, written only by the two functions. `is_pro()` reads it. |
| `gemini-proxy` | Applies Free limits (no AI at all: no Coach, photo, text or voice logging) to anyone who is not Pro, when `ENFORCE_PREMIUM=true`. |

## Set up (test mode first)

1. **Razorpay dashboard** → switch to *Test mode*.
2. **Subscriptions → Plans**: create a monthly and a yearly plan (INR). Copy each `plan_...` id.
3. **Settings → API Keys**: generate a key. Keep the Key Secret private.
4. **Settings → Webhooks**: add
   `https://afmlredstfjtcblujeyv.supabase.co/functions/v1/billing-webhook`
   with a secret you choose, and tick `subscription.authenticated`, `.activated`, `.charged`,
   `.pending`, `.halted`, `.cancelled`, `.completed`, `.paused`, `.resumed`.
5. **Supabase dashboard → Edge Functions → Secrets**, add:

   | Name | Value |
   |---|---|
   | `RAZORPAY_KEY_ID` | `rzp_test_...` |
   | `RAZORPAY_KEY_SECRET` | the Key Secret |
   | `RAZORPAY_WEBHOOK_SECRET` | the secret from step 4 |
   | `RAZORPAY_PLAN_MONTHLY` | `plan_...` |
   | `RAZORPAY_PLAN_YEARLY` | `plan_...` |

   Never put these in the app, `.env` or git.
6. Test a purchase in the app (UPI/card test details are in Razorpay's docs).
7. Turn the split on: `ENFORCE_PREMIUM=true` in the app's `.env` **and** as an
   Edge Function secret (so `gemini-proxy` enforces it too).
8. Going live: swap to live keys, live plan ids and a live webhook.

## Notes

- There is no free trial in this flow. A trial can be added later with a plan
  `start_at` in the future.
- Cancelling keeps Pro until the period already paid for ends.
- Google Play's rules require Play Billing for digital subscriptions sold inside
  an Android app distributed on Play. Check that policy before publishing there;
  Razorpay is the right fit for web and for builds distributed outside Play.
