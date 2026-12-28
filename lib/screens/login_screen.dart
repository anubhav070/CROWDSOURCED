import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/auth_service.dart';
import '../widgets/civic_ui.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override State<LoginScreen> createState()=>_LoginScreenState();
}
class _LoginScreenState extends State<LoginScreen> {
  final form=GlobalKey<FormState>();
  final name=TextEditingController(),email=TextEditingController(),password=TextEditingController();
  bool signup=false,hidden=true,busy=false;
  @override void dispose(){name.dispose();email.dispose();password.dispose();super.dispose();}
  Future<void> submit() async {
    if(!form.currentState!.validate())return;
    FocusScope.of(context).unfocus();
    final auth=context.read<AuthService>();
    setState(()=>busy=true);
    try {
      if(signup){await auth.signUp(email.text,password.text,name.text);}
      else {await auth.signIn(email.text,password.text);}
    } on FirebaseAuthException catch(e){if(mounted)notifyUser(context,e.message??'Authentication failed.');}
    catch(e){if(mounted)notifyUser(context,e.toString());}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext context)=>Scaffold(body:SafeArea(child:Center(child:SingleChildScrollView(
    padding:const EdgeInsets.all(24),child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:460),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Row(children:[Container(width:48,height:48,decoration:BoxDecoration(color:ink,borderRadius:BorderRadius.circular(15)),child:const Icon(Icons.location_city_rounded,color:lime,size:29)),
        const SizedBox(width:12),const Text('Crowdsourced\nCivic',style:TextStyle(color:ink,fontSize:19,fontWeight:FontWeight.w900,height:1.05))]),
      const Space(28),const DarkHero(title:'Better streets.\nStronger communities.',subtitle:'Report local issues. Track verified work. Celebrate the people making change happen.',icon:Icons.location_city_rounded),
      const Space(24),Heading(signup?'Create citizen account':'Welcome back',subtitle:signup?'Join your local civic community.':'Citizens, officers and administrators sign in here.'),
      const Space(18),Form(key:form,child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        if(signup)...[TextFormField(controller:name,textCapitalization:TextCapitalization.words,maxLength:80,decoration:const InputDecoration(labelText:'Full name',prefixIcon:Icon(Icons.person_outline),counterText:''),validator:(v)=>v!.trim().length<2?'Enter your name':null),const Space(12)],
        TextFormField(controller:email,keyboardType:TextInputType.emailAddress,decoration:const InputDecoration(labelText:'Email',prefixIcon:Icon(Icons.mail_outline)),validator:(v)=>!v!.contains('@')?'Enter a valid email':null),
        const Space(12),TextFormField(controller:password,obscureText:hidden,decoration:InputDecoration(labelText:'Password',prefixIcon:const Icon(Icons.lock_outline),suffixIcon:IconButton(onPressed:()=>setState(()=>hidden=!hidden),icon:Icon(hidden?Icons.visibility_outlined:Icons.visibility_off_outlined))),
          validator:(v)=>v!.length<6?'At least 6 characters':null),
        if(!signup)Align(alignment:Alignment.centerRight,child:TextButton(onPressed:busy?null:()async{
          if(!email.text.contains('@')){notifyUser(context,'Enter your email first.');return;}
          try{await FirebaseAuth.instance.sendPasswordResetEmail(email:email.text.trim());if(mounted)notifyUser(context,'If the account exists, a reset email has been sent.');}catch(e){if(mounted)notifyUser(context,'Could not request reset. Try again.');}
        },child:const Text('Forgot password?'))),
        const Space(14),FilledButton(onPressed:busy?null:submit,child:busy?const SizedBox(width:22,height:22,child:CircularProgressIndicator(strokeWidth:2,color:Colors.white)):Text(signup?'Create account':'Sign in')),
      ])),
      const Space(10),TextButton(onPressed:busy?null:()=>setState(()=>signup=!signup),child:Text(signup?'Already registered? Sign in':'New citizen? Create account')),
      const Text('Officer accounts are created by an administrator only.',textAlign:TextAlign.center,style:TextStyle(color:muted,fontSize:12)),
    ]))))));
}
