import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";

// Razorpay Subscriptions for Proteinix Pro. Secrets (set in the Supabase
// dashboard -> Edge Functions -> Secrets; never in the app):
//   RAZORPAY_KEY_ID, RAZORPAY_KEY_SECRET
//   RAZORPAY_PLAN_MONTHLY, RAZORPAY_PLAN_YEARLY   (plan ids from the Razorpay dashboard)
//
// One endpoint, chosen by `action`: plans | subscribe | verify | sync | cancel.
const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SUPABASE_ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const KEY_ID = Deno.env.get("RAZORPAY_KEY_ID");
const KEY_SECRET = Deno.env.get("RAZORPAY_KEY_SECRET");
const PLAN_IDS: Record<string, string | undefined> = {
  monthly: Deno.env.get("RAZORPAY_PLAN_MONTHLY"),
  yearly: Deno.env.get("RAZORPAY_PLAN_YEARLY"),
};
// Billing cycles a subscription is created for before it has to be renewed.
const TOTAL_COUNT: Record<string, number> = { monthly: 120, yearly: 10 };

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

async function rzp(path: string, init: RequestInit = {}) {
  const res = await fetch(`https://api.razorpay.com/v1${path}`, {
    ...init,
    headers: {
      Authorization: "Basic " + btoa(`${KEY_ID}:${KEY_SECRET}`),
      "Content-Type": "application/json",
    },
  });
  const body = await res.json().catch(() => ({}));
  return { ok: res.ok, status: res.status, body };
}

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

// Copies Razorpay's view of a subscription onto our row.
function fromEntity(e: Record<string, any>) {
  return {
    status: e.status as string,
    paid_count: Number(e.paid_count ?? 0),
    current_period_end: e.current_end ? new Date(e.current_end * 1000).toISOString() : null,
    cancel_at_period_end: !!e.has_scheduled_changes,
    updated_at: new Date().toISOString(),
  };
}

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);
  if (!KEY_ID || !KEY_SECRET) {
    return json({ error: "billing_not_configured", message: "Razorpay keys are not set" }, 503);
  }

  const authHeader = req.headers.get("Authorization");
  if (!authHeader) return json({ error: "unauthorized" }, 401);

  // Who is asking comes from their own token, never from the request body.
  const caller = createClient(SUPABASE_URL, SUPABASE_ANON_KEY, {
    global: { headers: { Authorization: authHeader } },
  });
  const { data: u, error: uErr } = await caller.auth.getUser();
  if (uErr || !u?.user) return json({ error: "unauthorized" }, 401);
  const uid = u.user.id;
  const admin = createClient(SUPABASE_URL, SERVICE_KEY);

  let body: Record<string, any>;
  try {
    body = await req.json();
  } catch {
    return json({ error: "bad_request" }, 400);
  }

  const mine = async () =>
    (await admin.from("subscriptions").select("*").eq("user_id", uid).maybeSingle()).data;

  switch (body.action) {
    case "plans": {
      const out: unknown[] = [];
      for (const key of ["yearly", "monthly"]) {
        const id = PLAN_IDS[key];
        if (!id) continue;
        const r = await rzp(`/plans/${id}`);
        if (!r.ok) continue;
        out.push({
          key,
          plan_id: id,
          amount: r.body.item?.amount ?? 0, // paise
          currency: r.body.item?.currency ?? "INR",
          period: r.body.period,
          interval: r.body.interval,
          name: r.body.item?.name ?? "",
        });
      }
      if (out.length === 0) return json({ error: "no_plans" }, 503);
      return json({ plans: out });
    }

    case "subscribe": {
      const plan = String(body.plan ?? "");
      const planId = PLAN_IDS[plan];
      if (!planId) return json({ error: "unknown_plan" }, 400);

      const { data: pro } = await caller.rpc("is_pro");
      if (pro === true) return json({ error: "already_subscribed" }, 409);

      const r = await rzp("/subscriptions", {
        method: "POST",
        body: JSON.stringify({
          plan_id: planId,
          total_count: TOTAL_COUNT[plan],
          quantity: 1,
          customer_notify: 1,
          notes: { user_id: uid, plan_key: plan },
        }),
      });
      if (!r.ok) return json({ error: "razorpay_error", message: r.body?.error?.description ?? "" }, 502);

      await admin.from("subscriptions").upsert({
        user_id: uid,
        plan_key: plan,
        razorpay_subscription_id: r.body.id,
        status: r.body.status ?? "created",
        paid_count: 0,
        cancel_at_period_end: false,
        updated_at: new Date().toISOString(),
      }, { onConflict: "user_id" });

      return json({ subscription_id: r.body.id, key_id: KEY_ID });
    }

    case "verify": {
      const paymentId = String(body.payment_id ?? "");
      const subId = String(body.subscription_id ?? "");
      const signature = String(body.signature ?? "");
      const row = await mine();
      if (!row || row.razorpay_subscription_id !== subId) {
        return json({ error: "not_found" }, 404);
      }
      const expected = await hmacHex(KEY_SECRET, `${paymentId}|${subId}`);
      if (!sameString(expected, signature)) return json({ error: "bad_signature" }, 400);

      const r = await rzp(`/subscriptions/${subId}`);
      const patch = r.ok ? fromEntity(r.body) : { status: "authenticated" };
      // A valid signature proves the first payment went through, even if
      // Razorpay has not flipped the subscription to active yet.
      await admin.from("subscriptions").update({
        ...patch,
        paid_count: Math.max(Number((patch as any).paid_count ?? 0), 1),
        updated_at: new Date().toISOString(),
      }).eq("user_id", uid);
      const { data: pro } = await caller.rpc("is_pro");
      return json({ pro: pro === true });
    }

    case "sync": {
      const row = await mine();
      if (!row?.razorpay_subscription_id) return json({ pro: false });
      const r = await rzp(`/subscriptions/${row.razorpay_subscription_id}`);
      if (r.ok) {
        await admin.from("subscriptions").update(fromEntity(r.body)).eq("user_id", uid);
      }
      const { data: pro } = await caller.rpc("is_pro");
      return json({ pro: pro === true });
    }

    case "cancel": {
      const row = await mine();
      if (!row?.razorpay_subscription_id) return json({ error: "not_found" }, 404);
      const id = row.razorpay_subscription_id;
      // Keep Pro until the period already paid for ends. Fall back to an
      // immediate cancel for a subscription that never started charging.
      let r = await rzp(`/subscriptions/${id}/cancel`, {
        method: "POST",
        body: JSON.stringify({ cancel_at_cycle_end: 1 }),
      });
      if (!r.ok) {
        r = await rzp(`/subscriptions/${id}/cancel`, {
          method: "POST",
          body: JSON.stringify({ cancel_at_cycle_end: 0 }),
        });
      }
      if (!r.ok) return json({ error: "razorpay_error", message: r.body?.error?.description ?? "" }, 502);
      await admin.from("subscriptions").update({
        ...fromEntity(r.body),
        cancel_at_period_end: true,
      }).eq("user_id", uid);
      return json({ ok: true });
    }

    default:
      return json({ error: "bad_request", message: "unknown action" }, 400);
  }
});
