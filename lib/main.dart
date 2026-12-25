import 'package:chance/bar2.dart';
import 'package:chance/home.dart';
import 'package:chance/leaderboard.dart';
import 'package:chance/login.dart';
import 'package:chance/profile.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main()async{
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: "https://teglnjazdtdzxnnjosld.supabase.co",
    anonKey: "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InRlZ2xuamF6ZHRkenhubmpvc2xkIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTgxNDI0NjgsImV4cCI6MjExMzcxODQ2OH0.isxlbFxFKuxiWpHtOCu_lK0x7sEL9y6q-FsU43LIFvY"
  );

  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  bool go = false;

  Future<void> getInstance()async{
    final prefs = await SharedPreferences.getInstance();
    final check = await prefs.getBool("activated");
    if(mounted){
      setState(() {
          go = check ?? false;
      });
      
    }
  }
  
  @override
  void initState(){
    super.initState();
     getInstance();

  }
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
  theme: ThemeData(fontFamily: "Font"),
  debugShowCheckedModeBanner: false,
  home: go
      ? const MainShell(
          initialIndex: 1, // الهوم في النص
          leaderboardPage: LeaderboardScreen(),
          homePage: Home(),
          profilePage: Profile(),
        )
      : const Login(),
);
  }
}