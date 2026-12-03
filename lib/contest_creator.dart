import 'package:material_ui/material_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:project_radio_active/functions.dart';
import 'package:project_radio_active/widgets.dart';

class ContestCreator extends StatefulWidget {
  const new({
    super.key,
    required this.password,
  });
  final String password;
  @override
  State<ContestCreator> createState() => _ContestCreatorState();
}

class _ContestCreatorState extends State<ContestCreator> {
  TextEditingController contestName = TextEditingController();
  DateTimeRange? eventDuration;
  TextEditingController toleranceInMinutes = TextEditingController();
  TextEditingController rules = TextEditingController();
  TextEditingController description = TextEditingController();

  bool submitting = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: appBar(),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(20),
        child: Column(
          spacing: 10,
          children: [
            //Contest Name
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: contestName,
                    decoration: InputDecoration(
                      border: OutlineInputBorder(),
                      label: Text(
                        "Contest Name",
                      ),
                      focusColor: Colors.redAccent,
                    ),
                  ),
                ),
              ],
            ),
            //From and to fields
            EventDurationPicker(
              onChange: (newRange){
                eventDuration = newRange;
              },
            ),
            //Tolerance in minutes (for determining confirmations)
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: toleranceInMinutes,
                    decoration: InputDecoration(
                      border: OutlineInputBorder(),
                      label: Text(
                        "Tolerance in minutes",
                      ),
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
                    decoration: InputDecoration(
                      border: OutlineInputBorder(),
                      label: Text(
                        "Rules",
                      ),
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
                    decoration: InputDecoration(
                      border: OutlineInputBorder(),
                      label: Text(
                        "Description",
                      ),
                      focusColor: Colors.redAccent,
                    ),
                  ),
                ),
              ],
            ),
            GestureDetector(
              onTap: (){
                //TODO: Submit contest
                if(!submitting){
                  submitting = true;
                  try{
                    //TODO: Parse fields and submit contest
                    
                    Navigator.pop(context);
                  }catch(error){
                    submitting = false;
                  }
                }
              },
              child: Container(
                color: Colors.redAccent,
                width: double.infinity,
                padding: EdgeInsets.all(10),
                child: Text(
                  "Create Contest",
                  style: TextStyle(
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
  const new({
    super.key,
    required this.onChange,
  });
  final Function(DateTimeRange? range) onChange;
  @override
  State<EventDurationPicker> createState() => _EventDurationPickerState();
}

class _EventDurationPickerState extends State<EventDurationPicker> {
  DateTimeRange? eventDuration;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: ()async{
        DateTimeRange? newRange = await showDateRangePicker(
          context: context, 
          initialDateRange: DateTimeRange(
            start: DateTime.now(), 
            end: DateTime.now().add(Duration(days: 1)),
          ),
          firstDate: DateTime(0), 
          lastDate: DateTime.now().add(Duration(days: 1825))
        );
        setState(() {
          eventDuration = newRange;
        });
        widget.onChange(eventDuration);
      },
      child: Container(
        color: Colors.redAccent,
        padding: EdgeInsets.all(10),
        width: double.infinity,
        child: eventDuration == null ? Text(
          "Event duration has not yet been selected (tap to select local date range)",
          style: TextStyle(
            color: Colors.white,
          ),
          textAlign: TextAlign.center,
        ) : Text(
          "${humanizeMonth(eventDuration!.start.month)}/${eventDuration!.start.day}/${eventDuration!.start.year} - ${humanizeMonth(eventDuration!.end.month)}/${eventDuration!.end.day}/${eventDuration!.end.year} local time",
          style: TextStyle(
            color: Colors.white,
          ),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}