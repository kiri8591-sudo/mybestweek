// V12.30.0 — Coach : vue immédiate « + / − / action » et détection de la procrastination.
// Un seul bloc en tête d'accueil fusionne les signaux des coachs (objectifs, reprise, Nutrition, reports)
// et propose UNE action maintenant. Les reports répétés d'une même activité sont repérés comme de
// l'évitement (et non comme une préférence de jour) : au 2e report on cherche ce qui bloque, au 3e on décide.

part of '../main.dart';

class _ProcrastinationItem {
  final String key; // identifiant d'activité, ou « title:nom » pour un moment libre
  final String title;
  final Activity? activity;
  final int count; // reports depuis la dernière réalisation, sur 14 jours
  final DateTime last;

  const _ProcrastinationItem({
    required this.key,
    required this.title,
    required this.activity,
    required this.count,
    required this.last,
  });

  /// À partir du 3e report : on décide (version courte, nouvelle méthode ou pause).
  bool get decide => count >= 3;
}

class _BalanceLine {
  final IconData icon;
  final String text;
  const _BalanceLine(this.icon, this.text);
}

class _BalanceAction {
  final String title;
  final String detail;
  final String primaryLabel;
  final VoidCallback onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  const _BalanceAction({
    required this.title,
    required this.detail,
    required this.primaryLabel,
    required this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
  });
}

class _ProgressChip {
  final IconData icon;
  final String label;
  final String value;
  final String sub;
  final VoidCallback? onTap;
  const _ProgressChip(this.icon, this.label, this.value, this.sub, [this.onTap]);
}

/// Barre de progression avec un repère : la part de la semaine déjà échue (rythme attendu).
class _PaceBar extends StatelessWidget {
  final double value;
  final double? expected;
  const _PaceBar({required this.value, this.expected});

  @override
  Widget build(BuildContext context) {
    final v = value.isNaN ? 0.0 : value.clamp(0.0, 1.0).toDouble();
    final e = expected;
    return LayoutBuilder(builder: (context, constraints) {
      return SizedBox(
        height: 10,
        child: Stack(clipBehavior: Clip.none, alignment: Alignment.centerLeft, children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: LinearProgressIndicator(
              value: v,
              minHeight: 4,
              backgroundColor: _colors.tintStrong,
              valueColor: AlwaysStoppedAnimation<Color>(_colors.accentOutline),
            ),
          ),
          if (e != null && e > 0 && e < 1)
            Positioned(
              left: (constraints.maxWidth * e - 1).clamp(0.0, max(0.0, constraints.maxWidth - 2)).toDouble(),
              top: 0,
              bottom: 0,
              child: Container(width: 2, decoration: BoxDecoration(color: _colors.textMuted, borderRadius: BorderRadius.circular(1))),
            ),
        ]),
      );
    });
  }
}

class _CoachBalance {
  final List<_BalanceLine> plus;
  final List<_BalanceLine> minus;
  final _BalanceAction? action;
  const _CoachBalance({required this.plus, required this.minus, required this.action});
}

extension _CoachBalancePart on _MaBelleSemaineAppState {
  // ----- reports : évitement, pas préférence --------------------------------------------------

  /// Un report = un moment déjà échu (ou du jour) repoussé vers un créneau plus tardif.
  /// Déplacer un moment futur est de la planification, pas un report.
  bool _isPostponementMove(ActivityMoveLog m) {
    final moveDay = m.date.weekday - 1;
    if (m.fromDay > moveDay) return false;
    int order(String p) => p == 'Matin' ? 0 : (p == 'Soir' ? 2 : 1);
    return m.toDay > m.fromDay || (m.toDay == m.fromDay && order(m.toPeriod) > order(m.fromPeriod));
  }

  /// Activités repoussées au moins 2 fois en 14 jours sans avoir été réalisées depuis.
  List<_ProcrastinationItem> _procrastinationItems() {
    final now = _clockNow;
    DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
    final cutoff = _addDays(dateOnly(now), -14);
    final grouped = <String, List<ActivityMoveLog>>{};
    for (final m in activityMoveLogs) {
      if (m.date.isBefore(cutoff) || m.date.isAfter(now) || !_isPostponementMove(m)) continue;
      final key = m.activityId ?? 'title:${m.activityName.trim().toLowerCase()}';
      grouped.putIfAbsent(key, () => <ActivityMoveLog>[]).add(m);
    }
    final result = <_ProcrastinationItem>[];
    grouped.forEach((key, moves) {
      final isTitleKey = key.startsWith('title:');
      final activity = isTitleKey ? null : findActivity(key);
      if (!isTitleKey && (activity == null || activity.isFrozen)) return;
      if (activity != null && _isNutritionInAnalysis(activity)) return;
      if (isTitleKey && _analysisNutritionScope().names.contains(key.substring(6))) return;
      final name = (activity?.name ?? moves.first.activityName).trim().toLowerCase();
      DateTime? lastDone;
      for (final log in logs) {
        final same = isTitleKey
            ? log.activityId == null && log.title.trim().toLowerCase() == key.substring(6)
            : log.activityId == key || (log.activityId == null && log.title.trim().toLowerCase() == name);
        if (!same) continue;
        final d = dateOnly(log.date);
        if (lastDone == null || d.isAfter(lastDone)) lastDone = d;
      }
      // Réaliser l'activité remet le compteur à zéro.
      final since = lastDone;
      final counted = since == null ? moves : moves.where((m) => dateOnly(m.date).isAfter(since)).toList();
      if (counted.length < 2) return;
      if (activity != null) {
        final snooze = _coachRemobSnoozes[activity.id];
        if (snooze != null && snooze.until.isAfter(now)) return;
      }
      final latest = counted.map((m) => m.date).reduce((a, b) => a.isAfter(b) ? a : b);
      result.add(_ProcrastinationItem(
        key: key,
        title: activity?.name ?? moves.first.activityName,
        activity: activity,
        count: counted.length,
        last: latest,
      ));
    });
    result.sort((a, b) {
      final byCount = b.count.compareTo(a.count);
      return byCount != 0 ? byCount : b.last.compareTo(a.last);
    });
    return result;
  }

  /// À appeler juste après un report : au 2e et au 3e report, on ouvre la fiche « qu'est-ce qui bloque ? ».
  void _maybeAskProcrastination(PlanItem item) {
    if (activityMoveLogs.isEmpty || !_isPostponementMove(activityMoveLogs.last)) return;
    final key = item.activityId ?? 'title:${item.title.trim().toLowerCase()}';
    for (final hit in _procrastinationItems()) {
      if (hit.key != key) continue;
      if (hit.count != 2 && hit.count != 3) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openProcrastinationSheet(hit);
      });
      return;
    }
  }

  Future<void> _openProcrastinationSheet(_ProcrastinationItem item) async {
    final navigationContext = _navigatorKey.currentContext;
    if (navigationContext == null || !mounted) return;
    final activity = item.activity;
    PlanItem? pending;
    for (final p in plan) {
      if (p.done || _isDateRangePlanItem(p)) continue;
      final same = activity != null ? p.activityId == activity.id : p.title.trim().toLowerCase() == item.title.trim().toLowerCase();
      if (same) {
        pending = p;
        break;
      }
    }
    String? selected = activity == null ? null : _coachRemobilizationReasons[activity.id];

    final result = await showModalBottomSheet<String>(
      context: navigationContext,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: _colors.card,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          String? adviceFor(String? key) {
            for (final entry in kCoachRemobilizationReasons) {
              if (entry.$1 == key) return entry.$3;
            }
            return null;
          }

          final advice = adviceFor(selected);
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  '« ${item.title} » repoussé ${item.count} fois',
                  style: TextStyle(fontSize: AppType.title, fontWeight: FontWeight.w900, color: _colors.textStrong),
                ),
                const SizedBox(height: 4),
                Text(
                  item.decide
                      ? 'Ce n’est plus un simple décalage : on décide maintenant, sans culpabiliser.'
                      : 'Deuxième report : qu’est-ce qui bloque vraiment ?',
                  style: TextStyle(fontSize: AppType.body, height: 1.35, color: _colors.textMuted),
                ),
                const SizedBox(height: 12),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final reason in kCoachRemobilizationReasons)
                    ChoiceChip(
                      label: Text(reason.$2),
                      selected: selected == reason.$1,
                      onSelected: (_) => setSheetState(() => selected = reason.$1),
                    ),
                ]),
                if (advice != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: _colors.tintSoft, borderRadius: BorderRadius.circular(AppRadius.m)),
                    child: Text(advice, style: TextStyle(fontSize: AppType.body, height: 1.35, color: _colors.textStrong)),
                  ),
                ],
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => Navigator.pop(sheetContext, 'short'),
                    icon: const Icon(Icons.bolt_rounded, size: 18),
                    label: const Text('Version courte aujourd’hui'),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 6, children: [
                  if (pending != null)
                    OutlinedButton(onPressed: () => Navigator.pop(sheetContext, 'slot'), child: const Text('Fixer un créneau')),
                  if (activity != null && item.decide)
                    OutlinedButton(onPressed: () => Navigator.pop(sheetContext, 'method'), child: const Text('Changer de méthode')),
                  if (activity != null && item.decide)
                    OutlinedButton(onPressed: () => Navigator.pop(sheetContext, 'pause'), child: const Text('Mettre en pause')),
                ]),
                if (activity != null)
                  Center(
                    child: TextButton(
                      onPressed: () => Navigator.pop(sheetContext, 'snooze'),
                      child: const Text('Me le rappeler dans 2 jours'),
                    ),
                  ),
              ]),
            ),
          );
        },
      ),
    );
    if (result == null || !mounted) return;

    if (activity != null && selected != null) {
      setState(() => _coachRemobilizationReasons[activity.id] = selected!);
      _queueLocalStatePersist();
    }
    switch (result) {
      case 'short':
        if (activity != null) {
          await _scheduleShortVersion(activity);
        } else {
          _showFeedback('Replace ce moment depuis le planning pour en faire une version courte.');
        }
        break;
      case 'slot':
        if (pending != null) await _moveGenericOrRegularPlanItem(pending);
        break;
      case 'method':
        if (activity != null) addOrEditActivity(original: activity);
        break;
      case 'pause':
        if (activity != null) _toggleActivityFrozen(activity);
        break;
      case 'snooze':
        if (activity != null) {
          final count = (_coachRemobSnoozes[activity.id]?.count ?? 0) + 1;
          setState(() {
            _coachRemobSnoozes[activity.id] = (until: _addDays(DateTime(_clockNow.year, _clockNow.month, _clockNow.day), 2), count: count);
          });
          _queueLocalStatePersist();
          _showFeedback('D’accord, le Coach reviendra dans 2 jours.');
        }
        break;
    }
  }

  // ----- rythme attendu et progression -------------------------------------------------------

  /// Moments déjà échus (jours passés, ou créneaux passés aujourd'hui) : repère du rythme attendu.
  ({int due, double ratio}) _weekPace(List<PlanItem> items) {
    if (items.isEmpty) return (due: 0, ratio: 0.0);
    final due = items.where((p) => p.day < today || (p.day == today && _homePeriodIsPast(p.period))).length;
    return (due: due, ratio: due / items.length);
  }

  _ProgressChip _weightProgressChip() {
    final now = _clockNow;
    final today0 = DateTime(now.year, now.month, now.day);
    final entries = <({DateTime date, double kg})>[];
    for (final e in _weightEntries) {
      final d = DateTime.tryParse('${e['date']}');
      final kg = e['kg'];
      if (d != null && kg is num) entries.add((date: DateTime(d.year, d.month, d.day), kg: kg.toDouble()));
    }
    entries.sort((a, b) => a.date.compareTo(b.date));
    String fmt(double v) => v.toStringAsFixed(1).replaceAll('.', ',');
    void openGoals() => setState(() => tab = 3);
    // Une donnée absente n'est pas un échec : on invite à saisir, sans juger.
    if (entries.isEmpty) return _ProgressChip(Icons.monitor_weight_outlined, 'Poids', 'À saisir', 'aucune pesée', openGoals);
    final last = entries.last;
    final age = _daysBetween(last.date, today0);
    if (age > 14) return _ProgressChip(Icons.monitor_weight_outlined, 'Poids', 'À saisir', 'dernière il y a $age j', openGoals);
    final window = entries.where((e) => _daysBetween(e.date, last.date) <= 28).toList();
    final span = _daysBetween(window.first.date, last.date);
    if (window.length >= 3 && span >= 14) {
      final delta = last.kg - window.first.kg;
      return _ProgressChip(Icons.monitor_weight_outlined, 'Poids', '${delta <= 0 ? '−' : '+'}${fmt(delta.abs())} kg', 'sur $span jours', openGoals);
    }
    return _ProgressChip(Icons.monitor_weight_outlined, 'Poids', '${fmt(last.kg)} kg', 'tendance : trop peu de pesées', openGoals);
  }

  List<_ProgressChip> _buildProgressChips() {
    final chips = <_ProgressChip>[];
    final trend = _coachWeekTrend();
    final diff = trend.thisDays - trend.lastDays;
    chips.add(_ProgressChip(
      Icons.calendar_month_outlined,
      'Jours actifs',
      '${trend.thisDays}',
      diff > 0 ? '↗ +$diff vs semaine passée' : (diff < 0 ? '↘ $diff vs semaine passée' : '= semaine passée'),
    ));
    chips.add(_ProgressChip(
      Icons.schedule_rounded,
      'Temps',
      _minutesLabel(trend.thisMin),
      'semaine passée à date : ${_minutesLabel(trend.lastMin)}',
    ));

    // Objectifs « en bonne voie » : atteints, ou au rythme attendu pour la période (jamais jugés d'avance).
    final now = _clockNow;
    var total = 0;
    var onTrack = 0;
    for (final g in _analysisGoals) {
      final activity = findActivity(g.activityId);
      if (activity == null || activity.isFrozen) continue;
      total++;
      if (!_remobCurrentPeriodBehind(g, _goalProgress(g, now), now)) onTrack++;
    }
    if (total > 0) {
      chips.add(_ProgressChip(Icons.flag_outlined, 'Objectifs', '$onTrack/$total', 'en bonne voie', () => setState(() => tab = 3)));
    }

    if (_homeShowWeight) chips.add(_weightProgressChip());
    return chips;
  }

  // ----- bloc « + / − / action » ---------------------------------------------------------------

  _NutritionCoachEngine? _balanceNutritionEngine() {
    final nutrition = _nutritionActivitiesForChecklist();
    if (nutrition.isEmpty) return null;
    return _NutritionCoachEngine(activities: nutrition, logs: logs, goals: _realizationGoals, now: _clockNow);
  }

  _CoachBalance _buildCoachBalance() {
    final plus = <_BalanceLine>[];
    final minus = <_BalanceLine>[];
    final remobilization = _coachRemobilizationItems();
    final procrastination = _procrastinationItems();
    final streak = _coachStreakInfo();
    final trend = _coachWeekTrend();
    final now = _clockNow;
    final todayItems = _analysisItemsForDay(today).where((p) => !p.optional && !_isDateRangePlanItem(p)).toList();
    final doneToday = todayItems.where((p) => p.done).length;
    final overdue = todayItems.where((p) => !p.done && !_isNutritionPlanItem(p) && _homePeriodIsPast(p.period)).toList()
      ..sort((a, b) => _homePeriodRank(a.period).compareTo(_homePeriodRank(b.period)));

    // ----- ce qui va bien -----
    for (final r in remobilization) {
      if (r.level == _CoachRemobilizationLevel.returnToTrack) {
        plus.add(_BalanceLine(Icons.trending_up_rounded, 'Belle reprise sur ${r.activity.name}'));
        break;
      }
    }
    final progress = _coachProgressItems();
    final reached = progress.where((p) => p.done).toList();
    final close = progress.where((p) => !p.done && p.ratio >= 0.66 && p.hint.isNotEmpty).toList();
    if (reached.isNotEmpty) {
      plus.add(_BalanceLine(Icons.flag_rounded, 'Objectif atteint : ${reached.first.title} (${reached.first.value})'));
    } else if (close.isNotEmpty) {
      plus.add(_BalanceLine(Icons.flag_outlined, '${close.first.title} : ${close.first.value}, ${close.first.hint.toLowerCase()}'));
    }
    if (streak.now >= 2) {
      plus.add(_BalanceLine(
        Icons.local_fire_department_rounded,
        streak.now >= streak.best && streak.now >= 3 ? 'Série de ${streak.now} jours : ton record' : 'Série de ${streak.now} jours${streak.best > streak.now ? ' (record ${streak.best})' : ''}',
      ));
    }
    final todayStart = DateTime(now.year, now.month, now.day);
    final contractStats = _contractStats(_addDays(todayStart, -(now.weekday - 1)), _addDays(todayStart, 1));
    if (contractStats.total >= 2 && contractStats.kept >= 1) {
      plus.add(_BalanceLine(Icons.assignment_turned_in_outlined, 'Contrats tenus : ${contractStats.kept}/${contractStats.total} cette semaine'));
    }
    if (trend.thisDays >= 2 && trend.thisDays > trend.lastDays) {
      plus.add(_BalanceLine(Icons.calendar_month_outlined, '${trend.thisDays} jours actifs cette semaine (${trend.lastDays} la semaine dernière)'));
    }
    if (doneToday > 0 && todayItems.isNotEmpty) {
      plus.add(_BalanceLine(Icons.check_circle_outline_rounded, '$doneToday/${todayItems.length} fait aujourd’hui'));
    }

    // ----- ce qui dérape -----
    final seen = <String>{};
    final yesterdayContract = _contractFor(DateTime(now.year, now.month, now.day - 1));
    if (yesterdayContract != null && _contractStatus(yesterdayContract) == _ContractStatus.missed) {
      minus.add(_BalanceLine(Icons.assignment_late_outlined, 'Contrat d’hier non tenu : « ${yesterdayContract.title} »'));
    }
    for (final p in procrastination) {
      seen.add(p.activity?.id ?? p.key);
      minus.add(_BalanceLine(Icons.event_repeat_rounded, '« ${p.title} » repoussé ${p.count} fois en 14 jours'));
    }
    if (overdue.isNotEmpty) {
      for (final o in overdue) {
        if (o.activityId != null) seen.add(o.activityId!);
      }
      final first = overdue.first;
      minus.add(_BalanceLine(
        Icons.schedule_rounded,
        overdue.length == 1
            ? '« ${first.title} » : créneau ${first.period.toLowerCase()} passé'
            : '${overdue.length} moments passés non faits : « ${first.title} »${overdue.length > 1 ? ' et ${overdue.length - 1} autre${overdue.length > 2 ? 's' : ''}' : ''}',
      ));
    }
    for (final r in remobilization) {
      if (r.level == _CoachRemobilizationLevel.returnToTrack || seen.contains(r.activity.id)) continue;
      seen.add(r.activity.id);
      final String text;
      switch (r.level) {
        case _CoachRemobilizationLevel.atRisk:
          text = '${r.activity.name} : en retard (${r.currentCount}/${r.target} ${r.periodLabel})';
          break;
        case _CoachRemobilizationLevel.missedOnce:
          text = '${r.activity.name} : dernière période manquée';
          break;
        case _CoachRemobilizationLevel.recurring:
        case _CoachRemobilizationLevel.pattern:
          text = '${r.activity.name} : ${r.missedPeriods} ${_remobUnit(r.goal, r.missedPeriods)} sous la cible';
          break;
        case _CoachRemobilizationLevel.overLimit:
          text = '${r.activity.name} : plafond dépassé';
          break;
        case _CoachRemobilizationLevel.returnToTrack:
          continue;
      }
      minus.add(_BalanceLine(Icons.error_outline_rounded, text));
    }

    // ----- une seule action maintenant -----
    _BalanceAction? action;
    final contract = _contractFor(now);
    if (contract != null && _contractStatus(contract) == _ContractStatus.open) {
      final pastSlot = _homePeriodIsPast(contract.period);
      action = _BalanceAction(
        title: 'Ton contrat : « ${contract.title} »',
        detail: now.hour >= 19
            ? 'La journée se termine : une version minimale suffit pour tenir ton contrat.'
            : (pastSlot
                ? 'Créneau ${contract.period.toLowerCase()} passé : fais-le maintenant, même en version minimale.'
                : 'Prévu ${contract.period.toLowerCase()}${contract.minimal ? ' · version minimale' : ''}. Tu t’y es engagé.'),
        primaryLabel: 'Je l’ai fait',
        onPrimary: () => _contractDone(contract),
        secondaryLabel: contract.minimal ? null : 'Version minimale',
        onSecondary: contract.minimal ? null : () => _contractMinimal(contract),
      );
    } else if (overdue.isNotEmpty) {
      final item = overdue.first;
      action = _BalanceAction(
        title: 'Fais « ${item.title} » maintenant',
        detail: 'Créneau ${item.period.toLowerCase()} passé${_itemIsCount(item) ? '' : ' · ${_minutesLabel(item.duration)}'}. Fais-le tel quel ou en version courte.',
        primaryLabel: 'Je l’ai fait',
        onPrimary: () => togglePlanItemDone(item, true),
        secondaryLabel: 'Reporter ou passer',
        onSecondary: () => _showPastPlanQuickActions(item),
      );
    } else if (procrastination.isNotEmpty) {
      final p = procrastination.first;
      action = _BalanceAction(
        title: 'Débloque « ${p.title} »',
        detail: p.decide ? 'Repoussé ${p.count} fois : décide maintenant, sans culpabiliser.' : 'Repoussé ${p.count} fois : qu’est-ce qui bloque ?',
        primaryLabel: 'Débloquer',
        onPrimary: () => _openProcrastinationSheet(p),
      );
    } else {
      _CoachRemobilizationItem? top;
      for (final r in remobilization) {
        if (r.level != _CoachRemobilizationLevel.returnToTrack && r.level != _CoachRemobilizationLevel.overLimit) {
          top = r;
          break;
        }
      }
      if (top != null) {
        final r = top;
        final canRamp = r.rampTarget != null;
        action = _BalanceAction(
          title: 'Relance « ${r.activity.name} »',
          detail: r.baseMessage,
          primaryLabel: canRamp ? 'Alléger à ${r.rampTarget}' : 'Trouver une solution',
          onPrimary: () => canRamp ? _applyCoachRamp(r) : _openCoachRemobilization(r),
          secondaryLabel: canRamp ? 'Autres solutions' : null,
          onSecondary: canRamp ? () => _openCoachRemobilization(r) : null,
        );
      } else {
        final next = _coachNextAction();
        if (next != null) {
          action = _BalanceAction(
            title: 'Prochaine action : ${_coachPendingTitle(next)}',
            detail: _itemIsCount(next) ? 'Une coche suffit.' : '${_minutesLabel(next.duration)} · ${next.period.toLowerCase()}',
            primaryLabel: 'Ouvrir',
            onPrimary: () => openItemActions(next),
          );
        }
      }
    }

    return _CoachBalance(plus: plus.take(3).toList(), minus: minus.take(3).toList(), action: action);
  }

  Widget _balanceRow(_BalanceLine line, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.only(top: 2), child: Icon(line.icon, size: 16, color: color)),
        const SizedBox(width: 7),
        Expanded(child: Text(line.text, style: TextStyle(fontSize: AppType.body, height: 1.3, color: _colors.textStrong))),
      ]),
    );
  }

  // ----- accueil : réussites, vigilance, action, progression en anneaux, défi de la semaine ----------

  ({int onTrack, int total}) _balanceGoalStats() {
    final now = _clockNow;
    var total = 0;
    var onTrack = 0;
    for (final g in _analysisGoals) {
      final activity = findActivity(g.activityId);
      if (activity == null || activity.isFrozen) continue;
      total++;
      if (!_remobCurrentPeriodBehind(g, _goalProgress(g, now), now)) onTrack++;
    }
    return (onTrack: onTrack, total: total);
  }

  ({DateTime date, double kg})? _lastWeightEntry() {
    DateTime? bestDate;
    double? bestKg;
    for (final e in _weightEntries) {
      final d = DateTime.tryParse('${e['date']}');
      final kg = e['kg'];
      if (d == null || kg is! num) continue;
      if (bestDate == null || d.isAfter(bestDate)) {
        bestDate = d;
        bestKg = kg.toDouble();
      }
    }
    return (bestDate == null || bestKg == null) ? null : (date: bestDate, kg: bestKg);
  }

  /// Anneaux de la semaine : chaque domaine garde son propre indicateur, calculé sur tes données.
  List<_RingData> _buildProgressRings() {
    final now = _clockNow;
    final monday = _reviewMonday(now);
    final rings = <_RingData>[];
    final trackable = plan.where((p) => p.activityId != null && !_isDateRangePlanItem(p) && !_isNutritionAnalysisItem(p)).toList();

    // Part des moments échus qui sont réalisés (au rythme attendu = 100 %).
    double? paceRatio(List<PlanItem> items) {
      if (items.isEmpty) return null;
      final pace = _weekPace(items);
      final done = items.where((p) => p.done).length;
      if (pace.due == 0) return done > 0 ? 1.0 : null;
      return min(1.0, done / pace.due);
    }

    String percent(double? ratio) => ratio == null ? '–' : '${(ratio * 100).round()}%';

    final activityRatio = paceRatio(trackable);
    rings.add(_RingData(
      label: 'Activité',
      sub: '(rythme de la semaine)',
      center: percent(activityRatio),
      ratio: activityRatio,
      color: const Color(0xFF2E9E5B),
      icon: Icons.directions_run_rounded,
      onTap: () => setState(() => tab = 1),
    ));

    final wellbeing = trackable.where((p) {
      final a = findActivity(p.activityId!);
      return a != null && a.category.toLowerCase().contains('bien');
    }).toList();
    if (wellbeing.isNotEmpty) {
      final ratio = paceRatio(wellbeing);
      rings.add(_RingData(
        label: 'Bien-être',
        sub: '(moments réalisés)',
        center: percent(ratio),
        ratio: ratio,
        color: const Color(0xFF7B61C9),
        icon: Icons.spa_outlined,
        onTap: () => setState(() => tab = 1),
      ));
    }

    final pnns = _pnnsWeek(monday, now.weekday);
    if (pnns.rows.isNotEmpty) {
      final ratio = pnns.total == 0 ? null : pnns.met / pnns.total;
      rings.add(_RingData(
        label: 'Nutrition',
        sub: '(repères PNNS)',
        center: percent(ratio),
        ratio: ratio,
        color: const Color(0xFF2F80ED),
        icon: Icons.restaurant_outlined,
        onTap: () => _openPnnsBilan(week: true),
      ));
    }

    if (_homeShowWeight) {
      final last = _lastWeightEntry();
      double? ratio;
      if (last != null && _weightStartKg > _weightTargetKg) {
        ratio = ((_weightStartKg - last.kg) / (_weightStartKg - _weightTargetKg)).clamp(0.0, 1.0).toDouble();
      }
      rings.add(_RingData(
        label: 'Poids',
        sub: last == null ? '(à saisir)' : '(dernier relevé)',
        center: last == null ? 'À saisir' : last.kg.toStringAsFixed(1).replaceAll('.', ','),
        centerUnit: last == null ? null : 'kg',
        ratio: ratio,
        color: const Color(0xFF1FA2A2),
        icon: Icons.monitor_weight_outlined,
        onTap: () => setState(() => tab = 3),
      ));
    }
    return rings;
  }

  Widget _balanceTile({
    required Color background,
    required Color accent,
    required IconData icon,
    required String title,
    required String value,
    required String sub,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.l),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 11),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(AppRadius.l),
            border: Border.all(color: accent.withValues(alpha: .25)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(icon, size: 18, color: accent),
              const SizedBox(width: 6),
              Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w800, color: _colors.textStrong))),
            ]),
            const SizedBox(height: 4),
            Text(value, style: TextStyle(fontSize: 30, height: 1.05, fontWeight: FontWeight.w900, color: _colors.textStrong)),
            const SizedBox(height: 2),
            Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: AppType.small, height: 1.25, color: _colors.textMuted)),
          ]),
        ),
      ),
    );
  }

  Future<void> _openBalanceDetails() async {
    final navigationContext = _navigatorKey.currentContext;
    if (navigationContext == null || !mounted) return;
    final data = _buildCoachBalance();
    final chips = _buildProgressChips();
    await showModalBottomSheet<void>(
      context: navigationContext,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: _colors.card,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Ma situation en détail', style: TextStyle(fontSize: AppType.title, fontWeight: FontWeight.w900, color: _colors.textStrong)),
            const SizedBox(height: 10),
            Text('Ça va bien', style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w800, color: _colors.accentText)),
            const SizedBox(height: 4),
            if (data.plus.isEmpty)
              _balanceRow(const _BalanceLine(Icons.wb_sunny_outlined, 'Pas encore de point positif aujourd’hui : une première coche suffit à lancer la série.'), _colors.textMuted)
            else
              for (final line in data.plus) _balanceRow(line, _colors.accentIcon),
            const SizedBox(height: 8),
            Text('À corriger', style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w800, color: _colors.goldText)),
            const SizedBox(height: 4),
            if (data.minus.isEmpty)
              _balanceRow(const _BalanceLine(Icons.check_circle_outline_rounded, 'Rien à corriger : tu es dans le cadre.'), _colors.textMuted)
            else
              for (final line in data.minus) _balanceRow(line, _colors.goldText),
            const SizedBox(height: 8),
            Text('Indicateurs de la semaine', style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w800, color: _colors.textMuted)),
            const SizedBox(height: 4),
            for (final chip in chips) _balanceRow(_BalanceLine(chip.icon, '${chip.label} : ${chip.value} · ${chip.sub}'), _colors.textMuted),
          ]),
        ),
      ),
    );
  }

  /// Défi de la semaine = la priorité choisie au bilan du dimanche, avec ses étapes.
  Widget _weeklyChallengeCard() {
    final now = _clockNow;
    final (week, _) = _isoWeek(now);
    final focus = _weeklyFocusEntry();

    Widget header() => Row(children: [
          Icon(Icons.emoji_events_outlined, size: 20, color: _colors.goldText),
          const SizedBox(width: 8),
          Expanded(child: Text('Mon défi de la semaine', style: TextStyle(fontSize: AppType.bodyL, fontWeight: FontWeight.w800, color: _colors.textStrong))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(color: _colors.tintStrong, borderRadius: BorderRadius.circular(AppRadius.pill)),
            child: Text('Semaine $week', style: TextStyle(fontSize: AppType.small, fontWeight: FontWeight.w800, color: _colors.accentText)),
          ),
        ]);

    if (focus == null) {
      return _AppCard(
        tone: _CardTone.tint,
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          header(),
          const SizedBox(height: 6),
          Text('Pas encore de défi cette semaine.', style: TextStyle(fontSize: AppType.bodyL, fontWeight: FontWeight.w800, color: _colors.textStrong)),
          const SizedBox(height: 2),
          Text('Choisis une seule priorité au bilan de la semaine : elle apparaîtra ici avec ses étapes.', style: TextStyle(fontSize: AppType.small, height: 1.3, color: _colors.textMuted)),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: _openLifeReview, child: const Text('Faire le bilan')),
        ]),
      );
    }
    if (focus.next) {
      return _AppCard(
        tone: _CardTone.tint,
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          header(),
          const SizedBox(height: 6),
          Text('Semaine prochaine : « ${focus.entry.focusTitle} »', style: TextStyle(fontSize: AppType.bodyL, fontWeight: FontWeight.w800, color: _colors.textStrong)),
        ]),
      );
    }

    final entry = focus.entry;
    final activity = entry.focusActivityId == null ? null : findActivity(entry.focusActivityId!);
    var target = 0;
    if (activity != null) {
      for (final g in _analysisGoals) {
        if (g.activityId == activity.id && g.cadence == 'semaine' && !g.isMaximum) {
          target = _goalTargetFor(g);
          break;
        }
      }
      if (target == 0) target = plan.where((p) => p.activityId == activity.id && !_isDateRangePlanItem(p)).length;
    }
    if (target <= 0) target = 3;
    target = max(1, min(7, target));
    final done = _focusDoneCount(entry);
    final reached = done >= target;
    return _AppCard(
      tone: _CardTone.tint,
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        header(),
        const SizedBox(height: 6),
        Text(entry.focusTitle, style: TextStyle(fontSize: AppType.title, fontWeight: FontWeight.w900, color: _colors.textStrong)),
        const SizedBox(height: 8),
        Row(children: [
          for (var i = 0; i < target; i++) ...[
            if (i > 0) Expanded(child: Container(height: 2, color: i < done ? _colors.accentIcon : _colors.borderTint)),
            Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i < done ? _colors.accentFill : Colors.transparent,
                border: Border.all(color: i < done ? _colors.accentFillBorder : _colors.borderTint, width: 1.6),
              ),
              child: i < done ? const Icon(Icons.check_rounded, size: 15, color: Colors.white) : null,
            ),
          ],
        ]),
        const SizedBox(height: 8),
        Text(
          reached ? 'Défi relevé ! 🎉 Bravo, tu peux viser plus haut.' : 'Plus que ${target - done} ${target - done > 1 ? 'étapes' : 'étape'} d’ici dimanche : tu es sur la bonne voie.',
          style: TextStyle(fontSize: AppType.small, height: 1.3, color: _colors.textMuted),
        ),
      ]),
    );
  }

  Widget _progressRingsCard() {
    final rings = _buildProgressRings();
    return _AppCard(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.trending_up_rounded, size: 20, color: _colors.accentIcon),
          const SizedBox(width: 8),
          Expanded(child: Text('Ma progression cette semaine', style: TextStyle(fontSize: AppType.bodyL, fontWeight: FontWeight.w800, color: _colors.textStrong))),
          TextButton(
            onPressed: _openBalanceDetails,
            style: TextButton.styleFrom(minimumSize: const Size(0, 30), padding: const EdgeInsets.symmetric(horizontal: 6)),
            child: const Text('Voir le détail'),
          ),
        ]),
        const SizedBox(height: 6),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final ring in rings)
            Expanded(
              child: InkWell(
                onTap: ring.onTap,
                borderRadius: BorderRadius.circular(AppRadius.m),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(children: [
                    _RingGauge(
                      ratio: ring.ratio ?? 0,
                      color: ring.color,
                      track: _colors.borderTint,
                      size: 66,
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(ring.center, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: _colors.textStrong)),
                        ),
                        if (ring.centerUnit != null) Text(ring.centerUnit!, style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: _colors.textMuted)),
                      ]),
                    ),
                    const SizedBox(height: 4),
                    Icon(ring.icon, size: 16, color: ring.color),
                    Text(ring.label, textAlign: TextAlign.center, style: TextStyle(fontSize: AppType.small, fontWeight: FontWeight.w800, color: _colors.textStrong)),
                    Text(ring.sub, textAlign: TextAlign.center, maxLines: 2, style: TextStyle(fontSize: AppType.micro, height: 1.2, color: _colors.textMuted)),
                  ]),
                ),
              ),
            ),
        ]),
      ]),
    );
  }

  // V12.40.1 — une erreur de calcul du nouveau tableau de bord ne doit plus
  // interrompre la construction de tout l'écran Accueil (IndexedStack).
  // Le détail est visible dans la carte et dans la console pour faciliter le diagnostic.
  Widget _homeCoachBalance() {
    try {
      return _homeCoachBalanceContent();
    } catch (error, stackTrace) {
      debugPrint('MyBestWeek · erreur du tableau de bord Accueil : $error');
      debugPrintStack(stackTrace: stackTrace);
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: _AppCard(
          tone: _CardTone.tint,
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(Icons.info_outline_rounded, color: _colors.goldText, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Le tableau de bord est momentanément indisponible.',
                  style: TextStyle(fontSize: AppType.bodyL, fontWeight: FontWeight.w800, color: _colors.textStrong),
                ),
              ),
            ]),
            const SizedBox(height: 5),
            Text(
              'Le reste de l’accueil reste accessible. Voici le détail à transmettre pour corriger le calcul :',
              style: TextStyle(fontSize: AppType.small, color: _colors.textMuted),
            ),
            const SizedBox(height: 6),
            SelectableText(
              error.toString(),
              style: TextStyle(fontSize: AppType.caption, color: _colors.goldText, fontFamily: 'monospace'),
            ),
          ]),
        ),
      );
    }
  }

  Widget _homeCoachBalanceContent() {
    final data = _buildCoachBalance();
    final action = data.action;
    final goals = _balanceGoalStats();
    final successValue = goals.total > 0 ? '${goals.onTrack}/${goals.total}' : '${data.plus.length}';
    final successSub = goals.total > 0
        ? 'objectifs en bonne voie'
        : (data.plus.length > 1 ? 'points positifs' : 'point positif');
    final vigilanceSub = data.minus.isEmpty ? 'Rien à corriger' : data.minus.first.text;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _AppCard(
          tone: _CardTone.tint,
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(Icons.explore_outlined, size: 18, color: _colors.accentIcon),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'MA SITUATION · CAP DU MOMENT',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: AppType.micro, fontWeight: FontWeight.w900, letterSpacing: .3, color: _colors.accentStrongText),
                ),
              ),
              TextButton(
                onPressed: _openLifeReview,
                style: TextButton.styleFrom(minimumSize: const Size(0, 30), padding: const EdgeInsets.symmetric(horizontal: 8)),
                child: Text(_lifeReviewDue() ? 'Bilan à faire' : 'Bilan'),
              ),
            ]),
            const SizedBox(height: 4),
            _contractSection(),
            if (_lifeReviewDue())
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _colors.card,
                    borderRadius: BorderRadius.circular(AppRadius.l),
                    border: Border.all(color: _colors.borderTint),
                  ),
                  child: Row(children: [
                    Icon(Icons.fact_check_outlined, size: 18, color: _colors.accentIcon),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'C’est l’heure du bilan de la semaine : 3 minutes pour choisir ton défi de la semaine prochaine.',
                        style: TextStyle(fontSize: AppType.small, height: 1.3, color: _colors.textStrong),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _openLifeReview,
                      style: FilledButton.styleFrom(minimumSize: const Size(0, 36), padding: const EdgeInsets.symmetric(horizontal: 12)),
                      child: const Text('Faire le bilan'),
                    ),
                  ]),
                ),
              ),
            // La hauteur de cette ligne est déterminée par le contenu des tuiles.
            // « stretch » imposait une hauteur maximale infinie dans cette Column
            // défilante et provoquait BoxConstraints forces an infinite height.
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _balanceTile(
                background: _colors.tintSoft,
                accent: _colors.accentIcon,
                icon: Icons.check_circle_rounded,
                title: 'Mes réussites',
                value: successValue,
                sub: successSub,
                onTap: _openBalanceDetails,
              ),
              const SizedBox(width: 8),
              _balanceTile(
                background: _colors.peachBg,
                accent: _colors.goldText,
                icon: Icons.error_outline_rounded,
                title: 'Points de vigilance',
                value: '${data.minus.length}',
                sub: vigilanceSub,
                onTap: _openBalanceDetails,
              ),
            ]),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _colors.card,
                borderRadius: BorderRadius.circular(AppRadius.l),
                border: Border.all(color: _colors.borderTint),
              ),
              child: action == null
                  ? Row(children: [
                      Icon(Icons.celebration_outlined, size: 20, color: _colors.accentIcon),
                      const SizedBox(width: 8),
                      Expanded(child: Text('Tout est à jour pour le moment. Profite.', style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w700, color: _colors.textStrong))),
                    ])
                  : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Icon(Icons.track_changes_rounded, size: 20, color: _colors.accentIcon),
                        const SizedBox(width: 8),
                        Text('Mon action prioritaire', style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w900, color: _colors.accentStrongText)),
                      ]),
                      const SizedBox(height: 6),
                      Text(action.title, style: TextStyle(fontSize: AppType.bodyL, height: 1.25, fontWeight: FontWeight.w800, color: _colors.textStrong)),
                      const SizedBox(height: 2),
                      Text(action.detail, style: TextStyle(fontSize: AppType.small, height: 1.3, color: _colors.textMuted)),
                      const SizedBox(height: 8),
                      Wrap(spacing: 8, runSpacing: 6, children: [
                        FilledButton(
                          onPressed: action.onPrimary,
                          style: FilledButton.styleFrom(minimumSize: const Size(0, 38), padding: const EdgeInsets.fromLTRB(14, 0, 8, 0)),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Text(action.primaryLabel),
                            const SizedBox(width: 2),
                            const Icon(Icons.chevron_right_rounded, size: 18),
                          ]),
                        ),
                        if (action.secondaryLabel != null && action.onSecondary != null)
                          OutlinedButton(
                            onPressed: action.onSecondary,
                            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 38), padding: const EdgeInsets.symmetric(horizontal: 12)),
                            child: Text(action.secondaryLabel!),
                          ),
                      ]),
                    ]),
            ),
          ]),
        ),
        const SizedBox(height: 10),
        _progressRingsCard(),
        const SizedBox(height: 10),
        _weeklyChallengeCard(),
      ]),
    );
  }
}

class _RingData {
  final String label;
  final String sub;
  final String center;
  final String? centerUnit;
  final double? ratio;
  final Color color;
  final IconData icon;
  final VoidCallback onTap;
  const _RingData({
    required this.label,
    required this.sub,
    required this.center,
    required this.ratio,
    required this.color,
    required this.icon,
    required this.onTap,
    this.centerUnit,
  });
}

class _RingPainter extends CustomPainter {
  final double ratio;
  final Color color;
  final Color track;
  final double stroke;
  const _RingPainter({required this.ratio, required this.color, required this.track, required this.stroke});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = track;
    canvas.drawArc(rect, 0, 2 * pi, false, base);
    final clamped = ratio.clamp(0.0, 1.0).toDouble();
    if (clamped > 0) {
      final arc = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = color;
      canvas.drawArc(rect, -pi / 2, 2 * pi * clamped, false, arc);
    }
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) =>
      old.ratio != ratio || old.color != color || old.track != track || old.stroke != stroke;
}

/// Anneau de progression avec un contenu au centre.
class _RingGauge extends StatelessWidget {
  final double ratio;
  final Color color;
  final Color track;
  final double size;
  final Widget child;
  const _RingGauge({required this.ratio, required this.color, required this.track, required this.size, required this.child});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _RingPainter(ratio: ratio, color: color, track: track, stroke: 7),
        child: Padding(padding: const EdgeInsets.all(10), child: Center(child: child)),
      ),
    );
  }
}
