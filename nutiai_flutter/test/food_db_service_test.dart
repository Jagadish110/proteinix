import 'package:flutter_test/flutter_test.dart';
import 'package:proteinix/models/food_scan_result.dart';
import 'package:proteinix/services/food_db_service.dart';

SharedFood _food(String name,
        {String unit = 'g', String? label, double? serving}) =>
    SharedFood(
      id: name,
      name: name,
      unit: unit,
      kcal100: 100,
      protein100: 5,
      carbs100: 10,
      fat100: 2,
      fiber100: 1,
      servingLabel: label,
      servingG: serving,
    );

void main() {
  group('normalizeFoodName', () {
    test('lower-cases, strips punctuation and singularises', () {
      expect(normalizeFoodName('2 Rotis, Eggs!'), '2 roti egg');
      expect(normalizeFoodName('Chapati (Roti)'), 'chapati roti');
      expect(normalizeFoodName('Glass'), 'glass');
      expect(normalizeFoodName('  Paneer   Bhurji '), 'paneer bhurji');
    });
  });

  group('FoodTextParser.parse', () {
    test('splits a whole meal into amounts and foods', () {
      final p = FoodTextParser.parse(
          '2 rotis, a katori of paneer bhurji and a glass of buttermilk');
      expect(p.length, 3);
      expect((p[0].qty, p[0].unit, p[0].name), (2.0, null, 'rotis'));
      expect(
          (p[1].qty, p[1].unit, p[1].name), (1.0, 'katori', 'paneer bhurji'));
      expect((p[2].qty, p[2].unit, p[2].name), (1.0, 'glass', 'buttermilk'));
    });

    test('weights, fractions and filler words', () {
      final g = FoodTextParser.parse('200g paneer').single;
      expect((g.qty, g.unit, g.name), (200.0, 'g', 'paneer'));
      final h = FoodTextParser.parse('1/2 cup dal').single;
      expect((h.qty, h.unit, h.name), (0.5, 'cup', 'dal'));
      final f = FoodTextParser.parse('I had dal and rice for lunch');
      expect(f.map((e) => e.name), ['dal', 'rice']);
    });

    test('a food that starts with "a" is not read as a quantity', () {
      final a = FoodTextParser.parse('apple').single;
      expect((a.qty, a.name), (null, 'apple'));
      final d = FoodTextParser.parse('a dosa').single;
      expect((d.qty, d.name), (1.0, 'dosa'));
    });

    test('a unit word with nothing after it stays part of the name', () {
      final p = FoodTextParser.parse('2 glass').single;
      expect(p.name, 'glass');
    });
  });

  group('FoodTextParser.amountFor', () {
    final roti = _food('Roti', label: 'roti', serving: 40);
    final dal = _food('Dal', label: 'katori', serving: 150);
    final chaas = _food('Buttermilk', unit: 'ml', label: 'glass', serving: 250);
    final bare = _food('Mystery');

    test('uses the food\'s own serving for counts and its own unit', () {
      expect(
          FoodTextParser.amountFor(roti, const ParsedFoodPart('roti', qty: 2)),
          80);
      expect(
          FoodTextParser.amountFor(
              dal, const ParsedFoodPart('dal', qty: 1, unit: 'katori')),
          150);
      expect(
          FoodTextParser.amountFor(
              chaas, const ParsedFoodPart('chaas', qty: 1, unit: 'glass')),
          250);
    });

    test('weights are taken as given', () {
      expect(
          FoodTextParser.amountFor(
              dal, const ParsedFoodPart('dal', qty: 200, unit: 'g')),
          200);
      expect(
          FoodTextParser.amountFor(
              chaas, const ParsedFoodPart('chaas', qty: 1, unit: 'l')),
          1000);
    });

    test('another container uses a typical size', () {
      expect(
          FoodTextParser.amountFor(
              dal, const ParsedFoodPart('dal', qty: 1, unit: 'cup')),
          240);
    });

    test('no way to know the amount means ask the AI', () {
      expect(
          FoodTextParser.amountFor(
              bare, const ParsedFoodPart('mystery', qty: 2)),
          isNull);
    });
  });

  group('what is left for the AI', () {
    test('each part keeps the words the user said', () {
      final parts = FoodTextParser.parse('2 roti and 1 bowl of mystery stew');
      expect(parts.map((p) => p.raw), ['2 roti', '1 bowl of mystery stew']);
    });

    test('buildResult sums the items', () {
      final r = FoodDbService.buildResult([
        FoodItem(name: 'a', calories: 100, proteinG: 5, carbsG: 10, fatG: 2),
        FoodItem(name: 'b', calories: 50, proteinG: 1, carbsG: 8, fatG: 1),
      ]);
      expect(r.totalCalories, 150);
      expect(r.totalProteinG, 6);
      expect(r.detected, isTrue);
    });

    test('merge puts the table items before the AI items', () {
      final ai = FoodDbService.buildResult(
          [FoodItem(name: 'ai food', calories: 70)],
          confidence: 'medium');
      final m =
          FoodDbService.merge([FoodItem(name: 'db food', calories: 30)], ai);
      expect(m.foodItems.map((i) => i.name), ['db food', 'ai food']);
      expect(m.totalCalories, 100);
      expect(m.confidence, 'medium');
    });
  });
}
