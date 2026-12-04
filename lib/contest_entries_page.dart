// ignore_for_file: use_build_context_synchronously

import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:project_radio_active/functions.dart';
import 'package:project_radio_active/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:toastification/toastification.dart';

const String _callSignPrefsKey = "callSign";

String _two(int n) => n.toString().padLeft(2, "0");

DateTime _parseDate(dynamic v) =>
    (v is DateTime ? v : DateTime.parse(v.toString())).toLocal();

class ContestEntriesPage extends StatefulWidget {
  const ContestEntriesPage({
    super.key,
    required this.contest,
  });
  final Map<String, dynamic> contest;

  @override
  State<ContestEntriesPage> createState() => _ContestEntriesPageState();
}

class _ContestEntriesPageState extends State<ContestEntriesPage> {
  String? callSign;
  Future<List<Map<String, dynamic>>>? entriesFuture;

  bool importing = false;

  final TextEditingController searchController = TextEditingController();
  String searchQuery = "";
  bool newestFirst = true;

  String get contestUUID => widget.contest["uuid"];

  /// Mirrors the server's date-only window check (UTC). Display hint only,
  /// the server stays the authority.
  bool get submissionOpen {
    DateTime day(DateTime d) => DateTime.utc(d.year, d.month, d.day);
    final DateTime now = day(DateTime.now().toUtc());
    final DateTime from = day(DateTime.parse(widget.contest["from"]).toUtc());
    final DateTime to = day(DateTime.parse(widget.contest["to"]).toUtc());
    return !now.isBefore(from) && !now.isAfter(to);
  }

  @override
  void initState() {
    super.initState();
    _loadCallSign();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  static String _formatDateTime(DateTime d) =>
      "${humanizeMonth(d.month)}/${d.day}/${d.year} ${_two(d.hour)}:${_two(d.minute)}";

  void _showError(Object error) {
    toastification.show(
      context: context,
      type: ToastificationType.error,
      title: Text(error.toString()),
      autoCloseDuration: const Duration(seconds: 3),
    );
  }

  void _showSuccess(String message) {
    toastification.show(
      context: context,
      type: ToastificationType.success,
      title: Text(message),
      autoCloseDuration: const Duration(seconds: 3),
    );
  }

  // ---------------------------------------------------------------------------
  // Call sign (entered once, then remembered)
  // ---------------------------------------------------------------------------

  Future<void> _loadCallSign() async {
    final prefs = await SharedPreferences.getInstance();
    final String? saved = prefs.getString(_callSignPrefsKey);
    if (!mounted) return;

    if (saved != null && saved.isNotEmpty) {
      _applyCallSign(saved);
      return;
    }

    final String? entered = await _promptCallSign(required: true);
    if (!mounted) return;
    if (entered == null) {
      // Can't continue without a call sign
      Navigator.pop(context);
      return;
    }
    await prefs.setString(_callSignPrefsKey, entered);
    _applyCallSign(entered);
  }

  void _applyCallSign(String newCallSign) {
    setState(() {
      callSign = newCallSign;
      entriesFuture = getUserEntries(
        contestUUID: contestUUID,
        callSign: newCallSign,
      );
    });
  }

  Future<void> _changeCallSign() async {
    final String? entered = await _promptCallSign(required: false);
    if (!mounted || entered == null || entered == callSign) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_callSignPrefsKey, entered);
    _applyCallSign(entered);
  }

  Future<String?> _promptCallSign({required bool required}) {
    final controller = TextEditingController(text: required ? "" : callSign);
    String? errorText;

    return showDialog<String>(
      context: context,
      barrierDismissible: !required,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          void submit() {
            final String value = controller.text.trim().toUpperCase();
            if (value.isEmpty) {
              setDialogState(() => errorText = "Call sign cannot be empty");
              return;
            }
            Navigator.pop(context, value);
          }

          return AlertDialog(
            title: const Text("Enter your call sign"),
            content: TextField(
              controller: controller,
              autofocus: true,
              textCapitalization: TextCapitalization.characters,
              onSubmitted: (_) => submit(),
              decoration: InputDecoration(
                border: const OutlineInputBorder(),
                label: const Text("Call sign"),
                errorText: errorText,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(required ? "Back" : "Cancel"),
              ),
              TextButton(
                onPressed: submit,
                child: const Text("Continue"),
              ),
            ],
          );
        },
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Data actions
  // ---------------------------------------------------------------------------

  void reload() {
    if (callSign == null) return;
    setState(() {
      entriesFuture = getUserEntries(
        contestUUID: contestUUID,
        callSign: callSign!,
      );
    });
  }

  Future<void> _openEntryForm({Map<String, dynamic>? entry}) async {
    final Map<String, dynamic>? result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => _EntryFormDialog(
        existingEntry: entry,
        ownCallSign: callSign!,
      ),
    );
    if (result == null || !mounted) return;

    try {
      if (entry == null) {
        await createEntry(
          contestUUID: contestUUID,
          callSign: callSign!,
          newEntry: result,
        );
      } else {
        await modifyEntry(
          entryUUID: entry["uuid"],
          contestUUID: contestUUID,
          updatedEntry: result,
        );
      }
      if (!mounted) return;
      reload();
    } catch (error) {
      if (!mounted) return;
      _showError(error);
    }
  }

  Future<void> _importFiles() async {
    if (importing || callSign == null) return;

    try {
      final FilePickerResult? picked = await FilePicker.platform.pickFiles(
        allowMultiple: true,
        withData: true,
      );
      if (picked == null || picked.files.isEmpty) return;

      final StringBuffer buffer = StringBuffer();
      for (final file in picked.files) {
        final bytes = file.bytes;
        if (bytes == null) {
          throw "Could not read ${file.name}";
        }
        buffer.writeln(utf8.decode(bytes, allowMalformed: true));
      }

      setState(() => importing = true);
      final String message = await importFiles(
        contestUUID: contestUUID,
        callSign: callSign!,
        fileString: buffer.toString(),
      );
      if (!mounted) return;
      _showSuccess(message);
      reload();
    } catch (error) {
      if (!mounted) return;
      _showError(error);
    } finally {
      if (mounted) setState(() => importing = false);
    }
  }

  /// Filters by the search query and sorts by entry date/time.
  List<Map<String, dynamic>> _filterAndSort(List<Map<String, dynamic>> all) {
    final String q = searchQuery.trim().toLowerCase();

    final List<Map<String, dynamic>> result = all.where((entry) {
      if (q.isEmpty) return true;
      for (final key in const ["callSign", "band", "mode", "frequency"]) {
        if ((entry[key] ?? "").toString().toLowerCase().contains(q)) {
          return true;
        }
      }
      return false;
    }).toList();

    result.sort((a, b) {
      final int cmp =
          _parseDate(a["dateTime"]).compareTo(_parseDate(b["dateTime"]));
      return newestFirst ? -cmp : cmp;
    });

    return result;
  }

  // ---------------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------------

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        Text(
          widget.contest["contestName"] ?? "Contest",
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
        ),
        Row(
          spacing: 10,
          children: [
            Expanded(
              child: Text("Logging as $callSign"),
            ),
            TextButton(
              onPressed: _changeCallSign,
              child: const Text("Change"),
            ),
          ],
        ),
        if (!submissionOpen)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            color: Colors.orange.shade100,
            child: const Text(
              "This contest is outside its submission window. Adding, importing and editing entries will be rejected.",
              style: TextStyle(color: Colors.black),
            ),
          ),
        GestureDetector(
          onTap: importing ? null : _importFiles,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            color: Colors.redAccent,
            child: importing
                ? const Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    ),
                  )
                : const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    spacing: 8,
                    children: [
                      Icon(Icons.upload_file, color: Colors.white),
                      Text(
                        "Import Files (ADIF / Cabrillo)",
                        style: TextStyle(color: Colors.white, fontSize: 18),
                      ),
                    ],
                  ),
          ),
        ),
        Row(
          spacing: 10,
          children: [
            Expanded(
              child: TextField(
                controller: searchController,
                onChanged: (value) => setState(() => searchQuery = value),
                decoration: InputDecoration(
                  border: const OutlineInputBorder(),
                  hintText: "Search entries",
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: searchQuery.isEmpty
                      ? null
                      : IconButton(
                          tooltip: "Clear",
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            searchController.clear();
                            setState(() => searchQuery = "");
                          },
                        ),
                ),
              ),
            ),
            IconButton(
              tooltip: newestFirst
                  ? "Sorted newest first (tap for oldest first)"
                  : "Sorted oldest first (tap for newest first)",
              icon: Icon(
                newestFirst ? Icons.arrow_downward : Icons.arrow_upward,
                color: Colors.redAccent,
              ),
              onPressed: () => setState(() => newestFirst = !newestFirst),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildEntries() {
    return RefreshIndicator(
      onRefresh: () async {
        reload();
        try {
          await entriesFuture;
        } catch (_) {
          // Error is displayed by the FutureBuilder below
        }
      },
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: entriesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  "Failed to load entries:\n${snapshot.error}",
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

          final allEntries = snapshot.data ?? [];
          if (allEntries.isEmpty) {
            return ListView(
              padding: const EdgeInsets.all(20),
              children: const [
                Text(
                  "No entries yet. Tap + to add one or import a file.",
                  textAlign: TextAlign.center,
                ),
              ],
            );
          }

          final entries = _filterAndSort(allEntries);
          if (entries.isEmpty) {
            return ListView(
              padding: const EdgeInsets.all(20),
              children: const [
                Text(
                  "No entries match your search.",
                  textAlign: TextAlign.center,
                ),
              ],
            );
          }

          return ListView.separated(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            // Extra bottom padding so the FAB doesn't cover the last item
            padding: const EdgeInsets.only(bottom: 90),
            itemCount: entries.length,
            separatorBuilder: (context, index) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final entry = entries[index];
              final String details = [
                entry["band"],
                entry["mode"],
                entry["frequency"],
              ].where((e) => e != null && e.toString().isNotEmpty).join(" • ");

              return Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  title: Text(
                    (entry["callSign"] ?? "Unknown").toString(),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    [
                      "${_formatDateTime(_parseDate(entry["dateTime"]))} local time",
                      if (details.isNotEmpty) details,
                    ].join("\n"),
                  ),
                  isThreeLine: details.isNotEmpty,
                  trailing: const Icon(Icons.edit),
                  onTap: () => _openEntryForm(entry: entry),
                ),
              );
            },
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: appBar(),
      floatingActionButton: callSign == null
          ? null
          : FloatingActionButton(
              onPressed: () => _openEntryForm(),
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.black,
              child: const Icon(Icons.add),
            ),
      body: SafeArea(
        child: callSign == null
            ? const Center(child: CircularProgressIndicator())
            : Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  spacing: 10,
                  children: [
                    _buildHeader(),
                    Expanded(child: _buildEntries()),
                  ],
                ),
              ),
      ),
    );
  }
}

/// Dialog for creating or editing a single entry. Pops with the entry map.
class _EntryFormDialog extends StatefulWidget {
  const _EntryFormDialog({
    this.existingEntry,
    required this.ownCallSign,
  });
  final Map<String, dynamic>? existingEntry;
  final String ownCallSign;

  @override
  State<_EntryFormDialog> createState() => _EntryFormDialogState();
}

class _EntryFormDialogState extends State<_EntryFormDialog> {
  final contactCallSign = TextEditingController();
  final band = TextEditingController();
  final mode = TextEditingController();
  final frequency = TextEditingController();
  late DateTime dateTime;
  String? errorText;

  bool get isEditing => widget.existingEntry != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existingEntry;
    if (e != null) {
      contactCallSign.text = (e["callSign"] ?? "").toString();
      band.text = (e["band"] ?? "").toString();
      mode.text = (e["mode"] ?? "").toString();
      frequency.text = (e["frequency"] ?? "").toString();
      dateTime = _parseDate(e["dateTime"]);
    } else {
      dateTime = DateTime.now();
    }
  }

  @override
  void dispose() {
    contactCallSign.dispose();
    band.dispose();
    mode.dispose();
    frequency.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: dateTime,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 1825)),
    );
    if (picked == null) return;
    setState(() {
      dateTime = DateTime(
        picked.year,
        picked.month,
        picked.day,
        dateTime.hour,
        dateTime.minute,
      );
    });
  }

  Future<void> _pickTime() async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(dateTime),
    );
    if (picked == null) return;
    setState(() {
      dateTime = DateTime(
        dateTime.year,
        dateTime.month,
        dateTime.day,
        picked.hour,
        picked.minute,
      );
    });
  }

  void _submit() {
    final String contact = contactCallSign.text.trim().toUpperCase();
    if (contact.isEmpty) {
      setState(() => errorText = "Contact call sign cannot be empty");
      return;
    }
    if (contact == widget.ownCallSign) {
      setState(() => errorText = "You can't log a contact with yourself");
      return;
    }
    Navigator.pop(context, {
      "callSign": contact,
      "dateTime": dateTime.toUtc().toIso8601String(),
      "band": band.text.trim(),
      "mode": mode.text.trim().toUpperCase(),
      "frequency": frequency.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(isEditing ? "Edit entry" : "New entry"),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 10,
            children: [
              const SizedBox(height: 4),
              TextField(
                controller: contactCallSign,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(
                  border: const OutlineInputBorder(),
                  label: const Text("Contact call sign"),
                  errorText: errorText,
                ),
              ),
              Row(
                spacing: 10,
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickDate,
                      icon: const Icon(Icons.calendar_today),
                      label: Text(
                        "${humanizeMonth(dateTime.month)}/${dateTime.day}/${dateTime.year}",
                      ),
                    ),
                  ),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickTime,
                      icon: const Icon(Icons.access_time),
                      label: Text(
                        "${_two(dateTime.hour)}:${_two(dateTime.minute)}",
                      ),
                    ),
                  ),
                ],
              ),
              const Text(
                "Local time",
                style: TextStyle(fontSize: 12),
              ),
              Row(
                spacing: 10,
                children: [
                  Expanded(
                    child: TextField(
                      controller: band,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        label: Text("Band"),
                        hintText: "e.g. 20m",
                      ),
                    ),
                  ),
                  Expanded(
                    child: TextField(
                      controller: mode,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        label: Text("Mode"),
                        hintText: "e.g. SSB",
                      ),
                    ),
                  ),
                ],
              ),
              TextField(
                controller: frequency,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  label: Text("Frequency"),
                  hintText: "e.g. 14.250",
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text("Cancel"),
        ),
        TextButton(
          onPressed: _submit,
          child: Text(isEditing ? "Save" : "Add"),
        ),
      ],
    );
  }
}