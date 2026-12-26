-- Before anyone has logged anything, "popular" falls back to the seed order.
-- Put everyday staples first and everything else behind them.
update public.foods set seed_rank = seed_rank + 100
 where source = 'seed'
   and name not in ('Chapati (Roti)','Plain Rice','Dal (Tadka)','Boiled Egg','Paneer','Curd','Idli','Plain Dosa','Banana','Milk','Chicken Curry','Poha','Paratha','Chole','Rajma Curry','Whey Protein')
   and seed_rank < 100;

with order_list(name, r) as (values
  ('Chapati (Roti)',1),('Plain Rice',2),('Dal (Tadka)',3),('Boiled Egg',4),('Paneer',5),('Curd',6),('Idli',7),('Plain Dosa',8),
  ('Banana',9),('Milk',10),('Chicken Curry',11),('Poha',12),('Paratha',13),('Chole',14),('Rajma Curry',15),('Whey Protein',16))
update public.foods f set seed_rank = o.r from order_list o where f.name = o.name and f.source = 'seed';
