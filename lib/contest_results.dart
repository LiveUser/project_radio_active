import 'package:material_ui/material_ui.dart';
import 'package:project_radio_active/functions.dart';
import 'package:project_radio_active/widgets.dart';

// Keep in sync with `_ContestCreatorState._catalog` in contest_creator.dart.
// The picker there is the canonical source; this copy lets the scoring card
// show every option an organizer could enable, including ones the current
// contest hasn't used. Rubric and multipliers share ONE catalog — in the
// rubric a key adds points, in the multiplier section it multiplies a
// contact's score.
const Map<String, num> _availableCatalog = {
  // Contact state
  "confirmed": 2,
  "unconfirmed": 1,

  // Bands — mirrors the entry page's band dropdown exactly.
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

  // Modes — entry page lets the operator pick these distinctly.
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

  // Station / power attributes — from entry `power`, `stationType`,
  // and/or worked-callsign suffix.
  "qrp": 2,
  "qro": 0,
  "mobile": 1,
  "stationary": 1,

  // Log integrity checks.
  "duplicate": 0,
  "outOfWindow": 0,

  // Geo comparisons — entry's country vs operator's inferred country.
  "outOfRegion": 1.5,
  "outOfCountry": 2,
  "outOfContinent": 3,
  "sameRegion": 1.0,
  "sameCountry": 1.0,
  "sameContinent": 1.0,
  "dxccEntity": 1.3,
  "cqZone": 1.2,
  "ituZone": 1.1,

  // Uniqueness across the whole log.
  "uniqueDXCC": 1.3,
  "uniqueZone": 1.2,
  "uniquePrefix": 1.2,
  "uniqueState": 1.2,
  "uniqueProvince": 1.2,
  "uniqueCallSign": 1.2,
  "uniqueBand": 1.5,
  "uniqueMode": 1.5,
};

// ============================================================================
// Log-checking policy
// ============================================================================

/// Penalty for each NIL or busted QSO, expressed in multiples of the rubric's
/// `confirmed` points. The QSO itself is always removed.
const int _nilPenaltyQsos = 1;

/// Credit prefix / DXCC / zone / state multipliers once per band instead of
/// once per contest.
const bool _multipliersPerBand = true;

/// Geographic factors are a single tier — only the best applicable one is
/// used per QSO instead of stacking.
const List<String> _geographicKeys = [
  "outOfContinent",
  "outOfCountry",
  "outOfRegion",
  "sameContinent",
  "sameCountry",
  "sameRegion",
];

// ============================================================================
// Support classification
//
// All catalog keys now fire from data the entry page collects or infers.
// `cqZone`/`ituZone`/`uniqueZone` and `uniqueState`/`uniqueProvince` only
// resolve for entities _inferCallInfo knows about (AK/HI/PR and major DXCC
// prefixes), so they're flagged as limited coverage.
// ============================================================================

enum _SupportStatus { supported, limited }

const Map<String, _SupportStatus> _keySupport = {
  "cqZone": _SupportStatus.limited,
  "ituZone": _SupportStatus.limited,
  "uniqueZone": _SupportStatus.limited,
  "uniqueState": _SupportStatus.limited,
  "uniqueProvince": _SupportStatus.limited,
};

_SupportStatus _statusOf(String key) =>
    _keySupport[key] ?? _SupportStatus.supported;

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
    final totalRemoved = analysis.contestants.fold<int>(
      0,
      (s, c) => s + c.removedCount,
    );

    return [
      Text(contestName, style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 6),
      Text("${_formatDate(from)} – ${_formatDate(to)} local time"),
      const SizedBox(height: 4),
      Text(
        "${analysis.contestants.length} contestants • "
        "$totalConfirmed verified • $totalValid in-window contacts • "
        "$totalRemoved NIL/busted • "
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

    final catalogKeys = _availableCatalog.keys.toSet();
    final extraKeys = scoring.multipliers.keys
        .where((k) => !catalogKeys.contains(k))
        .toList();
    final orderedMultiplierKeys = <String>[
      ..._availableCatalog.keys,
      ...extraKeys,
    ];

    final activeMultiplierCount = orderedMultiplierKeys
        .where((k) => scoring.multipliers.containsKey(k))
        .length;
    final totalMultiplierCount = orderedMultiplierKeys.length;

    final num maxBase = scoring.maxBasePerContact;
    final num maxMultiplier = scoring.maxMultiplierPerContact;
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
                      support: _statusOf(e.key),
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
                      support: _statusOf(e.key),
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
                      support: _statusOf(e.key),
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
                    support: _statusOf(key),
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
                        "Per QSO: (Σ matching rubric) × (Π matching multipliers)\n"
                        "Score = Σ QSO scores − NIL/busted penalties",
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        "Theoretical max per contact "
                        "(best case for a verified QSO, active rubric + "
                        "multipliers only; one geographic tier): "
                        "${_formatScore(maxBase)} pts × "
                        "${_formatScore(maxMultiplier)}× "
                        "= ${_formatScore(maxPerContact)} pts",
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.black54,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const _CheckingRules(),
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
        case _SupportStatus.limited:
          statusText = "limited coverage";
          statusColor = Colors.black38;
          break;
      }
    }

    final String displayValue = unit == "×" ? "$value×" : "$value $unit";
    final bool dim = !active;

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
          "${contestant.confirmedCount} verified • "
          "${contestant.validCount} in window • "
          "${contestant.removedCount} NIL/busted • "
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

/// Legend explaining the status labels used in the scoring card.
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
          "limited coverage",
          "Only resolves for entities the call-sign inference knows about "
          "(Alaska, Hawaii, Puerto Rico, and major DXCC prefixes). Other "
          "calls fall back to \"Unknown\" and won't fire.",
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

/// Explains how each logged contact is classified.
class _CheckingRules extends StatelessWidget {
  const _CheckingRules();

  @override
  Widget build(BuildContext context) {
    Widget row(String label, String description) => Padding(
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
                  style: const TextStyle(fontSize: 11, color: Colors.black45),
                ),
              ),
            ],
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "Log checking",
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: Colors.black54,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 4),
        row(
          "verified",
          "Both stations logged the QSO: same band, same mode group "
          "(CW / phone / digital), times within tolerance. Earns the "
          "`confirmed` rubric.",
        ),
        row(
          "unchecked",
          "The worked station submitted no log, so it can't be cross-checked. "
          "Accepted and earns the `unconfirmed` rubric.",
        ),
        row(
          "NIL",
          "The worked station submitted a log but has no matching QSO. "
          "Removed, plus a penalty of $_nilPenaltyQsos × `confirmed` points.",
        ),
        row(
          "busted",
          "A station with a nearly identical call (1 character off) logged "
          "this exact QSO with you. Removed, same penalty as NIL.",
        ),
        row(
          "duplicate",
          "Same station, band and mode group already logged earlier. "
          "The earliest QSO counts; later ones are removed.",
        ),
        row(
          "multipliers",
          _multipliersPerBand
              ? "Prefix, DXCC, zone, state and grid multipliers count once "
                  "per band, on the first accepted QSO."
              : "Prefix, DXCC, zone, state and grid multipliers count once "
                  "per contest, on the first accepted QSO.",
        ),
      ],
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
    final removed =
        entries.where((e) => e.inWindow && (e.isNil || e.isBusted)).length;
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
            "${_formatScore(score)} pts • $confirmed verified • "
            "$valid in window • $removed NIL/busted • "
            "${entries.length} logged",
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

    if (entry.invalidCall) {
      icon = Icons.block;
      color = Colors.grey;
      label = "Invalid call";
    } else if (!entry.inWindow) {
      icon = Icons.block;
      color = Colors.grey;
      label = "Out of window";
    } else if (entry.isDuplicate) {
      icon = Icons.copy;
      color = Colors.grey;
      label = "Duplicate";
    } else if (entry.isBusted) {
      icon = Icons.report_problem_outlined;
      color = Colors.red;
      label = "Busted call";
    } else if (entry.isNil) {
      icon = Icons.cancel_outlined;
      color = Colors.red;
      label = "Not in log";
    } else if (entry.confirmed) {
      icon = Icons.check_circle;
      color = Colors.green;
      label = "Verified";
    } else {
      icon = Icons.help_outline;
      color = Colors.orange;
      label = "Unchecked";
    }

    final details = [
      _formatDateTime(entry.whenUtc.toLocal()),
      entry.band,
      entry.mode,
      if (entry.frequency.isNotEmpty) "${entry.frequency} MHz",
    ];

    final badges = <Widget>[];
    if (entry.counted) {
      for (final m in scoring.appliedMultipliers(entry)) {
        badges.add(_badge(_humanizeKey(m.key), Colors.purple));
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
    this.stationType,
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

  /// Values collected on the entry page and now consumed by scoring.
  final String? power;
  final String? stationType;
  final String? country;

  /// Forward-compat fields — parsed if present in the payload, otherwise null.
  final String? gridSquare;
  final String? state;
  final String? dxccEntity;
  final String? cqZone;
  final String? ituZone;

  /// Call signs with operating suffixes (/P, /M, ...) stripped.
  late final String workedKey = _normalizeCall(workedCallSign);
  late final String ownerKey = _normalizeCall(ownerCallSign);

  late final String bandKey = band.toLowerCase();

  /// USB/LSB folded into SSB for uniqueness tracking (standard practice).
  late final String modeCanon = _canonicalMode(mode);

  /// CW / PHONE / DIGITAL grouping used for cross-checking and dupes.
  late final String modeFamily = _modeFamily(mode);

  late _CallInfo workedInfo;
  late _CallInfo ownerInfo;

  bool inWindow = false;

  bool confirmed = false;
  bool isDuplicate = false;
  bool isNil = false;
  bool isBusted = false;
  String? bustedAs;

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

  bool get invalidCall => workedKey.isEmpty || workedKey == ownerKey;

  bool get counted => inWindow && !isDuplicate && !isNil && !isBusted;

  /// "qrp" / "qro" / null. Prefers explicit power field; falls back to the
  /// worked call's `/QRP` suffix.
  String? get resolvedPowerTag {
    if (power != null && power!.isNotEmpty) {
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

  /// "mobile" / "stationary". Prefers the entry's station-type toggle, then
  /// falls back to `/M`, `/MM`, `/AM` suffix inference. Defaults to
  /// "stationary" when neither source says otherwise.
  String? get resolvedStationType {
    if (stationType != null && stationType!.isNotEmpty) {
      final s = stationType!.toLowerCase().trim();
      if (s == "mobile") return "mobile";
      if (s == "stationary") return "stationary";
    }
    final suffixes = _extractCallSuffixes(workedCallSign);
    if (suffixes.contains("M") ||
        suffixes.contains("MM") ||
        suffixes.contains("AM")) {
      return "mobile";
    }
    return "stationary";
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
  int get removedCount => entries
      .where((e) => e.inWindow && !e.isDuplicate && (e.isNil || e.isBusted))
      .length;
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

  /// Points removed for a NIL or busted QSO.
  num penaltyFor(_Entry entry) {
    if (!entry.inWindow || entry.isDuplicate) return 0;
    if (!entry.isNil && !entry.isBusted) return 0;
    return _nilPenaltyQsos * (rubric["confirmed"] ?? 0);
  }

  /// Multipliers that apply to this QSO. Geographic tiers don't stack: only
  /// the best one is kept.
  List<MapEntry<String, num>> appliedMultipliers(_Entry entry) {
    final result = <MapEntry<String, num>>[];
    MapEntry<String, num>? geo;
    for (final m in multipliers.entries) {
      if (!_keyApplies(m.key, entry)) continue;
      if (_geographicKeys.contains(m.key)) {
        if (geo == null || m.value > geo.value) geo = m;
      } else {
        result.add(m);
      }
    }
    if (geo != null) result.insert(0, geo);
    return result;
  }

  num pointsFor(_Entry entry) {
    if (entry.invalidCall) return 0;
    if (entry.isNil || entry.isBusted) return -penaltyFor(entry);

    num base = 0;
    for (final r in rubric.entries) {
      if (_keyApplies(r.key, entry)) base += r.value;
    }
    num mult = 1;
    for (final m in appliedMultipliers(entry)) {
      mult *= m.value;
    }
    return base * mult;
  }

  _EntryScoreBreakdown breakdownFor(_Entry entry) {
    if (entry.invalidCall) {
      return _EntryScoreBreakdown.skipped(
        "Invalid contact: blank call sign or a QSO with yourself. Not scored.",
      );
    }
    if (entry.isDuplicate) {
      final num override = rubric["duplicate"] ?? 0;
      return _EntryScoreBreakdown.skipped(
        override > 0
            ? "Duplicate. The rubric's `duplicate` entry awards "
                "${_formatScore(override)} pt to duplicates."
            : "Duplicate contact — an earlier QSO with the same station, "
                "band and mode group already counted. Duplicates score 0.",
      );
    }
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

    if (entry.isBusted || entry.isNil) {
      final pen = _formatScore(penaltyFor(entry));
      return _EntryScoreBreakdown.skipped(
        entry.isBusted
            ? "Busted call. ${entry.bustedAs} logged this exact QSO with "
                "${entry.ownerCallSign}, so ${entry.workedCallSign} looks "
                "like a copy error. QSO removed, penalty −$pen pt."
            : "Not in log. ${entry.workedCallSign} submitted a log with no "
                "matching QSO (band, mode group and time within tolerance). "
                "QSO removed, penalty −$pen pt.",
      );
    }

    final rubricItems = <MapEntry<String, num>>[];
    for (final r in rubric.entries) {
      if (_keyApplies(r.key, entry)) rubricItems.add(r);
    }
    final multiplierItems = appliedMultipliers(entry);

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

  Map<String, int> rubricTriggerCounts(List<_Entry> entries) {
    final counts = {for (final k in rubric.keys) k: 0};
    void bump(String k) {
      if (counts.containsKey(k)) counts[k] = counts[k]! + 1;
    }

    for (final e in entries) {
      if (e.invalidCall) continue;
      for (final key in rubric.keys) {
        if (_keyApplies(key, e)) bump(key);
      }
    }
    return counts;
  }

  Map<String, int> multiplierTriggerCounts(List<_Entry> entries) {
    final counts = {for (final k in multipliers.keys) k: 0};
    for (final e in entries) {
      if (!e.counted) continue;
      for (final m in appliedMultipliers(e)) {
        counts[m.key] = (counts[m.key] ?? 0) + 1;
      }
    }
    return counts;
  }

  /// Best-case base points for one scoring contact, respecting which
  /// groups are mutually exclusive.
  num get maxBasePerContact {
    num group(Iterable<String> keys) =>
        _maxOf(keys.where(rubric.containsKey).map((k) => rubric[k]!));

    num sum = 0;
    sum += group(["confirmed", "unconfirmed"]);
    sum += group(rubric.keys.where((k) => k.startsWith("band:")));
    sum += group(rubric.keys.where((k) => k.startsWith("mode:")));
    sum += group(["qrp", "qro"]);
    sum += group(["mobile", "stationary"]);
    sum += group(["outOfCountry", "sameCountry"]);
    sum += group(["outOfContinent", "sameContinent"]);
    sum += group(["outOfRegion", "sameRegion"]);

    // Non-mutually-exclusive keys stack.
    for (final key in rubric.keys) {
      if (key == "confirmed" ||
          key == "unconfirmed" ||
          key == "qrp" ||
          key == "qro" ||
          key == "mobile" ||
          key == "stationary" ||
          key == "outOfCountry" ||
          key == "sameCountry" ||
          key == "outOfContinent" ||
          key == "sameContinent" ||
          key == "outOfRegion" ||
          key == "sameRegion" ||
          key == "duplicate" ||
          key == "outOfWindow" ||
          key.startsWith("band:") ||
          key.startsWith("mode:")) {
        continue;
      }
      sum += rubric[key]!;
    }
    return sum;
  }

  /// Best-case multiplier product for one scoring contact: only the single
  /// best geographic tier and one value per mutually-exclusive group.
  num get maxMultiplierPerContact {
    num product = 1;

    num bestOf(Iterable<String> keys) =>
        _maxOf(keys.where(multipliers.containsKey).map((k) => multipliers[k]!));

    final geo = bestOf(_geographicKeys);
    if (geo > 1) product *= geo;

    final band = bestOf(multipliers.keys.where((k) => k.startsWith("band:")));
    if (band > 1) product *= band;

    final mode = bestOf(multipliers.keys.where((k) => k.startsWith("mode:")));
    if (mode > 1) product *= mode;

    final conf = bestOf(["confirmed", "unconfirmed"]);
    if (conf > 1) product *= conf;

    final power = bestOf(["qrp", "qro"]);
    if (power > 1) product *= power;

    final station = bestOf(["mobile", "stationary"]);
    if (station > 1) product *= station;

    for (final e in multipliers.entries) {
      if (_geographicKeys.contains(e.key)) continue;
      if (e.key.startsWith("band:")) continue;
      if (e.key.startsWith("mode:")) continue;
      if (e.key == "confirmed" ||
          e.key == "unconfirmed" ||
          e.key == "qrp" ||
          e.key == "qro" ||
          e.key == "mobile" ||
          e.key == "stationary") {
        continue;
      }
      if (e.value > 1) product *= e.value;
    }

    return product;
  }
}

/// The single source of truth for whether a catalog key applies to a given
/// entry. Used by rubric scoring, multiplier scoring, and trigger counts.
bool _keyApplies(String key, _Entry entry) {
  final k = key.toLowerCase();

  // Special states — don't require `counted` (that's what makes them special).
  if (k == "duplicate") return entry.isDuplicate;
  if (k == "outofwindow") return !entry.inWindow;
  if (k == "confirmed") return entry.counted && entry.confirmed;
  if (k == "unconfirmed") return entry.counted && !entry.confirmed;

  // Every other key only applies to a fully-valid, in-window, non-dupe QSO.
  if (!entry.counted) return false;

  if (k.startsWith("band:")) {
    return entry.bandKey == k.substring(5).trim();
  }
  if (k.startsWith("mode:")) {
    // Exact mode match — USB ≠ SSB — matching the entry page's picker.
    return entry.mode.toLowerCase().trim() == k.substring(5).trim();
  }

  if (k == "qrp") return entry.resolvedPowerTag == "qrp";
  if (k == "qro") return entry.resolvedPowerTag == "qro";
  if (k == "mobile") return entry.resolvedStationType == "mobile";
  if (k == "stationary") return entry.resolvedStationType == "stationary";

  switch (k) {
    case "outofcountry":
      return entry.outOfCountry;
    case "samecountry":
      return entry.sameCountry;
    case "outofcontinent":
      return entry.outOfContinent;
    case "samecontinent":
      return entry.sameContinent;
    case "outofregion":
      return entry.outOfRegion;
    case "sameregion":
      return entry.sameRegion;
    case "dxccentity":
      return entry.outOfDXCC;
    case "cqzone":
      return entry.outOfCQZone;
    case "ituzone":
      return entry.outOfITUZone;

    case "uniquecallsign":
      return entry.uniqueCallSign;
    case "uniqueband":
      return entry.uniqueBand;
    case "uniquemode":
      return entry.uniqueMode;
    case "uniqueprefix":
      return entry.newPrefix;
    case "uniquestate":
      return entry.newState;
    case "uniqueprovince":
      return entry.newProvince;
    case "uniquezone":
      return entry.newZone;
    case "uniquedxcc":
      return entry.newDXCC;
  }

  return false;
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

    // 1. Parse (entries sorted chronologically so "first" means first in time)
    final contestants = <_Contestant>[];
    for (final rawContestant in _asMapList(records["contestants"])) {
      final callSign = (rawContestant["callSign"] ?? "").toString().trim();
      final entries = <_Entry>[];

      for (final rawEntry in _asMapList(rawContestant["entries"])) {
        final whenUtc = _parseUtcDate(rawEntry["dateTime"]);
        final workedCallSign = (rawEntry["callSign"] ?? "").toString().trim();

        final entry = _Entry(
          uuid: (rawEntry["uuid"] ?? "").toString(),
          ownerCallSign: callSign,
          workedCallSign: workedCallSign,
          whenUtc: whenUtc,
          band: (rawEntry["band"] ?? "").toString().trim(),
          mode: (rawEntry["mode"] ?? "").toString().trim(),
          frequency: _formatFrequency(rawEntry["frequency"]),
          power: _asString(rawEntry["power"]),
          stationType: _asString(rawEntry["stationType"]),
          gridSquare: _asString(rawEntry["gridSquare"]),
          state: _asString(rawEntry["state"]),
          country: _asString(rawEntry["country"]),
          dxccEntity: _asString(rawEntry["dxccEntity"]),
          cqZone: _asString(rawEntry["cqZone"]),
          ituZone: _asString(rawEntry["ituZone"]),
        );

        // Prefer the entry's explicit country if set; fall back to inference.
        final inferred = _inferCallInfo(workedCallSign);
        entry.workedInfo = _CallInfo(
          country: entry.country ?? inferred.country,
          continent: inferred.continent,
          dxcc: inferred.dxcc,
          prefix: inferred.prefix,
          state: entry.state ?? inferred.state,
          cqZone: entry.cqZone ?? inferred.cqZone,
          ituZone: entry.ituZone ?? inferred.ituZone,
        );
        entry.ownerInfo = _inferCallInfo(callSign);
        entry.inWindow = !whenUtc.isBefore(windowStart) &&
            !whenUtc.isAfter(windowEnd) &&
            !entry.invalidCall;
        entries.add(entry);
      }

      entries.sort((a, b) => a.whenUtc.compareTo(b.whenUtc));
      contestants.add(_Contestant(callSign: callSign, entries: entries));
    }

    // 2. Duplicates: same station + band + mode group, earliest QSO counts.
    for (final c in contestants) {
      final seen = <String>{};
      for (final e in c.entries) {
        if (!e.inWindow) continue;
        final key = "${e.workedKey}|${e.bandKey}|${e.modeFamily}";
        if (!seen.add(key)) e.isDuplicate = true;
      }
    }

    // 3. Cross-check logs.
    final byOwner = <String, Map<String, List<_Entry>>>{};
    for (final c in contestants) {
      final byWorked =
          byOwner.putIfAbsent(_normalizeCall(c.callSign), () => {});
      for (final e in c.entries) {
        if (!e.inWindow || e.isDuplicate) continue;
        byWorked.putIfAbsent(e.workedKey, () => []).add(e);
      }
    }

    final toleranceSeconds = toleranceMinutes * 60;
    bool compatible(_Entry a, _Entry b) =>
        a.bandKey == b.bandKey &&
        a.modeFamily == b.modeFamily &&
        a.whenUtc.difference(b.whenUtc).inSeconds.abs() <= toleranceSeconds;

    // 3a. Match QSO pairs, closest in time first, strictly one-to-one.
    final pairs = <({_Entry a, _Entry b, int delta})>[];
    for (final c in contestants) {
      for (final e in c.entries) {
        if (!e.inWindow || e.isDuplicate) continue;
        final candidates = byOwner[e.workedKey]?[e.ownerKey];
        if (candidates == null) continue;
        for (final p in candidates) {
          if (!compatible(e, p)) continue;
          pairs.add((
            a: e,
            b: p,
            delta: e.whenUtc.difference(p.whenUtc).inSeconds.abs(),
          ));
        }
      }
    }
    pairs.sort((x, y) => x.delta.compareTo(y.delta));
    for (final p in pairs) {
      if (p.a.confirmed || p.b.confirmed) continue;
      p.a.confirmed = true;
      p.b.confirmed = true;
    }

    // 3b. Classify what's left.
    final logKeys = byOwner.keys.toSet();
    for (final c in contestants) {
      for (final e in c.entries) {
        if (!e.inWindow || e.isDuplicate || e.confirmed) continue;

        String? bustedAs;
        for (final other in byOwner.entries) {
          if (!_withinOneEdit(e.workedKey, other.key)) continue;
          final candidates = other.value[e.ownerKey];
          if (candidates == null) continue;
          if (candidates.any((p) => !p.confirmed && compatible(e, p))) {
            bustedAs = other.key;
            break;
          }
        }

        if (bustedAs != null) {
          e.isBusted = true;
          e.bustedAs = bustedAs;
        } else if (logKeys.contains(e.workedKey)) {
          e.isNil = true;
        }
      }
    }

    // 4. First-time flags + geography (accepted QSOs only).
    for (final c in contestants) {
      final seenCall = <String>{};
      final seenBand = <String>{};
      final seenMode = <String>{};
      final seenPrefix = <String>{};
      final seenState = <String>{};
      final seenCQZone = <String>{};
      final seenITUZone = <String>{};
      final seenDXCC = <String>{};
      final seenGrid = <String>{};

      for (final e in c.entries) {
        if (!e.counted) continue;

        String scoped(String v) => _multipliersPerBand ? "${e.bandKey}|$v" : v;

        e.uniqueCallSign = seenCall.add(e.workedKey);
        e.uniqueBand = seenBand.add(e.bandKey);
        e.uniqueMode = seenMode.add(e.modeCanon);

        final prefix = _wpxPrefix(e.workedKey);
        if (prefix.isNotEmpty) e.newPrefix = seenPrefix.add(scoped(prefix));

        final st = e.state ?? e.workedInfo.state;
        if (st != null && st.isNotEmpty) {
          e.newState = seenState.add(scoped(st));
          e.newProvince = e.newState;
        }

        final cq = e.cqZone ?? e.workedInfo.cqZone;
        final itu = e.ituZone ?? e.workedInfo.ituZone;
        if (cq != null && cq.isNotEmpty) {
          e.newCQZone = seenCQZone.add(scoped(cq));
        }
        if (itu != null && itu.isNotEmpty) {
          e.newITUZone = seenITUZone.add(scoped(itu));
        }
        e.newZone = e.newCQZone || e.newITUZone;

        final dxcc = e.dxccEntity ?? e.workedInfo.dxcc;
        if (dxcc.isNotEmpty && dxcc != "Unknown") {
          e.newDXCC = seenDXCC.add(scoped(dxcc));
        }

        final grid = e.gridSquare;
        if (grid != null && grid.isNotEmpty) {
          e.newGridSquare = seenGrid.add(scoped(grid));
        }

        final ownerC = e.ownerInfo.country;
        final workedC = e.workedInfo.country;
        if (ownerC != "Unknown" && workedC != "Unknown") {
          e.outOfCountry = ownerC != workedC;
          e.sameCountry = ownerC == workedC;
        }

        final ownerCont = e.ownerInfo.continent;
        final workedCont = e.workedInfo.continent;
        if (ownerCont != "??" && workedCont != "??") {
          e.outOfContinent = ownerCont != workedCont;
          e.sameContinent = ownerCont == workedCont;
        }
        e.outOfRegion = e.outOfContinent;
        e.sameRegion = e.sameContinent;

        final ownerDxcc = e.ownerInfo.dxcc;
        if (ownerDxcc != "Unknown" && dxcc.isNotEmpty && dxcc != "Unknown") {
          e.outOfDXCC = ownerDxcc != dxcc;
        }

        final ownerCq = e.ownerInfo.cqZone;
        final ownerItu = e.ownerInfo.ituZone;
        if (ownerCq != null &&
            ownerCq.isNotEmpty &&
            cq != null &&
            cq.isNotEmpty) {
          e.outOfCQZone = ownerCq != cq;
        }
        if (ownerItu != null &&
            ownerItu.isNotEmpty &&
            itu != null &&
            itu.isNotEmpty) {
          e.outOfITUZone = ownerItu != itu;
        }
      }
    }

    // 5. Score + rank
    final scoring = _ScoringConfig.fromRecords(records);
    for (final c in contestants) {
      for (final e in c.entries) {
        e.points = scoring.pointsFor(e);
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

const Set<String> _operatingSuffixes = {"P", "M", "MM", "AM", "QRP", "F"};

List<String> _extractCallSuffixes(String callSign) {
  final parts = callSign.toUpperCase().split("/");
  if (parts.length < 2) return const [];
  final result = <String>[];
  for (var i = 1; i < parts.length; i++) {
    final p = parts[i].trim();
    if (_operatingSuffixes.contains(p)) result.add(p);
  }
  return result;
}

/// Strips /P, /M, /MM, /AM, /QRP, /F so W1ABC/P matches W1ABC.
String _normalizeCall(String raw) {
  final parts = raw
      .toUpperCase()
      .split("/")
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty) return "";
  return [
    parts.first,
    ...parts.skip(1).where((p) => !_operatingSuffixes.contains(p)),
  ].join("/");
}

/// WPX-style prefix: K1, KH6, 9A1, 2E0...
String _wpxPrefix(String call) {
  final base = call.toUpperCase().split("/").first;
  final m = RegExp(r'^(?:[0-9][A-Z]+[0-9]|[A-Z]+[0-9])').firstMatch(base);
  return m?.group(0) ?? "";
}

/// USB/LSB are the same mode as SSB for uniqueness tracking.
String _canonicalMode(String mode) {
  final m = mode.toUpperCase().trim();
  if (m == "USB" || m == "LSB") return "SSB";
  return m;
}

/// Contests cross-check and dupe by mode group, not exact mode.
String _modeFamily(String mode) {
  final m = _canonicalMode(mode);
  switch (m) {
    case "CW":
      return "CW";
    case "SSB":
    case "AM":
    case "FM":
    case "PHONE":
      return "PHONE";
    case "RTTY":
    case "PSK31":
    case "PSK63":
    case "FT8":
    case "FT4":
    case "JT65":
    case "JS8":
    case "MFSK":
    case "DIGI":
    case "DATA":
      return "DIGITAL";
    default:
      return m;
  }
}

/// True when [a] and [b] differ by exactly one substitution, insertion,
/// deletion or adjacent transposition (the usual "busted call" test).
bool _withinOneEdit(String a, String b) {
  if (a == b) return false;
  final la = a.length;
  final lb = b.length;
  if ((la - lb).abs() > 1) return false;
  var i = 0;
  var j = 0;
  var edits = 0;
  while (i < la && j < lb) {
    if (a[i] == b[j]) {
      i++;
      j++;
      continue;
    }
    if (++edits > 1) return false;
    if (la == lb) {
      if (i + 1 < la && a[i] == b[j + 1] && a[i + 1] == b[j]) {
        i += 2;
        j += 2;
      } else {
        i++;
        j++;
      }
    } else if (la > lb) {
      i++;
    } else {
      j++;
    }
  }
  edits += (la - i) + (lb - j);
  return edits == 1;
}

num _maxOf(Iterable<num> values) =>
    values.fold<num>(0, (a, b) => b > a ? b : a);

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

  if (RegExp(r'^(?:[KNW][A-Z]?|A[A-L])[0-9]').hasMatch(cs)) {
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
  if (RegExp(r'^(?:J[A-S]|[78][J-N])').hasMatch(prefix)) {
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
  if (RegExp(r'^(?:R[A-Z0-9]|U[A-I])').hasMatch(prefix)) {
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
  return s
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');
}