// ignore_for_file: use_build_context_synchronously

import 'package:material_ui/material_ui.dart';
import 'package:project_radio_active/admin_panel.dart';
import 'package:project_radio_active/functions.dart';
import 'package:project_radio_active/widgets.dart';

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
            obscureText: true,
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
          onTap: ()async{
            //TODO: Verify credentials and pass on to the next page
            try{
              bool credentialsAreValid = await validCredentials(password: password.text);
              if(credentialsAreValid){
                Navigator.push(context, MaterialPageRoute(
                  builder: (context) =>  AdminPanel(
                    adminPassword: password.text,
                  ),
                ));
              }
            }catch(error){
              //Do nothing
              print(error);
            }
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