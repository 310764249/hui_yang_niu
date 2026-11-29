import 'package:flutter_test/flutter_test.dart';
import 'package:intellectual_breed/app/models/raw_material.dart';
import 'package:intellectual_breed/app/modules/recipe_create/controllers/recipe_create_controller.dart';

RawMaterial rawMaterial({
  required String name,
  required int type,
  required int individualType,
  int category = 2,
}) {
  return RawMaterial.fromJson({
    'id': name,
    'name': name,
    'type': type,
    'category': category,
    'individualType': individualType,
  });
}

void main() {
  test('fattening cow supports legacy and current weight dictionary values',
      () {
    final controller = RecipeCreateController();
    controller.gtzlList.value = [
      {'label': '200kg', 'value': 200},
      {'label': '300kg', 'value': '300'},
      {'label': '480kg', 'value': 480},
    ];

    controller.gtzlSelIndex = 1;
    expect(controller.selectedWeightType, 300);
    expect(controller.dailyGainOptionsForSelectedWeight(), [
      0.0,
      0.6,
      0.8,
      1.0,
      1.2,
      1.4,
    ]);

    controller.gtzlSelIndex = 2;
    expect(controller.dailyGainOptionsForSelectedWeight(), [
      0.0,
      1.0,
      1.2,
      1.4,
      1.6,
      1.8,
    ]);
  });

  test('weight value falls back to the numeric part of its label', () {
    final controller = RecipeCreateController();
    controller.gtzlList.value = [
      {'label': '350kg', 'value': null},
    ];
    controller.gtzlSelIndex = 0;

    expect(controller.selectedWeightType, 350);
    expect(controller.dailyGainOptionsForSelectedWeight(), isNotEmpty);
  });

  test('all additives can be selected before choosing a cow type', () {
    final controller = RecipeCreateController();
    controller.setAdditiveOptions([
      rawMaterial(name: '母牛添加剂', type: 4, individualType: 2),
      rawMaterial(name: '公牛添加剂', type: 4, individualType: 1),
      rawMaterial(name: '育肥精补料', type: 6, individualType: 4, category: 1),
      rawMaterial(name: '预混料', type: 5, individualType: 0),
    ]);

    expect(controller.hasSelectedCowType, isFalse);
    expect(controller.tjjNameList, ['母牛添加剂', '公牛添加剂', '育肥精补料']);
    controller.updateTjjSelectedItems([0, 2]);
    expect(controller.tjjSelectedDisplayNames.value, '母牛添加剂,育肥精补料');
  });

  test('switching cow types preserves selected additives', () {
    final controller = RecipeCreateController();
    controller.setAdditiveOptions([
      rawMaterial(name: '妊娠添加剂', type: 4, individualType: 1),
      rawMaterial(name: '哺乳添加剂', type: 4, individualType: 3),
      rawMaterial(name: '育肥添加剂', type: 4, individualType: 4),
    ]);

    controller.gtlxValue.value = 3;
    controller.updateYhlList();
    controller.updateTjjSelectedItems([1]);

    controller.gtlxValue.value = 4;
    controller.updateYhlList();
    expect(controller.tjjNameList, ['妊娠添加剂', '哺乳添加剂', '育肥添加剂']);
    expect(controller.tjjSelectedIndexList, [1]);
    expect(controller.tjjSelectedDisplayNames.value, '哺乳添加剂');
    expect(controller.tjjSelectedObjList.single['id'], '哺乳添加剂');
  });
}
