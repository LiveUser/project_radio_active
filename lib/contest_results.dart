import 'package:material_ui/material_ui.dart';
import 'package:project_radio_active/functions.dart';
import 'package:project_radio_active/widgets.dart';

class ContestResults extends StatefulWidget {
  const ContestResults({
    super.key,
    required this.contestUUID,
  });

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
          } catch (_) {
            // Surfaced by the FutureBuilder below.
          }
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
                  TextButton(
                    onPressed: reload,
                    child: const Text("Retry"),
                  ),
                ],
              );
            }

            final _ContestAnalysis analysis = _ContestAnalysis.fromRecords(
              snapshot.data ?? const <String, dynamic>{},
            );

            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
              children: [
                ..._buildHeader(context, analysis),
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
                const SizedBox(height: 20),
                Text(
                  "Scoring: ${_ContestAnalysis.confirmedPoints} pts per confirmed contact, "
                  "${_ContestAnalysis.unconfirmedPoints} pt per unconfirmed in-window "
                  "contact. Contacts outside the contest window (including the "
                  "±${analysis.toleranceMinutes} min tolerance) score 0. "
                  "A contact is confirmed when the other station logged a "
                  "reciprocal contact within ${analysis.toleranceMinutes} min.",
                  style: const TextStyle(color: Colors.black45, fontSize: 12),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  List<Widget> _buildHeader(BuildContext context, _ContestAnalysis analysis) {
    final Map<String, dynamic> records = analysis.records;
    final String contestName = (records["contestName"] ?? "Untitled").toString();
    final DateTime from = analysis.fromUtc.toLocal();
    final DateTime to = analysis.toUtc.toLocal();

    final int totalConfirmed = analysis.contestants.fold(
      0,
      (sum, contestant) => sum + contestant.confirmedCount,
    );
    final int totalValid = analysis.contestants.fold(
      0,
      (sum, contestant) => sum + contestant.validCount,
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
          "${contestant.score} pts • ${contestant.confirmedCount} confirmed • "
          "${contestant.validCount} in window • ${contestant.loggedCount} logged",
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

/// Full log view for a single contestant, showing every submitted contact
/// and whether the other station reciprocally logged it.
class _ContestantLogsPage extends StatelessWidget {
  const _ContestantLogsPage({
    required this.callSign,
    required this.entries,
    required this.fromUtc,
    required this.toUtc,
    required this.toleranceMinutes,
  });

  final String callSign;
  final List<_Entry> entries;
  final DateTime fromUtc;
  final DateTime toUtc;
  final int toleranceMinutes;

  @override
  Widget build(BuildContext context) {
    final List<_Entry> sortedEntries = [...entries]
      ..sort((a, b) => b.whenUtc.compareTo(a.whenUtc));

    final int confirmed = entries
        .where((entry) => entry.inWindow && entry.confirmed)
        .length;
    final int valid = entries.where((entry) => entry.inWindow).length;
    final int score = entries.fold(0, (sum, entry) => sum + entry.points);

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
            "$score pts • $confirmed confirmed • $valid in window • "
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

    if (!entry.inWindow) {
      icon = Icons.block;
      color = Colors.grey;
      label = "Out of window";
    } else if (entry.confirmed) {
      icon = Icons.check_circle;
      color = Colors.green;
      label = "Confirmed";
    } else {
      icon = Icons.help_outline;
      color = Colors.orange;
      label = "Unconfirmed";
    }

    final List<String> details = [
      _formatDateTime(entry.whenUtc.toLocal()),
      entry.band,
      entry.mode,
      if (entry.frequency.isNotEmpty) "${entry.frequency} MHz",
    ];

    return Card(
      key: ValueKey(entry.uuid),
      child: ListTile(
        leading: Icon(icon, color: color),
        title: Text(
          entry.workedCallSign.isEmpty ? "(unknown)" : entry.workedCallSign,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(details.join(" • ")),
        trailing: Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

// --- Internal analysis models ------------------------------------------------

class _Entry {
  _Entry({
    required this.uuid,
    required this.ownerCallSign,
    required this.workedCallSign,
    required this.whenUtc,
    required this.band,
    required this.mode,
    required this.frequency,
  });

  final String uuid;
  final String ownerCallSign;
  final String workedCallSign;
  final DateTime whenUtc;
  final String band;
  final String mode;
  final String frequency;

  /// Within the contest window (including the tolerance slack).
  bool inWindow = false;

  /// The other station logged a matching reciprocal contact.
  bool confirmed = false;

  int get points {
    if (!inWindow) return 0;
    return confirmed
        ? _ContestAnalysis.confirmedPoints
        : _ContestAnalysis.unconfirmedPoints;
  }
}

class _Contestant {
  _Contestant({required this.callSign, required this.entries});

  final String callSign;
  final List<_Entry> entries;

  int get score => entries.fold(0, (sum, entry) => sum + entry.points);

  int get confirmedCount => entries
      .where((entry) => entry.inWindow && entry.confirmed)
      .length;

  int get validCount => entries.where((entry) => entry.inWindow).length;

  int get loggedCount => entries.length;
}

class _ContestAnalysis {
  _ContestAnalysis({
    required this.records,
    required this.contestants,
    required this.fromUtc,
    required this.toUtc,
    required this.toleranceMinutes,
  });

  /// Points for a contact that the other station reciprocally logged.
  static const int confirmedPoints = 2;

  /// Points for an in-window contact nobody has confirmed.
  static const int unconfirmedPoints = 1;

  final Map<String, dynamic> records;
  final List<_Contestant> contestants;
  final DateTime fromUtc;
  final DateTime toUtc;
  final int toleranceMinutes;

  static _ContestAnalysis fromRecords(Map<String, dynamic> records) {
    final DateTime fromUtc = _parseUtcDate(records["from"]);
    final DateTime toUtc = _parseUtcDate(records["to"]);
    final int toleranceMinutes =
        (records["toleranceInMinutes"] as num?)?.toInt() ?? 0;

    final DateTime windowStart =
        fromUtc.subtract(Duration(minutes: toleranceMinutes));
    final DateTime windowEnd = toUtc.add(Duration(minutes: toleranceMinutes));

    // --- Parse contestants and entries ---------------------------------
    final List<_Contestant> contestants = [];
    for (final rawContestant in _asMapList(records["contestants"])) {
      final String callSign =
          (rawContestant["callSign"] ?? "").toString().trim();
      final List<_Entry> entries = [];

      for (final rawEntry in _asMapList(rawContestant["entries"])) {
        final DateTime whenUtc = _parseUtcDate(rawEntry["dateTime"]);
        final String workedCallSign =
            (rawEntry["callSign"] ?? "").toString().trim();

        final _Entry entry = _Entry(
          uuid: (rawEntry["uuid"] ?? "").toString(),
          ownerCallSign: callSign,
          workedCallSign: workedCallSign,
          whenUtc: whenUtc,
          band: (rawEntry["band"] ?? "").toString().trim(),
          mode: (rawEntry["mode"] ?? "").toString().trim(),
          frequency: _formatFrequency(rawEntry["frequency"]),
        );

        // In-window = inside the contest bounds plus tolerance slack.
        // Self-contacts and empty worked call signs are never valid.
        entry.inWindow =
            !whenUtc.isBefore(windowStart) &&
            !whenUtc.isAfter(windowEnd) &&
            workedCallSign.isNotEmpty &&
            workedCallSign.toUpperCase() != callSign.toUpperCase();

        entries.add(entry);
      }

      contestants.add(_Contestant(callSign: callSign, entries: entries));
    }

    // --- Index: owner callSign -> worked callSign -> entries -----------
    // index[B][A] returns every entry submitted by B that works A. That
    // is exactly what we need to confirm A's entry working B.
    final Map<String, Map<String, List<_Entry>>> index = {};
    for (final contestant in contestants) {
      final Map<String, List<_Entry>> byWorked = {};
      for (final entry in contestant.entries) {
        if (entry.workedCallSign.isEmpty) continue;
        byWorked
            .putIfAbsent(entry.workedCallSign.toUpperCase(), () => [])
            .add(entry);
      }
      index[contestant.callSign.toUpperCase()] = byWorked;
    }

    // A's entry working B is confirmed when B has a reciprocal entry
    // working A whose timestamp is within toleranceMinutes of A's.
    // Band/mode/frequency are intentionally not part of the match.
    final int toleranceSeconds = toleranceMinutes * 60;
    for (final contestant in contestants) {
      for (final entry in contestant.entries) {
        if (entry.workedCallSign.isEmpty) continue;
        if (entry.workedCallSign.toUpperCase() ==
            entry.ownerCallSign.toUpperCase()) {
          continue; // Self-contacts can never be confirmed.
        }

        final Map<String, List<_Entry>>? partnerLog =
            index[entry.workedCallSign.toUpperCase()];
        if (partnerLog == null) continue;

        final List<_Entry>? candidates =
            partnerLog[entry.ownerCallSign.toUpperCase()];
        if (candidates == null) continue;

        for (final candidate in candidates) {
          if (!candidate.inWindow) continue;
          final int deltaSeconds =
              candidate.whenUtc.difference(entry.whenUtc).inSeconds.abs();
          if (deltaSeconds <= toleranceSeconds) {
            entry.confirmed = true;
            candidate.confirmed = true;
            break;
          }
        }
      }
    }

    // --- Rank: score desc, then confirmed count, then call sign --------
    contestants.sort((a, b) {
      final int byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;
      final int byConfirmed = b.confirmedCount.compareTo(a.confirmedCount);
      if (byConfirmed != 0) return byConfirmed;
      return a.callSign.compareTo(b.callSign);
    });

    return _ContestAnalysis(
      records: records,
      contestants: contestants,
      fromUtc: fromUtc,
      toUtc: toUtc,
      toleranceMinutes: toleranceMinutes,
    );
  }
}

// --- Small shared helpers ----------------------------------------------------

List<Map<String, dynamic>> _asMapList(dynamic value) {
  if (value is! List) return const [];
  return value
      .whereType<Map>()
      .map((map) => Map<String, dynamic>.from(map))
      .toList();
}

DateTime _parseUtcDate(dynamic value) =>
    (value is DateTime ? value : DateTime.parse(value as String)).toUtc();

String _formatDate(DateTime d) =>
    "${humanizeMonth(d.month)} ${d.day}, ${d.year}";

String _formatTime(DateTime d) =>
    "${d.hour.toString().padLeft(2, "0")}:"
    "${d.minute.toString().padLeft(2, "0")}:"
    "${d.second.toString().padLeft(2, "0")}";

String _formatDateTime(DateTime d) =>
    "${humanizeMonth(d.month)} ${d.day}, ${_formatTime(d)}";

String _formatFrequency(dynamic value) {
  if (value is num) return value.toStringAsFixed(3);
  return (value ?? "").toString().trim();
}