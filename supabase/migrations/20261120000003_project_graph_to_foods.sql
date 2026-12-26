-- Copies the best, energy-checked numbers from the food graph into the flat
-- `foods` table the app reads. Existing rows (seed, community, barcode) always
-- win a name clash, so nothing the app already trusts is replaced.

alter table public.foods drop constraint if exists foods_source_check;
alter table public.foods add constraint foods_source_check
  check (source in ('seed', 'community', 'barcode', 'usda', 'off'));

-- Foods and dishes: USDA names, with reordered aliases ("cooked white rice")
-- and the first household measure as the typical serving.
create or replace function public.project_graph_foods(p_limit int default 50000)
returns int
language plpgsql
security definer
set search_path = public
as $$
declare n int;
begin
  with src as (
    select b.id, left(b.name, 80) as name, b.basis,
           b.kcal_100, b.protein_100, b.carbs_100, b.fat_100, b.fiber_100
      from public.food_best_checked b
     where b.kind in ('food', 'dish') and b.energy_ok
       and b.protein_100 <= 100 and b.carbs_100 <= 100 and b.fat_100 <= 100
       and coalesce(b.fiber_100, 0) <= 100
       and char_length(left(b.name, 80)) >= 2
     limit p_limit
  ), ins as (
    insert into public.foods
      (name, name_norm, aliases, unit, kcal_100, protein_100, carbs_100, fat_100,
       fiber_100, serving_label, serving_g, source)
    select s.name, public.food_norm(s.name),
           coalesce((select array_agg(distinct a.alias_norm)
                       from (select alias_norm from public.food_aliases
                              where node_id = s.id limit 4) a), '{}'),
           s.basis, round(s.kcal_100, 2), round(s.protein_100, 2),
           round(s.carbs_100, 2), round(s.fat_100, 2),
           round(coalesce(s.fiber_100, 0), 2),
           p.label, p.grams, 'usda'
      from src s
      left join lateral (
        select left(lower(fp.label), 40) as label, round(fp.grams, 1) as grams
          from public.food_portions fp
         where fp.node_id = s.id and fp.grams <= 400
         order by fp.seq nulls last, fp.id
         limit 1) p on true
    on conflict do nothing
    returning 1)
  select count(*) into n from ins;
  return n;
end;
$$;
revoke all on function public.project_graph_foods(int) from public, anon, authenticated;

-- Packaged products: keyed by barcode. The barcode is part of the lookup key so
-- two products with the same name (different sizes) both stay scannable.
create or replace function public.project_products_to_foods(p_limit int default 50000)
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
    select left(b.name, 80),
           public.food_norm(left(b.name, 80)) || ' ' || b.barcode,
           b.barcode, b.basis,
           round(b.kcal_100, 2), round(b.protein_100, 2), round(b.carbs_100, 2),
           round(b.fat_100, 2), round(coalesce(b.fiber_100, 0), 2), 'off'
      from public.food_best_checked b
     where b.kind = 'product' and b.barcode is not null and b.energy_ok
       and b.protein_100 <= 100 and b.carbs_100 <= 100 and b.fat_100 <= 100
       and coalesce(b.fiber_100, 0) <= 100
       and char_length(public.food_norm(left(b.name, 80))) >= 2
     limit p_limit
    on conflict do nothing
    returning 1)
  select count(*) into n from ins;
  return n;
end;
$$;
revoke all on function public.project_products_to_foods(int) from public, anon, authenticated;
