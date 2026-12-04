// ignore_for_file: use_build_context_synchronously

import 'package:material_ui/material_ui.dart';
import 'package:project_radio_active/admin_panel.dart';
import 'package:project_radio_active/functions.dart';
import 'package:project_radio_active/widgets.dart';
import 'package:toastification/toastification.dart';
import 'contest_entries_page.dart';
import 'contest_results.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Project Radio Active',
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: appBar(),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Wide screens: contests on the left, login on the right.
              // Narrow screens (phones): login on top, contests below.
              if (constraints.maxWidth >= 700) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 20,
                  children: [
                    Expanded(child: Contests()),
                    AdminLogin(
                      reload: (){
                        setState(() {
                          
                        });
                      },
                    ),
                  ],
                );
              }
              return Column(
                spacing: 20,
                children: [
                  AdminLogin(
                    reload: (){
                      setState(() {
                        
                      });
                    },
                  ),
                  Expanded(child: Contests()),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class Contests extends StatefulWidget {
  const Contests({super.key});

  @override
  State<Contests> createState() => _ContestsState();
}

class _ContestsState extends State<Contests> {
  late Future<List<Map<String, dynamic>>> contestsFuture;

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

  /// Filters by the search query (name or description) and sorts by start date.
  List<Map<String, dynamic>> _filterAndSort(List<Map<String, dynamic>> all) {
    final String q = searchQuery.trim().toLowerCase();

    final List<Map<String, dynamic>> result = all.where((contest) {
      if (q.isEmpty) return true;
      final String name =
          (contest["contestName"] ?? "").toString().toLowerCase();
      final String desc =
          (contest["description"] ?? "").toString().toLowerCase();
      return name.contains(q) || desc.contains(q);
    }).toList();

    result.sort((a, b) {
      final int cmp = _toDate(a["from"]).compareTo(_toDate(b["from"]));
      return newestFirst ? -cmp : cmp;
    });

    return result;
  }

  void _openContest(Map<String, dynamic> contest) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ContestEntriesPage(contest: contest),
      ),
    );
  }

  /// Shows the contest name, rules, and description in a dialog.
  /// Falls back to a friendly placeholder when either field is blank.
  void _showRulesAndDescription(
    BuildContext context,
    Map<String, dynamic> contest,
  ) {
    final String name = (contest["contestName"] ?? "Untitled").toString();
    final String rules = (contest["rules"] ?? "").toString().trim();
    final String description =
        (contest["description"] ?? "").toString().trim();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(name),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Rules",
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(rules.isEmpty ? "No rules provided." : rules),
              const SizedBox(height: 16),
              const Text(
                "Description",
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(description.isEmpty
                  ? "No description provided."
                  : description),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Close"),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Row(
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
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      spacing: 10,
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
              future: ()async{
                contestsFuture = getContests();
                return contestsFuture;
              }(),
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
                        "No contests available yet.",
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
                  itemCount: contests.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final contest = contests[index];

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
                        leading: GestureDetector(
                          onTap: (){
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => ContestResults(contestUUID: contest["uuid"]),
                              ),
                            );
                          },
                          child: Container(
                            width: 50,
                            height: 50,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.redAccent,
                            ),
                            child: Icon(
                              Icons.analytics,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: "Rules & description",
                              icon: const Icon(Icons.info_outline),
                              onPressed: () => _showRulesAndDescription(
                                context,
                                contest,
                              ),
                            ),
                            const Icon(Icons.chevron_right),
                          ],
                        ),
                        onTap: () => _openContest(contest),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class AdminLogin extends StatefulWidget {
  const AdminLogin({
    super.key,
    required this.reload,
  });
  final Function reload;
  @override
  State<AdminLogin> createState() => _AdminLoginState();
}

class _AdminLoginState extends State<AdminLogin> {
  final TextEditingController password = TextEditingController();
  bool loggingIn = false;

  @override
  void dispose() {
    password.dispose();
    super.dispose();
  }

  void _showError(String message) {
    toastification.show(
      context: context,
      type: ToastificationType.error,
      title: Text(message),
      autoCloseDuration: const Duration(seconds: 3),
    );
  }

  Future<void> _login() async {
    if (loggingIn) return;
    setState(() => loggingIn = true);
    try {
      //Verify credentials and pass on to the next page
      bool credentialsAreValid =
          await validCredentials(password: password.text);
      if (credentialsAreValid) {
        final String enteredPassword = password.text;
        password.clear();
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => AdminPanel(
              adminPassword: enteredPassword,
            ),
          ),
        );
        widget.reload();
      } else {
        _showError("Invalid password");
      }
    } catch (error) {
      _showError(error.toString());
    } finally {
      if (mounted) setState(() => loggingIn = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 10,
      children: [
        const Text("Admin Login"),
        SizedBox(
          width: 200,
          child: TextField(
            controller: password,
            obscureText: true,
            onSubmitted: (_) => _login(),
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              label: Text("Password"),
              focusColor: Colors.redAccent,
            ),
          ),
        ),
        GestureDetector(
          onTap: _login,
          child: Container(
            width: 200,
            padding: const EdgeInsets.all(10),
            color: Colors.redAccent,
            child: loggingIn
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
                : const Text(
                    "Login",
                    style: TextStyle(color: Colors.white),
                    textAlign: TextAlign.center,
                  ),
          ),
        ),
      ],
    );
  }
}