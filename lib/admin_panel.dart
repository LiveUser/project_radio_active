import 'package:material_ui/material_ui.dart';
import 'package:project_radio_active/contest_creator.dart';
import 'package:project_radio_active/widgets.dart';

class AdminPanel extends StatefulWidget {
  const new({
    super.key,
    required this.adminPassword,
  });
  final String adminPassword;

  @override
  State<AdminPanel> createState() => _AdminPanelState();
}

class _AdminPanelState extends State<AdminPanel> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: appBar(),
      floatingActionButton: FloatingActionButton(
        onPressed: ()async{
          //Insert Contest
          await Navigator.push(context, MaterialPageRoute(
            builder: (context) => ContestCreator(
              password: widget.adminPassword,
            ),
          ));
          setState(() {
            
          });
        },
        backgroundColor: Colors.redAccent,
        foregroundColor: Colors.black,
        child: Icon(
          Icons.add,
        ),
      ),
    );
  }
}