import 'package:material_ui/material_ui.dart';
import 'package:project_radio_active/functions.dart';
import 'package:project_radio_active/widgets.dart';

// Keep in sync with `_ContestCreatorState._multipliersCatalog` in
// contest_creator.dart. The picker there is the canonical source; this copy
// lets the scoring card show every multiplier an organizer could enable,
// including ones the current contest hasn't used.
const Map<String, num> _availableMultipliersCatalog = {
  // Geographic
  "outOfRegion": 1.5,
  "outOfCountry": 2,
  "outOfContinent": 3,
  "outOfGridSquare": 1.5,
  "sameRegion": 1.0,
  "sameCountry": 1.0,
  "sameContinent": 1.0,
  // DXCC / zones
  "dxccEntity": 1.3,
  "cqZone": 1.2,
  "ituZone": 1.1,
  "uniqueDXCC": 1.3,
  "uniqueZone": 1.2,
  "uniquePrefix": 1.2,
  "uniqueState": 1.2,
  "uniqueProvince": 1.2,
  // Uniqueness
  "uniqueCallSign": 1.2,
  "uniqueBand": 1.5,
  "uniqueMode": 1.5,
  "uniqueGridSquare": 1.1,
};

// ============================================================================
// Support classification
//
// With the current entry schema (callSign, dateTime, band, mode, frequency —
// plus call-sign text inference) some rubric and multiplier keys can never
// fire, and others only fire in narrow circumstances. These sets let the UI
// flag those cases so organizers don't chase keys that can't produce points.
// ============================================================================

enum _SupportStatus { supported, suffixOnly, limited, unsupported }

// Rubric keys that only fire when the worked call sign has a suffix.
const Map<String, _SupportStatus> _rubricSupport = {
  "qrp": _SupportStatus.suffixOnly,
  "qro": _SupportStatus.suffixOnly,
  "portable": _SupportStatus.suffixOnly,
  "mobile": _SupportStatus.suffixOnly,
  "field": _SupportStatus.suffixOnly,
};

// Multipliers with restricted coverage under the current schema.
const Map<String, _SupportStatus> _multiplierSupport = {
  "cqZone": _SupportStatus.limited,
  "ituZone": _SupportStatus.limited,
  "uniqueZone": _SupportStatus.limited,
  "uniqueState": _SupportStatus.limited,
  "uniqueProvince": _SupportStatus.limited,
  "uniqueGridSquare": _SupportStatus.unsupported,
  "outOfGridSquare": _SupportStatus.unsupported,
};

_SupportStatus _rubricStatusOf(String key) =>
    _rubricSupport[key] ?? _SupportStatus.supported;

_SupportStatus _multiplierStatusOf(String key) =>
    _multiplierSupport[key] ?? _SupportStatus.supported;

// ============================================================================
// ContestResults
// ============================================================================

class ContestResults extends StatefulWidget {
  const ContestResults({super.key, required this.contestUUID});
  final String contestUUID;
  @override
  State<ContestResults> createState() => _ContestResultsState();
}

class _ContestResultsState extends State<ContestResults> {
  late Future<Map<String, dynamic>> recordsFuture;

  @override
  void initState() {
    super.initState();
    recordsFuture = fetchRecords(contestUUID: widget.contestUUID);
  }

  @override
  void didUpdateWidget(covariant ContestResults oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.contestUUID != oldWidget.contestUUID) {
      recordsFuture = fetchRecords(contestUUID: widget.contestUUID);
    }
  }

  void reload() {
    setState(() {
      recordsFuture = fetchRecords(contestUUID: widget.contestUUID);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: appBar(),
      body: RefreshIndicator(
        onRefresh: () async {
          reload();
          try {
            await recordsFuture;
          } catch (_) {}
        },
        child: FutureBuilder<Map<String, dynamic>>(
          future: recordsFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Text(
                    "Failed to load results:\n${snapshot.error}",
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 10),
                  TextButton(onPressed: reload, child: const Text("Retry")),
                ],
              );
            }

            final analysis = _ContestAnalysis.fromRecords(
              snapshot.data ?? const <String, dynamic>{},
            );

            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
              children: [
                ..._buildHeader(context, analysis),
                const SizedBox(height: 16),
                _buildScoringCard(context, analysis),
                const SizedBox(height: 20),
                Text(
                  "Leaderboard",
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                if (analysis.contestants.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: Text(
                      "No contestants have submitted logs yet.",
                      textAlign: TextAlign.center,
                    ),
                  )
                else
                  for (var i = 0; i < analysis.contestants.length; i++)
                    _buildLeaderboardRow(
                      context,
                      analysis,
                      analysis.contestants[i],
                      i + 1,
                    ),
              ],
            );
          },
        ),
      ),
    );
  }

  List<Widget> _buildHeader(BuildContext context, _ContestAnalysis analysis) {
    final records = analysis.records;
    final contestName = (records["contestName"] ?? "Untitled").toString();
    final from = analysis.fromUtc.toLocal();
    final to = analysis.toUtc.toLocal();

    final totalConfirmed = analysis.contestants.fold<int>(
      0,
      (s, c) => s + c.confirmedCount,
    );
    final totalValid = analysis.contestants.fold<int>(
      0,
      (s, c) => s + c.validCount,
    );

    return [
      Text(contestName, style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 6),
      Text("${_formatDate(from)} – ${_formatDate(to)} local time"),
      const SizedBox(height: 4),
      Text(
        "${analysis.contestants.length} contestants • "
        "$totalConfirmed confirmed • $totalValid valid contacts • "
        "±${analysis.toleranceMinutes} min tolerance",
        style: const TextStyle(color: Colors.black54),
      ),
    ];
  }

  Widget _buildScoringCard(BuildContext context, _ContestAnalysis analysis) {
    final scoring = analysis.scoring;
    final allEntries = analysis.contestants.expand((c) => c.entries).toList();
    final rubricCounts = scoring.rubricTriggerCounts(allEntries);
    final multCounts = scoring.multiplierTriggerCounts(allEntries);

    final baseRubric = <String, num>{};
    final bandRubric = <String, num>{};
    final modeRubric = <String, num>{};
    for (final e in scoring.rubric.entries) {
      if (e.key.startsWith("band:")) {
        bandRubric[e.key] = e.value;
      } else if (e.key.startsWith("mode:")) {
        modeRubric[e.key] = e.value;
      } else {
        baseRubric[e.key] = e.value;
      }
    }

    final catalogKeys = _availableMultipliersCatalog.keys.toSet();
    final extraKeys = scoring.multipliers.keys
        .where((k) => !catalogKeys.contains(k))
        .toList();
    final orderedMultiplierKeys = <String>[
      ..._availableMultipliersCatalog.keys,
      ...extraKeys,
    ];

    final activeMultiplierCount = orderedMultiplierKeys
        .where((k) => scoring.multipliers.containsKey(k))
        .length;
    final totalMultiplierCount = orderedMultiplierKeys.length;

    final num maxBase = scoring.rubric.values.fold<num>(0, (s, v) => s + v);
    final num maxMultiplier =
        scoring.multipliers.values.fold<num>(1, (s, v) => s * v);
    final num maxPerContact = maxBase * maxMultiplier;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        initiallyExpanded: true,
        title: const Text(
          "Scoring rules",
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          "Rubric applied • $activeMultiplierCount of "
          "$totalMultiplierCount multipliers active",
          style: const TextStyle(color: Colors.black54, fontSize: 12),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (baseRubric.isNotEmpty) ...[
                  _sectionHeader("Base points"),
                  for (final e in baseRubric.entries)
                    _scoringRow(
                      _humanizeKey(e.key),
                      _formatScore(e.value),
                      rubricCounts[e.key] ?? 0,
                      unit: "pt",
                      support: _rubricStatusOf(e.key),
                    ),
                  const SizedBox(height: 12),
                ],
                if (bandRubric.isNotEmpty) ...[
                  _sectionHeader("Band bonuses"),
                  for (final e in bandRubric.entries)
                    _scoringRow(
                      _humanizeKey(e.key),
                      _formatScore(e.value),
                      rubricCounts[e.key] ?? 0,
                      unit: "pt",
                      support: _rubricStatusOf(e.key),
                    ),
                  const SizedBox(height: 12),
                ],
                if (modeRubric.isNotEmpty) ...[
                  _sectionHeader("Mode bonuses"),
                  for (final e in modeRubric.entries)
                    _scoringRow(
                      _humanizeKey(e.key),
                      _formatScore(e.value),
                      rubricCounts[e.key] ?? 0,
                      unit: "pt",
                      support: _rubricStatusOf(e.key),
                    ),
                  const SizedBox(height: 12),
                ],
                _sectionHeader(
                  "Multipliers ($activeMultiplierCount of "
                  "$totalMultiplierCount active)",
                ),
                for (final key in orderedMultiplierKeys)
                  _scoringRow(
                    _humanizeKey(key),
                    scoring.multipliers.containsKey(key)
                        ? _formatScore(scoring.multipliers[key]!)
                        : "—",
                    multCounts[key] ?? 0,
                    unit: "×",
                    active: scoring.multipliers.containsKey(key),
                    support: _multiplierStatusOf(key),
                  ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        "Score = (Σ matching rubric) × (Π matching multipliers)",
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        "Theoretical max per contact "
                        "(active rubric + multipliers only): "
                        "${_formatScore(maxBase)} pts × "
                        "${_formatScore(maxMultiplier)}× "
                        "= ${_formatScore(maxPerContact)} pts",
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.black54,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const _SupportLegend(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionHeader(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 6),
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: Colors.black54,
          letterSpacing: 0.8,
        ),
      ),
    );
  }

  Widget _scoringRow(
    String label,
    String value,
    int count, {
    required String unit,
    bool active = true,
    _SupportStatus support = _SupportStatus.supported,
  }) {
    final String statusText;
    final Color statusColor;

    if (!active) {
      statusText = "not used";
      statusColor = Colors.black26;
    } else if (count > 0) {
      statusText = "on $count contact${count == 1 ? "" : "s"}";
      statusColor = Colors.green.shade700;
    } else {
      switch (support) {
        case _SupportStatus.supported:
          statusText = "not triggered";
          statusColor = Colors.black38;
          break;
        case _SupportStatus.suffixOnly:
          statusText = "suffix only";
          statusColor = Colors.black38;
          break;
        case _SupportStatus.limited:
          statusText = "limited coverage";
          statusColor = Colors.black38;
          break;
        case _SupportStatus.unsupported:
          statusText = "never fires";
          statusColor = Colors.black26;
          break;
      }
    }

    final String displayValue = unit == "×" ? "$value×" : "$value $unit";
    final bool dim = !active || (count == 0 && support == _SupportStatus.unsupported);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: dim ? Colors.black38 : Colors.black87,
              ),
            ),
          ),
          Text(
            displayValue,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: dim ? Colors.black38 : Colors.black87,
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 120,
            child: Text(
              statusText,
              style: TextStyle(fontSize: 11, color: statusColor),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLeaderboardRow(
    BuildContext context,
    _ContestAnalysis analysis,
    _Contestant contestant,
    int rank,
  ) {
    final Color? medalColor = _medalColor(rank);

    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: medalColor ?? Colors.grey.shade300,
          foregroundColor: Colors.black,
          child: Text(
            "$rank",
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        title: Text(
          contestant.callSign.isEmpty ? "(unknown)" : contestant.callSign,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          "${_formatScore(contestant.score)} pts • "
          "${contestant.confirmedCount} confirmed • "
          "${contestant.validCount} in window • "
          "${contestant.loggedCount} logged",
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => _ContestantLogsPage(
                callSign: contestant.callSign,
                entries: contestant.entries,
                fromUtc: analysis.fromUtc,
                toUtc: analysis.toUtc,
                toleranceMinutes: analysis.toleranceMinutes,
                scoring: analysis.scoring,
              ),
            ),
          );
        },
      ),
    );
  }

  Color? _medalColor(int rank) {
    switch (rank) {
      case 1:
        return const Color(0xFFD4AF37);
      case 2:
        return const Color(0xFFB0B0B0);
      case 3:
        return const Color(0xFFCD7F32);
      default:
        return null;
    }
  }
}

/// Legend explaining the four status labels used in the scoring card.
class _SupportLegend extends StatelessWidget {
  const _SupportLegend();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "Status legend",
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: Colors.black54,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 4),
        _legendRow(
          "not triggered",
          "Configured and supported, but no contact matched.",
        ),
        _legendRow(
          "suffix only",
          "Only fires when the worked call sign has /QRP, /P, /M, /MM, "
          "/AM, or /F.",
        ),
        _legendRow(
          "limited coverage",
          "Only fires for Alaska (KL7), Hawaii (KH6), and Puerto Rico "
          "(KP4) call signs.",
        ),
        _legendRow(
          "never fires",
          "Requires per-entry data the current schema doesn't capture "
          "(grid square).",
        ),
        _legendRow(
          "not used",
          "Not configured for this contest. Enable it when editing.",
        ),
      ],
    );
  }

  Widget _legendRow(String label, String description) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Colors.black54,
              ),
            ),
          ),
          Expanded(
            child: Text(
              description,
              style: const TextStyle(
                fontSize: 11,
                color: Colors.black45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// _ContestantLogsPage
// ============================================================================

class _ContestantLogsPage extends StatelessWidget {
  const _ContestantLogsPage({
    required this.callSign,
    required this.entries,
    required this.fromUtc,
    required this.toUtc,
    required this.toleranceMinutes,
    required this.scoring,
  });

  final String callSign;
  final List<_Entry> entries;
  final DateTime fromUtc;
  final DateTime toUtc;
  final int toleranceMinutes;
  final _ScoringConfig scoring;

  @override
  Widget build(BuildContext context) {
    final sortedEntries = [...entries]
      ..sort((a, b) => b.whenUtc.compareTo(a.whenUtc));

    final confirmed = entries.where((e) => e.inWindow && e.confirmed).length;
    final valid = entries.where((e) => e.inWindow).length;
    final score = entries.fold<num>(0, (s, e) => s + e.points);

    return Scaffold(
      appBar: appBar(),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
        children: [
          Text(
            callSign.isEmpty ? "(unknown)" : callSign,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 4),
          Text(
            "${_formatScore(score)} pts • $confirmed confirmed • "
            "$valid in window • ${entries.length} logged",
            style: const TextStyle(color: Colors.black54),
          ),
          const SizedBox(height: 4),
          Text(
            "Contest window: ${_formatDateTime(fromUtc.toLocal())} – "
            "${_formatDateTime(toUtc.toLocal())} local (±$toleranceMinutes min)",
            style: const TextStyle(color: Colors.black45, fontSize: 12),
          ),
          const SizedBox(height: 16),
          if (sortedEntries.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Text("No logs submitted.", textAlign: TextAlign.center),
            )
          else
            for (final entry in sortedEntries) _buildEntryTile(entry),
        ],
      ),
    );
  }

  Widget _buildEntryTile(_Entry entry) {
    final IconData icon;
    final Color color;
    final String label;

    if (!entry.inWindow) {
      icon = Icons.block;
      color = Colors.grey;
      label = "Out of window";
    } else if (entry.isDuplicate) {
      icon = Icons.copy;
      color = Colors.grey;
      label = "Duplicate";
    } else if (entry.confirmed) {
      icon = Icons.check_circle;
      color = Colors.green;
      label = "Confirmed";
    } else {
      icon = Icons.help_outline;
      color = Colors.orange;
      label = "Unconfirmed";
    }

    final details = [
      _formatDateTime(entry.whenUtc.toLocal()),
      entry.band,
      entry.mode,
      if (entry.frequency.isNotEmpty) "${entry.frequency} MHz",
    ];

    final badges = <Widget>[];
    for (final key in scoring.multipliers.keys) {
      if (scoring.multiplierApplies(key, entry)) {
        badges.add(_badge(_humanizeKey(key), Colors.purple));
      }
    }

    return Card(
      key: ValueKey(entry.uuid),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: Icon(icon, color: color),
        title: Row(
          children: [
            Expanded(
              child: Text(
                entry.workedCallSign.isEmpty
                    ? "(unknown)"
                    : entry.workedCallSign,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            Text(
              "${_formatScore(entry.points)} pts",
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 2),
            Text(
              details.join(" • "),
              style: const TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                _badge(label, color),
                ...badges,
              ],
            ),
          ],
        ),
        children: [_buildBreakdown(entry)],
      ),
    );
  }

  Widget _buildBreakdown(_Entry entry) {
    final b = scoring.breakdownFor(entry);

    if (b.skipReason != null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.grey.shade100,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.info_outline, size: 16, color: Colors.black54),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  b.skipReason!,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.black54,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _breakdownHeader("Rubric applied"),
          if (b.rubricItems.isEmpty)
            _breakdownNote("No rubric items matched this contact.")
          else ...[
            for (final item in b.rubricItems)
              _breakdownRow(
                _humanizeKey(item.key),
                "+${_formatScore(item.value)} pt",
              ),
            const Divider(height: 12),
            _breakdownRow(
              "Base total",
              "${_formatScore(b.baseSum)} pt",
              bold: true,
            ),
          ],
          const SizedBox(height: 12),
          _breakdownHeader("Multipliers applied"),
          if (b.multiplierItems.isEmpty)
            _breakdownNote("No multipliers matched this contact.")
          else ...[
            for (final item in b.multiplierItems)
              _breakdownRow(
                _humanizeKey(item.key),
                "×${_formatScore(item.value)}",
              ),
            const Divider(height: 12),
            _breakdownRow(
              "Multiplier product",
              "×${_formatScore(b.multiplierProduct)}",
              bold: true,
            ),
          ],
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.redAccent.withAlpha(20),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: Colors.redAccent.withAlpha(80)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  "Final score",
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  "${_formatScore(b.baseSum)} × "
                  "${_formatScore(b.multiplierProduct)} = "
                  "${_formatScore(b.finalScore)} pt",
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _breakdownHeader(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: Colors.black54,
          letterSpacing: 0.8,
        ),
      ),
    );
  }

  Widget _breakdownRow(String label, String value, {bool bold = false}) {
    final style = TextStyle(
      fontSize: 12,
      fontWeight: bold ? FontWeight.w600 : FontWeight.normal,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(value, style: style),
        ],
      ),
    );
  }

  Widget _breakdownNote(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          color: Colors.black45,
          fontStyle: FontStyle.italic,
        ),
      ),
    );
  }

  Widget _badge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withAlpha(30),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withAlpha(100)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

// ============================================================================
// Data models
// ============================================================================

/// Per-entry view.
///
/// `power`, `stationClass`, `gridSquare`, `state`, `country`, `dxccEntity`,
/// `cqZone`, and `ituZone` are forward-compat: the current server schema
/// (callSign, dateTime, band, mode, frequency) doesn't populate them, so they
/// always parse as `null`. Their presence keeps the scoring engine ready for
/// a future schema extension without changes here.
class _Entry {
  _Entry({
    required this.uuid,
    required this.ownerCallSign,
    required this.workedCallSign,
    required this.whenUtc,
    required this.band,
    required this.mode,
    required this.frequency,
    this.power,
    this.stationClass,
    this.gridSquare,
    this.state,
    this.country,
    this.dxccEntity,
    this.cqZone,
    this.ituZone,
  });

  final String uuid;
  final String ownerCallSign;
  final String workedCallSign;
  final DateTime whenUtc;
  final String band;
  final String mode;
  final String frequency;

  final String? power;
  final String? stationClass;
  final String? gridSquare;
  final String? state;
  final String? country;
  final String? dxccEntity;
  final String? cqZone;
  final String? ituZone;

  late _CallInfo workedInfo;
  late _CallInfo ownerInfo;

  bool inWindow = false;
  bool confirmed = false;
  bool isDuplicate = false;

  bool uniqueCallSign = false;
  bool uniqueBand = false;
  bool uniqueMode = false;
  bool newPrefix = false;
  bool newState = false;
  bool newProvince = false;
  bool newZone = false;
  bool newCQZone = false;
  bool newITUZone = false;
  bool newDXCC = false;
  bool newGridSquare = false;

  bool outOfCountry = false;
  bool sameCountry = false;
  bool outOfContinent = false;
  bool sameContinent = false;
  bool outOfRegion = false;
  bool sameRegion = false;
  bool outOfGridSquare = false;
  bool outOfDXCC = false;
  bool outOfCQZone = false;
  bool outOfITUZone = false;

  num points = 0;

  String? get resolvedPowerTag {
    if (power != null) {
      final p = power!.toLowerCase().trim();
      if (p.contains("qrp")) return "qrp";
      if (p.contains("qro")) return "qro";
      final m = RegExp(r'(\d+)').firstMatch(p);
      if (m != null) {
        final watts = int.tryParse(m.group(1)!) ?? 0;
        if (watts > 0 && watts <= 5) return "qrp";
        if (watts >= 100) return "qro";
      }
    }
    if (_extractCallSuffixes(workedCallSign).contains("QRP")) return "qrp";
    return null;
  }

  String? get resolvedStationClass {
    if (stationClass != null) {
      final s = stationClass!.toLowerCase().trim();
      if (s == "portable" || s == "mobile" || s == "field") return s;
    }
    final suffixes = _extractCallSuffixes(workedCallSign);
    if (suffixes.contains("P")) return "portable";
    if (suffixes.contains("M") ||
        suffixes.contains("MM") ||
        suffixes.contains("AM")) {
      return "mobile";
    }
    if (suffixes.contains("F")) return "field";
    return null;
  }
}

class _Contestant {
  _Contestant({required this.callSign, required this.entries});

  final String callSign;
  final List<_Entry> entries;

  num get score => entries.fold<num>(0, (s, e) => s + e.points);
  int get confirmedCount =>
      entries.where((e) => e.inWindow && e.confirmed).length;
  int get validCount => entries.where((e) => e.inWindow).length;
  int get loggedCount => entries.length;
}

class _EntryScoreBreakdown {
  _EntryScoreBreakdown({
    required this.rubricItems,
    required this.multiplierItems,
    required this.baseSum,
    required this.multiplierProduct,
    required this.finalScore,
    this.skipReason,
  });

  factory _EntryScoreBreakdown.skipped(String reason) => _EntryScoreBreakdown(
        rubricItems: const [],
        multiplierItems: const [],
        baseSum: 0,
        multiplierProduct: 0,
        finalScore: 0,
        skipReason: reason,
      );

  final List<MapEntry<String, num>> rubricItems;
  final List<MapEntry<String, num>> multiplierItems;
  final num baseSum;
  final num multiplierProduct;
  final num finalScore;
  final String? skipReason;
}

// ============================================================================
// Scoring
// ============================================================================

class _ScoringConfig {
  _ScoringConfig({required this.rubric, required this.multipliers});

  final Map<String, num> rubric;
  final Map<String, num> multipliers;

  static _ScoringConfig fromRecords(Map<String, dynamic> records) {
    final rubric = _readNumMap(records["rubric"]);
    final multipliers = _readNumMap(records["multipliers"]);
    rubric.putIfAbsent("confirmed", () => 2);
    rubric.putIfAbsent("unconfirmed", () => 1);
    return _ScoringConfig(rubric: rubric, multipliers: multipliers);
  }

  num pointsFor(_Entry entry) {
    if (!entry.inWindow) {
      return rubric["outOfWindow"] ?? 0;
    }
    if (entry.isDuplicate) {
      return rubric["duplicate"] ?? 0;
    }

    num base = 0;
    for (final r in rubric.entries) {
      if (rubricApplies(r.key, entry)) base += r.value;
    }
    num mult = 1;
    for (final m in multipliers.entries) {
      if (multiplierApplies(m.key, entry)) mult *= m.value;
    }
    return base * mult;
  }

  _EntryScoreBreakdown breakdownFor(_Entry entry) {
    if (!entry.inWindow) {
      final num override = rubric["outOfWindow"] ?? 0;
      return _EntryScoreBreakdown.skipped(
        override > 0
            ? "Out of window. The rubric's `outOfWindow` entry awards "
                "${_formatScore(override)} pt to out-of-window contacts."
            : "Contact falls outside the contest window (including tolerance). "
                "No rubric or multiplier is applied.",
      );
    }
    if (entry.isDuplicate) {
      final num override = rubric["duplicate"] ?? 0;
      return _EntryScoreBreakdown.skipped(
        override > 0
            ? "Duplicate. The rubric's `duplicate` entry awards "
                "${_formatScore(override)} pt to duplicates."
            : "Duplicate contact — an earlier log with the same call sign, "
                "band, and mode already counted. Duplicates score 0.",
      );
    }

    final rubricItems = <MapEntry<String, num>>[];
    for (final r in rubric.entries) {
      if (rubricApplies(r.key, entry)) rubricItems.add(r);
    }
    final multiplierItems = <MapEntry<String, num>>[];
    for (final m in multipliers.entries) {
      if (multiplierApplies(m.key, entry)) multiplierItems.add(m);
    }

    final baseSum = rubricItems.fold<num>(0, (s, e) => s + e.value);
    final multProduct = multiplierItems.fold<num>(1, (s, e) => s * e.value);

    return _EntryScoreBreakdown(
      rubricItems: rubricItems,
      multiplierItems: multiplierItems,
      baseSum: baseSum,
      multiplierProduct: multProduct,
      finalScore: baseSum * multProduct,
    );
  }

  bool rubricApplies(String key, _Entry entry) {
    final k = key.toLowerCase();

    if (k == "confirmed") return entry.confirmed;
    if (k == "unconfirmed") return !entry.confirmed;
    if (k == "duplicate") return entry.isDuplicate;
    if (k == "outofwindow") return !entry.inWindow;

    if (k.startsWith("band:")) {
      return entry.band.toLowerCase() == k.substring(5).trim();
    }
    if (k.startsWith("mode:")) {
      return entry.mode.toLowerCase() == k.substring(5).trim();
    }

    if (k == "qrp") return entry.resolvedPowerTag == "qrp";
    if (k == "qro") return entry.resolvedPowerTag == "qro";

    if (k == "portable") return entry.resolvedStationClass == "portable";
    if (k == "mobile") return entry.resolvedStationClass == "mobile";
    if (k == "field") return entry.resolvedStationClass == "field";

    return false;
  }

  bool multiplierApplies(String key, _Entry entry) {
    switch (key) {
      case "outOfCountry":
        return entry.outOfCountry;
      case "sameCountry":
        return entry.sameCountry;
      case "outOfContinent":
        return entry.outOfContinent;
      case "sameContinent":
        return entry.sameContinent;
      case "outOfRegion":
        return entry.outOfRegion;
      case "sameRegion":
        return entry.sameRegion;
      case "outOfGridSquare":
        return entry.outOfGridSquare;
      case "dxccEntity":
        return entry.outOfDXCC;
      case "cqZone":
        return entry.outOfCQZone;
      case "ituZone":
        return entry.outOfITUZone;

      case "uniqueCallSign":
        return entry.uniqueCallSign;
      case "uniqueBand":
        return entry.uniqueBand;
      case "uniqueMode":
        return entry.uniqueMode;
      case "uniquePrefix":
        return entry.newPrefix;
      case "uniqueState":
        return entry.newState;
      case "uniqueProvince":
        return entry.newProvince;
      case "uniqueZone":
        return entry.newZone;
      case "uniqueDXCC":
        return entry.newDXCC;
      case "uniqueGridSquare":
        return entry.newGridSquare;
    }
    return false;
  }

  Map<String, int> rubricTriggerCounts(List<_Entry> entries) {
    final counts = <String, int>{};
    for (final key in rubric.keys) {
      counts[key] = 0;
    }
    for (final entry in entries) {
      for (final key in rubric.keys) {
        if (rubricApplies(key, entry)) counts[key] = counts[key]! + 1;
      }
    }
    return counts;
  }

  Map<String, int> multiplierTriggerCounts(List<_Entry> entries) {
    final counts = <String, int>{};
    for (final key in multipliers.keys) {
      counts[key] = 0;
    }
    for (final entry in entries) {
      for (final key in multipliers.keys) {
        if (multiplierApplies(key, entry)) counts[key] = counts[key]! + 1;
      }
    }
    return counts;
  }
}

class _ContestAnalysis {
  _ContestAnalysis({
    required this.records,
    required this.contestants,
    required this.fromUtc,
    required this.toUtc,
    required this.toleranceMinutes,
    required this.scoring,
  });

  final Map<String, dynamic> records;
  final List<_Contestant> contestants;
  final DateTime fromUtc;
  final DateTime toUtc;
  final int toleranceMinutes;
  final _ScoringConfig scoring;

  static _ContestAnalysis fromRecords(Map<String, dynamic> records) {
    final fromUtc = _parseUtcDate(records["from"]);
    final toUtc = _parseUtcDate(records["to"]);
    final toleranceMinutes =
        (records["toleranceInMinutes"] as num?)?.toInt() ?? 0;

    final windowStart = fromUtc.subtract(Duration(minutes: toleranceMinutes));
    final windowEnd = toUtc.add(Duration(minutes: toleranceMinutes));

    final contestants = <_Contestant>[];
    for (final rawContestant in _asMapList(records["contestants"])) {
      final callSign = (rawContestant["callSign"] ?? "").toString().trim();
      final entries = <_Entry>[];

      for (final rawEntry in _asMapList(rawContestant["entries"])) {
        final whenUtc = _parseUtcDate(rawEntry["dateTime"]);
        final workedCallSign =
            (rawEntry["callSign"] ?? "").toString().trim();

        final entry = _Entry(
          uuid: (rawEntry["uuid"] ?? "").toString(),
          ownerCallSign: callSign,
          workedCallSign: workedCallSign,
          whenUtc: whenUtc,
          band: (rawEntry["band"] ?? "").toString().trim(),
          mode: (rawEntry["mode"] ?? "").toString().trim(),
          frequency: _formatFrequency(rawEntry["frequency"]),
          power: _asString(rawEntry["power"]),
          stationClass: _asString(rawEntry["stationClass"]),
          gridSquare: _asString(rawEntry["gridSquare"]),
          state: _asString(rawEntry["state"]),
          country: _asString(rawEntry["country"]),
          dxccEntity: _asString(rawEntry["dxccEntity"]),
          cqZone: _asString(rawEntry["cqZone"]),
          ituZone: _asString(rawEntry["ituZone"]),
        );

        entry.workedInfo = _inferCallInfo(workedCallSign);
        entry.ownerInfo = _inferCallInfo(callSign);

        entry.inWindow = !whenUtc.isBefore(windowStart) &&
            !whenUtc.isAfter(windowEnd) &&
            workedCallSign.isNotEmpty &&
            workedCallSign.toUpperCase() != callSign.toUpperCase();

        entries.add(entry);
      }

      contestants.add(_Contestant(callSign: callSign, entries: entries));
    }

    final index = <String, Map<String, List<_Entry>>>{};
    for (final contestant in contestants) {
      final byWorked = <String, List<_Entry>>{};
      for (final entry in contestant.entries) {
        if (entry.workedCallSign.isEmpty) continue;
        byWorked
            .putIfAbsent(entry.workedCallSign.toUpperCase(), () => [])
            .add(entry);
      }
      index[contestant.callSign.toUpperCase()] = byWorked;
    }

    final toleranceSeconds = toleranceMinutes * 60;
    for (final contestant in contestants) {
      for (final entry in contestant.entries) {
        if (entry.workedCallSign.isEmpty) continue;
        if (entry.workedCallSign.toUpperCase() ==
            entry.ownerCallSign.toUpperCase()) {
          continue;
        }
        final partnerLog = index[entry.workedCallSign.toUpperCase()];
        if (partnerLog == null) continue;
        final candidates = partnerLog[entry.ownerCallSign.toUpperCase()];
        if (candidates == null) continue;
        for (final c in candidates) {
          if (!c.inWindow) continue;
          final delta = c.whenUtc.difference(entry.whenUtc).inSeconds.abs();
          if (delta <= toleranceSeconds) {
            entry.confirmed = true;
            c.confirmed = true;
            break;
          }
        }
      }
    }

    for (final contestant in contestants) {
      final seen = <String>{};
      for (final entry in contestant.entries) {
        if (!entry.inWindow) continue;
        final key = "${entry.workedCallSign.toUpperCase()}|"
            "${entry.band.toLowerCase()}|"
            "${entry.mode.toLowerCase()}";
        if (seen.contains(key)) {
          entry.isDuplicate = true;
        } else {
          seen.add(key);
        }
      }
    }

    final workedCount = <String, int>{};
    for (final contestant in contestants) {
      for (final entry in contestant.entries) {
        if (!entry.inWindow) continue;
        final key = entry.workedCallSign.toUpperCase();
        workedCount[key] = (workedCount[key] ?? 0) + 1;
      }
    }

    for (final contestant in contestants) {
      final bandCount = <String, int>{};
      final modeCount = <String, int>{};
      final seenPrefix = <String>{};
      final seenState = <String>{};
      final seenCQZone = <String>{};
      final seenITUZone = <String>{};
      final seenDXCC = <String>{};
      final seenGrid = <String>{};

      for (final entry in contestant.entries) {
        if (!entry.inWindow) continue;
        bandCount[entry.band.toLowerCase()] =
            (bandCount[entry.band.toLowerCase()] ?? 0) + 1;
        modeCount[entry.mode.toLowerCase()] =
            (modeCount[entry.mode.toLowerCase()] ?? 0) + 1;
      }

      for (final entry in contestant.entries) {
        if (!entry.inWindow) continue;

        entry.uniqueCallSign =
            (workedCount[entry.workedCallSign.toUpperCase()] ?? 0) == 1;
        entry.uniqueBand = (bandCount[entry.band.toLowerCase()] ?? 0) == 1;
        entry.uniqueMode = (modeCount[entry.mode.toLowerCase()] ?? 0) == 1;

        final prefix = entry.workedInfo.prefix;
        if (prefix.isNotEmpty) {
          entry.newPrefix = seenPrefix.add(prefix);
        }

        final st = entry.state ?? entry.workedInfo.state;
        if (st != null && st.isNotEmpty) {
          entry.newState = seenState.add(st);
          entry.newProvince = entry.newState;
        }

        final cq = entry.cqZone ?? entry.workedInfo.cqZone;
        final itu = entry.ituZone ?? entry.workedInfo.ituZone;
        if (cq != null && cq.isNotEmpty) {
          entry.newCQZone = seenCQZone.add(cq);
        }
        if (itu != null && itu.isNotEmpty) {
          entry.newITUZone = seenITUZone.add(itu);
        }
        entry.newZone = entry.newCQZone || entry.newITUZone;

        final dxcc = entry.dxccEntity ?? entry.workedInfo.dxcc;
        if (dxcc.isNotEmpty && dxcc != "Unknown") {
          entry.newDXCC = seenDXCC.add(dxcc);
        }

        final grid = entry.gridSquare;
        if (grid != null && grid.isNotEmpty) {
          entry.newGridSquare = seenGrid.add(grid);
        }

        final ownerC = entry.ownerInfo.country;
        final workedC = entry.workedInfo.country;
        if (ownerC != "Unknown" && workedC != "Unknown") {
          entry.outOfCountry = ownerC != workedC;
          entry.sameCountry = ownerC == workedC;
        }

        final ownerCont = entry.ownerInfo.continent;
        final workedCont = entry.workedInfo.continent;
        if (ownerCont != "??" && workedCont != "??") {
          entry.outOfContinent = ownerCont != workedCont;
          entry.sameContinent = ownerCont == workedCont;
        }
        entry.outOfRegion = entry.outOfContinent;
        entry.sameRegion = entry.sameContinent;

        final ownerDxcc = entry.ownerInfo.dxcc;
        if (ownerDxcc != "Unknown" && dxcc.isNotEmpty && dxcc != "Unknown") {
          entry.outOfDXCC = ownerDxcc != dxcc;
        }

        final ownerCq = entry.ownerInfo.cqZone;
        final ownerItu = entry.ownerInfo.ituZone;
        if (ownerCq != null &&
            ownerCq.isNotEmpty &&
            cq != null &&
            cq.isNotEmpty) {
          entry.outOfCQZone = ownerCq != cq;
        }
        if (ownerItu != null &&
            ownerItu.isNotEmpty &&
            itu != null &&
            itu.isNotEmpty) {
          entry.outOfITUZone = ownerItu != itu;
        }
      }
    }

    final scoring = _ScoringConfig.fromRecords(records);
    for (final contestant in contestants) {
      for (final entry in contestant.entries) {
        entry.points = scoring.pointsFor(entry);
      }
    }

    contestants.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;
      final byConfirmed = b.confirmedCount.compareTo(a.confirmedCount);
      if (byConfirmed != 0) return byConfirmed;
      return a.callSign.compareTo(b.callSign);
    });

    return _ContestAnalysis(
      records: records,
      contestants: contestants,
      fromUtc: fromUtc,
      toUtc: toUtc,
      toleranceMinutes: toleranceMinutes,
      scoring: scoring,
    );
  }
}

// ============================================================================
// Call sign inference
// ============================================================================

class _CallInfo {
  const _CallInfo({
    required this.country,
    required this.continent,
    required this.dxcc,
    required this.prefix,
    this.state,
    this.cqZone,
    this.ituZone,
  });

  final String country;
  final String continent;
  final String dxcc;
  final String prefix;
  final String? state;
  final String? cqZone;
  final String? ituZone;

  static const unknown = _CallInfo(
    country: "Unknown",
    continent: "??",
    dxcc: "Unknown",
    prefix: "",
  );
}

List<String> _extractCallSuffixes(String callSign) {
  final parts = callSign.toUpperCase().split("/");
  if (parts.length < 2) return const [];
  final result = <String>[];
  for (var i = 1; i < parts.length; i++) {
    final p = parts[i].trim();
    if (["P", "M", "MM", "AM", "QRP", "F"].contains(p)) result.add(p);
  }
  return result;
}

_CallInfo _inferCallInfo(String raw) {
  final basePart = raw.toUpperCase().split("/").first;
  final cs = basePart.replaceAll(RegExp(r'[^A-Z0-9]'), '');
  if (cs.isEmpty) return _CallInfo.unknown;

  if (RegExp(r'^(KL7|AL7|NL7|WL7)').hasMatch(cs)) {
    return const _CallInfo(
      country: "United States",
      continent: "NA",
      dxcc: "Alaska",
      prefix: "KL7",
      state: "AK",
      cqZone: "1",
      ituZone: "1",
    );
  }
  if (RegExp(r'^(KH6|AH6|NH6|WH6)').hasMatch(cs)) {
    return const _CallInfo(
      country: "United States",
      continent: "NA",
      dxcc: "Hawaii",
      prefix: "KH6",
      state: "HI",
      cqZone: "31",
      ituZone: "61",
    );
  }
  if (RegExp(r'^(KP4|WP4|NP4)').hasMatch(cs)) {
    return const _CallInfo(
      country: "Puerto Rico",
      continent: "NA",
      dxcc: "Puerto Rico",
      prefix: "KP4",
      state: "PR",
      cqZone: "8",
      ituZone: "11",
    );
  }

  if (RegExp(r'^[AKWN][0-9]').hasMatch(cs) ||
      RegExp(r'^[AKWN][A-Z][0-9]').hasMatch(cs)) {
    return const _CallInfo(
      country: "United States",
      continent: "NA",
      dxcc: "United States",
      prefix: "K/W/N",
    );
  }

  if (RegExp(r'^V[EAOY][0-9]').hasMatch(cs)) {
    return const _CallInfo(
      country: "Canada",
      continent: "NA",
      dxcc: "Canada",
      prefix: "VE",
    );
  }

  final m = RegExp(r'^([0-9]?[A-Z]+)').firstMatch(cs);
  final prefix = m?.group(1) ?? cs.substring(0, 1);
  final first = prefix[0];

  if (first == 'G' || first == 'M' || prefix == "2E") {
    return _CallInfo(
      country: "United Kingdom",
      continent: "EU",
      dxcc: "United Kingdom",
      prefix: prefix,
    );
  }
  if (RegExp(r'^D[A-R]').hasMatch(prefix)) {
    return _CallInfo(
      country: "Germany",
      continent: "EU",
      dxcc: "Germany",
      prefix: prefix,
    );
  }
  if (first == 'F') {
    return _CallInfo(
      country: "France",
      continent: "EU",
      dxcc: "France",
      prefix: prefix,
    );
  }
  if (first == 'I') {
    return _CallInfo(
      country: "Italy",
      continent: "EU",
      dxcc: "Italy",
      prefix: prefix,
    );
  }
  if (RegExp(r'^E[A-H]').hasMatch(prefix)) {
    return _CallInfo(
      country: "Spain",
      continent: "EU",
      dxcc: "Spain",
      prefix: prefix,
    );
  }
  if (first == 'J' || RegExp(r'^[78][A-Z]').hasMatch(prefix)) {
    return _CallInfo(
      country: "Japan",
      continent: "AS",
      dxcc: "Japan",
      prefix: prefix,
    );
  }
  if (prefix.startsWith("VK")) {
    return _CallInfo(
      country: "Australia",
      continent: "OC",
      dxcc: "Australia",
      prefix: prefix,
    );
  }
  if (prefix.startsWith("ZL") || prefix.startsWith("ZM")) {
    return _CallInfo(
      country: "New Zealand",
      continent: "OC",
      dxcc: "New Zealand",
      prefix: prefix,
    );
  }
  if (prefix.startsWith("VU")) {
    return _CallInfo(
      country: "India",
      continent: "AS",
      dxcc: "India",
      prefix: prefix,
    );
  }
  if (prefix.startsWith("ZS") ||
      prefix.startsWith("ZR") ||
      prefix.startsWith("ZT") ||
      prefix.startsWith("ZU")) {
    return _CallInfo(
      country: "South Africa",
      continent: "AF",
      dxcc: "South Africa",
      prefix: prefix,
    );
  }
  if (RegExp(r'^P[P-Y]').hasMatch(prefix) ||
      RegExp(r'^Z[VWXYZ]').hasMatch(prefix)) {
    return _CallInfo(
      country: "Brazil",
      continent: "SA",
      dxcc: "Brazil",
      prefix: prefix,
    );
  }
  if (RegExp(r'^L[O-W]').hasMatch(prefix)) {
    return _CallInfo(
      country: "Argentina",
      continent: "SA",
      dxcc: "Argentina",
      prefix: prefix,
    );
  }
  if (first == 'B') {
    return _CallInfo(
      country: "China",
      continent: "AS",
      dxcc: "China",
      prefix: prefix,
    );
  }
  if (prefix.startsWith("HL") ||
      prefix.startsWith("DS") ||
      prefix.startsWith("DT")) {
    return _CallInfo(
      country: "South Korea",
      continent: "AS",
      dxcc: "South Korea",
      prefix: prefix,
    );
  }
  if (RegExp(r'^[RU][A-Z0-9]').hasMatch(prefix)) {
    return _CallInfo(
      country: "Russia",
      continent: "EU",
      dxcc: "Russia",
      prefix: prefix,
    );
  }

  return _CallInfo(
    country: "Unknown",
    continent: "??",
    dxcc: "Unknown",
    prefix: prefix,
  );
}

// ============================================================================
// Helpers
// ============================================================================

String _humanizeKey(String key) {
  if (key.startsWith("band:")) return "Band ${key.substring(5)}";
  if (key.startsWith("mode:")) return "Mode ${key.substring(5)}";
  var result = key.replaceAllMapped(
    RegExp(r'([a-z])([A-Z])'),
    (m) => "${m.group(1)} ${m.group(2)}",
  );
  result = result
      .replaceAll("Dxcc", "DXCC")
      .replaceAll("Cq ", "CQ ")
      .replaceAll("Itu ", "ITU ");
  if (result.isEmpty) return key;
  return result[0].toUpperCase() + result.substring(1);
}

List<Map<String, dynamic>> _asMapList(dynamic v) {
  if (v is! List) return const [];
  return v.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();
}

Map<String, num> _readNumMap(dynamic raw) {
  if (raw is! Map) return {};
  final parsed = <String, num>{};
  raw.forEach((k, v) {
    final n = v is num ? v : num.tryParse(v?.toString() ?? "");
    if (n != null) parsed[k.toString()] = n;
  });
  return parsed;
}

String? _asString(dynamic v) {
  if (v == null) return null;
  final s = v.toString().trim();
  return s.isEmpty ? null : s;
}

DateTime _parseUtcDate(dynamic v) =>
    (v is DateTime ? v : DateTime.parse(v as String)).toUtc();

String _formatDate(DateTime d) =>
    "${humanizeMonth(d.month)} ${d.day}, ${d.year}";

String _formatTime(DateTime d) =>
    "${d.hour.toString().padLeft(2, "0")}:"
    "${d.minute.toString().padLeft(2, "0")}:"
    "${d.second.toString().padLeft(2, "0")}";

String _formatDateTime(DateTime d) =>
    "${humanizeMonth(d.month)} ${d.day}, ${_formatTime(d)}";

String _formatFrequency(dynamic v) {
  if (v is num) return v.toStringAsFixed(3);
  return (v ?? "").toString().trim();
}

String _formatScore(num s) {
  if (s == s.roundToDouble()) return s.toInt().toString();
  return s.toStringAsFixed(1);
}