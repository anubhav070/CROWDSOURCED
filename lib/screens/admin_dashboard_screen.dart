import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../models/complaint_model.dart';
import '../services/complaint_service.dart';
import '../widgets/civic_ui.dart';
import '../widgets/role_shell.dart';
import 'add_officer_screen.dart';
import 'complaint_details_screen.dart';
import 'leaderboard_screen.dart';
import 'profile_screen.dart';
import 'admin_analytics_screen.dart';

class AdminDashboardScreen extends StatelessWidget{
  const AdminDashboardScreen({super.key});
  @override Widget build(BuildContext context)=>const RoleShell(role:'admin',pages:[_AdminQueue(),_Officers(),LeaderboardScreen(),ProfileScreen()],destinations:[
    NavigationDestination(icon:Icon(Icons.dashboard_outlined),selectedIcon:Icon(Icons.dashboard_rounded),label:'Requests'),
    NavigationDestination(icon:Icon(Icons.engineering_outlined),selectedIcon:Icon(Icons.engineering_rounded),label:'Officers'),
    NavigationDestination(icon:Icon(Icons.emoji_events_outlined),selectedIcon:Icon(Icons.emoji_events_rounded),label:'Rankings'),
    NavigationDestination(icon:Icon(Icons.person_outline),selectedIcon:Icon(Icons.person),label:'Profile'),
  ]);
}
class _AdminQueue extends StatefulWidget{
  const _AdminQueue();
  @override State<_AdminQueue> createState()=>_AdminQueueState();
}
class _AdminQueueState extends State<_AdminQueue>{
  late final stream=ComplaintService().getAllComplaints();String filter='All';
  final search=TextEditingController();
  @override void dispose(){search.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>StreamBuilder<List<Complaint>>(stream:stream,builder:(context,s){
    final all=s.data??[];
    final pending=all.where((c)=>c.status==ComplaintStatus.pending).length;
    final review=all.where((c)=>c.status==ComplaintStatus.review).length;
    final resolved=all.where((c)=>c.status==ComplaintStatus.resolved).length;
    final q=search.text.trim().toLowerCase();
    final results=all.where((c)=>(filter=='All'||c.status==filter)&&('${c.title} ${c.category} ${c.id} ${c.reporter}'.toLowerCase().contains(q))).toList();
    return PageBody(children:[
      const Heading('Admin control centre',subtitle:'Manage reports, assignments and verified public outcomes.'),
      const Space(),DarkHero(title:review>0?'$review proofs to review':'Complaint operations',subtitle:'$pending new complaints waiting for assignment. Review work before it is published.',icon:Icons.admin_panel_settings_outlined,
        action:SizedBox(width:double.infinity,child:FilledButton.icon(style:FilledButton.styleFrom(backgroundColor:lime,foregroundColor:ink),onPressed:()=>setState(()=>filter=ComplaintStatus.review),icon:const Icon(Icons.fact_check_outlined),label:const Text('Review pending proofs')))),
      const Space(10),OutlinedButton.icon(onPressed:()=>openPage(context,const AdminAnalyticsScreen()),icon:const Icon(Icons.insights_rounded),label:const Text('City intelligence & SLA heatmap')),
      const Space(),StatRow([StatCard('New requests',pending,Icons.inbox_outlined,tint:const Color(0xFFFFE8BE)),StatCard('Need review',review,Icons.fact_check_outlined),StatCard('Resolved',resolved,Icons.verified_outlined)]),
      const Space(22),Row(children:[Expanded(child:Text('Complaint queue',style:Theme.of(context).textTheme.titleLarge)),Text('${results.length} cases',style:const TextStyle(color:muted))]),const Space(10),
      TextField(controller:search,onChanged:(_)=>setState((){}),decoration:const InputDecoration(hintText:'Search reports',prefixIcon:Icon(Icons.search))),
      const Space(10),SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(children:[for(final v in ['All',...ComplaintStatus.all])Padding(padding:const EdgeInsets.only(right:8),child:ChoiceChip(label:Text(ComplaintStatus.label(v)),selected:filter==v,onSelected:(_)=>setState(()=>filter=v)))])),const Space(12),
      if(s.hasError)ErrorState(s.error!)else if(s.connectionState==ConnectionState.waiting)const Busy()
      else if(results.isEmpty)const EmptyState(Icons.inbox_outlined,'No matching requests','Choose another status or wait for new complaints.')
      else for(final c in results)ComplaintTile(c,onTap:()=>openPage(context,ComplaintDetailsScreen(id:c.id))),
    ]);
  });
}
class _Officers extends StatefulWidget{const _Officers();@override State<_Officers> createState()=>_OfficersState();}
class _OfficersState extends State<_Officers>{
  late final stream=ComplaintService().officers();
  @override Widget build(BuildContext context)=>StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(stream:stream,builder:(context,s){
    final docs=s.data?.docs??[];
    return PageBody(children:[
      const Heading('Field team',subtitle:'Create officers and manage their department assignments.'),const Space(),
      DarkHero(title:'${docs.length} field officers',subtitle:'Only administrators can create field officer accounts.',icon:Icons.engineering_outlined,
        action:SizedBox(width:double.infinity,child:FilledButton.icon(style:FilledButton.styleFrom(backgroundColor:lime,foregroundColor:ink),onPressed:()=>openPage(context,const AddOfficerScreen()),icon:const Icon(Icons.person_add_alt_1),label:const Text('Add officer')))),
      const Space(),Text('Officer directory',style:Theme.of(context).textTheme.titleLarge),const Space(12),
      if(s.hasError)ErrorState(s.error!)else if(s.connectionState==ConnectionState.waiting)const Busy()
      else if(docs.isEmpty)const EmptyState(Icons.engineering_outlined,'No officers yet','Add your first officer to start assigning complaints.'),
      for(final doc in docs)Padding(padding:const EdgeInsets.only(bottom:10),child:Panel(child:Row(children:[
        const CircleAvatar(backgroundColor:lime,child:Icon(Icons.engineering_outlined,color:ink)),const SizedBox(width:12),
        Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(doc.data()['name']?.toString()??'Officer',style:const TextStyle(fontWeight:FontWeight.w800)),Text('${doc.data()['department']??'—'} • ${doc.data()['area']??'—'}',style:const TextStyle(color:muted,fontSize:12)),
          Text(doc.data()['email']?.toString()??'',style:const TextStyle(color:muted,fontSize:12)),
        ])),Column(children:[Text('${doc.data()['resolved_count']??0}',style:const TextStyle(fontWeight:FontWeight.w900,fontSize:20,color:teal)),const Text('resolved',style:TextStyle(color:muted,fontSize:11))])
      ]))),
    ]);
  });
}
