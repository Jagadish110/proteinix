"""USDA FoodData Central -> food graph.

Reads the SR Legacy and FNDDS (survey) CSV downloads, checks every food's
numbers, and writes clean files plus a quality report. With --load it also
writes them to Supabase.

    python -I usda_import.py --sr <sr_legacy folder> --fndds <survey folder> --out <out folder>
    SUPABASE_DB_URL=... python -I usda_import.py ... --load

USDA FoodData Central is public domain (CC0). Nothing here is ever fetched from
the network; point it at the unzipped CSV folders.
"""
import argparse
import csv
import json
import os
import re
import sys
import uuid
from collections import Counter, defaultdict

NS = uuid.UUID("6f0f1c2e-5b7a-4a52-9a43-1f6c0d9a0001")

# FDC nutrient ids -> our nutrient names (per 100 g).
NUTRIENTS = {
    1008: "kcal", 2047: "kcal_atwater_general", 2048: "kcal_atwater_specific",
    1003: "protein", 1005: "carbs", 1004: "fat", 1079: "fiber", 2000: "sugar",
    1093: "sodium_mg", 1258: "sat_fat", 1051: "water",
}

# FNDDS (survey) food_nutrient rows use the older nutrient numbers instead.
NUTRIENTS_NBR = {
    208: "kcal", 203: "protein", 205: "carbs", 204: "fat", 291: "fiber",
    269: "sugar", 307: "sodium_mg", 606: "sat_fat", 255: "water",
}

# dataset -> (kind of node, method, base confidence, source name)
DATASETS = {
    "sr": ("food", "lab", 0.85, "usda_sr_legacy"),
    "fndds": ("dish", "calculated", 0.80, "usda_fndds"),
}

csv.field_size_limit(1 << 24)


def rows(path):
    with open(path, newline="", encoding="utf-8-sig") as f:
        yield from csv.DictReader(f)


def find_dir(root):
    """The zip unpacks into one nested folder; accept either level."""
    if os.path.exists(os.path.join(root, "food.csv")):
        return root
    for name in os.listdir(root):
        p = os.path.join(root, name)
        if os.path.isdir(p) and os.path.exists(os.path.join(p, "food.csv")):
            return p
    sys.exit(f"food.csv not found under {root}")


def norm(s):
    return re.sub(r"\s+", " ", re.sub(r"[^a-z0-9 ]+", " ", s.lower())).strip()


def num(v):
    try:
        return float(v)
    except (TypeError, ValueError):
        return None


def aliases_for(desc):
    """USDA names read 'Rice, white, cooked'. People say 'cooked white rice'."""
    parts = [p.strip() for p in desc.split(",") if p.strip()]
    out = set()
    if len(parts) > 1:
        out.add(norm(" ".join(parts[1:] + parts[:1])))
        out.add(norm(" ".join(parts)))
    out.discard(norm(desc))
    return out


def portion_label(r, units):
    desc = (r.get("portion_description") or "").strip()
    if desc:
        label = desc
    else:
        amt = num(r.get("amount")) or 1
        unit = units.get(r.get("measure_unit_id"), "")
        if unit in ("undetermined", ""):
            unit = ""
        mod = (r.get("modifier") or "").strip()
        label = " ".join(x for x in [f"{amt:g}", unit, mod] if x)
    return label[:80]


def load_dataset(key, folder):
    kind, method, conf, source = DATASETS[key]
    d = find_dir(folder)
    cats = {}
    if key == "sr":
        cats = {r["id"]: r["description"] for r in rows(os.path.join(d, "food_category.csv"))}
    else:
        cats = {r["wweia_food_category"]: r["wweia_food_category_description"]
                for r in rows(os.path.join(d, "wweia_food_category.csv"))}
    units = {r["id"]: r["name"] for r in rows(os.path.join(d, "measure_unit.csv"))}

    foods = {}
    for r in rows(os.path.join(d, "food.csv")):
        foods[r["fdc_id"]] = {
            "fdc_id": r["fdc_id"], "name": r["description"].strip(),
            "category": cats.get(r["food_category_id"], ""),
            "n": {}, "dp": {}, "portions": [],
        }

    table = NUTRIENTS_NBR if key == "fndds" else NUTRIENTS
    wanted = set(table)
    for r in rows(os.path.join(d, "food_nutrient.csv")):
        try:
            nid = int(r["nutrient_id"])
        except ValueError:
            continue
        if nid not in wanted or r["fdc_id"] not in foods:
            continue
        amt = num(r["amount"])
        if amt is None:
            continue
        f = foods[r["fdc_id"]]
        f["n"][table[nid]] = amt
        f["dp"][table[nid]] = int(num(r["data_points"]) or 0) or None

    for r in rows(os.path.join(d, "food_portion.csv")):
        f = foods.get(r["fdc_id"])
        g = num(r["gram_weight"])
        if f is None or not g or g <= 0:
            continue
        label = portion_label(r, units)
        if not label or "not specified" in label.lower():
            continue
        f["portions"].append((int(num(r["seq_num"]) or 99), label, g))
    return kind, method, conf, source, foods


def check(f):
    """Return None if the food passes, else the reason it was rejected."""
    n = f["n"]
    kcal = n.get("kcal")
    if kcal is None:
        kcal = n.get("kcal_atwater_specific", n.get("kcal_atwater_general"))
    f["kcal"] = kcal
    for k in ("protein", "carbs", "fat"):
        if k not in n:
            return f"missing_{k}"
    if kcal is None:
        return "missing_kcal"
    p, c, fat = n["protein"], n["carbs"], n["fat"]
    if kcal > 950:
        return "kcal_over_950"
    if p + c + fat > 105:
        return "macros_over_100g"
    expected = 4 * p + 4 * c + 9 * fat
    if abs(kcal - expected) > 0.30 * max(kcal, 20) + 15:
        return "energy_mismatch"
    if len(f["name"]) < 2:
        return "bad_name"
    return None


def build(args):
    out = args.out
    os.makedirs(out, exist_ok=True)
    nodes, facts, aliases, portions, edges = [], [], [], [], []
    cat_nodes = {}
    report = {"datasets": {}, "rejected_examples": defaultdict(list)}

    for key, folder in (("sr", args.sr), ("fndds", args.fndds)):
        if not folder:
            continue
        kind, method, conf, source, foods = load_dataset(key, folder)
        rej = Counter()
        kept = 0
        seen_names = Counter()
        for f in foods.values():
            why = check(f)
            if why:
                rej[why] += 1
                ex = report["rejected_examples"][f"{key}:{why}"]
                if len(ex) < 5:
                    ex.append({"fdc_id": f["fdc_id"], "name": f["name"],
                               "kcal": f["kcal"], "p": f["n"].get("protein"),
                               "c": f["n"].get("carbs"), "f": f["n"].get("fat")})
                continue
            kept += 1
            nid = str(uuid.uuid5(NS, f"fdc:{f['fdc_id']}"))
            seen_names[norm(f["name"])] += 1
            nodes.append({"id": nid, "kind": kind, "name": f["name"][:300],
                          "fdc_id": f["fdc_id"]})
            for a in aliases_for(f["name"]):
                if a:
                    aliases.append({"node_id": nid, "alias": a, "source": source})
            for nut, val in f["n"].items():
                if nut.startswith("kcal_atwater"):
                    continue
                facts.append({"node_id": nid, "nutrient": nut, "per100": round(val, 3),
                              "method": method, "source": source,
                              "source_ref": f["fdc_id"], "n": f["dp"].get(nut),
                              "confidence": conf})
            if "kcal" not in f["n"]:
                facts.append({"node_id": nid, "nutrient": "kcal",
                              "per100": round(f["kcal"], 3), "method": "calculated",
                              "source": source, "source_ref": f["fdc_id"], "n": None,
                              "confidence": conf - 0.1})
            seen = set()
            for seq, label, g in sorted(f["portions"])[:12]:
                if label.lower() in seen:
                    continue
                seen.add(label.lower())
                portions.append({"node_id": nid, "label": label, "grams": round(g, 2),
                                 "seq": seq, "source": source})
            if f["category"]:
                cid = str(uuid.uuid5(NS, f"cat:{norm(f['category'])}"))
                cat_nodes[cid] = f["category"]
                edges.append({"src": nid, "dst": cid, "rel": "is_a",
                              "source": source, "confidence": 0.9})
        report["datasets"][key] = {
            "source": source, "foods_in_file": len(foods), "kept": kept,
            "rejected": dict(rej),
            "duplicate_names": sum(1 for v in seen_names.values() if v > 1),
        }

    for cid, name in cat_nodes.items():
        nodes.append({"id": cid, "kind": "category", "name": name[:300], "fdc_id": None})

    def dump(name, items):
        with open(os.path.join(out, name), "w", encoding="utf-8") as fh:
            for it in items:
                fh.write(json.dumps(it, ensure_ascii=False) + "\n")

    dump("nodes.jsonl", nodes)
    dump("aliases.jsonl", aliases)
    dump("facts.jsonl", facts)
    dump("portions.jsonl", portions)
    dump("edges.jsonl", edges)

    cov = Counter(f["nutrient"] for f in facts)
    report["totals"] = {"nodes": len(nodes), "categories": len(cat_nodes),
                        "aliases": len(aliases), "facts": len(facts),
                        "portions": len(portions), "edges": len(edges),
                        "fact_coverage": dict(cov)}
    report["rejected_examples"] = dict(report["rejected_examples"])
    with open(os.path.join(out, "report.json"), "w", encoding="utf-8") as fh:
        json.dump(report, fh, indent=2, ensure_ascii=False)
    print(json.dumps({"datasets": report["datasets"], "totals": report["totals"]}, indent=2))
    return report


def read(out, name):
    with open(os.path.join(out, name), encoding="utf-8") as fh:
        for line in fh:
            yield json.loads(line)


def load(out, datasets):
    url = os.environ.get("SUPABASE_DB_URL")
    if not url:
        # Or a private file next to this script: SUPABASE_DB_URL=postgresql://...
        env_file = os.path.join(os.path.dirname(os.path.abspath(__file__)), ".env.local")
        if os.path.exists(env_file):
            for line in open(env_file, encoding="utf-8"):
                if line.strip().startswith("SUPABASE_DB_URL="):
                    url = line.split("=", 1)[1].strip().strip('"').strip("'")
    if not url:
        sys.exit("No database connection. Set SUPABASE_DB_URL or put it in "
                 "tools/food_graph/.env.local (see README).")
    import psycopg  # imported late so a dry run needs only the standard library

    with psycopg.connect(url, autocommit=False) as conn, conn.cursor() as cur:
        cur.executemany(
            "insert into public.food_nodes (id, kind, name, name_norm, barcode, external) "
            "values (%s, %s, %s, public.food_norm(%s), %s, %s::jsonb) "
            "on conflict (id) do update set name = excluded.name, kind = excluded.kind",
            [(n["id"], n["kind"], n["name"], n["name"], n.get("barcode"),
              json.dumps({"fdc_id": n["fdc_id"]} if n["fdc_id"] else {}))
             for n in read(out, "nodes.jsonl")])
        cur.executemany(
            "insert into public.food_aliases (node_id, alias_norm, source) values (%s, %s, %s) "
            "on conflict do nothing",
            [(a["node_id"], a["alias"], a["source"]) for a in read(out, "aliases.jsonl")])
        cur.executemany(
            "insert into public.food_facts (node_id, nutrient, per100, method, source, "
            "source_ref, n_samples, confidence) values (%s,%s,%s,%s,%s,%s,%s,%s) "
            "on conflict (node_id, nutrient, source, source_ref) do update "
            "set per100 = excluded.per100, confidence = excluded.confidence",
            [(x["node_id"], x["nutrient"], x["per100"], x["method"], x["source"],
              x["source_ref"], x["n"], x["confidence"]) for x in read(out, "facts.jsonl")])
        cur.executemany(
            "insert into public.food_portions (node_id, label, grams, seq, source) "
            "values (%s,%s,%s,%s,%s) on conflict (node_id, label, source) do update "
            "set grams = excluded.grams",
            [(p["node_id"], p["label"], p["grams"], p["seq"], p["source"])
             for p in read(out, "portions.jsonl")])
        cur.executemany(
            "insert into public.food_edges (src, dst, rel, source, confidence) "
            "values (%s,%s,%s,%s,%s) on conflict do nothing",
            [(e["src"], e["dst"], e["rel"], e["source"], e["confidence"])
             for e in read(out, "edges.jsonl")])
        for name, d in datasets.items():
            cur.execute("insert into public.food_imports (source, version, nodes, facts) "
                        "values (%s, %s, %s, 0)", (d["source"], name, d["kept"]))
        conn.commit()
    print("loaded")


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--sr")
    ap.add_argument("--fndds")
    ap.add_argument("--out", required=True)
    ap.add_argument("--load", action="store_true")
    ap.add_argument("--load-only", action="store_true",
                    help="load files already in --out (e.g. from off_import.py)")
    a = ap.parse_args()
    if a.load_only:
        with open(os.path.join(a.out, "report.json"), encoding="utf-8") as fh:
            load(a.out, json.load(fh)["datasets"])
        sys.exit(0)
    rep = build(a)
    if a.load:
        load(a.out, rep["datasets"])
