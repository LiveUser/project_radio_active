import 'package:material_ui/material_ui.dart';
import 'package:project_radio_active/widgets.dart';

class AdminPanel extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: appBar(),
      floatingActionButton: FloatingActionButton(
        onPressed: (){
          //TODO: Insert Contest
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