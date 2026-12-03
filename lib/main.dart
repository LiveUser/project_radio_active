import 'package:material_ui/material_ui.dart';
import 'package:project_radio_active/admin_panel.dart';
import 'package:project_radio_active/widgets.dart';

void main() {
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

class HomePage extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: appBar(),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            spacing: 10,
            children: [
              Contests(),
              AdminLogin(),
            ],
          ),
        ),
      ),
    );
  }
}
class Contests extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return Placeholder();
  }
}
class AdminLogin extends StatefulWidget {
  const new({super.key});

  @override
  State<AdminLogin> createState() => _AdminLoginState();
}

class _AdminLoginState extends State<AdminLogin> {
  final TextEditingController password = TextEditingController();

  @override
  Widget build(BuildContext context) {
    return Column(
      spacing: 10,
      children: [
        Text(
          "Admin Login",
        ),
        SizedBox(
          width: 200,
          child: TextField(
            controller: password,
            decoration: InputDecoration(
              border: OutlineInputBorder(),
              label: Text(
                "Password",
              ),
              focusColor: Colors.redAccent,
            ),
          ),
        ),
        GestureDetector(
          onTap: (){
            //TODO: Verify credentials and pass on to the next page
            Navigator.push(context, MaterialPageRoute(
              builder: (context) =>  AdminPanel(),
            ));
          },
          child: Container(
            width: 200,
            padding: EdgeInsets.all(10),
            color: Colors.redAccent,
            child: Text(
              "Login",
            ),
          ),
        ),
      ],
    );
  }
}