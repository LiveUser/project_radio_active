// ignore_for_file: use_build_context_synchronously

import 'package:material_ui/material_ui.dart';
import 'package:project_radio_active/functions.dart';
import 'package:project_radio_active/widgets.dart';
import 'package:toastification/toastification.dart';

class ContestCreator extends StatefulWidget {
  const ContestCreator({
    super.key,
    required this.password,
    this.existingContest, // null = create, non-null = edit
  });
  final String password;
  final Map<String, dynamic>? existingContest;

  @override
  State<ContestCreator> createState() => _ContestCreatorState();
}

class _ContestCreatorState extends State<ContestCreator> {
  // -------------------------------------------------------------------------
  // Unified catalog
  //
  // Every entry in this catalog is computable from data the entry page
  // already collects or infers:
  //   - callSign        (country/DXCC/continent/zones via prefix lookup)
  //   - country         (explicit field, else inferred from callSign)
  //   - band, mode      (dropdown values)
  //   - frequency, power
  //   - stationType     (Stationary / Mobile toggle)
  //   - dateTime        (UTC, checked against the contest window)
  //   - prior entries   (for `duplicate` and every `unique*`)
  //
  // The same catalog powers both the rubric editor and the multipliers
  // editor. In the rubric an item means "award N points for a matching
  // contact"; in multipliers it means "multiply a matching contact's score
  // by N".
  //
  // Deliberately omitted (no data source on the entry page):
  //   - `portable`, `field`   (no toggle for either)
  //   - `outOfGridSquare`, `uniqueGridSquare`  (grid never collected)
  // -------------------------------------------------------------------------

  static const Map<String, num> _catalog = {
    // Contact confirmation state.
    "confirmed": 2,
    "unconfirmed": 1,

    // Band-specific — mirrors the entry page's band dropdown exactly.
    "band:160m": 2,
    "band:80m": 2,
    "band:60m": 2,
    "band:40m": 2,
    "band:30m": 2,
    "band:20m": 2,
    "band:17m": 2,
    "band:15m": 2,
    "band:12m": 2,
    "band:10m": 2,
    "band:6m": 2,
    "band:2m": 2,
    "band:1.25m": 2,
    "band:70cm": 2,
    "band:33cm": 2,
    "band:23cm": 2,

    // Mode-specific — subset of the entry page's mode dropdown that has
    // well-known contest scoring. Add more here if you want per-mode
    // scoring for other modes.
    "mode:SSB": 1,
    "mode:USB": 1,
    "mode:LSB": 1,
    "mode:CW": 3,
    "mode:FM": 1,
    "mode:AM": 1,
    "mode:RTTY": 2,
    "mode:PSK31": 2,
    "mode:PSK63": 2,
    "mode:FT8": 1,
    "mode:FT4": 1,
    "mode:JT65": 1,
    "mode:MFSK": 1,

    // Station / power attributes — from the entry's station type, power
    // field, and/or call-sign suffix.
    "qrp": 2,
    "qro": 0,
    "mobile": 1,
    "stationary": 1,

    // Log integrity checks.
    "duplicate": 0,
    "outOfWindow": 0,

    // Geo comparisons — entry's country vs operator's inferred
    // country/continent.
    "outOfRegion": 1.5,
    "outOfCountry": 2,
    "outOfContinent": 3,
    "sameRegion": 1.0,
    "sameCountry": 1.0,
    "sameContinent": 1.0,
    "dxccEntity": 1.3,
    "cqZone": 1.2,
    "ituZone": 1.1,

    // Uniqueness across the whole log — inferred from entry fields.
    "uniqueDXCC": 1.3,
    "uniqueZone": 1.2,
    "uniquePrefix": 1.2,
    "uniqueState": 1.2,
    "uniqueProvince": 1.2,
    "uniqueCallSign": 1.2,
    "uniqueBand": 1.5,
    "uniqueMode": 1.5,
  };

  static const Set<String> _mandatoryRubricKeys = {
    "confirmed",
    "unconfirmed",
  };

  static const Map<String, num> _defaultRubric = {
    "confirmed": 2,
    "unconfirmed": 1,
  };

  // A reasonable starting point. Multipliers remain optional — the user can
  // delete every row and save with an empty multipliers map.
  static const Map<String, num> _defaultMultipliers = {
    "outOfRegion": 1.5,
    "outOfCountry": 2,
    "outOfContinent": 3,
  };

  // -------------------------------------------------------------------------

  final contestName = TextEditingController();
  final toleranceInMinutes = TextEditingController();
  final rules = TextEditingController();
  final description = TextEditingController();
  DateTimeRange? eventDuration;

  Map<String, num> rubric = {};
  Map<String, num> multipliers = {};

  bool submitting = false;

  bool get isEditing => widget.existingContest != null;

  static DateTime _toDate(dynamic v) =>
      (v is DateTime ? v : DateTime.parse(v as String)).toLocal();

  static Map<String, num> _readNumMap(dynamic raw, Map<String, num> fallback) {
    if (raw is Map && raw.isNotEmpty) {
      final parsed = <String, num>{};
      raw.forEach((key, value) {
        final num? n =
            value is num ? value : num.tryParse(value?.toString() ?? "");
        if (n != null) parsed[key.toString()] = n;
      });
      if (parsed.isNotEmpty) return parsed;
    }
    return Map<String, num>.from(fallback);
  }

  @override
  void initState() {
    super.initState();
    final c = widget.existingContest;
    if (c != null) {
      contestName.text = c["contestName"] ?? "";
      toleranceInMinutes.text = c["toleranceInMinutes"].toString();
      rules.text = c["rules"] ?? "";
      description.text = c["description"] ?? "";
      eventDuration = DateTimeRange(
        start: _toDate(c["from"]),
        end: _toDate(c["to"]),
      );
      rubric = _readNumMap(c["rubric"], _defaultRubric);
      // Multipliers are optional — allow an empty stored map to round-trip.
      multipliers = _readNumMap(c["multipliers"], const {});
    } else {
      rubric = Map<String, num>.from(_defaultRubric);
      multipliers = Map<String, num>.from(_defaultMultipliers);
    }
    for (final key in _mandatoryRubricKeys) {
      rubric.putIfAbsent(key, () => _catalog[key] ?? 0);
    }
  }

  @override
  void dispose() {
    contestName.dispose();
    toleranceInMinutes.dispose();
    rules.dispose();
    description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: appBar(),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          spacing: 10,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: contestName,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      label: Text("Contest Name"),
                      focusColor: Colors.redAccent,
                    ),
                  ),
                ),
              ],
            ),
            EventDurationPicker(
              initialRange: eventDuration,
              onChange: (newRange) {
                eventDuration = newRange;
              },
            ),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: toleranceInMinutes,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      label: Text("Tolerance in minutes"),
                      focusColor: Colors.redAccent,
                    ),
                  ),
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: rules,
                    keyboardType: TextInputType.multiline,
                    maxLines: null,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      label: Text("Rules"),
                      focusColor: Colors.redAccent,
                    ),
                  ),
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: description,
                    keyboardType: TextInputType.multiline,
                    maxLines: null,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      label: Text("Description"),
                      focusColor: Colors.redAccent,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            const Divider(),
            const SizedBox(height: 10),
            _KeyValueEditor(
              title: "Scoring rubric",
              subtitle:
                  "Points awarded per matching contact. `confirmed` and "
                  "`unconfirmed` are required and cannot be removed. Any "
                  "`band:<name>` or `mode:<name>` row awards its points when "
                  "the contact's band/mode matches. Rows like `outOfCountry` "
                  "or `uniqueBand` add bonus points for those contacts. Same "
                  "option set as the multipliers section below.",
              valueLabel: "Points",
              catalog: _catalog,
              initial: rubric,
              defaults: _defaultRubric,
              mandatoryKeys: _mandatoryRubricKeys,
              onChanged: (values) => rubric = values,
            ),
            _infoNote(
              "Band and mode values match the entry page's selectable "
              "options. `qrp` / `qro` come from the entry's power field "
              "and/or the worked call's `/QRP` suffix. `mobile` / "
              "`stationary` come from the entry's Stationary/Mobile toggle. "
              "`duplicate` fires when the same call/band/mode is already in "
              "your log; `outOfWindow` fires when the entry's UTC timestamp "
              "falls outside the contest window.",
            ),
            const SizedBox(height: 10),
            const Divider(),
            const SizedBox(height: 10),
            _KeyValueEditor(
              title: "Multipliers (optional)",
              subtitle:
                  "Optional multipliers applied to qualifying contacts. "
                  "Leave empty if this contest doesn't use multipliers. "
                  "Every multiplier is drawn from the same option set as the "
                  "rubric — in this section a matching row multiplies a "
                  "contact's score instead of adding to it.",
              valueLabel: "Factor",
              catalog: _catalog,
              initial: multipliers,
              defaults: _defaultMultipliers,
              mandatoryKeys: const <String>{},
              onChanged: (values) => multipliers = values,
            ),
            _infoNote(
              "Geo multipliers (`outOf*`, `same*`, `dxccEntity`, `cqZone`, "
              "`ituZone`) compare each entry's country to your own country "
              "and continent, inferred from your operator call sign. "
              "`unique*` multipliers credit only the first occurrence of the "
              "corresponding value in your log. `uniqueState` / "
              "`uniqueProvince` currently only resolve to Alaska, Hawaii, "
              "and Puerto Rico — other entities won't trigger them.",
            ),
            const SizedBox(height: 20),
            GestureDetector(
              onTap: () async {
                if (!submitting) {
                  submitting = true;
                  try {
                    if (contestName.text.isEmpty) {
                      throw "Contest name field cannot be empty";
                    }
                    if (eventDuration == null) {
                      throw "Must select event duration";
                    }
                    final toleranceInMinutesAsInt =
                        int.tryParse(toleranceInMinutes.text);
                    if (toleranceInMinutesAsInt == null) {
                      throw "Tolerance in minutes must be an integer";
                    }
                    if (rules.text.isEmpty || description.text.isEmpty) {
                      throw "Rules and description cannot be empty.";
                    }
                    if (rubric.isEmpty) {
                      throw "Rubric must contain at least one entry";
                    }
                    for (final key in _mandatoryRubricKeys) {
                      if (!rubric.containsKey(key)) {
                        throw "Rubric must include a value for '$key'";
                      }
                    }
                    // Multipliers intentionally not required — empty is valid.

                    if (isEditing) {
                      await updateContest(
                        password: widget.password,
                        uuid: widget.existingContest!["uuid"],
                        contestName: contestName.text,
                        from: eventDuration!.start,
                        to: eventDuration!.end,
                        toleranceInMinutes: toleranceInMinutesAsInt,
                        rules: rules.text,
                        description: description.text,
                        rubric: Map<String, dynamic>.from(rubric),
                        multipliers: Map<String, dynamic>.from(multipliers),
                      );
                    } else {
                      await addContest(
                        password: widget.password,
                        contestName: contestName.text,
                        from: eventDuration!.start,
                        to: eventDuration!.end,
                        toleranceInMinutes: toleranceInMinutesAsInt,
                        rules: rules.text,
                        description: description.text,
                        rubric: Map<String, dynamic>.from(rubric),
                        multipliers: Map<String, dynamic>.from(multipliers),
                      );
                    }
                    Navigator.pop(context);
                  } catch (error) {
                    submitting = false;
                    toastification.show(
                      context: context,
                      type: ToastificationType.error,
                      title: Text(error.toString()),
                      autoCloseDuration: const Duration(seconds: 3),
                    );
                  }
                }
              },
              child: Container(
                color: Colors.redAccent,
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                child: Text(
                  isEditing ? "Save Changes" : "Create Contest",
                  style: const TextStyle(fontSize: 30, color: Colors.white),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoNote(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.blue.shade50,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: Colors.blue.shade100),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.info_outline,
              size: 16,
              color: Colors.blue.shade700,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.blue.shade900,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class EventDurationPicker extends StatefulWidget {
  const EventDurationPicker({
    super.key,
    required this.onChange,
    this.initialRange,
  });
  final Function(DateTimeRange? range) onChange;
  final DateTimeRange? initialRange;

  @override
  State<EventDurationPicker> createState() => _EventDurationPickerState();
}

class _EventDurationPickerState extends State<EventDurationPicker> {
  DateTimeRange? eventDuration;

  @override
  void initState() {
    super.initState();
    eventDuration = widget.initialRange;
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () async {
        final now = DateTime.now();
        final defaultLast = now.add(const Duration(days: 1825));
        final last =
            (eventDuration != null && eventDuration!.end.isAfter(defaultLast))
                ? eventDuration!.end
                : defaultLast;

        final newRange = await showDateRangePicker(
          context: context,
          initialDateRange: eventDuration ??
              DateTimeRange(start: now, end: now.add(const Duration(days: 1))),
          firstDate: DateTime(2000),
          lastDate: last,
        );
        if (newRange == null) return;
        setState(() => eventDuration = newRange);
        widget.onChange(newRange);
      },
      child: Container(
        color: Colors.redAccent,
        padding: const EdgeInsets.all(10),
        width: double.infinity,
        child: Text(
          eventDuration == null
              ? "Event duration has not yet been selected (tap to select local date range)"
              : "${humanizeMonth(eventDuration!.start.month)}/${eventDuration!.start.day}/${eventDuration!.start.year} - ${humanizeMonth(eventDuration!.end.month)}/${eventDuration!.end.day}/${eventDuration!.end.year} local time",
          style: const TextStyle(color: Colors.white),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Key/value editor
// ---------------------------------------------------------------------------

class _KeyValueEditor extends StatefulWidget {
  const _KeyValueEditor({
    required this.title,
    required this.subtitle,
    required this.valueLabel,
    required this.catalog,
    required this.initial,
    required this.defaults,
    required this.onChanged,
    this.mandatoryKeys = const <String>{},
  });

  final String title;
  final String subtitle;
  final String valueLabel;
  final Map<String, num> catalog;
  final Map<String, num> initial;
  final Map<String, num> defaults;
  final void Function(Map<String, num> values) onChanged;
  final Set<String> mandatoryKeys;

  @override
  State<_KeyValueEditor> createState() => _KeyValueEditorState();
}

class _KeyValueEditorState extends State<_KeyValueEditor> {
  late List<_KeyValueRow> _rows;
  int _nextId = 0;

  @override
  void initState() {
    super.initState();
    _rows = widget.initial.entries
        .map((e) => _KeyValueRow(
              id: _nextId++,
              key: e.key,
              valueController: TextEditingController(text: _formatNum(e.value)),
            ))
        .toList();
    _ensureMandatoryKeys();
  }

  void _ensureMandatoryKeys() {
    for (final key in widget.mandatoryKeys) {
      if (_rows.any((row) => row.key == key)) continue;
      final num value = widget.catalog[key] ?? 0;
      _rows.add(_KeyValueRow(
        id: _nextId++,
        key: key,
        valueController: TextEditingController(text: _formatNum(value)),
      ));
    }
  }

  Set<String> get _usedKeys => _rows.map((r) => r.key).toSet();

  Set<String> _otherKeys(int exceptId) =>
      _rows.where((r) => r.id != exceptId).map((r) => r.key).toSet();

  void _notifyChange() {
    final map = <String, num>{};
    for (final row in _rows) {
      final num? value = num.tryParse(row.valueController.text.trim());
      if (value == null) continue;
      map[row.key] = value;
    }
    widget.onChanged(map);
  }

  Future<String?> _showPicker({
    required String title,
    required List<String> options,
    String? currentValue,
  }) {
    return showDialog<String>(
      context: context,
      builder: (context) => _SearchablePickerDialog(
        title: title,
        options: options,
        currentValue: currentValue,
      ),
    );
  }

  Future<void> _editKey(_KeyValueRow row) async {
    if (widget.mandatoryKeys.contains(row.key)) return;

    final excluded = _otherKeys(row.id);
    final options = widget.catalog.keys
        .where((k) => !excluded.contains(k))
        .toList();
    if (!options.contains(row.key)) options.add(row.key);

    final picked = await _showPicker(
      title: "Choose ${widget.title.toLowerCase()} item",
      options: options,
      currentValue: row.key,
    );
    if (picked == null || picked == row.key) return;

    setState(() => row.key = picked);
    _notifyChange();
  }

  Future<void> _addRow() async {
    final used = _usedKeys;
    final options = widget.catalog.keys
        .where((k) => !used.contains(k) && !widget.mandatoryKeys.contains(k))
        .toList();
    if (options.isEmpty) return;

    final picked = await _showPicker(
      title: "Choose ${widget.title.toLowerCase()} item",
      options: options,
    );
    if (picked == null) return;

    final num defaultValue = widget.catalog[picked] ?? 1;
    setState(() {
      _rows.add(_KeyValueRow(
        id: _nextId++,
        key: picked,
        valueController: TextEditingController(text: _formatNum(defaultValue)),
      ));
    });
    _notifyChange();
  }

  void _removeRow(_KeyValueRow row) {
    if (widget.mandatoryKeys.contains(row.key)) return;
    setState(() => _rows.removeWhere((r) => r.id == row.id));
    row.dispose();
    _notifyChange();
  }

  void _resetToDefaults() {
    for (final row in _rows) {
      row.dispose();
    }
    setState(() {
      _rows = widget.defaults.entries
          .map((e) => _KeyValueRow(
                id: _nextId++,
                key: e.key,
                valueController: TextEditingController(text: _formatNum(e.value)),
              ))
          .toList();
      _ensureMandatoryKeys();
    });
    _notifyChange();
  }

  @override
  void dispose() {
    for (final row in _rows) {
      row.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final canAdd = widget.catalog.keys.any(
      (k) => !_usedKeys.contains(k) && !widget.mandatoryKeys.contains(k),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.title,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        const SizedBox(height: 4),
        Text(
          widget.subtitle,
          style: const TextStyle(color: Colors.black54, fontSize: 12),
        ),
        const SizedBox(height: 8),
        if (_rows.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text(
              "No items selected yet. Tap 'Add entry' to choose one.",
              style: TextStyle(
                color: Colors.black45,
                fontStyle: FontStyle.italic,
              ),
            ),
          )
        else
          for (final row in _rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Expanded(flex: 3, child: _buildKeyField(row)),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: row.valueController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => _notifyChange(),
                      decoration: InputDecoration(
                        border: const OutlineInputBorder(),
                        labelText: widget.valueLabel,
                        isDense: true,
                      ),
                    ),
                  ),
                  if (widget.mandatoryKeys.contains(row.key))
                    const Tooltip(
                      message: "Required — cannot be removed",
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: 12),
                        child: Icon(Icons.lock_outline, size: 20),
                      ),
                    )
                  else
                    IconButton(
                      tooltip: "Remove",
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _removeRow(row),
                    ),
                ],
              ),
            ),
        Row(
          children: [
            TextButton.icon(
              onPressed: canAdd ? _addRow : null,
              icon: const Icon(Icons.add),
              label: Text(canAdd ? "Add entry" : "All entries added"),
            ),
            const SizedBox(width: 8),
            TextButton.icon(
              onPressed: _resetToDefaults,
              icon: const Icon(Icons.restart_alt),
              label: const Text("Reset to defaults"),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildKeyField(_KeyValueRow row) {
    final isMandatory = widget.mandatoryKeys.contains(row.key);
    final content = Text(row.key, overflow: TextOverflow.ellipsis);

    if (isMandatory) {
      return InputDecorator(
        decoration: const InputDecoration(
          border: OutlineInputBorder(),
          labelText: "Name",
          isDense: true,
        ),
        child: content,
      );
    }

    return InkWell(
      onTap: () => _editKey(row),
      borderRadius: BorderRadius.circular(4),
      child: InputDecorator(
        decoration: const InputDecoration(
          border: OutlineInputBorder(),
          labelText: "Name",
          isDense: true,
          suffixIcon: Icon(Icons.arrow_drop_down),
        ),
        child: content,
      ),
    );
  }
}

class _KeyValueRow {
  _KeyValueRow({
    required this.id,
    required this.key,
    required this.valueController,
  });

  final int id;
  String key;
  final TextEditingController valueController;

  void dispose() => valueController.dispose();
}

// ---------------------------------------------------------------------------
// Searchable picker
// ---------------------------------------------------------------------------

class _SearchablePickerDialog extends StatefulWidget {
  const _SearchablePickerDialog({
    required this.title,
    required this.options,
    this.currentValue,
  });

  final String title;
  final List<String> options;
  final String? currentValue;

  @override
  State<_SearchablePickerDialog> createState() =>
      _SearchablePickerDialogState();
}

class _SearchablePickerDialogState extends State<_SearchablePickerDialog> {
  final TextEditingController _search = TextEditingController();
  late List<String> _filtered;

  @override
  void initState() {
    super.initState();
    _filtered = widget.options;
    _search.addListener(_applyFilter);
  }

  @override
  void dispose() {
    _search.removeListener(_applyFilter);
    _search.dispose();
    super.dispose();
  }

  void _applyFilter() {
    final q = _search.text.trim().toLowerCase();
    setState(() {
      _filtered = q.isEmpty
          ? widget.options
          : widget.options.where((o) => o.toLowerCase().contains(q)).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 400,
        height: 420,
        child: Column(
          children: [
            TextField(
              controller: _search,
              autofocus: true,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.search),
                hintText: "Search items…",
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _filtered.isEmpty
                  ? const Center(child: Text("No matches"))
                  : ListView.builder(
                      itemCount: _filtered.length,
                      itemBuilder: (context, index) {
                        final option = _filtered[index];
                        final selected = option == widget.currentValue;
                        return ListTile(
                          dense: true,
                          selected: selected,
                          title: Text(option),
                          trailing: selected
                              ? const Icon(Icons.check, size: 18)
                              : null,
                          onTap: () => Navigator.pop(context, option),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text("Cancel"),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------

String _formatNum(num n) {
  if (n is int || n == n.roundToDouble()) return n.toInt().toString();
  return n.toString();
}