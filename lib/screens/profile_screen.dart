import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/auth_service.dart';
import '../services/complaint_service.dart';
import '../services/api_service.dart';
import '../services/location_service.dart';
import '../widgets/civic_ui.dart';
import 'reward_screen.dart';
class ProfileScreen extends StatefulWidget{
  const ProfileScreen({super.key});
  @override State<ProfileScreen> createState()=>_ProfileScreenState();
}
class _ProfileScreenState extends State<ProfileScreen>{
  late final stream=ComplaintService().profile();bool busy=false;
  Future<void> home(bool clear)async{
    setState(()=>busy=true);
    try{if(clear){await ApiService.delete('/home');}else{
      final p=await LocationService().getCurrentPosition();
      if(p.accuracy>100)throw Exception('GPS accuracy is low. Try again near your home.');
      await ApiService.put('/home',{'latitude':p.latitude,'longitude':p.longitude});
    }if(mounted)notifyUser(context,clear?'Saved home removed.':'Home location saved privately.');
    }catch(e){if(mounted)notifyUser(context,e.toString());}finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> edit(String old)async{
    final ctrl=TextEditingController(text:old);
    final value=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Edit display name'),content:TextField(controller:ctrl,maxLength:80),actions:[
      TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,ctrl.text.trim()),child:const Text('Save'))]));
    ctrl.dispose();
    if(value!=null&&value.length>=2&&mounted){try{await context.read<AuthService>().updateDisplayName(value);}catch(e){if(mounted)notifyUser(context,e.toString());}}
  }
  @override Widget build(BuildContext context){
    final auth=context.watch<AuthService>();
    return StreamBuilder<DocumentSnapshot<Map<String,dynamic>>>(stream:stream,builder:(context,s){
      if(s.hasError)return PageBody(children:[ErrorState(s.error!)]);
      if(!s.hasData)return const Busy();
      final p=s.data!.data()??{};final name=p['name']?.toString()??'Member';final saved=p['homeLat']!=null&&p['homeLng']!=null;
      return PageBody(children:[
        const Heading('Your account'),const Space(),
        Panel(child:Row(children:[
          CircleAvatar(radius:30,backgroundColor:lime,child:Text(name.isNotEmpty?name[0].toUpperCase():'C',style:const TextStyle(fontSize:26,fontWeight:FontWeight.w800,color:ink))),
          const SizedBox(width:13),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(name,style:Theme.of(context).textTheme.titleLarge),Text(p['email']?.toString()??'',style:const TextStyle(color:muted)),const Space(4),Text(auth.role.toUpperCase(),style:const TextStyle(color:teal,fontSize:11,fontWeight:FontWeight.w800))])),
          IconButton(onPressed:()=>edit(name),icon:const Icon(Icons.edit_outlined))
        ])),const Space(),
        StatRow([StatCard('Points',(p['points'] as num?)?.toInt()??0,Icons.stars_outlined),StatCard('Resolved',(p['resolved_count'] as num?)?.toInt()??0,Icons.verified_outlined),StatCard('Appreciations',(p['appreciations'] as num?)?.toInt()??0,Icons.favorite_border)]),
        const Space(),if(auth.role=='citizen')...[
          OutlinedButton.icon(onPressed:()=>openPage(context,RewardScreen(name:name,points:(p['points'] as num?)?.toInt()??0,resolved:(p['resolved_count'] as num?)?.toInt()??0,appreciations:(p['appreciations'] as num?)?.toInt()??0)),icon:const Icon(Icons.emoji_events_outlined),label:const Text('Achievements & certificate')),
          const Space(),
          Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
            Row(children:[const Icon(Icons.home_outlined,color:teal),const SizedBox(width:8),Text('Saved home location',style:Theme.of(context).textTheme.titleMedium)]),
            const Space(7),Text(saved?'Home is set. The app can show your local 5 km feed without live GPS.':'While at home, capture your current GPS to set your home base.',style:const TextStyle(color:muted)),
            const Space(10),OutlinedButton.icon(onPressed:busy?null:()=>home(false),icon:const Icon(Icons.my_location),label:Text(busy?'Updating…':saved?'Change saved home':'Set current location as home')),
            if(saved)TextButton(onPressed:busy?null:()=>home(true),child:const Text('Remove saved home')),
          ])),const Space(),
        ],
        const Panel(child:Text('Privacy: complaint details and GPS are shared only with authorized people. Approved public summaries use the 5 km community filter. Your display name appears in rankings when you earn points.')),
        const Space(),OutlinedButton.icon(onPressed:()async{
          try{await FirebaseAuth.instance.sendPasswordResetEmail(email:auth.user!.email!);if(context.mounted)notifyUser(context,'Password reset email requested.');}catch(e){if(context.mounted)notifyUser(context,e.toString());}
        },icon:const Icon(Icons.lock_reset),label:const Text('Reset password')),
        const Space(10),FilledButton.icon(onPressed:auth.signOut,icon:const Icon(Icons.logout),label:const Text('Sign out')),
      ]);
    });
  }
}
