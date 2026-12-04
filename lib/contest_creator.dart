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
  final contestName = TextEditingController();
  final toleranceInMinutes = TextEditingController();
  final rules = TextEditingController();
  final description = TextEditingController();
  DateTimeRange? eventDuration;

  bool submitting = false;

  bool get isEditing => widget.existingContest != null;

  static DateTime _toDate(dynamic v) =>
      (v is DateTime ? v : DateTime.parse(v as String)).toLocal();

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
            //Contest Name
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
            //From and to fields
            EventDurationPicker(
              initialRange: eventDuration,
              onChange: (newRange) {
                eventDuration = newRange;
              },
            ),
            //Tolerance in minutes (for determining confirmations)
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
            //Rules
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
            //Description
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
            GestureDetector(
              onTap: () async {
                //Submit contest
                //Prevent submitting more than once with the boolean
                if (!submitting) {
                  submitting = true;
                  try {
                    //Parse fields and submit contest
                    if (contestName.text.isEmpty) {
                      throw "Contest name field cannot be empty";
                    }
                    if (eventDuration == null) {
                      throw "Must select event duration";
                    }
                    int? toleranceInMinutesAsInt =
                        int.tryParse(toleranceInMinutes.text);
                    if (toleranceInMinutesAsInt == null) {
                      throw "Tolerance in minutes must be an integer";
                    }
                    if (rules.text.isEmpty || description.text.isEmpty) {
                      throw "Rules and description cannot be empty.";
                    }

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
                  style: const TextStyle(
                    fontSize: 30,
                    color: Colors.white,
                  ),
                  textAlign: TextAlign.center,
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

        DateTimeRange? newRange = await showDateRangePicker(
          context: context,
          initialDateRange: eventDuration ??
              DateTimeRange(start: now, end: now.add(const Duration(days: 1))),
          firstDate: DateTime(2000),
          lastDate: last,
        );
        // Cancelling the dialog returns null; keep the previous selection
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