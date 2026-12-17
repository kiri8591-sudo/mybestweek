// V12.34.1 — Journal alimentaire quotidien et bilan hebdomadaire selon les repères fournis.
part of '../main.dart';

String _foodDiaryDateKey(DateTime date) {
  final d = DateTime(date.year, date.month, date.day);
  return '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

DateTime _foodDiaryDateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

DateTime _foodDiaryMonday(DateTime date) {
  final d = _foodDiaryDateOnly(date);
  return d.subtract(Duration(days: d.weekday - DateTime.monday));
}

const List<String> _foodDiaryWeekdays = <String>[
  'Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi', 'Dimanche',
];

const List<String> _foodDiaryWeekdaysShort = <String>[
  'Lu', 'Ma', 'Me', 'Je', 'Ve', 'Sa', 'Di',
];

class _FoodDiaryPage extends StatefulWidget {
  final DateTime initialDate;
  final Map<String, Map<String, dynamic>> initialEntries;
  final void Function(DateTime date, Map<String, dynamic> values) onSave;

  const _FoodDiaryPage({
    required this.initialDate,
    required this.initialEntries,
    required this.onSave,
  });

  @override
  State<_FoodDiaryPage> createState() => _FoodDiaryPageState();
}

class _FoodDiaryPageState extends State<_FoodDiaryPage> {
  static const List<String> _numericKeys = <String>[
    'fruitVeg',
    'dairy',
    'starchMeals',
    'proteinMeals',
    'fishMeals',
    'fattyFishMeals',
    'legumeMeals',
    'nutsHandfuls',
    'poultryGrams',
    'redMeatGrams',
    'processedMeatGrams',
    'waterMl',
    'sweetServings',
    'sugaryDrinks',
    'saltyProducts',
    'alcoholDrinks',
    'physicalMinutes',
    'strengthSessions',
  ];

  static const List<_FoodFieldSpec> _fieldSpecs = <_FoodFieldSpec>[
    _FoodFieldSpec('fruitVeg', 'Portions dans la journée', 'portions', '1 portion = environ 80 à 100 g', 20),
    _FoodFieldSpec('dairy', 'Produits laitiers', 'portions', '1 yaourt, 180 g de fromage blanc, 30 g de fromage ou 250 ml de lait', 10),
    _FoodFieldSpec('starchMeals', 'Repas avec féculents', 'repas', 'Pain, céréales, pommes de terre ou légumes secs ; selon l’appétit', 3),
    _FoodFieldSpec('proteinMeals', 'Repas avec viande, poisson ou œufs', 'repas', 'Repère du texte : 1 à 2 fois par jour', 3),
    _FoodFieldSpec('fishMeals', 'Poisson', 'portions', 'Une portion correspond à environ 100 g cuits', 5),
    _FoodFieldSpec('fattyFishMeals', 'Poisson gras', 'portions', 'Sardine, maquereau, hareng, saumon…', 5),
    _FoodFieldSpec('legumeMeals', 'Légumes secs', 'repas', 'Lentilles, pois chiches, haricots, pois cassés…', 5),
    _FoodFieldSpec('nutsHandfuls', 'Fruits à coque non salés', 'poignées', 'Petite poignée : noix, amandes, noisettes…', 5),
    _FoodFieldSpec('poultryGrams', 'Volaille', 'g', 'Poids approximatif de la portion consommée', 1000),
    _FoodFieldSpec('redMeatGrams', 'Viandes rouges et autres viandes', 'g', 'Bœuf, porc, veau, agneau, mouton, abats…', 1000),
    _FoodFieldSpec('processedMeatGrams', 'Charcuterie', 'g', 'Jambon, saucisson, pâté, lardons…', 500),
    _FoodFieldSpec('waterMl', 'Eau et infusions non sucrées', 'ml', 'Repère du texte : au moins 1 500 ml par jour', 5000),
    _FoodFieldSpec('sweetServings', 'Produits sucrés', 'portions', 'À limiter ; le texte ne fixe pas de seuil chiffré', 20),
    _FoodFieldSpec('sugaryDrinks', 'Boissons sucrées', 'verres', 'À limiter', 20),
    _FoodFieldSpec('saltyProducts', 'Produits ou plats très salés', 'portions', 'À limiter ; goûter avant de resaler', 20),
    _FoodFieldSpec('alcoholDrinks', 'Boissons alcoolisées', 'verres', 'À réduire / éviter selon les repères fournis', 20),
    _FoodFieldSpec('physicalMinutes', 'Activité physique', 'minutes', 'Repère associé : 30 minutes de marche rapide ou équivalent', 300),
    _FoodFieldSpec('strengthSessions', 'Renforcement, souplesse ou équilibre', 'séance(s)', 'Le repère senior fourni mentionne 2 à 3 séances par semaine', 3),
  ];

  late DateTime _selectedDate;
  late Map<String, Map<String, dynamic>> _allEntries;
  Map<String, String> _draft = <String, String>{};
  String? _wholegrain;
  String _view = 'Jour';

  @override
  void initState() {
    super.initState();
    final requestedDate = _foodDiaryDateOnly(widget.initialDate);
    final today = _foodDiaryDateOnly(DateTime.now());
    _selectedDate = requestedDate.isAfter(today) ? today : requestedDate;
    _allEntries = <String, Map<String, dynamic>>{
      for (final entry in widget.initialEntries.entries)
        entry.key: Map<String, dynamic>.from(entry.value),
    };
    _loadDraft();
  }

  String get _selectedKey => _foodDiaryDateKey(_selectedDate);

  Map<String, dynamic>? get _selectedEntry => _allEntries[_selectedKey];

  final Map<String, Map<String, String>> _draftsByDate = <String, Map<String, String>>{};
  final Map<String, String?> _wholegrainDraftsByDate = <String, String?>{};

  void _stashDraft() {
    _draftsByDate[_selectedKey] = Map<String, String>.from(_draft);
    _wholegrainDraftsByDate[_selectedKey] = _wholegrain;
  }

  void _loadDraft() {
    final draft = _draftsByDate[_selectedKey];
    if (draft != null) {
      _draft = Map<String, String>.from(draft);
      _wholegrain = _wholegrainDraftsByDate[_selectedKey];
      return;
    }
    final existing = _selectedEntry ?? const <String, dynamic>{};
    _draft = <String, String>{};
    for (final key in _numericKeys) {
      final raw = existing[key];
      if (raw != null) _draft[key] = '$raw';
    }
    final wholegrain = existing['wholegrain'];
    _wholegrain = wholegrain == 'oui' || wholegrain == 'non' ? '$wholegrain' : null;
  }

  int? _number(String key) {
    final value = _draft[key]?.trim() ?? '';
    return value.isEmpty ? null : int.tryParse(value);
  }

  String _dateLabel(DateTime date, {bool withYear = true}) {
    const months = <String>[
      'janvier', 'février', 'mars', 'avril', 'mai', 'juin',
      'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre',
    ];
    final weekday = _foodDiaryWeekdays[date.weekday - 1].toLowerCase();
    return '$weekday ${date.day} ${months[date.month - 1]}${withYear ? ' ${date.year}' : ''}';
  }

  void _shiftSelectedDate(int days) {
    var next = _foodDiaryDateOnly(_selectedDate.add(Duration(days: days)));
    final today = _foodDiaryDateOnly(DateTime.now());
    if (next.isAfter(today)) {
      if (_view == 'Semaine' && days > 0) {
        next = today;
      } else {
        return;
      }
    }
    setState(() {
      _stashDraft();
      _selectedDate = next;
      _loadDraft();
    });
  }

  void _selectDate(DateTime date) {
    setState(() {
      _stashDraft();
      _selectedDate = _foodDiaryDateOnly(date);
      _view = 'Jour';
      _loadDraft();
    });
  }

  void _save() {
    final values = <String, dynamic>{};
    for (final key in _numericKeys) {
      final raw = _draft[key]?.trim() ?? '';
      if (raw.isEmpty) continue; // vide = non renseigné, et non zéro
      final parsed = int.tryParse(raw);
      final spec = _fieldSpecs.firstWhere((item) => item.keyName == key);
      if (parsed != null) values[key] = parsed.clamp(0, spec.max);
    }
    if (_wholegrain != null) values['wholegrain'] = _wholegrain;
    if (values.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Renseigne au moins un repère, y compris 0 si tu n’en as pas consommé.')),
      );
      return;
    }
    values['savedAt'] = DateTime.now().toIso8601String();
    _allEntries[_selectedKey] = Map<String, dynamic>.from(values);
    _draftsByDate.remove(_selectedKey);
    _wholegrainDraftsByDate.remove(_selectedKey);
    widget.onSave(_selectedDate, values);
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Bilan alimentaire enregistré.')),
    );
  }

  Widget _field(_FoodFieldSpec spec) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(spec.label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                if (spec.hint.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      spec.hint,
                      style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 116,
            child: TextFormField(
              key: ValueKey('$_selectedKey-${spec.keyName}'),
              initialValue: _draft[spec.keyName] ?? '',
              keyboardType: TextInputType.number,
              inputFormatters: <TextInputFormatter>[FilteringTextInputFormatter.digitsOnly],
              textAlign: TextAlign.end,
              decoration: InputDecoration(
                isDense: true,
                hintText: '—',
                suffixText: spec.unit,
                filled: true,
                fillColor: Theme.of(context).colorScheme.surface.withOpacity(.75),
                contentPadding: const EdgeInsets.symmetric(horizontal: 9, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(11),
                  borderSide: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(11),
                  borderSide: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
                ),
              ),
              onChanged: (value) => _draft[spec.keyName] = value,
            ),
          ),
        ],
      ),
    );
  }

  Widget _section(String title, String subtitle, List<Widget> children, IconData icon) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(13, 12, 13, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 19, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 7),
                Expanded(child: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900))),
              ],
            ),
            const SizedBox(height: 3),
            Text(subtitle, style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant)),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _wholegrainSelector() {
    Widget choice(String label, String? value) {
      final selected = _wholegrain == value;
      return ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => setState(() => _wholegrain = value),
        visualDensity: VisualDensity.compact,
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Au moins un féculent complet', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
          Text(
            'Pain complet, pâtes complètes, riz complet ou autre céréale complète.',
            style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 5),
          Wrap(spacing: 6, children: [
            choice('Non renseigné', null),
            choice('Oui', 'oui'),
            choice('Non', 'non'),
          ]),
        ],
      ),
    );
  }

  List<_FoodDayIndicator> _dailyIndicators() {
    final result = <_FoodDayIndicator>[];
    void add(String key, String label, String value, String detail, bool? reached) {
      if (_number(key) != null) result.add(_FoodDayIndicator(label, value, detail, reached));
    }

    final fruitVeg = _number('fruitVeg');
    add('fruitVeg', 'Fruits et légumes', '${fruitVeg ?? 0}/5 portions', 'Objectif de repère : au moins 5 portions (80 à 100 g chacune).', fruitVeg == null ? null : fruitVeg >= 5);
    final dairy = _number('dairy');
    add('dairy', 'Produits laitiers', '${dairy ?? 0}/2 portions', 'Repère adulte repris dans la synthèse PNNS fournie : 2 par jour.', dairy == null ? null : dairy >= 2);
    final protein = _number('proteinMeals');
    add('proteinMeals', 'Viande, poisson ou œufs', '${protein ?? 0} repas', 'Le texte indique 1 à 2 fois par jour.', protein == null ? null : protein >= 1 && protein <= 2);
    final nuts = _number('nutsHandfuls');
    add('nutsHandfuls', 'Fruits à coque', '${nuts ?? 0} poignée(s)', 'Repère : une petite poignée non salée par jour.', nuts == null ? null : nuts >= 1);
    final water = _number('waterMl');
    add('waterMl', 'Eau', water == null ? '' : '${(water / 1000).toStringAsFixed(1).replaceAll('.', ',')} L', 'Repère fourni : au moins 1,5 litre par jour.', water == null ? null : water >= 1500);
    final activity = _number('physicalMinutes');
    add('physicalMinutes', 'Activité physique', '${activity ?? 0} min', 'Repère associé : au moins 30 minutes de marche rapide ou équivalent.', activity == null ? null : activity >= 30);
    if (_wholegrain != null) {
      result.add(_FoodDayIndicator(
        'Féculents complets',
        _wholegrain == 'oui' ? 'Oui' : 'Non',
        'Repère : en consommer au moins une fois par jour.',
        _wholegrain == 'oui',
      ));
    }
    return result;
  }

  Widget _dailyAssessment() {
    final indicators = _dailyIndicators();
    if (indicators.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(13),
          child: Text('Renseigne quelques quantités puis enregistre la journée : le bilan se construira à partir des données réellement saisies.'),
        ),
      );
    }
    final reached = indicators.where((item) => item.reached == true).length;
    final assessed = indicators.where((item) => item.reached != null).length;
    return Card(
      margin: const EdgeInsets.only(top: 2, bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.fact_check_outlined, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 7),
                const Expanded(child: Text('Lecture de la journée', style: TextStyle(fontWeight: FontWeight.w900))),
                Text('$reached/$assessed', style: const TextStyle(fontWeight: FontWeight.w900)),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Repères chiffrés renseignés et atteints. Les champs laissés vides ne sont pas comptés comme des écarts.',
              style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            for (final item in indicators) _dailyIndicatorRow(item),
            const SizedBox(height: 4),
            Text(
              'Féculents : ${_number('starchMeals') == null ? 'non renseigné' : '${_number('starchMeals')} repas sur la journée'}. '
              'Les produits sucrés, le sel et les graisses sont à limiter, mais ne sont pas notés sans mesure fiable.',
              style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dailyIndicatorRow(_FoodDayIndicator item) {
    final color = item.reached == true
        ? Colors.green.shade700
        : item.reached == false
            ? Colors.orange.shade800
            : Theme.of(context).colorScheme.onSurfaceVariant;
    final status = item.reached == true
        ? 'Atteint'
        : item.reached == false
            ? 'À renforcer'
            : 'Non évalué';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            item.reached == true
                ? Icons.check_circle_rounded
                : item.reached == false
                    ? Icons.info_outline_rounded
                    : Icons.remove_circle_outline,
            size: 17,
            color: color,
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(item.label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12))),
                    Text('${item.value} · $status', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11, color: color)),
                  ],
                ),
                Text(item.detail, style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Map<String, dynamic>?> _weekEntries() {
    final monday = _foodDiaryMonday(_selectedDate);
    return List<Map<String, dynamic>?>.generate(7, (index) {
      final date = monday.add(Duration(days: index));
      return _allEntries[_foodDiaryDateKey(date)];
    });
  }

  int? _entryInt(Map<String, dynamic>? entry, String key) {
    if (entry == null || entry[key] == null) return null;
    final value = entry[key];
    if (value is num) return value.toInt();
    return int.tryParse('$value');
  }

  List<Map<String, dynamic>> _knownValues(String key) {
    return <Map<String, dynamic>>[
      for (final entry in _weekEntries())
        if (entry != null && _entryInt(entry, key) != null) entry,
    ];
  }

  int _sumWeek(String key) => _knownValues(key).fold<int>(0, (sum, entry) => sum + (_entryInt(entry, key) ?? 0));

  double? _averageWeek(String key) {
    final known = _knownValues(key);
    if (known.isEmpty) return null;
    return known.fold<int>(0, (sum, entry) => sum + (_entryInt(entry, key) ?? 0)) / known.length;
  }

  Widget _weeklyMetric({
    required String title,
    required String value,
    required String detail,
    required bool? reached,
    bool informational = false,
  }) {
    final color = reached == true
        ? Colors.green.shade700
        : reached == false
            ? Colors.orange.shade800
            : Theme.of(context).colorScheme.onSurfaceVariant;
    final status = informational
        ? 'Repère descriptif'
        : reached == true
            ? 'Atteint'
            : reached == false
                ? 'À renforcer'
                : 'Partiel / non évalué';
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(11),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w900))),
                Text(status, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11, color: color)),
              ],
            ),
            const SizedBox(height: 3),
            Text(value, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
            Text(detail, style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }

  Widget _weeklyOverview() {
    final monday = _foodDiaryMonday(_selectedDate);
    final entries = _weekEntries();
    final recordedDays = entries.whereType<Map<String, dynamic>>().length;
    final fruitAvg = _averageWeek('fruitVeg');
    final dairyAvg = _averageWeek('dairy');
    final proteinAvg = _averageWeek('proteinMeals');
    final starchAvg = _averageWeek('starchMeals');
    final waterAvg = _averageWeek('waterMl');
    final nutsAvg = _averageWeek('nutsHandfuls');
    final wholegrainDays = entries.where((entry) => entry?['wholegrain'] == 'oui').length;
    final wholegrainCoverage = entries.where((entry) => entry != null && entry.containsKey('wholegrain')).length;
    final fishCoverage = _knownValues('fishMeals').length;
    final fishTotal = _sumWeek('fishMeals');
    final fattyFishTotal = _sumWeek('fattyFishMeals');
    final fattyFishCoverage = _knownValues('fattyFishMeals').length;
    final legumeCoverage = _knownValues('legumeMeals').length;
    final legumeTotal = _sumWeek('legumeMeals');
    final redCoverage = _knownValues('redMeatGrams').length;
    final processedCoverage = _knownValues('processedMeatGrams').length;
    final redMeatTotal = _sumWeek('redMeatGrams');
    final poultryTotal = _sumWeek('poultryGrams');
    final poultryCoverage = _knownValues('poultryGrams').length;
    final processedTotal = _sumWeek('processedMeatGrams');
    final activityCoverage = _knownValues('physicalMinutes').length;
    final activeDays = _knownValues('physicalMinutes').where((entry) => (_entryInt(entry, 'physicalMinutes') ?? 0) >= 30).length;
    final strengthCoverage = _knownValues('strengthSessions').length;
    final strengthTotal = _sumWeek('strengthSessions');

    bool? fullWeekCheck(String key, bool Function(double value) test) {
      final avg = _averageWeek(key);
      if (avg == null || _knownValues(key).length < 7) return null;
      return _weekEntries().every((entry) {
        final value = _entryInt(entry, key);
        return value != null && test(value.toDouble());
      });
    }

    String avgText(double? value, String unit) =>
        value == null ? '—' : '${value.toStringAsFixed(1).replaceAll('.', ',')} $unit / jour renseigné';

    final weekEnd = monday.add(const Duration(days: 6));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: Padding(
            padding: const EdgeInsets.all(13),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('BILAN DE LA SEMAINE', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: .4)),
                const SizedBox(height: 5),
                Text(
                  'Du ${monday.day.toString().padLeft(2, '0')}/${monday.month.toString().padLeft(2, '0')} au ${weekEnd.day.toString().padLeft(2, '0')}/${weekEnd.month.toString().padLeft(2, '0')}/${weekEnd.year}',
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 4),
                Text(
                  '$recordedDays jour(s) sur 7 avec au moins une donnée saisie. Les jours et champs non renseignés ne sont jamais assimilés à zéro.',
                  style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
        _weeklyMetric(
          title: 'Fruits et légumes',
          value: '${avgText(fruitAvg, 'portions')} · ${_knownValues('fruitVeg').length}/7 jours saisis',
          detail: 'Objectif quotidien : au moins 5 portions. La moyenne est calculée uniquement sur les jours où cette donnée est renseignée.',
          reached: fullWeekCheck('fruitVeg', (value) => value >= 5),
        ),
        _weeklyMetric(
          title: 'Produits laitiers',
          value: '${avgText(dairyAvg, 'portions')} · ${_knownValues('dairy').length}/7 jours saisis',
          detail: 'Repère adulte de la synthèse PNNS fournie : 2 par jour.',
          reached: fullWeekCheck('dairy', (value) => value >= 2),
        ),
        _weeklyMetric(
          title: 'Repas avec viande, poisson ou œufs',
          value: '${avgText(proteinAvg, 'repas')} · ${_knownValues('proteinMeals').length}/7 jours saisis',
          detail: 'Le texte fourni indique 1 à 2 fois par jour. Les jours non renseignés ne sont pas comptés comme zéro.',
          reached: fullWeekCheck('proteinMeals', (value) => value >= 1 && value <= 2),
        ),
        _weeklyMetric(
          title: 'Féculents',
          value: '${avgText(starchAvg, 'repas')} · ${_knownValues('starchMeals').length}/7 jours saisis',
          detail: 'Le texte recommande leur présence aux repas, selon l’appétit. La saisie compte le nombre de repas où ils sont présents, sans imposer de grammage.',
          reached: null,
          informational: true,
        ),
        _weeklyMetric(
          title: 'Poisson',
          value: fishCoverage == 0
              ? '—'
              : '$fishTotal portion(s) relevée(s) · ${fattyFishCoverage == 0 ? 'type de poisson non renseigné' : 'dont $fattyFishTotal poisson(s) gras ($fattyFishCoverage/7 jours)'}',
          detail: 'Objectif hebdomadaire : au moins 2 portions, avec alternance de poissons gras et maigres. Le repère est déjà atteint dès 2 portions ; sinon, la semaine reste à compléter.',
          reached: fishTotal >= 2 ? true : fishCoverage < 7 ? null : false,
        ),
        _weeklyMetric(
          title: 'Légumes secs',
          value: legumeCoverage == 0 ? '—' : '$legumeTotal repas avec légumes secs sur $legumeCoverage jour(s) renseigné(s)',
          detail: 'Objectif hebdomadaire : au moins 2 fois. Le repère est déjà atteint dès 2 repas ; sinon, la semaine reste à compléter.',
          reached: legumeTotal >= 2 ? true : legumeCoverage < 7 ? null : false,
        ),
        _weeklyMetric(
          title: 'Fruits à coque non salés',
          value: '${avgText(nutsAvg, 'poignée(s)')} · ${_knownValues('nutsHandfuls').length}/7 jours saisis',
          detail: 'Repère : une petite poignée par jour.',
          reached: fullWeekCheck('nutsHandfuls', (value) => value >= 1),
        ),
        _weeklyMetric(
          title: 'Eau et infusions',
          value: waterAvg == null ? '—' : '${(waterAvg / 1000).toStringAsFixed(1).replaceAll('.', ',')} L / jour renseigné',
          detail: 'Repère fourni : au moins 1,5 litre par jour. Les boissons sucrées et alcoolisées sont suivies séparément.',
          reached: fullWeekCheck('waterMl', (value) => value >= 1500),
        ),
        _weeklyMetric(
          title: 'Viandes rouges et autres viandes',
          value: redCoverage == 0 ? '—' : '$redMeatTotal g relevés sur $redCoverage jour(s)',
          detail: 'Plafond hebdomadaire du texte : 500 g pour bœuf, porc, veau, mouton, agneau et abats. La volaille est suivie séparément.',
          reached: redCoverage < 7 ? (redMeatTotal > 500 ? false : null) : redMeatTotal <= 500,
        ),
        _weeklyMetric(
          title: 'Volaille',
          value: poultryCoverage == 0 ? '—' : '$poultryTotal g relevés sur $poultryCoverage jour(s)',
          detail: 'Le texte recommande de privilégier la volaille ; aucun plafond chiffré n’est fixé dans le référentiel fourni.',
          reached: null,
          informational: true,
        ),
        _weeklyMetric(
          title: 'Charcuterie',
          value: processedCoverage == 0 ? '—' : '$processedTotal g relevés sur $processedCoverage jour(s)',
          detail: 'Plafond hebdomadaire du texte : 150 g. Une conclusion fiable demande 7 jours de saisie.',
          reached: processedCoverage < 7 ? (processedTotal > 150 ? false : null) : processedTotal <= 150,
        ),
        _weeklyMetric(
          title: 'Féculents complets',
          value: '$wholegrainDays jour(s) avec au moins un féculent complet · $wholegrainCoverage/7 jours renseignés',
          detail: 'Repère : aller vers les féculents complets au moins une fois par jour.',
          reached: wholegrainCoverage < 7 ? null : wholegrainDays == 7,
        ),
        _weeklyMetric(
          title: 'Activité physique',
          value: '$activeDays jour(s) à 30 minutes ou plus · $activityCoverage/7 jours renseignés',
          detail: 'Repère adulte : 30 minutes de marche rapide ou équivalent par jour. Pour les seniors, le texte ajoute renforcement, souplesse et équilibre 2 à 3 fois par semaine.',
          reached: activityCoverage < 7 ? null : activeDays == 7,
        ),
        _weeklyMetric(
          title: 'Renforcement, souplesse et équilibre',
          value: strengthCoverage == 0 ? '—' : '$strengthTotal séance(s) sur $strengthCoverage jour(s) renseigné(s)',
          detail: 'Repère senior du texte fourni : 2 à 3 séances par semaine.',
          reached: strengthTotal >= 2 ? true : strengthCoverage < 7 ? null : false,
        ),
        Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('À limiter, sans note artificielle', style: TextStyle(fontWeight: FontWeight.w900)),
                const SizedBox(height: 4),
                Text(
                  'Produits sucrés : ${_knownValues('sweetServings').isEmpty ? '—' : '${_sumWeek('sweetServings')} portion(s) (${_knownValues('sweetServings').length}/7 jours)'} · '
                  'boissons sucrées : ${_knownValues('sugaryDrinks').isEmpty ? '—' : '${_sumWeek('sugaryDrinks')} verre(s) (${_knownValues('sugaryDrinks').length}/7)'} · '
                  'produits très salés : ${_knownValues('saltyProducts').isEmpty ? '—' : '${_sumWeek('saltyProducts')} portion(s) (${_knownValues('saltyProducts').length}/7)'} · '
                  'alcool : ${_knownValues('alcoholDrinks').isEmpty ? '—' : '${_sumWeek('alcoholDrinks')} verre(s) (${_knownValues('alcoholDrinks').length}/7)'}.',
                  style: const TextStyle(fontSize: 12, height: 1.35),
                ),
                const SizedBox(height: 4),
                Text(
                  'Le référentiel fourni recommande de limiter ces consommations mais ne donne pas de seuil chiffré quotidien pour les produits sucrés ou salés. Les totaux sont donc descriptifs, pas une note de conformité.',
                  style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        const Text('Détail jour par jour', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
        const SizedBox(height: 6),
        for (var i = 0; i < 7; i++)
          _weekDayRow(monday.add(Duration(days: i)), entries[i]),
        const SizedBox(height: 8),
        _referenceNote(),
      ],
    );
  }

  Widget _weekDayRow(DateTime date, Map<String, dynamic>? entry) {
    final fruit = _entryInt(entry, 'fruitVeg');
    final water = _entryInt(entry, 'waterMl');
    final fish = _entryInt(entry, 'fishMeals');
    final isFuture = date.isAfter(_foodDiaryDateOnly(DateTime.now()));
    final subtitle = isFuture
        ? 'À venir'
        : entry == null
            ? 'Aucune saisie'
        : <String>[
            if (fruit != null) '🍎 $fruit portions de fruits/légumes',
            if (water != null) '💧 ${(water / 1000).toStringAsFixed(1)} L',
            if (fish != null) '🐟 $fish portion(s) de poisson',
          ].join(' · ').isEmpty
            ? 'Journée enregistrée · autres repères à compléter'
            : <String>[
                if (fruit != null) '🍎 $fruit portions',
                if (water != null) '💧 ${(water / 1000).toStringAsFixed(1)} L',
                if (fish != null) '🐟 $fish poisson',
              ].join(' · ');
    return Card(
      margin: const EdgeInsets.only(bottom: 5),
      child: ListTile(
        dense: true,
        onTap: date.isAfter(_foodDiaryDateOnly(DateTime.now())) ? null : () => _selectDate(date),
        leading: CircleAvatar(
          radius: 16,
          child: Text(_foodDiaryWeekdaysShort[date.weekday - 1], style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900)),
        ),
        title: Text(_dateLabel(date, withYear: false), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
        subtitle: Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
        trailing: Icon(
          isFuture
              ? Icons.schedule
              : entry == null
                  ? Icons.add_circle_outline
                  : Icons.edit_outlined,
          size: 18,
        ),
      ),
    );
  }

  Widget _referenceNote() {
    return Card(
      color: Theme.of(context).colorScheme.surface,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Repères utilisés', style: TextStyle(fontWeight: FontWeight.w900)),
            const SizedBox(height: 5),
            const Text(
              '• Au moins 5 portions de fruits et légumes par jour (80 à 100 g chacune).\n'
              '• 2 produits laitiers par jour pour un adulte ; féculents aux repas, en privilégiant le complet au moins une fois par jour.\n'
              '• Poisson au moins 2 fois par semaine ; légumes secs au moins 2 fois par semaine ; une petite poignée de fruits à coque non salés par jour.\n'
              '• Limiter les viandes autres que la volaille à 500 g par semaine et la charcuterie à 150 g par semaine.\n'
              '• Eau : au moins 1,5 litre par jour ; activité physique : 30 minutes de marche rapide ou équivalent.\n'
              '• Pour les seniors (65 ans et plus) : ajouter renforcement musculaire, assouplissement et équilibre 2 à 3 fois par semaine.',
              style: TextStyle(fontSize: 11, height: 1.4),
            ),
            const SizedBox(height: 5),
            Text(
              'Le texte transmis mentionne aussi 500 à 700 g de féculents par jour, sans préciser clairement s’il s’agit du poids cru ou cuit : cette quantité n’est donc pas utilisée comme seuil automatique. '
              'Le bilan ne calcule pas les calories, la part de lipides, les acides gras saturés ni le sel réellement consommé : ces calculs demanderaient un journal détaillé des aliments et de leurs étiquettes.',
              style: TextStyle(fontSize: 11, height: 1.35, color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final monday = _foodDiaryMonday(_selectedDate);
    final weekEnd = monday.add(const Duration(days: 6));
    final hasSavedEntry = _selectedEntry != null;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mon alimentation'),
        actions: [
          IconButton(
            tooltip: 'Voir les repères utilisés',
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              showDragHandle: true,
              isScrollControlled: true,
              builder: (_) => SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: _referenceNote(),
                ),
              ),
            ),
            icon: const Icon(Icons.info_outline_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Row(
              children: [
                Expanded(
                  child: SegmentedButton<String>(
                    segments: const <ButtonSegment<String>>[
                      ButtonSegment<String>(value: 'Jour', label: Text('Jour'), icon: Icon(Icons.today_outlined)),
                      ButtonSegment<String>(value: 'Semaine', label: Text('Semaine'), icon: Icon(Icons.date_range_outlined)),
                    ],
                    selected: <String>{_view},
                    showSelectedIcon: false,
                    onSelectionChanged: (selection) => setState(() {
                      _stashDraft();
                      _view = selection.first;
                    }),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 2, 10, 7),
            child: Row(
              children: [
                IconButton(
                  tooltip: _view == 'Jour' ? 'Jour précédent' : 'Semaine précédente',
                  onPressed: () => _shiftSelectedDate(_view == 'Jour' ? -1 : -7),
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        _view == 'Jour'
                            ? _dateLabel(_selectedDate)
                            : 'Du ${monday.day.toString().padLeft(2, '0')}/${monday.month.toString().padLeft(2, '0')} au ${weekEnd.day.toString().padLeft(2, '0')}/${weekEnd.month.toString().padLeft(2, '0')}/${weekEnd.year}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
                      ),
                      if (_view == 'Jour')
                        Text(
                          hasSavedEntry ? 'Bilan enregistré · modifiable' : 'Aucune saisie pour cette journée',
                          style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: _view == 'Jour' ? 'Jour suivant' : 'Semaine suivante',
                  onPressed: _view == 'Jour'
                      ? (_selectedDate.isBefore(_foodDiaryDateOnly(DateTime.now())) ? () => _shiftSelectedDate(1) : null)
                      : (_foodDiaryMonday(_selectedDate).isBefore(_foodDiaryMonday(DateTime.now())) ? () => _shiftSelectedDate(7) : null),
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
          ),
          Expanded(
            child: _view == 'Jour'
                ? _dailyView()
                : ListView(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
                    children: [_weeklyOverview()],
                  ),
          ),
        ],
      ),
      floatingActionButton: _view == 'Jour'
          ? FloatingActionButton.extended(
              onPressed: _save,
              icon: const Icon(Icons.save_outlined),
              label: const Text('Enregistrer'),
            )
          : null,
    );
  }

  Widget _dailyView() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 90),
      children: [
        Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.edit_note_rounded, color: Theme.of(context).colorScheme.primary, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Saisis les quantités consommées. Un champ vide signifie « non renseigné » ; saisis 0 si tu n’en as pas consommé. Le bilan ne transforme pas une donnée manquante en écart.',
                    style: TextStyle(fontSize: 12, height: 1.35, color: Theme.of(context).colorScheme.onSurfaceVariant),
                  ),
                ),
              ],
            ),
          ),
        ),
        _section(
          'Végétaux et fibres',
          'Les repères portent sur les portions et la variété, pas sur un comptage de calories.',
          <Widget>[
            _field(_fieldSpecs[0]),
            _field(_fieldSpecs[6]),
            _field(_fieldSpecs[7]),
            _wholegrainSelector(),
          ],
          Icons.spa_outlined,
        ),
        _section(
          'Équilibre des repas',
          'Les féculents sont à adapter à l’appétit et présents aux repas ; le texte propose aussi 1 à 2 prises de viande, poisson ou œufs par jour.',
          <Widget>[
            _field(_fieldSpecs[1]),
            _field(_fieldSpecs[2]),
            _field(_fieldSpecs[3]),
          ],
          Icons.restaurant_outlined,
        ),
        _section(
          'Poissons et viandes',
          'Poisson : environ 100 g cuits par portion. Les plafonds de viande et de charcuterie se vérifient sur la semaine.',
          <Widget>[
            _field(_fieldSpecs[4]),
            _field(_fieldSpecs[5]),
            _field(_fieldSpecs[8]),
            _field(_fieldSpecs[9]),
            _field(_fieldSpecs[10]),
          ],
          Icons.restaurant_outlined,
        ),
        _section(
          'Boissons et consommations à limiter',
          'L’eau est la boisson indispensable. Le texte donne un repère de 8 g de sel maximum par jour, mais le journal ne mesure pas le sel réellement ajouté ou contenu dans les aliments.',
          <Widget>[
            _field(_fieldSpecs[11]),
            _field(_fieldSpecs[12]),
            _field(_fieldSpecs[13]),
            _field(_fieldSpecs[14]),
            _field(_fieldSpecs[15]),
          ],
          Icons.local_drink_outlined,
        ),
        _section(
          'Mouvement',
          'Ce repère complète le bilan alimentaire : au moins 30 minutes par jour pour les adultes.',
          <Widget>[
            _field(_fieldSpecs[16]),
            _field(_fieldSpecs[17]),
          ],
          Icons.directions_walk_outlined,
        ),
        _dailyAssessment(),
        _referenceNote(),
      ],
    );
  }
}

class _FoodFieldSpec {
  final String keyName;
  final String label;
  final String unit;
  final String hint;
  final int max;

  const _FoodFieldSpec(this.keyName, this.label, this.unit, this.hint, this.max);
}

class _FoodDayIndicator {
  final String label;
  final String value;
  final String detail;
  final bool? reached;

  const _FoodDayIndicator(this.label, this.value, this.detail, this.reached);
}

extension _NutritionFoodDiaryPart on _MaBelleSemaineAppState {
  void _openFoodDiary(DateTime date) {
    final navigatorContext = _navigatorKey.currentContext;
    if (navigatorContext == null) return;
    final snapshot = <String, Map<String, dynamic>>{
      for (final entry in _foodDiaryEntries.entries)
        entry.key: Map<String, dynamic>.from(entry.value),
    };
    Navigator.of(navigatorContext).push(
      MaterialPageRoute<void>(
        builder: (_) => _FoodDiaryPage(
          initialDate: date,
          initialEntries: snapshot,
          onSave: (savedDate, values) {
            final key = _foodDiaryDateKey(savedDate);
            setState(() {
              _foodDiaryEntries[key] = Map<String, dynamic>.from(values);
            });
            _queueLocalStatePersist();
          },
        ),
      ),
    );
  }
}
