import 'package:material_ui/material_ui.dart';
import 'package:project_radio_active/contest_creator.dart';
import 'package:project_radio_active/functions.dart';
import 'package:project_radio_active/widgets.dart';
import 'package:toastification/toastification.dart';

class AdminPanel extends StatefulWidget {
  const AdminPanel({
    super.key,
    required this.adminPassword,
  });
  final String adminPassword;

  @override
  State<AdminPanel> createState() => _AdminPanelState();
}

class _AdminPanelState extends State<AdminPanel> {
  late Future<List<Map<String, dynamic>>> contestsFuture;

  // UUIDs currently being deleted (prevents double taps)
  final Set<String> deleting = {};

  final TextEditingController searchController = TextEditingController();
  String searchQuery = "";
  bool newestFirst = true;

  @override
  void initState() {
    super.initState();
    contestsFuture = getContests();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  void reload() {
    setState(() {
      contestsFuture = getContests();
    });
  }

  static DateTime _toDate(dynamic v) =>
      (v is DateTime ? v : DateTime.parse(v as String)).toLocal();

  static String _formatDate(DateTime d) =>
      "${humanizeMonth(d.month)}/${d.day}/${d.year}";

  void _showError(Object error) {
    toastification.show(
      context: context,
      type: ToastificationType.error,
      title: Text(error.toString()),
      autoCloseDuration: const Duration(seconds: 3),
    );
  }

  /// Filters by the search query (name or description) and sorts by start date.
  List<Map<String, dynamic>> _filterAndSort(List<Map<String, dynamic>> all) {
    final String q = searchQuery.trim().toLowerCase();

    final List<Map<String, dynamic>> result = all.where((contest) {
      if (q.isEmpty) return true;
      final String name = (contest["contestName"] ?? "").toString().toLowerCase();
      final String desc = (contest["description"] ?? "").toString().toLowerCase();
      return name.contains(q) || desc.contains(q);
    }).toList();

    result.sort((a, b) {
      final int cmp = _toDate(a["from"]).compareTo(_toDate(b["from"]));
      return newestFirst ? -cmp : cmp;
    });

    return result;
  }

  Future<void> _openEditor({Map<String, dynamic>? contest}) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ContestCreator(
          password: widget.adminPassword,
          existingContest: contest,
        ),
      ),
    );
    if (!mounted) return;
    reload();
  }

  Future<void> _confirmDelete(Map<String, dynamic> contest) async {
    final String uuid = contest["uuid"];
    if (deleting.contains(uuid)) return;

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Delete contest?"),
        content: Text(
          "\"${contest["contestName"]}\" will be permanently deleted.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
            child: const Text("Delete"),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => deleting.add(uuid));
    try {
      await deleteContest(
        password: widget.adminPassword,
        uuid: uuid,
      );
      if (!mounted) return;
      deleting.remove(uuid);
      reload();
    } catch (error) {
      if (!mounted) return;
      setState(() => deleting.remove(uuid));
      _showError(error);
    }
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      child: Row(
        spacing: 10,
        children: [
          Expanded(
            child: TextField(
              controller: searchController,
              onChanged: (value) => setState(() => searchQuery = value),
              decoration: InputDecoration(
                border: const OutlineInputBorder(),
                hintText: "Search contests",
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
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: appBar(),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openEditor(),
        backgroundColor: Colors.redAccent,
        foregroundColor: Colors.black,
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          _buildSearchBar(),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                reload();
                try {
                  await contestsFuture;
                } catch (_) {
                  // Error is displayed by the FutureBuilder below
                }
              },
              child: FutureBuilder<List<Map<String, dynamic>>>(
                future: contestsFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (snapshot.hasError) {
                    return ListView(
                      padding: const EdgeInsets.all(20),
                      children: [
                        Text(
                          "Failed to load contests:\n${snapshot.error}",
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

                  final allContests = snapshot.data ?? [];
                  if (allContests.isEmpty) {
                    return ListView(
                      padding: const EdgeInsets.all(20),
                      children: const [
                        Text(
                          "No contests yet. Tap + to create one.",
                          textAlign: TextAlign.center,
                        ),
                      ],
                    );
                  }

                  final contests = _filterAndSort(allContests);
                  if (contests.isEmpty) {
                    return ListView(
                      padding: const EdgeInsets.all(20),
                      children: const [
                        Text(
                          "No contests match your search.",
                          textAlign: TextAlign.center,
                        ),
                      ],
                    );
                  }

                  return ListView.separated(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    // Extra bottom padding so the FAB doesn't cover the last item
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 90),
                    itemCount: contests.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final contest = contests[index];
                      final bool isDeleting =
                          deleting.contains(contest["uuid"]);

                      return Card(
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          title: Text(
                            contest["contestName"] ?? "Untitled",
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            "${_formatDate(_toDate(contest["from"]))} - ${_formatDate(_toDate(contest["to"]))} local time",
                          ),
                          onTap: isDeleting
                              ? null
                              : () => _openEditor(contest: contest),
                          trailing: isDeleting
                              ? const SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      tooltip: "Edit",
                                      icon: const Icon(Icons.edit),
                                      onPressed: () =>
                                          _openEditor(contest: contest),
                                    ),
                                    IconButton(
                                      tooltip: "Delete",
                                      icon: const Icon(
                                        Icons.delete,
                                        color: Colors.redAccent,
                                      ),
                                      onPressed: () => _confirmDelete(contest),
                                    ),
                                  ],
                                ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}