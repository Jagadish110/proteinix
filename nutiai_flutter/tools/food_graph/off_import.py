"""Open Food Facts (India) -> food graph files, same format usda_import.py loads.

Two ways in:

  Bulk dump (best, one download, no rate limits). Streams the official file and
  keeps only products sold in India:
    python -I off_import.py --out <out> --dump https://openfoodfacts-ds.s3.eu-west-3.amazonaws.com/en.openfoodfacts.org.products.csv.gz

  Search API (small samples; their servers often answer 503):
    python -I off_import.py --out <out> --pages 20

Then load: python -I usda_import.py --load-only --out <out>

Open Food Facts data is ODbL: keep the "Contains information from Open Food
Facts" credit somewhere users can see it, and share back improvements.
"""
import argparse
import csv
import gzip
import io
import json
import os
import re
import sys
import time
import urllib.parse
import urllib.request
import uuid

NS = uuid.UUID("6f0f1c2e-5b7a-4a52-9a43-1f6c0d9a0001")
UA = "ProteinixFoodGraph/1.0 (nutrition app; import script)"
FIELDS = "code,product_name,brands,nutriments,quantity"
NUT_KEYS = ["energy-kcal_100g", "proteins_100g", "carbohydrates_100g", "fat_100g",
            "fiber_100g", "sugars_100g", "saturated-fat_100g", "sodium_100g"]

csv.field_size_limit(1 << 24)


def fetch(country, page):
    q = urllib.parse.urlencode({
        "countries_tags_en": country, "fields": FIELDS,
        "page_size": 100, "page": page, "sort_by": "unique_scans_n",
    })
    req = urllib.request.Request(
        f"https://world.openfoodfacts.org/api/v2/search?{q}", headers={"User-Agent": UA})
    with urllib.request.urlopen(req, timeout=60) as r:
        if r.status != 200:
            sys.exit(f"HTTP {r.status}")
        return json.load(r)


def n(nut, key):
    v = nut.get(key)
    try:
        return float(v)
    except (TypeError, ValueError):
        return None


def check(nut):
    kcal, pr, c, f = (n(nut, "energy-kcal_100g"), n(nut, "proteins_100g"),
                      n(nut, "carbohydrates_100g"), n(nut, "fat_100g"))
    if None in (kcal, pr, c, f):
        return "missing_macros"
    if min(kcal, pr, c, f) < 0:
        return "negative"
    if kcal > 950:
        return "kcal_over_950"
    if pr + c + f > 105:
        return "macros_over_100g"
    if abs(kcal - (4 * pr + 4 * c + 9 * f)) > 0.30 * max(kcal, 20) + 15:
        return "energy_mismatch"
    return None


def from_api(country, pages):
    for page in range(1, pages + 1):
        data = None
        for attempt in range(4):
            try:
                data = fetch(country, page)
                break
            except Exception as e:  # 503s are common; wait and retry
                print(f"page {page} attempt {attempt + 1}: {e}", flush=True)
                time.sleep(20 * (attempt + 1))
        if data is None:
            print("giving up; keeping what was fetched", flush=True)
            return
        products = data.get("products", [])
        if not products:
            return
        yield from products
        time.sleep(7)


def from_dump(src, country_tag):
    """Streams the tab-separated dump, yielding only products for one country."""
    if src.startswith("http"):
        req = urllib.request.Request(src, headers={"User-Agent": UA})
        raw = urllib.request.urlopen(req, timeout=120)
    else:
        raw = open(src, "rb")
    text = io.TextIOWrapper(gzip.GzipFile(fileobj=raw), encoding="utf-8", errors="replace",
                            newline="")
    reader = csv.DictReader(text, delimiter="\t", quoting=csv.QUOTE_NONE)
    seen = 0
    for row in reader:
        seen += 1
        if seen % 200000 == 0:
            print(f"scanned {seen:,} rows", flush=True)
        if country_tag not in (row.get("countries_tags") or ""):
            continue
        yield {"code": row.get("code"), "product_name": row.get("product_name"),
               "brands": row.get("brands"),
               "nutriments": {k: row.get(k) for k in NUT_KEYS}}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True)
    ap.add_argument("--pages", type=int, default=5)
    ap.add_argument("--country", default="india")
    ap.add_argument("--dump", help="URL or path of the OFF products .csv.gz dump")
    a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True)

    source = from_dump(a.dump, f"en:{a.country}") if a.dump else from_api(a.country, a.pages)

    nodes, facts = [], []
    seen_codes = set()
    rej, total = {}, 0
    mapping = {"kcal": "energy-kcal_100g", "protein": "proteins_100g",
               "carbs": "carbohydrates_100g", "fat": "fat_100g",
               "fiber": "fiber_100g", "sugar": "sugars_100g",
               "sat_fat": "saturated-fat_100g"}
    for p in source:
        total += 1
        code = str(p.get("code") or "").strip()
        name = (p.get("product_name") or "").strip()
        brand = (p.get("brands") or "").split(",")[0].strip()
        if not re.fullmatch(r"\d{8,14}", code) or len(name) < 2 or code in seen_codes:
            rej["bad_code_or_name"] = rej.get("bad_code_or_name", 0) + 1
            continue
        nut = p.get("nutriments") or {}
        why = check(nut)
        if why:
            rej[why] = rej.get(why, 0) + 1
            continue
        seen_codes.add(code)
        if brand and brand.lower() not in name.lower():
            name = f"{name} ({brand})"
        nid = str(uuid.uuid5(NS, f"off:{code}"))
        nodes.append({"id": nid, "kind": "product", "name": name[:300],
                      "fdc_id": None, "barcode": code})
        for nutrient, key in mapping.items():
            v = n(nut, key)
            if v is not None and v >= 0:
                facts.append({"node_id": nid, "nutrient": nutrient,
                              "per100": round(v, 3), "method": "label",
                              "source": "off", "source_ref": code, "n": None,
                              "confidence": 0.6})
        sodium = n(nut, "sodium_100g")
        if sodium is not None and sodium >= 0:
            facts.append({"node_id": nid, "nutrient": "sodium_mg",
                          "per100": round(sodium * 1000, 1), "method": "label",
                          "source": "off", "source_ref": code, "n": None,
                          "confidence": 0.6})
        if total % 2000 == 0:
            print(f"{len(nodes)} kept of {total} India products", flush=True)

    def dump(name, items):
        with open(os.path.join(a.out, name), "w", encoding="utf-8") as fh:
            for it in items:
                fh.write(json.dumps(it, ensure_ascii=False) + "\n")

    dump("nodes.jsonl", nodes)
    dump("facts.jsonl", facts)
    for empty in ("aliases.jsonl", "portions.jsonl", "edges.jsonl"):
        dump(empty, [])
    report = {"datasets": {"off": {"source": "off", "foods_in_file": total,
                                   "kept": len(nodes), "rejected": rej}},
              "totals": {"nodes": len(nodes), "facts": len(facts)}}
    with open(os.path.join(a.out, "report.json"), "w", encoding="utf-8") as fh:
        json.dump(report, fh, indent=2)
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
