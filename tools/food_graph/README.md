# Food graph importers

Fills the `food_*` graph tables (migration `20261120000002_food_graph.sql`).
Every number is stored with where it came from; the app reads the best one by
rule (lab > label > calculated > crowd > ai).

## 1. USDA (SR Legacy + FNDDS)

Download and unzip from https://fdc.nal.usda.gov/download-datasets (public domain):
"SR Legacy" and "FNDDS" (survey) CSV zips.

```powershell
python -I tools/food_graph/usda_import.py --sr <sr_legacy folder> --fndds <survey folder> --out <out folder>
```

Dry run: writes `*.jsonl` and `report.json` (kept / rejected counts and
examples). A food is rejected if protein, carbs or fat is missing, macros
exceed 105 g per 100 g, or the energy is more than 30% + 15 kcal away from
4P + 4C + 9F. (This also catches beer, sweeteners and diet mixes, where the
USDA number is right and the formula is not; they are left out, not guessed.)

## 2. Open Food Facts (India, packaged products with barcodes)

Best: the official bulk dump (one 1.5 GB download, streamed, keeps only products
sold in India; the search API often answers 503 after the first page):

```powershell
python -I tools/food_graph/off_import.py --out <off folder> --dump https://openfoodfacts-ds.s3.eu-west-3.amazonaws.com/en.openfoodfacts.org.products.csv.gz
```

Small sample through the search API instead: `--pages 20` (one request every
7 seconds). ODbL licence: show "Contains information from Open Food Facts" in
the app.

## 3. Load

`pip install "psycopg[binary]"`, then give the loader the Supabase Postgres
connection string (Dashboard > Connect > Session pooler, with your database
password filled in). Either set `SUPABASE_DB_URL` in your terminal, or save one
line in `tools/food_graph/.env.local` (git-ignored):

```
SUPABASE_DB_URL=postgresql://postgres.xxxx:PASSWORD@aws-0-xx.pooler.supabase.com:5432/postgres
```

Do not paste it into chat or commit it.

```powershell
$env:SUPABASE_DB_URL = "postgresql://..."
python -I tools/food_graph/usda_import.py --sr <sr> --fndds <survey> --out <out> --load
python -I tools/food_graph/usda_import.py --load-only --out <off folder>
```

Re-running is safe (ids are derived from the source id; upserts).

Then, to make scanned barcodes instant in the app:

```sql
select public.project_products_to_foods();
```
