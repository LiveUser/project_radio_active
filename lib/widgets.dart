import 'package:material_ui/material_ui.dart';

AppBar appBar({List<Widget>? actions}) {
  return AppBar(
    centerTitle: true,
    title: Text(
      "Project Radio Active",
      style: TextStyle(fontFamily: "Dots", fontSize: 25),
    ),
    backgroundColor: Colors.redAccent,
    foregroundColor: Colors.black,
    actions: actions,
  );
}
