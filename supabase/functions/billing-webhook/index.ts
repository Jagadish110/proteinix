import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";

// Razorpay -> us. Razorpay calls this when a subscription is charged, fails,
// is cancelled and so on, so Pro follows the real payment state even when the
// app is closed. It has no user token (Razorpay is the caller), so it proves
// who sent the request with the webhook signature instead.
//
// Secret: RAZORPAY_WEBHOOK_SECRET (the one typed into the webhook screen in
// the Razorpay dashboard). Webhook URL:
//   https://<project>.supabase.co/functions/v1/billing-webhook
// Events to tick: subscription.authenticated, .activated, .charged, .pending,
// .halted, .cancelled, .completed, .paused, .resumed
const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const WEBHOOK_SECRET = Deno.env.get("RAZORPAY_WEBHOOK_SECRET");

async function hmacHex(secret: string, message: string) {
  const key = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(secret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const sig = await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(message));
  return [...new Uint8Array(sig)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

function sameString(a: string, b: string) {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") return new Response("method_not_allowed", { status: 405 });
  if (!WEBHOOK_SECRET) return new Response("not_configured", { status: 503 });

  const raw = await req.text();
  const signature = req.headers.get("x-razorpay-signature") ?? "";
  const expected = await hmacHex(WEBHOOK_SECRET, raw);
  if (!sameString(expected, signature)) return new Response("bad_signature", { status: 400 });

  let event: Record<string, any>;
  try {
    event = JSON.parse(raw);
  } catch {
    return new Response("bad_request", { status: 400 });
  }

  const admin = createClient(SUPABASE_URL, SERVICE_KEY);

  // Razorpay retries; apply each event once.
  const eventId = req.headers.get("x-razorpay-event-id") ?? "";
  if (eventId) {
    const { error } = await admin.from("billing_events").insert({
      event_id: eventId,
      event: String(event.event ?? ""),
    });
    if (error) {
      // Duplicate key: already handled.
      if ((error as any).code === "23505") return new Response("ok", { status: 200 });
      return new Response("error", { status: 500 });
    }
  }

  const entity = event?.payload?.subscription?.entity;
  if (String(event.event ?? "").startsWith("subscription.") && entity?.id) {
    const patch = {
      status: String(entity.status),
      paid_count: Number(entity.paid_count ?? 0),
      current_period_end: entity.current_end
        ? new Date(entity.current_end * 1000).toISOString()
        : null,
      cancel_at_period_end: !!entity.has_scheduled_changes,
      updated_at: new Date().toISOString(),
    };
    const { data: updated, error } = await admin
      .from("subscriptions")
      .update(patch)
      .eq("razorpay_subscription_id", entity.id)
      .select("user_id");
    if (error) return new Response("error", { status: 500 });

    // The row is normally written when the user starts checkout. If it is
    // somehow missing, rebuild it from the user id we put in the notes.
    if ((updated?.length ?? 0) === 0 && entity.notes?.user_id) {
      const { error: upErr } = await admin.from("subscriptions").upsert({
        user_id: entity.notes.user_id,
        plan_key: entity.notes.plan_key ?? null,
        razorpay_subscription_id: entity.id,
        ...patch,
      }, { onConflict: "user_id" });
      if (upErr) return new Response("error", { status: 500 });
    }
  }

  return new Response("ok", { status: 200 });
});
