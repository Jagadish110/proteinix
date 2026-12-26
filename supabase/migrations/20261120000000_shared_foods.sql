-- Shared food table: one row per food, nutrition per 100 g (or 100 ml).
--
-- Read by every signed-in user, so a food someone has already logged comes back
-- instantly instead of going to the AI. Nobody can write to it directly: rows
-- arrive either from the seed below or through contribute_food(), which only
-- promotes a food once several different users agree on its numbers.

create extension if not exists pg_trgm with schema extensions;

-- Lower-case, letters and digits only, and a crude singular ("rotis" -> "roti"),
-- so "2 Rotis" and "roti" land on the same key. Mirrored in
-- lib/services/food_db_service.dart (normalizeFoodName).
create or replace function public.food_norm(t text)
returns text
language sql
immutable
as $$
  select trim(regexp_replace(
    regexp_replace(
      regexp_replace(lower(coalesce(t, '')), '[^a-z0-9]+', ' ', 'g'),
      '([a-z0-9]{2,}[a-rt-z0-9])s(?= |$)', '\1', 'g'),
    ' +', ' ', 'g'))
$$;

create table if not exists public.foods (
  id            uuid primary key default gen_random_uuid(),
  name          text not null check (char_length(name) between 2 and 80),
  name_norm     text not null unique,
  aliases       text[] not null default '{}',
  barcode       text unique,
  unit          text not null default 'g' check (unit in ('g', 'ml')),
  kcal_100      numeric(7,2) not null check (kcal_100 between 0 and 950),
  protein_100   numeric(6,2) not null check (protein_100 between 0 and 100),
  carbs_100     numeric(6,2) not null check (carbs_100 between 0 and 100),
  fat_100       numeric(6,2) not null check (fat_100 between 0 and 100),
  fiber_100     numeric(6,2) not null default 0 check (fiber_100 between 0 and 100),
  serving_label text,
  serving_g     numeric(7,1) check (serving_g is null or serving_g > 0),
  source        text not null check (source in ('seed', 'community', 'barcode')),
  seed_rank     int,
  use_count     int not null default 0,
  created_at    timestamptz not null default now()
);

create index if not exists foods_name_trgm
  on public.foods using gin (name_norm extensions.gin_trgm_ops);
create index if not exists foods_aliases_gin
  on public.foods using gin (aliases);

alter table public.foods enable row level security;

drop policy if exists foods_read on public.foods;
create policy foods_read on public.foods
  for select to authenticated using (true);
-- No insert / update / delete policy on purpose: the table is only written by
-- the SECURITY DEFINER functions below and by migrations.

-- ── Matching ─────────────────────────────────────────────────────────────────

create or replace function public.match_foods(q text, max_rows int default 3)
returns table (
  id uuid, name text, unit text,
  kcal_100 numeric, protein_100 numeric, carbs_100 numeric, fat_100 numeric,
  fiber_100 numeric, serving_label text, serving_g numeric, source text,
  score real
)
language sql
stable
set search_path = public, extensions
as $$
  select f.id, f.name, f.unit, f.kcal_100, f.protein_100, f.carbs_100,
         f.fat_100, f.fiber_100, f.serving_label, f.serving_g, f.source,
         greatest(
           case when f.name_norm = q or q = any (f.aliases) then 1.0
                else similarity(f.name_norm, q) end,
           coalesce((select max(similarity(a, q)) from unnest(f.aliases) a), 0)
         )::real as score
  from public.foods f
  where f.name_norm operator(extensions.%) q
     or f.name_norm = q
     or q = any (f.aliases)
     or exists (select 1 from unnest(f.aliases) a where a operator(extensions.%) q)
  order by score desc, f.use_count desc
  limit least(greatest(max_rows, 1), 10)
$$;

create or replace function public.popular_foods(n int default 12)
returns table (
  id uuid, name text, unit text,
  kcal_100 numeric, protein_100 numeric, carbs_100 numeric, fat_100 numeric,
  fiber_100 numeric, serving_label text, serving_g numeric, source text
)
language sql
stable
as $$
  select f.id, f.name, f.unit, f.kcal_100, f.protein_100, f.carbs_100,
         f.fat_100, f.fiber_100, f.serving_label, f.serving_g, f.source
  from public.foods f
  order by f.use_count desc, f.seed_rank asc nulls last, f.name
  limit least(greatest(n, 1), 40)
$$;

-- Popularity: each log of a food nudges its counter. Capped per call so one
-- request cannot move many rows.
create or replace function public.bump_food_use(ids uuid[])
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.uid() is null or ids is null then return; end if;
  update public.foods
     set use_count = use_count + 1
   where id = any (ids[1:10]);
end;
$$;

-- ── Learning ─────────────────────────────────────────────────────────────────
-- A user's estimate is only a vote. It becomes a shared food once enough
-- different users agree, so one wrong answer cannot poison the table.

create table if not exists public.food_candidates (
  id          bigserial primary key,
  user_id     uuid not null,
  name        text not null,
  name_norm   text not null,
  barcode     text,
  unit        text not null default 'g' check (unit in ('g', 'ml')),
  kcal_100    numeric(7,2) not null,
  protein_100 numeric(6,2) not null,
  carbs_100   numeric(6,2) not null,
  fat_100     numeric(6,2) not null,
  fiber_100   numeric(6,2) not null default 0,
  created_at  timestamptz not null default now(),
  unique (user_id, name_norm)
);
create index if not exists food_candidates_norm on public.food_candidates (name_norm);
alter table public.food_candidates enable row level security;
-- No policies: only contribute_food() touches it.

create or replace function public.contribute_food(
  p_name text, p_unit text, p_kcal numeric, p_protein numeric,
  p_carbs numeric, p_fat numeric, p_fiber numeric default 0,
  p_barcode text default null
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  n text := public.food_norm(p_name);
  need int := case when p_barcode is null then 3 else 2 end;
  agree int;
  m_kcal numeric; m_prot numeric; m_carb numeric; m_fat numeric; m_fib numeric;
begin
  if auth.uid() is null then return; end if;
  if n is null or char_length(n) < 2 or char_length(p_name) > 80 then return; end if;
  if p_unit is null or p_unit not in ('g', 'ml') then return; end if;

  -- Plausible nutrition only: in range, and the calories have to roughly
  -- follow from the macros (4 / 4 / 9 kcal per gram).
  if p_kcal is null or p_kcal < 0 or p_kcal > 950 then return; end if;
  if least(p_protein, p_carbs, p_fat, p_fiber) < 0 then return; end if;
  if p_protein + p_carbs + p_fat > 105 then return; end if;
  if abs(p_kcal - (4 * p_protein + 4 * p_carbs + 9 * p_fat)) > 0.30 * greatest(p_kcal, 20) + 15 then
    return;
  end if;

  -- Already shared: nothing to learn.
  if exists (
    select 1 from public.foods
     where name_norm = n or (p_barcode is not null and barcode = p_barcode)
  ) then
    return;
  end if;

  insert into public.food_candidates
    (user_id, name, name_norm, barcode, unit, kcal_100, protein_100, carbs_100, fat_100, fiber_100)
  values
    (auth.uid(), left(p_name, 80), n, p_barcode, p_unit, p_kcal, p_protein, p_carbs, p_fat, coalesce(p_fiber, 0))
  on conflict (user_id, name_norm) do update set
    kcal_100 = excluded.kcal_100, protein_100 = excluded.protein_100,
    carbs_100 = excluded.carbs_100, fat_100 = excluded.fat_100,
    fiber_100 = excluded.fiber_100, barcode = coalesce(excluded.barcode, public.food_candidates.barcode);

  -- Consensus: enough different users within 25 % of the median.
  with c as (
    select * from public.food_candidates where name_norm = n
  ), med as (
    select percentile_cont(0.5) within group (order by kcal_100) as k,
           percentile_cont(0.5) within group (order by protein_100) as p,
           percentile_cont(0.5) within group (order by carbs_100) as cb,
           percentile_cont(0.5) within group (order by fat_100) as f,
           percentile_cont(0.5) within group (order by fiber_100) as fb
      from c
  )
  select count(*), max(med.k), max(med.p), max(med.cb), max(med.f), max(med.fb)
    into agree, m_kcal, m_prot, m_carb, m_fat, m_fib
    from c, med
   where abs(c.kcal_100 - med.k) <= 0.25 * med.k + 5
     and abs(c.protein_100 - med.p) <= 0.25 * med.p + 1.5;

  if agree >= need then
    insert into public.foods
      (name, name_norm, barcode, unit, kcal_100, protein_100, carbs_100, fat_100,
       fiber_100, source)
    values
      (left(p_name, 80), n, p_barcode, p_unit, round(m_kcal, 1), round(m_prot, 1),
       round(m_carb, 1), round(m_fat, 1), round(coalesce(m_fib, 0), 1),
       case when p_barcode is null then 'community' else 'barcode' end)
    on conflict do nothing;
  end if;
end;
$$;

revoke all on function public.contribute_food(text, text, numeric, numeric, numeric, numeric, numeric, text) from public, anon;
grant execute on function public.contribute_food(text, text, numeric, numeric, numeric, numeric, numeric, text) to authenticated;
revoke all on function public.bump_food_use(uuid[]) from public, anon;
grant execute on function public.bump_food_use(uuid[]) to authenticated;
revoke all on function public.match_foods(text, int) from public, anon;
grant execute on function public.match_foods(text, int) to authenticated;
revoke all on function public.popular_foods(int) from public, anon;
grant execute on function public.popular_foods(int) to authenticated;

-- ── Seed: common Indian and everyday foods (approximate typical values) ──────
with seed (name, aliases, unit, kcal, p, c, f, fb, serving_label, serving_g, rank) as (
  values
  ('Chapati (Roti)', array['roti','chapati','phulka','chapathi','fulka']::text[], 'g', 300, 9.5, 55, 4.5, 5, 'roti', 40, 1),
  ('Paratha', array['plain paratha','parantha']::text[], 'g', 326, 7, 46, 13, 3, 'paratha', 80, 2),
  ('Aloo Paratha', array['potato paratha']::text[], 'g', 270, 6, 38, 10, 3, 'paratha', 110, 3),
  ('Naan', array['butter naan','plain naan']::text[], 'g', 310, 9, 50, 8, 2, 'naan', 90, 4),
  ('Puri', array['poori']::text[], 'g', 390, 8, 48, 18, 3, 'puri', 30, 5),
  ('Plain Rice', array['rice','steamed rice','white rice','boiled rice','cooked rice']::text[], 'g', 130, 2.7, 28, 0.3, 0.4, 'katori', 150, 6),
  ('Jeera Rice', array['cumin rice']::text[], 'g', 150, 3, 27, 3, 0.5, 'katori', 150, 7),
  ('Chicken Biryani', array['biryani','chicken dum biryani']::text[], 'g', 165, 9, 20, 5, 1, 'plate', 300, 8),
  ('Veg Biryani', array['vegetable biryani','veg pulao','pulao']::text[], 'g', 150, 3.5, 24, 4.5, 1.5, 'plate', 300, 9),
  ('Curd Rice', array['thayir sadam','dahi rice']::text[], 'g', 125, 3.5, 20, 3, 0.5, 'plate', 200, 10),
  ('Khichdi', array['dal khichdi','moong dal khichdi']::text[], 'g', 110, 4, 19, 2, 2, 'katori', 150, 11),
  ('Poha', array['flattened rice','aval','kanda poha']::text[], 'g', 130, 2.5, 24, 3, 1.5, 'plate', 200, 12),
  ('Upma', array['rava upma','sooji upma']::text[], 'g', 150, 3.5, 22, 5.5, 1.5, 'plate', 200, 13),
  ('Idli', array['idly','steamed idli']::text[], 'g', 135, 4.2, 28, 0.4, 1, 'idli', 40, 14),
  ('Plain Dosa', array['dosa','sada dosa']::text[], 'g', 168, 3.9, 29, 3.7, 1, 'dosa', 100, 15),
  ('Masala Dosa', array['masala dose']::text[], 'g', 200, 4.5, 28, 8, 2, 'dosa', 180, 16),
  ('Uttapam', array['uthappam','oothappam']::text[], 'g', 160, 5, 26, 4, 1.5, 'uttapam', 120, 17),
  ('Besan Chilla', array['chilla','cheela','besan cheela']::text[], 'g', 190, 9, 22, 7, 3, 'chilla', 80, 18),
  ('Dhokla', array['khaman dhokla']::text[], 'g', 160, 6, 25, 4, 2, 'piece', 40, 19),
  ('Sambar', array['sambhar']::text[], 'g', 50, 2.5, 7, 1.5, 2, 'katori', 150, 20),
  ('Dal (Tadka)', array['dal','daal','dal tadka','toor dal','yellow dal','lentils','dal fry']::text[], 'g', 105, 6, 14, 3, 3, 'katori', 150, 21),
  ('Dal Makhani', array['dal makhni','black dal']::text[], 'g', 130, 5.5, 13, 6, 3, 'katori', 150, 22),
  ('Rajma Curry', array['rajma','kidney beans curry']::text[], 'g', 120, 6, 16, 3.5, 5, 'katori', 150, 23),
  ('Chole', array['chana masala','chickpea curry','chole masala']::text[], 'g', 150, 7, 20, 5, 6, 'katori', 150, 24),
  ('Kadhi', array['kadhi pakora','gujarati kadhi']::text[], 'g', 95, 3.5, 8, 5, 0.5, 'katori', 150, 25),
  ('Palak Paneer', array['spinach paneer']::text[], 'g', 150, 7.5, 5, 11, 2, 'katori', 150, 26),
  ('Paneer Butter Masala', array['paneer makhani','butter paneer']::text[], 'g', 200, 8, 8, 15, 1, 'katori', 150, 27),
  ('Paneer', array['cottage cheese','raw paneer']::text[], 'g', 265, 18, 1.2, 20, 0, '100g', 100, 28),
  ('Paneer Bhurji', array['paneer scramble']::text[], 'g', 215, 13, 5, 16, 1.5, 'katori', 150, 29),
  ('Chicken Curry', array['chicken gravy','chicken masala']::text[], 'g', 150, 14, 4, 8, 1, 'katori', 150, 30),
  ('Butter Chicken', array['murgh makhani','chicken makhani']::text[], 'g', 170, 13, 6, 11, 1, 'katori', 150, 31),
  ('Grilled Chicken Breast', array['chicken breast','grilled chicken','boiled chicken']::text[], 'g', 165, 31, 0, 3.6, 0, '100g', 100, 32),
  ('Chicken Tikka', array['tandoori chicken']::text[], 'g', 150, 22, 3, 5, 0.5, 'piece', 40, 33),
  ('Boiled Egg', array['egg','eggs','boiled eggs','hard boiled egg']::text[], 'g', 155, 13, 1.1, 11, 0, 'egg', 50, 34),
  ('Egg White', array['egg whites','boiled egg white']::text[], 'g', 52, 11, 0.7, 0.2, 0, 'egg white', 33, 35),
  ('Omelette', array['omelet','egg omelette','masala omelette']::text[], 'g', 154, 11, 1, 12, 0, 'omelette', 100, 36),
  ('Fish Curry', array['fish gravy','machli curry']::text[], 'g', 130, 14, 3, 7, 0.5, 'katori', 150, 37),
  ('Fish Fry', array['fried fish']::text[], 'g', 210, 20, 6, 12, 0.5, 'piece', 80, 38),
  ('Mutton Curry', array['lamb curry','mutton masala']::text[], 'g', 190, 15, 4, 13, 1, 'katori', 150, 39),
  ('Aloo Sabzi', array['potato curry','aloo curry']::text[], 'g', 105, 2, 14, 5, 2, 'katori', 150, 40),
  ('Mixed Veg Curry', array['mixed vegetables','veg curry','sabzi','vegetable curry']::text[], 'g', 85, 2.5, 10, 4, 3, 'katori', 150, 41),
  ('Aloo Gobi', array['potato cauliflower']::text[], 'g', 100, 2.5, 11, 5, 2.5, 'katori', 150, 42),
  ('Soya Chunks', array['soya chunks cooked','meal maker','soy chunks']::text[], 'g', 115, 17, 8, 0.5, 4, 'katori', 100, 43),
  ('Curd', array['dahi','yogurt','plain curd','yoghurt']::text[], 'g', 61, 3.5, 4.7, 3.3, 0, 'katori', 150, 44),
  ('Greek Yogurt', array['greek yoghurt','hung curd']::text[], 'g', 97, 9, 4, 5, 0, 'katori', 150, 45),
  ('Milk', array['whole milk','full cream milk','cow milk']::text[], 'ml', 62, 3.3, 4.8, 3.3, 0, 'glass', 250, 46),
  ('Toned Milk', array['skimmed milk','low fat milk','double toned milk']::text[], 'ml', 50, 3.1, 4.7, 1.5, 0, 'glass', 250, 47),
  ('Buttermilk', array['chaas','chaach','mattha','spiced buttermilk']::text[], 'ml', 40, 2, 3, 1.5, 0, 'glass', 250, 48),
  ('Lassi', array['sweet lassi']::text[], 'ml', 90, 3, 14, 2.5, 0, 'glass', 250, 49),
  ('Cheese Slice', array['processed cheese','cheese']::text[], 'g', 310, 20, 4, 24, 0, 'slice', 20, 50),
  ('Mozzarella', array['mozzarella cheese']::text[], 'g', 280, 22, 2.2, 22, 0, 'slice', 28, 51),
  ('Ghee', array['clarified butter']::text[], 'g', 900, 0, 0, 100, 0, 'tsp', 5, 52),
  ('Butter', array['white butter']::text[], 'g', 717, 0.9, 0.1, 81, 0, 'tsp', 5, 53),
  ('Cooking Oil', array['oil','vegetable oil','sunflower oil']::text[], 'g', 884, 0, 0, 100, 0, 'tsp', 5, 54),
  ('Samosa', array['aloo samosa','veg samosa']::text[], 'g', 300, 5, 30, 17, 2, 'samosa', 60, 55),
  ('Pakora', array['pakoda','bhajiya','onion pakora']::text[], 'g', 300, 8, 28, 18, 3, 'piece', 25, 56),
  ('Vada Pav', array['wada pav']::text[], 'g', 270, 6, 36, 11, 2, 'vada pav', 120, 57),
  ('Pav Bhaji', array['bhaji pav']::text[], 'g', 150, 3.5, 20, 7, 2, 'plate', 250, 58),
  ('Roasted Chana', array['bhuna chana','roasted gram','dalia']::text[], 'g', 375, 22, 58, 5, 17, '30g', 30, 59),
  ('Peanuts', array['roasted peanuts','moongfali','groundnuts']::text[], 'g', 590, 26, 16, 49, 8.5, '30g', 30, 60),
  ('Almonds', array['badam','almond']::text[], 'g', 579, 21, 22, 50, 12.5, 'almond', 1.2, 61),
  ('Peanut Butter', array['pb']::text[], 'g', 588, 25, 20, 50, 6, 'tbsp', 16, 62),
  ('Whey Protein', array['protein shake','whey','protein powder','whey shake']::text[], 'g', 400, 80, 8, 6, 0, 'scoop', 30, 63),
  ('Banana', array['bananas','kela']::text[], 'g', 89, 1.1, 23, 0.3, 2.6, 'banana', 118, 64),
  ('Apple', array['apples','seb']::text[], 'g', 52, 0.3, 14, 0.2, 2.4, 'apple', 180, 65),
  ('Orange', array['oranges','santra']::text[], 'g', 47, 0.9, 12, 0.1, 2.4, 'orange', 130, 66),
  ('Mango', array['mangoes','aam']::text[], 'g', 60, 0.8, 15, 0.4, 1.6, 'mango', 200, 67),
  ('Papaya', array['papita']::text[], 'g', 43, 0.5, 11, 0.3, 1.7, 'bowl', 150, 68),
  ('Watermelon', array['tarbooz']::text[], 'g', 30, 0.6, 8, 0.2, 0.4, 'bowl', 200, 69),
  ('Grapes', array['angoor']::text[], 'g', 69, 0.7, 18, 0.2, 0.9, 'bowl', 100, 70),
  ('Oats (Cooked)', array['oats','oatmeal','porridge','oats porridge']::text[], 'g', 70, 2.5, 12, 1.5, 1.7, 'bowl', 250, 71),
  ('Bread (White)', array['white bread','bread slice','bread']::text[], 'g', 265, 9, 49, 3.2, 2.7, 'slice', 30, 72),
  ('Brown Bread', array['whole wheat bread','multigrain bread']::text[], 'g', 250, 10, 43, 4, 5, 'slice', 30, 73),
  ('Pasta (Cooked)', array['pasta','macaroni','penne']::text[], 'g', 158, 5.8, 31, 0.9, 1.8, 'bowl', 200, 74),
  ('Noodles (Cooked)', array['noodles','hakka noodles','maggi']::text[], 'g', 138, 4.5, 25, 2.1, 1.2, 'bowl', 200, 75),
  ('Pizza', array['pizza slice','cheese pizza']::text[], 'g', 266, 11, 33, 10, 2, 'slice', 100, 76),
  ('Veg Burger', array['burger','aloo tikki burger']::text[], 'g', 250, 8, 33, 10, 2, 'burger', 150, 77),
  ('French Fries', array['fries','chips fries']::text[], 'g', 312, 3.4, 41, 15, 3.8, 'portion', 100, 78),
  ('Sandwich (Veg)', array['veg sandwich','sandwich','cheese sandwich']::text[], 'g', 230, 8, 30, 8, 2.5, 'sandwich', 150, 79),
  ('Chai (Milk Tea)', array['tea','chai','masala chai','tea with milk']::text[], 'ml', 45, 1.2, 6, 1.8, 0, 'cup', 150, 80),
  ('Coffee (Milk)', array['coffee','filter coffee','milk coffee']::text[], 'ml', 40, 1.5, 4.5, 1.8, 0, 'cup', 150, 81),
  ('Sugar', array['cheeni','white sugar']::text[], 'g', 387, 0, 100, 0, 0, 'tsp', 4, 82),
  ('Sweet Potato', array['shakarkandi','boiled sweet potato']::text[], 'g', 86, 1.6, 20, 0.1, 3, 'piece', 130, 83),
  ('Potato (Boiled)', array['boiled potato','aloo']::text[], 'g', 87, 1.9, 20, 0.1, 1.8, 'potato', 150, 84),
  ('Cucumber', array['kheera','kakdi']::text[], 'g', 15, 0.7, 3.6, 0.1, 0.5, 'cucumber', 200, 85),
  ('Salad', array['green salad','kachumber']::text[], 'g', 25, 1.2, 5, 0.2, 1.8, 'bowl', 100, 86),
  ('Moong Sprouts', array['sprouts','sprout salad','moong sprout']::text[], 'g', 105, 7, 19, 0.5, 5, 'bowl', 100, 87),
  ('Tofu', array['soya paneer']::text[], 'g', 76, 8, 1.9, 4.8, 0.3, '100g', 100, 88),
  ('Hummus', array['houmous']::text[], 'g', 166, 8, 14, 10, 6, 'tbsp', 15, 89),
  ('Gulab Jamun', array['gulabjamun']::text[], 'g', 330, 5, 50, 12, 0.5, 'piece', 40, 90),
  ('Jalebi', array['jilebi']::text[], 'g', 380, 3, 70, 10, 0.5, 'piece', 30, 91),
  ('Ice Cream', array['icecream','vanilla ice cream']::text[], 'g', 207, 3.5, 24, 11, 0.7, 'scoop', 66, 92),
  ('Coconut Water', array['nariyal pani','tender coconut water']::text[], 'ml', 19, 0.7, 3.7, 0.2, 1.1, 'glass', 250, 93),
  ('Orange Juice', array['fresh orange juice','mosambi juice','juice']::text[], 'ml', 45, 0.7, 10, 0.2, 0.2, 'glass', 250, 94)
)
insert into public.foods
  (name, name_norm, aliases, unit, kcal_100, protein_100, carbs_100, fat_100,
   fiber_100, serving_label, serving_g, source, seed_rank)
select s.name,
       public.food_norm(s.name),
       array(select public.food_norm(a) from unnest(s.aliases) a),
       s.unit, s.kcal, s.p, s.c, s.f, s.fb, s.serving_label, s.serving_g,
       'seed', s.rank
  from seed s
on conflict (name_norm) do nothing;
