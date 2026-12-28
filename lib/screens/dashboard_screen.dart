import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/complaint_model.dart';
import '../services/auth_service.dart';
import '../services/complaint_service.dart';
import '../widgets/civic_ui.dart';
import '../widgets/role_shell.dart';
import 'file_complaint_screen.dart';
import 'complaint_details_screen.dart';
import 'community_feed_screen.dart';
import 'leaderboard_screen.dart';
import 'profile_screen.dart';
import 'ai_assistant_screen.dart';

class DashboardScreen extends StatelessWidget{
  const DashboardScreen({super.key});
  @override Widget build(BuildContext context)=>const RoleShell(role:'citizen',pages:[_CitizenHome(),CommunityFeedScreen(),LeaderboardScreen(),ProfileScreen()],destinations:[
    NavigationDestination(icon:Icon(Icons.home_outlined),selectedIcon:Icon(Icons.home_rounded),label:'My reports'),
    NavigationDestination(icon:Icon(Icons.groups_outlined),selectedIcon:Icon(Icons.groups_rounded),label:'Community'),
    NavigationDestination(icon:Icon(Icons.emoji_events_outlined),selectedIcon:Icon(Icons.emoji_events_rounded),label:'Rankings'),
    NavigationDestination(icon:Icon(Icons.person_outline),selectedIcon:Icon(Icons.person),label:'Profile'),
  ]);
}
class _CitizenHome extends StatefulWidget{
  const _CitizenHome();
  @override State<_CitizenHome> createState()=>_CitizenHomeState();
}
class _CitizenHomeState extends State<_CitizenHome>{
  late final stream=ComplaintService().getUserComplaints();String filter='All';
  @override Widget build(BuildContext context){
    final user=context.watch<AuthService>().user;
    final name=user?.displayName?.trim().split(' ').first??'Citizen';
    return StreamBuilder<List<Complaint>>(stream:stream,builder:(context,s){
      final all=s.data??[];
      final resolved=all.where((c)=>c.status==ComplaintStatus.resolved).length;
      final active=all.where((c)=>![ComplaintStatus.resolved,ComplaintStatus.rejected].contains(c.status)).length;
      final filtered=all.where((c)=>filter=='All'||(filter=='Open'&&![ComplaintStatus.resolved,ComplaintStatus.rejected].contains(c.status))||c.status==filter).toList();
      return PageBody(children:[
        Heading('Hello, ${name.isEmpty?'Citizen':name}',subtitle:'Track the improvements you started.'),
        const Space(),DarkHero(title:'See a problem?\nMake a difference.',subtitle:'Submit a private complaint directly to the civic team.',icon:Icons.add_location_alt_outlined,
          action:SizedBox(width:double.infinity,child:FilledButton.icon(style:FilledButton.styleFrom(backgroundColor:lime,foregroundColor:ink),onPressed:()=>openPage(context,const FileComplaintScreen()),icon:const Icon(Icons.add_rounded),label:const Text('Report a new issue')))),
        const Space(10),OutlinedButton.icon(onPressed:()=>openPage(context,const AiAssistantScreen()),icon:const Icon(Icons.auto_awesome),label:const Text('AI assistant • voice report')),
        const Space(),StatRow([StatCard('Total reports',all.length,Icons.assignment_outlined),StatCard('Open cases',active,Icons.pending_actions_outlined,tint:const Color(0xFFFFE8BE)),StatCard('Resolved',resolved,Icons.verified_outlined)]),
        const Space(22),Text('My complaints',style:Theme.of(context).textTheme.titleLarge),const Space(10),
        Wrap(spacing:8,runSpacing:6,children:[for(final value in ['All','Open','Resolved','Rejected'])ChoiceChip(label:Text(value),selected:filter==value,onSelected:(_)=>setState(()=>filter=value))]),
        const Space(12),
        if(s.hasError)ErrorState(s.error!)else if(s.connectionState==ConnectionState.waiting)const Busy()
        else if(filtered.isEmpty)const EmptyState(Icons.assignment_outlined,'No complaints here','New reports and progress updates will appear in this list.')
        else for(final c in filtered)ComplaintTile(c,onTap:()=>openPage(context,ComplaintDetailsScreen(id:c.id))),
      ]);
    });
  }
}
