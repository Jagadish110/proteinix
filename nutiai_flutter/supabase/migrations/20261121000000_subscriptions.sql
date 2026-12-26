-- Paid plans, billed through Razorpay Subscriptions.
--
-- One row per user. It is written only by the `billing` and `billing-webhook`
-- edge functions (service role); a signed-in user can read their own row and
-- nothing else, so a patched app cannot grant itself Pro.

create table if not exists public.subscriptions (
  user_id                  uuid primary key references auth.users(id) on delete cascade,
  provider                 text not null default 'razorpay',
  plan_key                 text check (plan_key in ('monthly', 'yearly')),
  razorpay_subscription_id text unique,
  -- Razorpay's own states: created, authenticated, active, pending, halted,
  -- cancelled, completed, expired, paused.
  status                   text not null default 'created',
  paid_count               integer not null default 0,
  current_period_end       timestamptz,
  cancel_at_period_end     boolean not null default false,
  updated_at               timestamptz not null default now()
);

alter table public.subscriptions enable row level security;

drop policy if exists subscriptions_select_own on public.subscriptions;
create policy subscriptions_select_own on public.subscriptions
  for select to authenticated using (auth.uid() = user_id);

-- Webhook de-duplication: Razorpay retries, and the same event must not be
-- applied twice. No policies: only the service role touches it.
create table if not exists public.billing_events (
  event_id    text primary key,
  event       text not null,
  received_at timestamptz not null default now()
);
alter table public.billing_events enable row level security;

-- Does the signed-in user hold Pro right now?
--  - active: paid and renewing
--  - authenticated with a first payment: paid, waiting for Razorpay to flip it
--  - cancelled / pending (retrying a charge) / completed: keeps Pro until the
--    period they already paid for ends
create or replace function public.is_pro()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select coalesce((
    select s.status = 'active'
        or (s.status = 'authenticated' and s.paid_count >= 1)
        or (s.status in ('cancelled', 'pending', 'completed')
            and s.current_period_end is not null
            and s.current_period_end > now())
      from public.subscriptions s
     where s.user_id = auth.uid()
  ), false)
$$;

revoke all on function public.is_pro() from public, anon;
grant execute on function public.is_pro() to authenticated;
