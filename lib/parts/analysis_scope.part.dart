// V12.37.0 — La nutrition se suit et s'analyse à part.
// Les analyses et commentaires liés aux activités (coach, cockpit, bilans, statistiques, séries, jours actifs)
// n'incluent jamais les aliments : la Nutrition garde sa carte, son Coach Nutrition et son bilan PNNS.
// Sont considérés comme nutrition : les activités de catégorie Nutrition (ou reconnues comme telles),
// les aliments rattachés à un repère PNNS (à la main) et ceux que les repères reconnaissent par leur nom.

part of '../main.dart';

final RegExp _nutritionLegacyNamePattern = RegExp(
  r'poisson|saumon|thon|sardine|truite|l[ée]gumineuse|lentille|haricot|pois.?chiche|f[eè]ve|carnet.?calorique|journal.?alimentaire|noter.*repas|pes[eé]e|fromage|brocoli|carotte',
);

const Set<String> _nutritionIconValues = <String>{
  'pack://balanced_meal',
  'pack://carrot',
  'pack://broccoli',
  'pack://fish',
  'pack://beans',
  'pack://apple',
  'pack://cheese',
  'pack://water_glass',
  'pack://scale',
};

bool _nutritionCategoryLabel(String? value) {
  final key = (value ?? '').replaceAll(RegExp(r'[\u200B-\u200D\uFEFF]'), '').trim().toLowerCase();
  return key == 'alimentation' || key.contains('nutrition');
}

/// Une activité est de la nutrition par sa catégorie, ou (anciennes fiches) par son nom ou son icône.
bool _isNutritionActivityRecord(Activity activity) {
  if (_nutritionCategoryLabel(activity.category)) return true;
  final name = activity.name.trim().toLowerCase();
  return _nutritionLegacyNamePattern.hasMatch(name) || _nutritionIconValues.contains(activity.emoji.trim().toLowerCase());
}

typedef _NutritionScope = ({Set<String> ids, Set<String> names});
typedef _AnalysisData = ({List<ActivityLog> logs, List<Activity> activities, List<RealizationGoal> goals});

bool _isNutritionLogIn(ActivityLog log, _NutritionScope scope) {
  if (_nutritionCategoryLabel(log.category)) return true;
  final id = log.activityId;
  if (id != null) return scope.ids.contains(id);
  return scope.names.contains(log.title.trim().toLowerCase());
}

/// Journal, activités et objectifs sans la nutrition, pour les pages d'analyse (statistiques, bilans).
_AnalysisData _withoutNutrition(
  List<ActivityLog> logs,
  List<Activity> activities,
  List<RealizationGoal> goals, {
  Set<String> extraIds = const <String>{},
}) {
  final nutrition = [
    for (final a in activities)
      if (_isNutritionActivityRecord(a) || extraIds.contains(a.id)) a
  ];
  final scope = (
    ids: <String>{...extraIds, for (final a in nutrition) a.id},
    names: <String>{for (final a in nutrition) a.name.trim().toLowerCase()},
  );
  return (
    logs: [for (final l in logs) if (!_isNutritionLogIn(l, scope)) l],
    activities: [for (final a in activities) if (!scope.ids.contains(a.id)) a],
    goals: [for (final g in goals) if (!scope.ids.contains(g.activityId)) g],
  );
}

extension _AnalysisScopePart on _MaBelleSemaineAppState {
  /// Aliments à tenir à part : mémorisé tant que les activités, les rattachements et les repères ne changent pas.
  _NutritionScope _analysisNutritionScope() {
    // L'accueil interroge cette portée des centaines de fois par affichage : on la mémorise un quart de seconde.
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final recent = _nutritionScopeCache;
    if (recent != null && nowMs - _nutritionScopeAtMs >= 0 && nowMs - _nutritionScopeAtMs < 250) return recent;
    final signature = StringBuffer();
    for (final a in activities) {
      if (a.countOnly || _isNutritionActivityRecord(a)) {
        signature
          ..write(a.id)
          ..write('|')
          ..write(a.name)
          ..write('|')
          ..write(a.category)
          ..write(';');
      }
    }
    for (final e in _pnnsAttach.entries) {
      signature
        ..write(e.key)
        ..write('>')
        ..write(e.value)
        ..write(';');
    }
    for (final c in _pnnsCustom) {
      signature
        ..write(c['id'])
        ..write(c['keywords'])
        ..write(';');
    }
    final key = signature.toString();
    final cached = _nutritionScopeCache;
    if (cached != null && key == _nutritionScopeKey) {
      _nutritionScopeAtMs = nowMs;
      return cached;
    }

    final ids = <String>{
      for (final a in activities)
        if (_isNutritionActivityRecord(a)) a.id,
    };
    for (final e in _pnnsAttach.entries) {
      if (e.value.isNotEmpty) ids.add(e.key);
    }
    ids.addAll(_pnnsAutoAssignments(_pnnsAllRefs()).keys);
    final names = <String>{
      for (final a in activities)
        if (ids.contains(a.id)) a.name.trim().toLowerCase(),
    };
    final scope = (ids: ids, names: names);
    _nutritionScopeCache = scope;
    _nutritionScopeKey = key;
    _nutritionScopeAtMs = nowMs;
    return scope;
  }

  bool _isNutritionInAnalysis(Activity activity) => _analysisNutritionScope().ids.contains(activity.id);

  bool _isNutritionAnalysisItem(PlanItem item) {
    if (_isNutritionPlanItem(item)) return true;
    final id = item.activityId;
    return id != null && _analysisNutritionScope().ids.contains(id);
  }

  List<ActivityLog> get _analysisLogs {
    final scope = _analysisNutritionScope();
    return [for (final l in logs) if (!_isNutritionLogIn(l, scope)) l];
  }

  List<RealizationGoal> get _analysisGoals {
    final scope = _analysisNutritionScope();
    return [for (final g in _realizationGoals) if (!scope.ids.contains(g.activityId)) g];
  }

  List<PlanItem> _analysisItemsForDay(int day) => [
        for (final p in actionableItemsForDay(day))
          if (!_isNutritionAnalysisItem(p)) p
      ];
}
