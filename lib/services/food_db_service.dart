import 'dart:async';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/food_scan_result.dart';
import 'open_food_facts_service.dart';
import 'supabase_service.dart';

/// The shared food table: look a food up before asking the AI, and teach the
/// table what the AI found.
///
/// Everything here is best-effort. A lookup that fails, is offline or finds
/// nothing simply returns null and the caller carries on to the AI exactly as it
/// always did, so this can only make logging faster, never break it.

/// Mirrors `public.food_norm` in the database: lower-case, letters and digits
/// only, and a crude singular so "2 Rotis" and "roti" share a key.
String normalizeFoodName(String t) {
  final cleaned = t.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
  final words = cleaned.split(' ').where((w) => w.isNotEmpty).map((w) {
    // Same rule as the SQL: a trailing "s" goes unless the word is short or
    // ends in "ss".
    if (w.length >= 4 && w.endsWith('s') && !w.endsWith('ss')) {
      return w.substring(0, w.length - 1);
    }
    return w;
  });
  return words.join(' ');
}

/// One row of the shared table.
class SharedFood {
  const SharedFood({
    required this.id,
    required this.name,
    required this.unit,
    required this.kcal100,
    required this.protein100,
    required this.carbs100,
    required this.fat100,
    required this.fiber100,
    this.servingLabel,
    this.servingG,
    this.score = 1,
  });

  final String id;
  final String name;
  final String unit; // 'g' or 'ml'
  final double kcal100;
  final double protein100;
  final double carbs100;
  final double fat100;
  final double fiber100;
  final String? servingLabel;
  final double? servingG;

  /// Trigram similarity to the query that found it; 1 is an exact name or alias.
  final double score;

  factory SharedFood.fromRow(Map<String, dynamic> r) {
    double n(Object? v) => (v as num?)?.toDouble() ?? 0;
    return SharedFood(
      id: r['id'].toString(),
      name: (r['name'] ?? '').toString(),
      unit: (r['unit'] ?? 'g').toString(),
      kcal100: n(r['kcal_100']),
      protein100: n(r['protein_100']),
      carbs100: n(r['carbs_100']),
      fat100: n(r['fat_100']),
      fiber100: n(r['fiber_100']),
      servingLabel: r['serving_label'] as String?,
      servingG: (r['serving_g'] as num?)?.toDouble(),
      score: n(r['score'] ?? 1),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'unit': unit,
        'kcal_100': kcal100,
        'protein_100': protein100,
        'carbs_100': carbs100,
        'fat_100': fat100,
        'fiber_100': fiber100,
        'serving_label': servingLabel,
        'serving_g': servingG,
        'score': score,
      };
}

/// What the table could answer for a typed or spoken meal.
class TextResolution {
  const TextResolution(this.items, this.unknown);

  /// Foods found in the table, already scaled to the amount said.
  final List<FoodItem> items;

  /// Parts the table does not know (or whose amount is unclear).
  final List<ParsedFoodPart> unknown;
}

/// A phrase split into "2", "katori", "dal".
class ParsedFoodPart {
  const ParsedFoodPart(this.name, {this.qty, this.unit, this.raw = ''});

  /// The phrase as the user said it, for passing on to the AI untouched.
  final String raw;
  final String name;
  final double? qty;
  final String? unit;

  @override
  String toString() => 'ParsedFoodPart($qty ${unit ?? ''} $name)';
}

class FoodTextParser {
  const FoodTextParser._();

  static const _words = <String, double>{
    'a': 1,
    'an': 1,
    'one': 1,
    'two': 2,
    'three': 3,
    'four': 4,
    'five': 5,
    'six': 6,
    'seven': 7,
    'eight': 8,
    'nine': 9,
    'ten': 10,
    'half': 0.5,
    'quarter': 0.25,
  };

  /// Units a person actually says, mapped to a canonical name.
  static const _units = <String, String>{
    'g': 'g',
    'gm': 'g',
    'gms': 'g',
    'gram': 'g',
    'grams': 'g',
    'kg': 'kg',
    'ml': 'ml',
    'l': 'l',
    'litre': 'l',
    'litres': 'l',
    'liter': 'l',
    'liters': 'l',
    'cup': 'cup',
    'cups': 'cup',
    'glass': 'glass',
    'glasses': 'glass',
    'katori': 'katori',
    'katoris': 'katori',
    'bowl': 'bowl',
    'bowls': 'bowl',
    'plate': 'plate',
    'plates': 'plate',
    'tbsp': 'tbsp',
    'tsp': 'tsp',
    'spoon': 'tsp',
    'spoons': 'tsp',
    'scoop': 'scoop',
    'scoops': 'scoop',
    'slice': 'slice',
    'slices': 'slice',
    'piece': 'piece',
    'pieces': 'piece',
    'pc': 'piece',
    'pcs': 'piece',
    'handful': 'handful',
  };

  static final _split = RegExp(
      r'\s*(?:,|;|\+|&|\n|\band\b|\bwith\b|\bplus\b)\s*',
      caseSensitive: false);

  static final _filler = RegExp(
      r'^(?:i\s+)?(?:had|ate|eaten|have|having|for\s+(?:breakfast|lunch|dinner)|today|some|about|around|approx|approximately|my|the)\s+',
      caseSensitive: false);

  static List<ParsedFoodPart> parse(String text) {
    final parts = <ParsedFoodPart>[];
    // "... for lunch", "... today" describe the meal, not a food.
    final cleaned = text.toLowerCase().replaceAll(
        RegExp(
            r'\s+(?:for\s+)?(?:breakfast|lunch|dinner|today|tonight|this morning)\b'),
        '');
    for (var chunk in cleaned.split(_split)) {
      chunk = chunk.trim();
      // "had", "for lunch" and friends can stack.
      for (var i = 0; i < 3; i++) {
        chunk = chunk.replaceFirst(_filler, '').trim();
      }
      if (chunk.isEmpty) continue;
      final part = _parseChunk(chunk);
      if (part != null) parts.add(part);
    }
    return parts;
  }

  static ParsedFoodPart? _parseChunk(String chunk) {
    double? qty;
    String rest = chunk;

    // "200g paneer", "2 rotis", "1/2 cup dal", "1.5 katori rice".
    final num = RegExp(r'^(\d+/\d+|\d+(?:\.\d+)?)\s*(.*)$').firstMatch(chunk);
    if (num != null) {
      final raw = num.group(1)!;
      if (raw.contains('/')) {
        final p = raw.split('/');
        qty = (double.tryParse(p[0]) ?? 0) / (double.tryParse(p[1]) ?? 1);
      } else {
        qty = double.tryParse(raw);
      }
      rest = num.group(2)!;
    } else {
      final first = chunk.split(RegExp(r'\s+')).first;
      final w = _words[first];
      if (w != null && chunk.length > first.length) {
        qty = w;
        rest = chunk.substring(first.length).trim();
      }
    }

    String? unit;
    final unitMatch = RegExp(r'^([a-z]+)\b\s*(?:of\s+)?(.*)$').firstMatch(rest);
    if (unitMatch != null) {
      final canon = _units[unitMatch.group(1)!];
      // Only a unit when something follows it ("2 katori dal"), so a food that
      // happens to share a unit's spelling is not swallowed.
      if (canon != null && unitMatch.group(2)!.trim().isNotEmpty) {
        unit = canon;
        rest = unitMatch.group(2)!;
      }
    }
    rest = rest.replaceFirst(RegExp(r'^of\s+'), '').trim();
    if (rest.isEmpty) return null;
    return ParsedFoodPart(rest, qty: qty, unit: unit, raw: chunk);
  }

  /// Grams (or ml) for [part] of [food], or null when the amount is not
  /// something we can say with confidence — the caller then asks the AI.
  static double? amountFor(SharedFood food, ParsedFoodPart part) {
    final qty = part.qty ?? 1;
    final unit = part.unit;
    switch (unit) {
      case 'g':
      case 'ml':
        return qty;
      case 'kg':
      case 'l':
        return qty * 1000;
    }

    final serving = food.servingG;
    final label = food.servingLabel == null
        ? null
        : normalizeFoodName(food.servingLabel!);

    // No unit, or the food's own unit ("2 rotis", "1 katori dal"): its typical
    // serving is the best figure there is.
    if (unit == null || unit == 'piece' || (label != null && label == unit)) {
      return serving == null ? null : qty * serving;
    }

    // A container that is not the food's own: use a typical size.
    const generic = <String, double>{
      'cup': 240,
      'glass': 250,
      'katori': 150,
      'bowl': 250,
      'plate': 300,
      'tbsp': 15,
      'tsp': 5,
      'scoop': 30,
      'slice': 30,
      'handful': 30,
    };
    final g = generic[unit];
    return g == null ? null : qty * g;
  }
}

class FoodDbService {
  const FoodDbService._();

  /// Below this a name is a guess, not a match, and the AI is asked instead.
  static const minScore = 0.62;

  static const _cacheKey = 'shared_food_cache_v1';
  static const _cacheMax = 300;

  // ── Lookup ────────────────────────────────────────────────────────────────

  /// Marks an item whose numbers came from the table, so it is not offered back
  /// to the table as if the AI had found it.
  static const tableNote = 'From the shared food table';

  /// Photo scans name the dish themselves, so a looser match than for typed
  /// text would risk swapping one dish for a similar-sounding one.
  static const refineScore = 0.8;

  static Future<List<SharedFood>> _match(String key, int max) async {
    final rows = await SupabaseService.client
        .rpc('match_foods', params: {'q': key, 'max_rows': max});
    return (rows as List)
        .map((r) => SharedFood.fromRow(Map<String, dynamic>.from(r)))
        .toList();
  }

  static FoodItem _itemFrom(SharedFood food, double grams, List<String> alts) {
    final m = grams / 100;
    return FoodItem(
      name: food.name,
      quantity: grams,
      unit: food.unit,
      caloriesPer100g: food.kcal100,
      calories: (food.kcal100 * m).round(),
      proteinG: food.protein100 * m,
      carbsG: food.carbs100 * m,
      fatG: food.fat100 * m,
      fiberG: food.fiber100 * m,
      confidenceNote: tableNote,
      alternatives: alts,
    );
  }

  /// A result built from a list of items, with totals summed from them.
  static FoodScanResult buildResult(
    List<FoodItem> items, {
    String confidence = 'high',
    String mealType = '',
    String method = 'From the shared food table, using typical serving sizes.',
  }) =>
      FoodScanResult(
        detected: items.isNotEmpty,
        foodItems: items,
        totalCalories: items.fold(0, (s, i) => s + i.calories),
        totalProteinG: items.fold(0.0, (s, i) => s + i.proteinG),
        totalCarbsG: items.fold(0.0, (s, i) => s + i.carbsG),
        totalFatG: items.fold(0.0, (s, i) => s + i.fatG),
        totalFiberG: items.fold(0.0, (s, i) => s + i.fiberG),
        totalSugarG: items.fold(0.0, (s, i) => s + i.sugarG),
        totalSodiumMg: items.fold(0, (s, i) => s + i.sodiumMg),
        confidence: confidence,
        mealType: mealType,
        portionEstimationMethod: method,
      );

  /// Splits a typed or spoken meal into what the table knows and what it does
  /// not, so the AI is only asked about the second part. Null means the text
  /// could not be split at all (or the table was unreachable), and the caller
  /// sends all of it to the AI.
  static Future<TextResolution?> resolveParts(String text) async {
    try {
      final parts = FoodTextParser.parse(text);
      if (parts.isEmpty || parts.length > 8) return null;

      final cache = await _loadCache();
      var cacheDirty = false;
      final items = <FoodItem>[];
      final unknown = <ParsedFoodPart>[];
      final ids = <String>[];

      for (final p in parts) {
        final key = normalizeFoodName(p.name);
        if (key.length < 2) {
          unknown.add(p);
          continue;
        }
        SharedFood? hit = cache[key];
        var alternatives = <String>[];
        if (hit == null) {
          final list = await _match(key, 3);
          if (list.isEmpty || list.first.score < minScore) {
            unknown.add(p);
            continue;
          }
          hit = list.first;
          alternatives = [for (final f in list.skip(1)) f.name];
          cache[key] = hit;
          cacheDirty = true;
        }
        final amount = FoodTextParser.amountFor(hit, p);
        if (amount == null || amount <= 0 || amount > 5000) {
          // The food is known but this amount is not something to guess.
          unknown.add(p);
          continue;
        }
        items.add(_itemFrom(hit, amount, alternatives));
        ids.add(hit.id);
      }

      if (cacheDirty) unawaited(_saveCache(cache));
      if (ids.isNotEmpty) unawaited(bump(ids));
      return TextResolution(items, unknown);
    } catch (_) {
      return null;
    }
  }

  /// Table items followed by the AI's estimate for everything else.
  static FoodScanResult merge(List<FoodItem> fromTable, FoodScanResult ai) =>
      buildResult(
        [...fromTable, ...ai.foodItems],
        confidence: ai.confidence,
        mealType: ai.mealType,
        method: 'Shared food table for some items, AI estimate for the rest.',
      );

  /// Swaps the AI's nutrition figures for the table's wherever the table knows
  /// the same food, keeping the AI's portion estimate. Anything the table does
  /// not know, or knows under a clearly different energy value, stays as the AI
  /// gave it.
  static Future<FoodScanResult> refine(FoodScanResult r) async {
    if (!r.detected || r.foodItems.isEmpty) return r;
    try {
      final cache = await _loadCache();
      var cacheDirty = false;
      var changed = false;
      final ids = <String>[];
      final out = <FoodItem>[];

      for (final i in r.foodItems) {
        final key = normalizeFoodName(i.name);
        if (key.length < 2 ||
            i.quantity <= 0 ||
            (i.unit != 'g' && i.unit != 'ml')) {
          out.add(i);
          continue;
        }
        SharedFood? hit = cache[key];
        if (hit == null || hit.score < refineScore) {
          final list = await _match(key, 1);
          hit = list.isNotEmpty && list.first.score >= refineScore
              ? list.first
              : null;
          if (hit != null) {
            cache[key] = hit;
            cacheDirty = true;
          }
        }
        final ai100 = i.calories * 100 / i.quantity;
        final plausible = ai100 <= 0 ||
            (hit != null &&
                hit.kcal100 >= ai100 * 0.6 &&
                hit.kcal100 <= ai100 * 1.67);
        if (hit == null || hit.unit != i.unit || !plausible) {
          out.add(i);
          continue;
        }
        final m = i.quantity / 100;
        out.add(FoodItem(
          name: i.name,
          quantity: i.quantity,
          unit: i.unit,
          caloriesPer100g: hit.kcal100,
          calories: (hit.kcal100 * m).round(),
          proteinG: hit.protein100 * m,
          carbsG: hit.carbs100 * m,
          fatG: hit.fat100 * m,
          fiberG: hit.fiber100 * m,
          sugarG: i.sugarG,
          sodiumMg: i.sodiumMg,
          cookingMethod: i.cookingMethod,
          confidenceNote: tableNote,
          alternatives: i.alternatives,
        ));
        ids.add(hit.id);
        changed = true;
      }

      if (cacheDirty) unawaited(_saveCache(cache));
      if (!changed) return r;
      unawaited(bump(ids));
      final t = buildResult(out);
      return r.copyWith(
        foodItems: out,
        totalCalories: t.totalCalories,
        totalProteinG: t.totalProteinG,
        totalCarbsG: t.totalCarbsG,
        totalFatG: t.totalFatG,
        totalFiberG: t.totalFiberG,
        calorieCheck: '',
      );
    } catch (_) {
      return r;
    }
  }

  /// Searches the table by name for the Log food search box.
  static Future<List<SharedFood>> search(String query, {int limit = 6}) async {
    try {
      final key = normalizeFoodName(query);
      if (key.length < 2) return const [];
      final rows = await SupabaseService.client
          .rpc('match_foods', params: {'q': key, 'max_rows': limit});
      return (rows as List)
          .map((r) => SharedFood.fromRow(Map<String, dynamic>.from(r)))
          .where((f) => f.score >= 0.35)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  /// The most-logged foods, for one-tap logging with no AI at all.
  static Future<List<SharedFood>> popular({int limit = 12}) async {
    try {
      final rows = await SupabaseService.client
          .rpc('popular_foods', params: {'n': limit});
      return (rows as List)
          .map((r) => SharedFood.fromRow(Map<String, dynamic>.from(r)))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  /// A packaged product the table already knows by barcode.
  static Future<BarcodeProduct?> byBarcode(String code) async {
    try {
      final row = await SupabaseService.client
          .from('foods')
          .select()
          .eq('barcode', code)
          .maybeSingle();
      if (row == null) return null;
      final f = SharedFood.fromRow(Map<String, dynamic>.from(row));
      return BarcodeProduct(
        barcode: code,
        name: f.name,
        kcalPer100: f.kcal100,
        proteinPer100: f.protein100,
        carbsPer100: f.carbs100,
        fatPer100: f.fat100,
        fiberPer100: f.fiber100,
        servingSize: f.servingG,
        isLiquid: f.unit == 'ml',
      );
    } catch (_) {
      return null;
    }
  }

  // ── Learning ──────────────────────────────────────────────────────────────

  /// Counts a log towards a food's popularity.
  static Future<void> bump(List<String> ids) async {
    if (ids.isEmpty) return;
    try {
      await SupabaseService.client.rpc('bump_food_use', params: {'ids': ids});
    } catch (_) {}
  }

  /// Offers what the AI found as a vote. The server only turns votes into a
  /// shared food once several different people agree, so this can be sent
  /// freely.
  static Future<void> contributeFromAi(FoodScanResult result) async {
    if (!result.detected || result.confidence.toLowerCase() == 'low') return;
    for (final i in result.foodItems.take(6)) {
      if (i.quantity <= 0 || i.calories <= 0) continue;
      // Its numbers came from the table; nothing new to teach it.
      if (i.confidenceNote == tableNote) continue;
      if (i.unit != 'g' && i.unit != 'ml') continue;
      final k = 100 / i.quantity;
      await _contribute(
        name: i.name,
        unit: i.unit,
        kcal: i.calories * k,
        protein: i.proteinG * k,
        carbs: i.carbsG * k,
        fat: i.fatG * k,
        fiber: i.fiberG * k,
      );
    }
  }

  /// A product fetched from Open Food Facts, offered for the shared table.
  static Future<void> contributeBarcode(BarcodeProduct p) => _contribute(
        name: p.name,
        unit: p.unit,
        kcal: p.kcalPer100,
        protein: p.proteinPer100,
        carbs: p.carbsPer100,
        fat: p.fatPer100,
        fiber: p.fiberPer100,
        barcode: p.barcode,
      );

  static Future<void> _contribute({
    required String name,
    required String unit,
    required double kcal,
    required double protein,
    required double carbs,
    required double fat,
    required double fiber,
    String? barcode,
  }) async {
    try {
      await SupabaseService.client.rpc('contribute_food', params: {
        'p_name': name,
        'p_unit': unit,
        'p_kcal': double.parse(kcal.toStringAsFixed(1)),
        'p_protein': double.parse(protein.toStringAsFixed(1)),
        'p_carbs': double.parse(carbs.toStringAsFixed(1)),
        'p_fat': double.parse(fat.toStringAsFixed(1)),
        'p_fiber': double.parse(fiber.toStringAsFixed(1)),
        'p_barcode': barcode,
      });
    } catch (_) {
      // Learning is a bonus; never surface a failure from it.
    }
  }

  // ── Local copy ────────────────────────────────────────────────────────────

  static Future<Map<String, SharedFood>> _loadCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cacheKey);
      if (raw == null) return {};
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return {
        for (final e in map.entries)
          e.key: SharedFood.fromRow(Map<String, dynamic>.from(e.value as Map))
      };
    } catch (_) {
      return {};
    }
  }

  static Future<void> _saveCache(Map<String, SharedFood> cache) async {
    try {
      // Oldest entries first out: maps keep insertion order.
      final keys = cache.keys.toList();
      final keep = keys.length > _cacheMax
          ? keys.sublist(keys.length - _cacheMax)
          : keys;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _cacheKey,
        jsonEncode({for (final k in keep) k: cache[k]!.toJson()}),
      );
    } catch (_) {}
  }
}
