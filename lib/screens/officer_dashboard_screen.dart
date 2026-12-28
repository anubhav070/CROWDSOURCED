import 'package:flutter/material.dart';
import '../models/complaint_model.dart';
import '../services/complaint_service.dart';
import '../widgets/civic_ui.dart';
import '../widgets/role_shell.dart';
import '../services/location_service.dart';
import 'package:geolocator/geolocator.dart';
import 'complaint_details_screen.dart';
import 'leaderboard_screen.dart';
import 'profile_screen.dart';

class OfficerDashboardScreen extends StatelessWidget{
  const OfficerDashboardScreen({super.key});
  @override Widget build(BuildContext context)=>const RoleShell(role:'officer',pages:[_Tasks(),LeaderboardScreen(),ProfileScreen()],destinations:[
    NavigationDestination(icon:Icon(Icons.assignment_outlined),selectedIcon:Icon(Icons.assignment_rounded),label:'My tasks'),
    NavigationDestination(icon:Icon(Icons.emoji_events_outlined),selectedIcon:Icon(Icons.emoji_events_rounded),label:'Rankings'),
    NavigationDestination(icon:Icon(Icons.person_outline),selectedIcon:Icon(Icons.person),label:'Profile'),
  ]);
}
class _Tasks extends StatefulWidget{const _Tasks();@override State<_Tasks> createState()=>_TasksState();}
class _TasksState extends State<_Tasks>{
  late final stream=ComplaintService().getOfficerComplaints();String filter='Active';bool planning=false;Position? start;
  Future<void> plan()async{
    setState(()=>planning=true);
    try{final p=await LocationService().getCurrentPosition();if(mounted)setState(()=>start=p);}
    catch(e){if(mounted)notifyUser(context,e.toString());}finally{if(mounted)setState(()=>planning=false);}
  }
  @override Widget build(BuildContext context)=>StreamBuilder<List<Complaint>>(stream:stream,builder:(context,s){
    final all=s.data??[];
    final active=all.where((c)=>[ComplaintStatus.assigned,ComplaintStatus.onSite,ComplaintStatus.rework].contains(c.status)).length;
    final review=all.where((c)=>c.status==ComplaintStatus.review).length;
    final resolved=all.where((c)=>c.status==ComplaintStatus.resolved).length;
    final tasks=all.where((c)=>filter=='All'||(filter=='Active'&&[ComplaintStatus.assigned,ComplaintStatus.onSite,ComplaintStatus.rework].contains(c.status))||c.status==filter).toList();
    tasks.sort((a,b){
      final late=(b.overdue?1:0).compareTo(a.overdue?1:0);
      if(late!=0)return late;
      final priority=b.priorityScore.compareTo(a.priorityScore);
      if(priority!=0)return priority;
      if(start!=null){
        double distance(Complaint c)=>c.hasLocation?Geolocator.distanceBetween(start!.latitude,start!.longitude,c.latitude!,c.longitude!):double.infinity;
        final proximity=distance(a).compareTo(distance(b));
        if(proximity!=0)return proximity;
      }
      return a.createdAt.compareTo(b.createdAt);
    });
    return PageBody(children:[
      const Heading('Field operations',subtitle:'Your assigned tasks and verification progress.'),const Space(),
      DarkHero(title:'$active active field tasks',subtitle:'Open a task, navigate to the site, confirm GPS arrival and capture proof after fixing the issue.',icon:Icons.engineering_outlined),
      const Space(),StatRow([StatCard('Active tasks',active,Icons.location_on_outlined),StatCard('In review',review,Icons.hourglass_top_rounded,tint:const Color(0xFFFFE8BE)),StatCard('Verified',resolved,Icons.verified_outlined)]),
      const Space(10),OutlinedButton.icon(onPressed:planning?null:plan,icon:const Icon(Icons.route_rounded),label:Text(planning?'Getting location…':start==null?'Plan field tasks by urgency & distance':'Refresh nearby task order')),
      if(start!=null)const Padding(padding:EdgeInsets.only(top:5),child:Text('Overdue and high priority first, then straight-line distance from your current location. Open a task for directions.',style:TextStyle(color:muted,fontSize:12))),
      const Space(22),Text('Assigned complaints',style:Theme.of(context).textTheme.titleLarge),const Space(10),
      Wrap(spacing:8,runSpacing:5,children:[for(final v in ['Active',ComplaintStatus.review,ComplaintStatus.resolved,'All'])ChoiceChip(label:Text(ComplaintStatus.label(v)),selected:filter==v,onSelected:(_)=>setState(()=>filter=v))]),const Space(12),
      if(s.hasError)ErrorState(s.error!)else if(s.connectionState==ConnectionState.waiting)const Busy()
      else if(tasks.isEmpty)const EmptyState(Icons.task_alt_outlined,'No tasks here','New assignments and status updates appear automatically.')
      else for(final c in tasks)ComplaintTile(c,onTap:()=>openPage(context,ComplaintDetailsScreen(id:c.id))),
    ]);
  });
}
