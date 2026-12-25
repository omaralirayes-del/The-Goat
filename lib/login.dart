import 'package:chance/bar2.dart';
import 'package:chance/home.dart';
import 'package:chance/leaderboard.dart';

import 'package:chance/profile.dart';
import 'package:chance/signup.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class Login extends StatefulWidget {
  const Login({super.key});

  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> {
  Future<void>  savebool()async{
    final prefs =await SharedPreferences.getInstance();
    await prefs.setBool("activated", true);

  }
  bool secure = true; 
    TextEditingController username = TextEditingController();
  TextEditingController password = TextEditingController();
  
  String errorMessage= "";
bool isLoading = false;
 final supabase = Supabase.instance.client;
Future<void> login() async {
  final name = username.text.trim();
  final pin = password.text.trim();

  // إخفاء أي خطأ سابق قبل بدء المحاولة الجديدة
  setState(() => errorMessage = "");

  // 1. التأكد أن الحقول ليست فارغة
  if (name.isEmpty && pin.isEmpty) {
    setState(() => errorMessage = 'Please enter username and password');
    return;
  }
  if (name.isEmpty) {
    setState(() => errorMessage = 'Please enter username');
    return;
  }
  if (pin.isEmpty) {
    setState(() => errorMessage = 'Please enter password');
    return;
  }

  setState(() => isLoading = true);

  try {
    
    final userRow = await supabase
        .from('profiles')
        .select()
        .eq('username', name)
        .maybeSingle();

    if (userRow == null) {
      setState(() => errorMessage = 'User not found');
      return;
    }

    // 3. التحقق من مطابقة الرقم السري
    final savedPin = (userRow['password'] ?? '').toString();
    if (savedPin != pin) {
      setState(() => errorMessage = 'Password not true');
      return;
    }

    if(mounted){
      await savebool();
      if(mounted){
       Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
  MaterialPageRoute(
    builder: (context) => const MainShell(
      initialIndex: 1, // الهوم في النص
      leaderboardPage: LeaderboardScreen(),
      homePage: Home(),
      profilePage: Profile(),
    ),
  ),
  (route) => false,
);
      }


    }
  }  catch (e, st) {
    debugPrint('LOGIN ERROR: $e');
    debugPrint('STACK TRACE: $st');
    if (!mounted) return;
   setState(() {
     isLoading = false;
    errorMessage = 'Error: $e';
   });
  }
}
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Container(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              height: 200,
              alignment: Alignment.center,
             
              decoration: BoxDecoration(color: const Color.fromARGB(255, 2, 104, 6),borderRadius: BorderRadius.only(bottomLeft: Radius.circular(65),bottomRight: Radius.circular(65))),
               child: Column(
                 children: [
                  const SizedBox( height:60),
                   Text("The Goat",style: TextStyle(color: Colors.white,fontSize: 40,fontWeight: FontWeight.bold),),
                   const SizedBox( height:30),
                    Text("LogIn",style: TextStyle(color: Colors.white,fontSize: 20,fontWeight: FontWeight.bold),),

                 ],
               ),

              ),
              const SizedBox(height: 60,),
              Container(
                width: 200,
                height: 50,
                margin: EdgeInsets.all(5),
                child: TextField(
                  
                  controller: username,
                  cursorColor: Colors.white,
                  style: TextStyle(
                    color: Colors.white,
                    
                    fontSize: 15,
                  ),
                  decoration: InputDecoration(
                    fillColor: Color(0xff026806),
                    filled: true,
                    focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: Colors.white)),
                    hintText: "Username",
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    hintStyle: TextStyle(fontWeight: FontWeight.w400,fontSize: 16,color: Colors.white)
                  ),
                )
              ),
              Container(
                width: 200,
                height: 50,
                margin: EdgeInsets.all(5),
                child: TextField(
                  
                  controller: password,
                  obscureText: secure,
                  
                  cursorColor: Colors.white,
                  style: TextStyle(
                    color: Colors.white,
                    
                    fontSize: 15,
                  ),
                  decoration: InputDecoration(
                    
                    fillColor: Color(0xff026806),
                    filled: true,
                    focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: Colors.white)),
                    hintText: "Password",
                    
                    suffixIcon: IconButton(onPressed: (){setState(() {
                      secure = !secure;
                    });}, icon: Icon(Icons.stream,color: Colors.white,size: 12,)),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    hintStyle: TextStyle(fontWeight: FontWeight.w400,fontSize: 16,color: Colors.white)
                  ),
                )
              ),
              const SizedBox(height: 120,),
              Container(margin: EdgeInsets.all(2),height: 60,width: 130,child: MaterialButton(shape: OutlineInputBorder(borderRadius: BorderRadius.circular(30)),onPressed: ()async{await login();},color: Color(0xff026806),child: isLoading? CircularProgressIndicator(color: Colors.white,strokeWidth: 2,) :Text("Login",style: TextStyle(color: Colors.white,fontSize: 20,fontWeight: FontWeight.w500),),))
           
           ,const SizedBox(height: 7,),   Row(mainAxisAlignment: MainAxisAlignment.center,children: [
            Text("Don't have an account.!",style: TextStyle(color: Colors.white,fontSize: 13),),
            TextButton(onPressed: (){Navigator.of(context).push(MaterialPageRoute(builder: (context)=>Signup()));}, child: Text("SignUp",style: TextStyle(color: Color.fromARGB(255, 3, 168, 9)),))
           ],)
       ,    Center(
            child: Text("$errorMessage",style: TextStyle(color: Colors.red,fontSize: 20),),
           )

          ],
        ),
      ),
    );
  }
}