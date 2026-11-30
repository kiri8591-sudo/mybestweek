// V12.38.0 — Quantités Nutrition : une habitude, un jour, N portions.
// Une portion = une réalisation (un moment réalisé + une entrée de journal), exactement comme avant : les
// objectifs, le Coach Nutrition et le bilan PNNS comptent donc les portions sans rien changer. Ce qui change,
// c'est la saisie : un compteur +/− (grille de la semaine, carte du jour) remplace les lignes multipliées.

part of '../main.dart';

const int _nutritionMaxPortions = 12;

extension _NutritionQuantityPart on _MaBelleSemaineAppState {
  /// Réalisations de l'habitude ce jour-là, la plus récente en dernier.
  List<ActivityLog> _nutritionDayLogs(Activity activity, int day) {
    final result = [for (final l in logs) if (_nutritionLogMatchesActivityDay(l, activity, day)) l];
    result.sort((a, b) => a.date.compareTo(b.date));
    return result;
  }

  /// Nombre de portions réalisées (une portion = une réalisation).
  int _nutritionDayQuantity(Activity activity, int day) {
    final fromLogs = _nutritionDayLogs(activity, day).length;
    if (fromLogs > 0) return fromLogs;
    return plan.where((i) => i.day == day && i.activityId == activity.id && i.done).length;
  }

  /// Ajoute une portion : coche un moment prévu s'il en reste, sinon crée une portion réalisée.
  void _addNutritionRealization(Activity activity, int day) {
    if (!mounted) return;
    final current = _nutritionDayQuantity(activity, day);
    if (current >= _nutritionMaxPortions) {
      _showFeedback('$_nutritionMaxPortions portions au maximum par jour pour « ${activity.name} ».');
      return;
    }
    if (current == 0) {
      _setNutritionActivityDoneForDay(activity, day, true);
      return;
    }
    final pending = plan.where((i) => i.day == day && i.activityId == activity.id && !i.done).toList();
    if (pending.isNotEmpty) {
      togglePlanItemDone(pending.first, true);
      return;
    }
    _prepareUndoSnapshot();
    final now = DateTime.now();
    final date = _nutritionDateForDay(day);
    final duration = max(1, activity.duration);
    final item = PlanItem(
      id: 'nutrition_done_${activity.id}_${day}_${now.microsecondsSinceEpoch}',
      day: day,
      period: _periodForActivity(activity, day),
      timeLabel: null,
      activityId: activity.id,
      title: activity.name,
      details: 'Nutrition · portion supplémentaire.',
      duration: duration,
      optional: false,
      userAdded: true,
      fixedInWeeklyTemplate: false,
      manualPlacement: true,
      done: true,
      realisedMinutes: activity.countOnly ? 1 : duration,
      feeling: 'Bien',
    );
    setState(() {
      _clearManualDayRemoval(activity.id, day);
      plan.add(item);
      logs.add(ActivityLog(
        date: DateTime(date.year, date.month, date.day, now.hour, now.minute, now.second),
        title: activity.name,
        emoji: activity.emoji,
        category: activity.category,
        period: item.period,
        day: day,
        plannedMinutes: duration,
        realisedMinutes: activity.countOnly ? 1 : duration,
        feeling: 'Bien',
        unplanned: false,
        planItemId: item.id,
        activityId: activity.id,
      ));
      _sortPlan();
    });
    if (day == today && _todayIsCompleted()) _upsertTodayDailySummary(persist: false);
    _queueLocalStatePersist();
    _refreshGoalsAfterRealization();
    _maybeAwardDailyPriorityBonus();
  }

  /// Retire la dernière portion : le moment créé pour elle disparaît, un moment prévu redevient « à faire ».
  void _removeNutritionRealization(Activity activity, int day) {
    if (!mounted) return;
    final current = _nutritionDayQuantity(activity, day);
    if (current <= 0) return;
    if (current == 1) {
      _setNutritionActivityDoneForDay(activity, day, false);
      return;
    }
    final dayLogs = _nutritionDayLogs(activity, day);
    PlanItem? itemOf(ActivityLog l) {
      final id = l.planItemId;
      if (id == null) return null;
      for (final p in plan) {
        if (p.id == id) return p;
      }
      return null;
    }

    // On retire d'abord les portions créées en surplus, puis seulement des portions d'un moment prévu.
    ActivityLog? chosen;
    PlanItem? chosenItem;
    for (final l in dayLogs.reversed) {
      final item = itemOf(l);
      if (item != null && item.id.startsWith('nutrition_done_')) {
        chosen = l;
        chosenItem = item;
        break;
      }
    }
    if (chosen == null && dayLogs.isNotEmpty) {
      chosen = dayLogs.last;
      chosenItem = itemOf(chosen);
    }
    if (chosenItem == null) {
      for (final p in plan) {
        if (p.day == day && p.activityId == activity.id && p.done) chosenItem = p;
      }
    }
    _prepareUndoSnapshot();
    setState(() {
      final item = chosenItem;
      if (item != null) {
        if (item.id.startsWith('nutrition_done_')) {
          plan.remove(item);
        } else {
          item.done = false;
          item.realisedMinutes = null;
          item.feeling = null;
        }
      }
      if (chosen != null) logs.remove(chosen);
    });
    _queueLocalStatePersist();
    _refreshGoalsAfterRealization();
  }

  /// Amène la quantité du jour à [quantity] portions (0 à 12).
  void _setNutritionDayQuantity(Activity activity, int day, int quantity) {
    final target = max(0, min(_nutritionMaxPortions, quantity));
    var guard = 0;
    while (_nutritionDayQuantity(activity, day) < target && guard++ < 30) {
      final before = _nutritionDayQuantity(activity, day);
      _addNutritionRealization(activity, day);
      if (_nutritionDayQuantity(activity, day) <= before) break;
    }
    while (_nutritionDayQuantity(activity, day) > target && guard++ < 60) {
      final before = _nutritionDayQuantity(activity, day);
      _removeNutritionRealization(activity, day);
      if (_nutritionDayQuantity(activity, day) >= before) break;
    }
  }

  /// Feuille de saisie : compteur +/− et accès rapides, pour une habitude et un jour.
  Future<void> _openNutritionQuantitySheet(Activity activity, int day) async {
    final navigationContext = _navigatorKey.currentContext;
    if (navigationContext == null || !mounted) return;
    await showModalBottomSheet<void>(
      context: navigationContext,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: _colors.card,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          final quantity = _nutritionDayQuantity(activity, day);
          void change(int next) {
            _setNutritionDayQuantity(activity, day, next);
            setSheetState(() {});
          }

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  _activityIconWidget(activity.emoji, size: 32),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(activity.name, style: TextStyle(fontSize: AppType.title, fontWeight: FontWeight.w900, color: _colors.textStrong)),
                  ),
                ]),
                const SizedBox(height: 2),
                Text('${dayNames[day]} · une portion = une réalisation', style: TextStyle(fontSize: AppType.body, color: _colors.textMuted)),
                const SizedBox(height: 14),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  IconButton.filledTonal(
                    onPressed: quantity > 0 ? () => change(quantity - 1) : null,
                    icon: const Icon(Icons.remove_rounded),
                  ),
                  SizedBox(
                    width: 84,
                    child: Text(
                      '$quantity',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 38, fontWeight: FontWeight.w900, color: _colors.textStrong),
                    ),
                  ),
                  IconButton.filled(
                    onPressed: quantity < _nutritionMaxPortions ? () => change(quantity + 1) : null,
                    icon: const Icon(Icons.add_rounded),
                  ),
                ]),
                const SizedBox(height: 12),
                Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
                  for (final n in const [1, 2, 3, 4, 5, 6])
                    ChoiceChip(
                      label: Text('$n'),
                      selected: quantity == n,
                      onSelected: (_) => change(n),
                    ),
                ]),
                const SizedBox(height: 8),
                Center(
                  child: TextButton(
                    onPressed: quantity > 0 ? () => change(0) : null,
                    child: const Text('Remettre à zéro'),
                  ),
                ),
                Center(
                  child: FilledButton(onPressed: () => Navigator.pop(sheetContext), child: const Text('Terminé')),
                ),
              ]),
            ),
          );
        },
      ),
    );
  }

  /// Case de la grille hebdomadaire : vide, ✓ (1 portion) ou le nombre de portions.
  Widget _nutritionQuantityCell(Activity activity, int index, double width) {
    final quantity = _nutritionDayQuantity(activity, index);
    final filled = quantity > 0;
    return SizedBox(
      width: width,
      height: 38,
      child: Center(
        child: Tooltip(
          message: '${activity.name} · ${dayNames[index]}${filled ? ' · $quantity' : ''}',
          child: InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap: () {
              if (quantity == 0) {
                _setNutritionActivityDoneForDay(activity, index, true);
              } else {
                _openNutritionQuantitySheet(activity, index);
              }
            },
            onLongPress: () => _openNutritionQuantitySheet(activity, index),
            child: Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: filled ? _colors.accentFill : Colors.transparent,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: filled ? _colors.accentFillBorder : _colors.accentIcon, width: 1.6),
              ),
              child: !filled
                  ? null
                  : (quantity == 1
                      ? const Icon(Icons.check_rounded, size: 17, color: Colors.white)
                      : Text('$quantity', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Colors.white))),
            ),
          ),
        ),
      ),
    );
  }

  /// Carte du jour : une seule ligne par habitude à portions multiples, avec un compteur,
  /// au lieu d'une ligne par portion.
  List<Widget> _nutritionGroupedRows(List<PlanItem> items) {
    final order = <String>[];
    final groups = <String, List<PlanItem>>{};
    for (final item in items) {
      final key = item.activityId ?? 'item_${item.id}';
      if (!groups.containsKey(key)) order.add(key);
      groups.putIfAbsent(key, () => <PlanItem>[]).add(item);
    }
    final rows = <Widget>[];
    for (final key in order) {
      final group = groups[key]!;
      final activity = group.first.activityId == null ? null : findActivity(group.first.activityId!);
      final grouped = activity != null && (activity.allowMultiplePerDay || group.length > 1);
      if (!grouped) {
        for (final item in group) {
          rows.add(_nutritionItemRow(item));
        }
      } else {
        rows.add(_nutritionQuantityRow(activity, group));
      }
    }
    return rows;
  }

  Widget _nutritionQuantityRow(Activity activity, List<PlanItem> group) {
    final day = group.first.day;
    final quantity = _nutritionDayQuantity(activity, day);
    final planned = max(group.length, quantity);
    final complete = quantity >= planned && quantity > 0;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.fromLTRB(8, 4, 4, 4),
        decoration: BoxDecoration(
          color: _darkMode ? const Color(0xFF252D22) : _colors.card,
          borderRadius: BorderRadius.circular(AppRadius.m),
          border: Border.all(color: _darkMode ? const Color(0xFF46513F) : borderForNutrition()),
        ),
        child: Row(children: [
          _activityIconWidget(activity.emoji, size: 27),
          const SizedBox(width: 8),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadius.m),
              onTap: () => _openNutritionQuantitySheet(activity, day),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(activity.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: _detailTitleStyle()),
                  const SizedBox(height: 1),
                  Text(
                    complete ? '$quantity ${quantity > 1 ? 'portions' : 'portion'} · ✓' : '$quantity / $planned ${planned > 1 ? 'portions' : 'portion'}',
                    style: _detailMetaStyle(),
                  ),
                ]),
              ),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'Retirer une portion',
            onPressed: quantity > 0
                ? () {
                    HapticFeedback.selectionClick();
                    _removeNutritionRealization(activity, day);
                  }
                : null,
            icon: const Icon(Icons.remove_circle_outline_rounded),
          ),
          SizedBox(
            width: 30,
            child: Text('$quantity', textAlign: TextAlign.center, style: TextStyle(fontSize: AppType.bodyL, fontWeight: FontWeight.w900, color: _colors.textStrong)),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'Ajouter une portion',
            onPressed: quantity < _nutritionMaxPortions
                ? () {
                    HapticFeedback.selectionClick();
                    _addNutritionRealization(activity, day);
                  }
                : null,
            icon: Icon(Icons.add_circle_rounded, color: _colors.accentIcon),
          ),
        ]),
      ),
    );
  }
}
