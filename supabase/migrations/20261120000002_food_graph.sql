-- Food knowledge graph: nodes (foods, dishes, products, categories...), edges
-- between them, and every nutrient number as its own fact with provenance.
--
-- Nothing here is ever overwritten. A food can carry several values for the same
-- nutrient (a lab figure, a label, a calculation, a user vote) and the view
-- food_best_facts picks one by rule: lab > label > calculated > crowd > ai.
-- The app's `foods` table stays the fast, flat projection it already reads.

create table if not exists public.food_nodes (
  id         uuid primary key default gen_random_uuid(),
  kind       text not null check (kind in
               ('food','dish','product','category','cuisine','method','allergen','diet')),
  name       text not null check (char_length(name) between 1 and 300),
  name_norm  text not null,
  lang       text not null default 'en',
  barcode    text unique,
  external   jsonb not null default '{}'::jsonb,   -- {"fdc_id": 123, "off_code": "..."}
  created_at timestamptz not null default now()
);
create unique index if not exists food_nodes_fdc
  on public.food_nodes ((external->>'fdc_id')) where external ? 'fdc_id';
create unique index if not exists food_nodes_category
  on public.food_nodes (kind, name_norm, lang) where kind in ('category','cuisine','method','allergen','diet');
create index if not exists food_nodes_name_trgm
  on public.food_nodes using gin (name_norm extensions.gin_trgm_ops);
create index if not exists food_nodes_kind on public.food_nodes (kind);

create table if not exists public.food_aliases (
  node_id    uuid not null references public.food_nodes(id) on delete cascade,
  alias_norm text not null,
  lang       text not null default 'en',
  source     text not null,
  primary key (node_id, alias_norm, lang)
);
create index if not exists food_aliases_trgm
  on public.food_aliases using gin (alias_norm extensions.gin_trgm_ops);

create table if not exists public.food_edges (
  src        uuid not null references public.food_nodes(id) on delete cascade,
  dst        uuid not null references public.food_nodes(id) on delete cascade,
  rel        text not null check (rel in
               ('is_a','variant_of','contains','cooked_by','part_of',
                'suits_diet','contains_allergen','same_as')),
  amount     numeric,
  unit       text,
  source     text not null,
  confidence real not null default 0.5 check (confidence between 0 and 1),
  created_at timestamptz not null default now(),
  primary key (src, dst, rel)
);
create index if not exists food_edges_dst on public.food_edges (dst, rel);

-- One row per (food, nutrient, source): per 100 g or 100 ml.
create table if not exists public.food_facts (
  id           bigserial primary key,
  node_id      uuid not null references public.food_nodes(id) on delete cascade,
  nutrient     text not null check (nutrient in
                 ('kcal','protein','carbs','fat','fiber','sugar','sodium_mg','sat_fat','water')),
  per100       numeric not null check (per100 >= 0),
  basis        text not null default 'g' check (basis in ('g','ml')),
  method       text not null check (method in ('lab','label','calculated','crowd','ai')),
  source       text not null,            -- 'usda_sr_legacy', 'usda_fndds', 'off', 'seed', 'community'
  source_ref   text not null default '',
  n_samples    int,
  confidence   real not null default 0.5 check (confidence between 0 and 1),
  retrieved_at timestamptz not null default now(),
  unique (node_id, nutrient, source, source_ref)
);
create index if not exists food_facts_node on public.food_facts (node_id, nutrient);

-- Household measures: "1 cup", "1 medium", "1 roti" and what they weigh.
create table if not exists public.food_portions (
  id        bigserial primary key,
  node_id   uuid not null references public.food_nodes(id) on delete cascade,
  label     text not null,
  grams     numeric not null check (grams > 0),
  seq       int,
  source    text not null,
  unique (node_id, label, source)
);
create index if not exists food_portions_node on public.food_portions (node_id);

create table if not exists public.food_imports (
  id          bigserial primary key,
  source      text not null,
  version     text,
  nodes       int not null default 0,
  facts       int not null default 0,
  imported_at timestamptz not null default now()
);

alter table public.food_nodes    enable row level security;
alter table public.food_aliases  enable row level security;
alter table public.food_edges    enable row level security;
alter table public.food_facts    enable row level security;
alter table public.food_portions enable row level security;
alter table public.food_imports  enable row level security;

-- Readable by signed-in users, writable by nobody but the importer (which uses
-- the database owner / service role and bypasses RLS).
do $$
declare t text;
begin
  foreach t in array array['food_nodes','food_aliases','food_edges','food_facts','food_portions'] loop
    execute format('drop policy if exists %I on public.%I', t || '_read', t);
    execute format('create policy %I on public.%I for select to authenticated using (true)', t || '_read', t);
  end loop;
end $$;

-- The best value per nutrient, by rule.
create or replace view public.food_best_facts with (security_invoker = true) as
select distinct on (f.node_id, f.nutrient)
       f.node_id, f.nutrient, f.per100, f.basis, f.method, f.source, f.confidence, f.n_samples
  from public.food_facts f
 order by f.node_id, f.nutrient,
          case f.method when 'lab' then 1 when 'label' then 2
                        when 'calculated' then 3 when 'crowd' then 4 else 5 end,
          f.confidence desc, coalesce(f.n_samples, 0) desc, f.retrieved_at desc;

-- One row per food with the numbers the app cares about, plus the sanity checks.
create or replace view public.food_best with (security_invoker = true) as
select n.id, n.kind, n.name, n.barcode, n.external,
       max(b.per100) filter (where b.nutrient = 'kcal')      as kcal_100,
       max(b.per100) filter (where b.nutrient = 'protein')   as protein_100,
       max(b.per100) filter (where b.nutrient = 'carbs')     as carbs_100,
       max(b.per100) filter (where b.nutrient = 'fat')       as fat_100,
       max(b.per100) filter (where b.nutrient = 'fiber')     as fiber_100,
       max(b.per100) filter (where b.nutrient = 'sugar')     as sugar_100,
       max(b.per100) filter (where b.nutrient = 'sodium_mg') as sodium_mg_100,
       min(b.basis)                                          as basis,
       min(case b.method when 'lab' then 1 when 'label' then 2
                         when 'calculated' then 3 when 'crowd' then 4 else 5 end) as best_method_rank
  from public.food_nodes n
  join public.food_best_facts b on b.node_id = n.id
 group by n.id;

create or replace view public.food_best_checked with (security_invoker = true) as
select fb.*,
       (fb.kcal_100 is not null and fb.protein_100 is not null
        and fb.carbs_100 is not null and fb.fat_100 is not null
        and fb.kcal_100 between 0 and 950
        and fb.protein_100 + fb.carbs_100 + fb.fat_100 <= 105
        and abs(fb.kcal_100 - (4 * fb.protein_100 + 4 * fb.carbs_100 + 9 * fb.fat_100))
              <= 0.30 * greatest(fb.kcal_100, 20) + 15) as energy_ok
  from public.food_best fb;

-- Packaged products with a barcode and consistent numbers become instant
-- lookups in the app's flat `foods` table. Run by the importer, not by users.
create or replace function public.project_products_to_foods(p_limit int default 20000)
returns int
language plpgsql
security definer
set search_path = public
as $$
declare n int;
begin
  with ins as (
    insert into public.foods
      (name, name_norm, barcode, unit, kcal_100, protein_100, carbs_100, fat_100,
       fiber_100, source)
    select left(b.name, 80), public.food_norm(left(b.name, 80)), b.barcode, b.basis,
           round(b.kcal_100, 1), round(b.protein_100, 1), round(b.carbs_100, 1),
           round(b.fat_100, 1), round(coalesce(b.fiber_100, 0), 1), 'barcode'
      from public.food_best_checked b
     where b.kind = 'product' and b.barcode is not null and b.energy_ok
       and char_length(public.food_norm(left(b.name, 80))) >= 2
     limit p_limit
    on conflict do nothing
    returning 1)
  select count(*) into n from ins;
  return n;
end;
$$;
revoke all on function public.project_products_to_foods(int) from public, anon, authenticated;
