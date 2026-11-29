///
class FormulaGapModel {
  final String name;
  final double baseValue;
  final double value;
  final double gapPercent;
  final String rawMaterialName;
  final double? suggestAddWeight;
  final int alertLevel;
  final String remark;

  const FormulaGapModel({
    required this.name,
    required this.baseValue,
    required this.value,
    required this.gapPercent,
    required this.rawMaterialName,
    this.suggestAddWeight,
    required this.alertLevel,
    required this.remark,
  });

  factory FormulaGapModel.fromJson(Map<String, dynamic> json) {
    final rawGapValue = '${json['gapPercent'] ?? 0}'.trim();
    final hasPercentSuffix = rawGapValue.endsWith('%');
    final rawGap = double.tryParse(rawGapValue.replaceAll('%', '')) ?? 0;
    final baseValue = double.tryParse('${json['baseValue'] ?? 0}') ?? 0;
    final value = double.tryParse('${json['value'] ?? 0}') ?? 0;
    // The contract uses a 0..1 ratio, but older environments returned 25.6
    // for 25.6%. Normalize that legacy response at the boundary.
    var gapPercent = hasPercentSuffix || (rawGap > 1 && rawGap <= 100)
        ? rawGap / 100
        : rawGap;
    if (gapPercent <= 0 && baseValue > 0 && value < baseValue) {
      gapPercent = ((baseValue - value) / baseValue).clamp(0.0, 1.0);
    }
    return FormulaGapModel(
      name: json['name']?.toString() ?? '',
      baseValue: baseValue,
      value: value,
      gapPercent: gapPercent,
      // Recommendations are calculated by the server from the selected
      // ingredients and their prices. Do not infer one locally: it could
      // recommend an ingredient that is already selected.
      rawMaterialName: _recommendationName(json),
      suggestAddWeight: _nullableDouble(json['suggestAddWeight']),
      alertLevel: int.tryParse('${json['alertLevel'] ?? 0}') ?? 0,
      remark: json['remark']?.toString() ?? '',
    );
  }

  static double? _nullableDouble(dynamic value) {
    if (value == null || value.toString().trim().isEmpty) return null;
    return double.tryParse(value.toString());
  }

  static String _recommendationName(Map<String, dynamic> json) {
    const keys = [
      'rawMaterialName',
      'recommendedRawMaterialName',
      'recommendedMaterialName',
      'suggestedRawMaterialName',
    ];
    for (final key in keys) {
      final value = json[key];
      if (value is Map) {
        final name = value['name']?.toString().trim() ?? '';
        if (name.isNotEmpty) return name;
      } else {
        final name = value?.toString().trim() ?? '';
        if (name.isNotEmpty) return name;
      }
    }
    return '';
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'baseValue': baseValue,
        'value': value,
        'gapPercent': gapPercent,
        'rawMaterialName': rawMaterialName,
        if (suggestAddWeight != null) 'suggestAddWeight': suggestAddWeight,
        'alertLevel': alertLevel,
        'remark': remark,
      };

  /// The ratio is the source of truth. Exactly 20% is still an orange warning.
  int get warningLevel {
    if (gapPercent > 0.2) return 2;
    if (gapPercent > 0.1) return 1;
    if (gapPercent <= 0 && alertLevel >= 1 && alertLevel <= 2) {
      return alertLevel;
    }
    return 0;
  }

  bool get hasWarning => warningLevel > 0;
  bool get hasRedWarning => warningLevel >= 2;
  String get displayGapPercent {
    final percent = gapPercent * 100;
    final rounded = percent.toStringAsFixed(1);
    return '${rounded.endsWith('.0') ? rounded.substring(0, rounded.length - 2) : rounded}%';
  }

  String get _recommendedRawMaterialName {
    return rawMaterialName.endsWith('原料')
        ? rawMaterialName
        : '$rawMaterialName原料';
  }

  String get deficitMessage => '$name营养成分缺失，缺口为$displayGapPercent';

  String get recommendationMessage {
    if (rawMaterialName.isEmpty) return '';
    final suggestedWeight = suggestAddWeight;
    final weightMessage = suggestedWeight == null || suggestedWeight <= 0
        ? ''
        : ' ${suggestedWeight.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '')}kg/d';
    return '，建议增加$_recommendedRawMaterialName$weightMessage';
  }

  String get warningMessage => '$deficitMessage$recommendationMessage';
}

class FormulaModel {
  int? formulaType;
  late final String? id; //ID
  late final String? nutritionId; //营养标准ID
  late final String? name; //名称
  late final int? individualCate; //品种 西门塔尔、秦川牛
  late final int?
      individualType; //配方目标 1：妊娠母牛配方；2：哺乳母牛配方；3：犊牛配方；4：育肥牛配方；5：公牛配方；
  late final int? weightType; //个体重量
  late final int? calvingMonths; //产犊后月数
  late final int? gestationMonths; //妊娠月数
  late int? cowCount; //牛只存栏
  late final double? dailyGainWeight; //日增重
  late final double? milkProduction; //泌乳量
  late final int? milkGrade; //泌乳等级
  late final double? baseDM; //基准干物质(%鲜样)
  late final double? dm; //干物质(%鲜样)R
  late final double? baseAsh; //基准灰分(%DM)
  late final double? ash; //灰分(%DM)
  late final double? baseStarch; //基准淀粉(%DM)
  late final double? starch; //淀粉(%DM)
  late final double? baseFat; //基准脂肪(%DM)
  late final double? fat; //脂肪(%DM)
  late final double? baseFibre; //基准粗纤维(%DM)
  late final double? fibre; //粗纤维(%DM)
  late final double? baseNDF; //基准中性洗涤纤维(%DM)
  late final double? ndf; //中性洗涤纤维(%DM)
  late final double? baseADF; //基准酸性洗涤纤维(%DM)
  late final double? adf; //酸性洗涤纤维(%DM)
  late final double? baseCP; //基准粗蛋白(%DM)
  late final double? cp; //粗蛋白(%DM)
  late final double? baseDE; //基准消化能
  late final double? rdp; //粗蛋白(%DM)
  late final double? baseRDP; //基准消化能
  late final double? rup; //基准消化能
  late final double? baseRUP;
  late final double? me;
  late final double? baseME;
  late final double? mLys;
  late final double? baseMLys;
  late final double? mMet;
  late final double? baseMMet;
  late final double? de; //消化能
  late final double? baseMJ; //基准综合净能
  late final double? mj; //综合净能
  late final double? baseRND; //基准肉牛能量单位
  late final double? rnd; //肉牛能量单位
  late final double? baseCa; //基准钙(%DM)
  late final double? ca; //钙(%DM)
  late final double? baseP; //基准磷(%DM)
  late final double? p; //磷(%DM)
  late final double? baseNEm; //基准维持净能(Kcal/d)
  late final double? nEm; //维持净能(Kcal/d)
  late final double? baseNEg; //基准生长净能(Kcal/d)
  late final double? nEg; //生长净能(Kcal/d)
  late final double? baseMP; //基准代谢蛋白(g/d)
  late final double? mp; //代谢蛋白(g/d)
  late final double? weight; //重量
  late final double? price;
  late final bool? enable; //是否启用
  late final String? date; //发明时间
  late final String? description; //描述
  late final String? taboo; //禁忌事项
  late final String? executor; //制作人
  late final int?
      status; //状态 1：有效；2-营养标准更新；3-原料营养成分更新；3-营养标准删除；4-原料删除；5-配方更新；6-配方删除
  late final String? remark; //备注
  late final String? tenantId; //租户
  late final String? created; //创建时间
  late final String? createdBy; //创建人
  late final String? modified; //修改时间
  late final String? modifiedBy; //修改人
  late final String? rowVersion; //行版本
  late final double? baseRoughagesPercent; //行版本
  late final double? roughagesPercent; //行版本
  // 创建配方跳转参数, 考虑到列表进详情的用处, 这里去掉了late final
  List<FormulaItemModel>? roughages; //粗饲料集
  List<FormulaItemModel>? energyFeed; //能量饲料集
  List<FormulaItemModel>? proteinFeed; //蛋白饲料集
  List<FormulaItemModel>? additives; //添加剂集
  List<FormulaItemModel>? premix; //预混料集
  List<FormulaGapModel>? gaps;

  FormulaModel({
    required this.id,
    required this.nutritionId,
    this.name,
    this.roughagesPercent,
    this.baseRoughagesPercent,
    required this.individualCate,
    required this.individualType,
    required this.weightType,
    required this.calvingMonths,
    required this.gestationMonths,
    required this.dailyGainWeight,
    required this.milkProduction,
    required this.milkGrade,
    required this.baseDM,
    required this.dm,
    required this.cowCount,
    required this.baseAsh,
    required this.ash,
    required this.baseStarch,
    required this.starch,
    required this.baseFat,
    required this.fat,
    required this.baseFibre,
    required this.fibre,
    required this.baseNDF,
    required this.ndf,
    required this.baseADF,
    required this.adf,
    required this.baseCP,
    required this.cp,
    required this.baseDE,
    required this.de,
    required this.baseMJ,
    required this.mj,
    required this.baseRND,
    required this.rnd,
    required this.baseCa,
    required this.ca,
    required this.baseP,
    required this.p,
    required this.baseNEm,
    required this.nEm,
    required this.baseNEg,
    required this.nEg,
    required this.baseMP,
    required this.rdp,
    required this.baseRDP,
    required this.rup,
    required this.baseRUP,
    required this.me,
    required this.baseME,
    required this.mLys,
    required this.baseMLys,
    required this.mMet,
    required this.baseMMet,
    required this.mp,
    required this.weight,
    required this.price,
    required this.enable,
    required this.date,
    this.description,
    this.taboo,
    this.executor,
    required this.status,
    this.remark,
    required this.tenantId,
    required this.created,
    this.createdBy,
    this.modified,
    this.modifiedBy,
    required this.rowVersion,
    this.roughages,
    this.energyFeed,
    this.proteinFeed,
    this.additives,
    this.premix,
    this.formulaType,
    this.gaps,
  });

  // 是否验证配方
  bool isVerified() => formulaType == 1;

  FormulaModel.fromJson(Map<String, dynamic> json) {
    id = json['id'];
    formulaType = json['formulaType'];
    nutritionId = json['nutritionId'];
    name = json['name'];
    cowCount = json['cowCount'];
    individualCate = json['individualCate'];
    individualType = json['individualType'];
    weightType = json['weightType'];
    calvingMonths = json['calvingMonths'];
    gestationMonths = json['gestationMonths'];
    roughagesPercent = double.parse((json['roughagesPercent'] ?? 0).toString());
    baseRoughagesPercent = double.parse(
      (json['baseRoughagesPercent'] ?? 0).toString(),
    );
    dailyGainWeight = double.parse((json['dailyGainWeight'] ?? 0).toString());
    milkProduction = double.parse((json['milkProduction'] ?? 0).toString());
    milkGrade = json['milkGrade'];
    baseDM = double.parse((json['baseDM'] ?? 0).toString());
    dm = double.parse((json['dm'] ?? 0).toString());
    baseAsh = double.parse((json['baseAsh'] ?? 0).toString());
    ash = double.parse((json['ash'] ?? 0).toString());
    baseStarch = double.parse((json['baseStarch'] ?? 0).toString());
    starch = double.parse((json['starch'] ?? 0).toString());
    baseFat = double.parse((json['baseFat'] ?? 0).toString());
    fat = double.parse((json['fat'] ?? 0).toString());
    baseFibre = double.parse((json['baseFibre'] ?? 0).toString());
    fibre = double.parse((json['fibre'] ?? 0).toString());
    baseNDF = double.parse((json['baseNDF'] ?? 0).toString());
    ndf = double.parse((json['ndf'] ?? 0).toString());
    baseADF = double.parse((json['baseADF'] ?? 0).toString());
    adf = double.parse((json['adf'] ?? 0).toString());
    baseCP = double.parse((json['baseCP'] ?? 0).toString());
    cp = double.parse((json['cp'] ?? 0).toString());
    baseDE = double.parse((json['baseDE'] ?? 0).toString());
    de = double.parse((json['de'] ?? 0).toString());
    baseMJ = double.parse((json['baseMJ'] ?? 0).toString());
    mj = double.parse((json['mj'] ?? 0).toString());
    baseRND = double.parse((json['baseRND'] ?? 0).toString());
    rnd = double.parse((json['rnd'] ?? 0).toString());
    baseCa = double.parse((json['baseCa'] ?? 0).toString());
    ca = double.parse((json['ca'] ?? 0).toString());
    baseP = double.parse((json['baseP'] ?? 0).toString());
    p = double.parse((json['p'] ?? 0).toString());
    baseNEm = double.parse((json['baseNEm'] ?? 0).toString());
    rdp = double.parse((json['rdp'] ?? 0).toString());
    baseRDP = double.parse((json['baseRDP'] ?? 0).toString());
    baseRUP = double.parse((json['baseRUP'] ?? 0).toString());
    rup = double.parse((json['rup'] ?? 0).toString());
    baseME = double.parse((json['baseME'] ?? 0).toString());
    me = double.parse((json['me'] ?? 0).toString());
    baseMLys = double.parse((json['baseMLys'] ?? 0).toString());
    mLys = double.parse((json['mLys'] ?? 0).toString());
    baseMMet = double.parse((json['baseMMet'] ?? 0).toString());
    mMet = double.parse((json['mMet'] ?? 0).toString());
    nEm = double.parse((json['nEm'] ?? 0).toString());
    baseNEg = double.parse((json['baseNEg'] ?? 0).toString());
    nEg = double.parse((json['nEg'] ?? 0).toString());
    baseMP = double.parse((json['baseMP'] ?? 0).toString());
    mp = double.parse((json['mp'] ?? 0).toString());
    weight = double.parse((json['weight'] ?? 0).toString());
    price = double.parse((json['price'] ?? 0).toString());
    enable = json['enable'];
    date = json['date'];
    description = json['description'];
    taboo = json['taboo'];
    executor = json['executor'];
    status = json['status'];
    remark = json['remark'];
    tenantId = json['tenantId'];
    created = json['created'];
    createdBy = json['createdBy'];
    modified = json['modified'];
    modifiedBy = json['modifiedBy'];
    rowVersion = json['rowVersion'];
    if (json['roughages'] != null) {
      roughages = <FormulaItemModel>[];
      json['roughages'].forEach((v) {
        roughages!.add(FormulaItemModel.fromJson(v));
      });
    }
    if (json['energyFeed'] != null) {
      energyFeed = <FormulaItemModel>[];
      json['energyFeed'].forEach((v) {
        energyFeed!.add(FormulaItemModel.fromJson(v));
      });
    }
    if (json['proteinFeed'] != null) {
      proteinFeed = <FormulaItemModel>[];
      json['proteinFeed'].forEach((v) {
        proteinFeed!.add(FormulaItemModel.fromJson(v));
      });
    }
    if (json['additives'] != null) {
      additives = <FormulaItemModel>[];
      json['additives'].forEach((v) {
        additives!.add(FormulaItemModel.fromJson(v));
      });
    }
    if (json['premix'] != null) {
      premix = <FormulaItemModel>[];
      json['premix'].forEach((v) {
        premix!.add(FormulaItemModel.fromJson(v));
      });
    }
    if (json['gaps'] is List) {
      gaps = (json['gaps'] as List)
          .whereType<Map>()
          .map(
            (v) => FormulaGapModel.fromJson(Map<String, dynamic>.from(v)),
          )
          .toList();
    }
    if (gaps == null || gaps!.isEmpty) {
      gaps = _deriveNutritionGaps();
    }
  }

  List<FormulaGapModel> _deriveNutritionGaps() {
    final nutrients = <(String, double?, double?)>[
      ('干物质', baseDM, dm),
      ('粗料比', baseRoughagesPercent, roughagesPercent),
      ('粗蛋白', baseCP, cp),
      ('瘤胃降解蛋白', baseRDP, rdp),
      ('瘤胃非降解蛋白', baseRUP, rup),
      ('代谢蛋白', baseMP, mp),
      ('代谢赖氨酸', baseMLys, mLys),
      ('代谢蛋氨酸', baseMMet, mMet),
      ('代谢能', baseME, me),
      ('维持净能', baseNEm, nEm),
      ('增重净能', baseNEg, nEg),
      ('钙', baseCa, ca),
      ('磷', baseP, p),
    ];
    return nutrients
        .where((item) => (item.$2 ?? 0) > 0 && (item.$3 ?? 0) < (item.$2 ?? 0))
        .map((item) {
          final base = item.$2!;
          final actual = item.$3!;
          final ratio = ((base - actual) / base).clamp(0.0, 1.0);
          return FormulaGapModel(
            name: item.$1,
            baseValue: base,
            value: actual,
            gapPercent: ratio,
            rawMaterialName: '',
            alertLevel: ratio > 0.2 ? 2 : (ratio > 0.1 ? 1 : 0),
            remark: '',
          );
        })
        .where((gap) => gap.hasWarning)
        .toList();
  }

  static String _normalizeNutritionName(String value) => value
        .replaceAll(RegExp(r'[(（][^)）]*[)）]'), '')
        .replaceAll(RegExp(r'\s+'), '')
        .toLowerCase();

  static const _nutritionAliases = <String, List<String>>{
      '干物质采食量': ['干物质', 'dmi'],
      '粗料比': ['粗料比'],
      '粗蛋白需要量': ['粗蛋白', 'cp'],
      '瘤胃降解蛋白': ['rdp'],
      '瘤胃非降解蛋白': ['rup'],
      '代谢蛋白': ['mp'],
      '代谢赖氨酸': ['lys'],
      '代谢蛋氨酸': ['met'],
      '代谢能': ['me'],
      '维持净能': ['nem'],
      '增重净能': ['生长净能', 'neg'],
      '钙': ['ca'],
      '磷': ['p'],
  };

  static String _nutritionKey(String name) {
    final normalized = _normalizeNutritionName(name);
    for (final entry in _nutritionAliases.entries) {
      if (entry.value.contains(normalized)) return entry.key;
    }
    return normalized;
  }

  FormulaModel withVerification(Map<String, dynamic> response) {
    final previous = toJson()..remove('gaps');
    final verified = FormulaModel.fromJson({...previous, ...response});
    verified.cowCount = cowCount ?? verified.cowCount;
    verified.formulaType = formulaType ?? verified.formulaType;

    final previousRecommendations = {
      for (final gap in gaps ?? const <FormulaGapModel>[])
        if (gap.rawMaterialName.isNotEmpty && gap.name.trim().isNotEmpty)
          _nutritionKey(gap.name): gap,
    };
    verified.gaps = verified.gaps?.map((gap) {
      final previousGap = previousRecommendations[_nutritionKey(gap.name)];
      if (gap.rawMaterialName.isNotEmpty || previousGap == null) return gap;

      return FormulaGapModel(
        name: gap.name,
        baseValue: gap.baseValue,
        value: gap.value,
        gapPercent: gap.gapPercent,
        rawMaterialName: previousGap.rawMaterialName,
        suggestAddWeight: gap.suggestAddWeight ??
            (gap.baseValue == previousGap.baseValue &&
                    gap.value == previousGap.value &&
                    gap.gapPercent == previousGap.gapPercent
                ? previousGap.suggestAddWeight
                : null),
        alertLevel: gap.alertLevel,
        remark: gap.remark,
      );
    }).toList();
    return verified;
  }

  FormulaGapModel? gapFor(String nutritionName) {
    final name = _normalizeNutritionName(nutritionName);
    final names = <String>[name, ...?_nutritionAliases[name]];
    for (final gap in gaps ?? const <FormulaGapModel>[]) {
      if (!gap.hasWarning) continue;
      final gapName = _normalizeNutritionName(gap.name);
      if (gapName.isEmpty) continue;
      final matched = names.any(
        (item) => item.contains(gapName) || gapName.contains(item),
      );
      if (matched) return gap;
    }
    return null;
  }

  List<FormulaGapModel> get warningGaps => (gaps ?? const <FormulaGapModel>[])
      .where((gap) => gap.hasWarning)
      .toList();

  bool get hasNutritionWarning => warningGaps.isNotEmpty;

  bool get hasRedNutritionWarning =>
      warningGaps.any((gap) => gap.hasRedWarning);

  Map<String, dynamic> toJson() {
    final data = <String, dynamic>{};
    data['id'] = id;
    data['formulaType'] = formulaType;
    data['nutritionId'] = nutritionId;
    if (gaps != null) data['gaps'] = gaps!.map((v) => v.toJson()).toList();
    data['name'] = name;
    data['cowCount'] = cowCount;
    data['individualCate'] = individualCate;
    data['individualType'] = individualType;
    data['weightType'] = weightType;
    data['calvingMonths'] = calvingMonths;
    data['gestationMonths'] = gestationMonths;
    data['dailyGainWeight'] = dailyGainWeight;
    data['milkProduction'] = milkProduction;
    data['milkGrade'] = milkGrade;
    data['baseDM'] = baseDM;
    data['dm'] = dm;
    data['baseAsh'] = baseAsh;
    data['ash'] = ash;
    data['baseStarch'] = baseStarch;
    data['starch'] = starch;
    data['baseFat'] = baseFat;
    data['fat'] = fat;
    data['baseFibre'] = baseFibre;
    data['fibre'] = fibre;
    data['baseNDF'] = baseNDF;
    data['ndf'] = ndf;
    data['baseADF'] = baseADF;
    data['adf'] = adf;
    data['baseCP'] = baseCP;
    data['cp'] = cp;
    data['baseRDP'] = baseRDP;
    data['rdp'] = rdp;
    data['baseRUP'] = baseRUP;
    data['rup'] = rup;
    data['baseME'] = baseME;
    data['me'] = me;
    data['baseMLys'] = baseMLys;
    data['mLys'] = mLys;
    data['baseMMet'] = baseMMet;
    data['mMet'] = mMet;
    data['baseDE'] = baseDE;
    data['de'] = de;
    data['baseMJ'] = baseMJ;
    data['mj'] = mj;
    data['baseRND'] = baseRND;
    data['rnd'] = rnd;
    data['baseCa'] = baseCa;
    data['ca'] = ca;
    data['baseP'] = baseP;
    data['p'] = p;
    data['baseNEm'] = baseNEm;
    data['nEm'] = nEm;
    data['baseNEg'] = baseNEg;
    data['nEg'] = nEg;
    data['baseMP'] = baseMP;
    data['mp'] = mp;
    data['baseRoughagesPercent'] = baseRoughagesPercent;
    data['roughagesPercent'] = roughagesPercent;
    data['weight'] = weight;
    data['price'] = price;
    data['enable'] = enable;
    data['date'] = date;
    data['description'] = description;
    data['taboo'] = taboo;
    data['executor'] = executor;
    data['status'] = status;
    data['remark'] = remark;
    data['tenantId'] = tenantId;
    data['created'] = created;
    data['createdBy'] = createdBy;
    data['modified'] = modified;
    data['modifiedBy'] = modifiedBy;
    data['rowVersion'] = rowVersion;
    if (roughages != null) {
      data['roughages'] = roughages!.map((e) => e.toJson()).toList();
    } else {
      data['roughages'] = null;
    }
    if (energyFeed != null) {
      data['energyFeed'] = energyFeed!.map((e) => e.toJson()).toList();
    } else {
      data['energyFeed'] = null;
    }
    if (proteinFeed != null) {
      data['proteinFeed'] = proteinFeed!.map((e) => e.toJson()).toList();
    } else {
      data['proteinFeed'] = null;
    }
    if (additives != null) {
      data['additives'] = additives!.map((e) => e.toJson()).toList();
    } else {
      data['additives'] = null;
    }
    if (premix != null) {
      data['premix'] = premix!.map((e) => e.toJson()).toList();
    } else {
      data['premix'] = null;
    }
    return data;
  }
}

//配方原料项目
class FormulaItemModel {
  late final String? formulaId; //配方ID
  late final String id; //原料ID
  late final double? demand; //干物质需要量重量(kg)
  late final double? weight; //毛重重量(kg)
  late final int type; //原料类型 0: 未知；1: 粗饲料; 2: 能量饲料；3：蛋白饲料；4：添加剂；5：预混料；6：精补料；
  late final String? name; //原料名称
  late final int code; //原料编号
  late final double? dm; //原料干物质(%鲜样)
  late final double? ash; //原料灰分(%DM)
  late final double? starch; //原料淀粉(%DM)
  late final double? fat; //原料脂肪(%DM)
  late final double? fibre; //原料粗纤维(%DM)
  late final double? ndf; //原料中性洗涤纤维(%DM)
  late final double? adf; //原料酸性洗涤纤维(%DM)
  late final double? cp; //原料粗蛋白(%DM)
  late final double? de; //原料消化能
  late final double? mj; //原料综合净能
  late final double? rnd; //原料肉牛能量单位
  late final double? ca; //原料钙(%DM)
  late final double? p; //原料磷(%DM)

  late final double? nEm;
  late final double? nEg;
  late final double? mp;
  late final double? price;
  late final int? variable;
  late final int? correlation;
  late final double? referenceValues;
  late final String? ruleCode;
  late final String? ruleRemark;

  late final String? remark; //原料备注

  FormulaItemModel({
    this.formulaId,
    required this.id,
    required this.demand,
    required this.weight,
    required this.type,
    this.name,
    required this.code,
    required this.dm,
    required this.ash,
    required this.starch,
    required this.fat,
    required this.fibre,
    required this.ndf,
    required this.adf,
    required this.cp,
    required this.de,
    required this.mj,
    required this.rnd,
    required this.ca,
    required this.p,
    required this.nEm,
    required this.nEg,
    required this.mp,
    required this.price,
    required this.variable,
    required this.correlation,
    required this.referenceValues,
    required this.ruleCode,
    required this.ruleRemark,
    this.remark,
  });
  FormulaItemModel.fromJson(Map<String, dynamic> json) {
    formulaId = json['formulaId'];
    id = json['id'];
    demand = double.parse((json['demand'] ?? 0).toString());
    weight = double.parse((json['weight'] ?? 0).toString());
    type = json['type'];
    name = json['name'];
    code = json['code'];
    dm = double.parse((json['dm'] ?? 0).toString());
    ash = double.parse((json['ash'] ?? 0).toString());
    starch = double.parse((json['starch'] ?? 0).toString());
    fat = double.parse((json['fat'] ?? 0).toString());
    fibre = double.parse((json['fibre'] ?? 0).toString());
    ndf = double.parse((json['ndf'] ?? 0).toString());
    adf = double.parse((json['adf'] ?? 0).toString());
    cp = double.parse((json['cp'] ?? 0).toString());
    de = double.parse((json['de'] ?? 0).toString());
    mj = double.parse((json['mj'] ?? 0).toString());
    rnd = double.parse((json['rnd'] ?? 0).toString());
    ca = double.parse((json['ca'] ?? 0).toString());
    p = double.parse((json['p'] ?? 0).toString());

    nEm = double.parse((json['nEm'] ?? 0).toString());
    nEg = double.parse((json['nEg'] ?? 0).toString());
    mp = double.parse((json['mp'] ?? 0).toString());
    price = double.parse((json['price'] ?? 0).toString());
    variable = json['variable'];
    correlation = json['correlation'];
    referenceValues = double.parse((json['referenceValues'] ?? 0).toString());
    ruleCode = json['ruleCode'];
    ruleRemark = json['ruleRemark'];

    remark = json['remark'];
  }

  Map<String, dynamic> toJson() {
    final data = <String, dynamic>{};
    data['formulaId'] = formulaId;
    data['id'] = id;
    data['demand'] = demand;
    data['weight'] = weight;
    data['type'] = type;
    data['name'] = name;
    data['code'] = code;
    data['dm'] = dm;
    data['ash'] = ash;
    data['starch'] = starch;
    data['fat'] = fat;
    data['fibre'] = fibre;
    data['ndf'] = ndf;
    data['adf'] = adf;
    data['cp'] = cp;
    data['de'] = de;
    data['mj'] = mj;
    data['rnd'] = rnd;
    data['ca'] = ca;
    data['p'] = p;

    data['nEm'] = nEm;
    data['nEg'] = nEg;
    data['mp'] = mp;
    data['price'] = price;
    data['variable'] = variable;
    data['correlation'] = correlation;
    data['referenceValues'] = referenceValues;
    data['ruleCode'] = ruleCode;
    data['ruleRemark'] = ruleRemark;

    data['remark'] = remark;
    return data;
  }
}
