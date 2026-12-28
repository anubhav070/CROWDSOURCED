import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/complaint_model.dart';
import '../services/auth_service.dart';
import '../services/complaint_service.dart';
import '../services/location_service.dart';
import '../widgets/civic_ui.dart';
import '../widgets/status_stepper.dart';
import 'assign_officer_screen.dart';
import 'submit_resolution_screen.dart';
import 'verify_resolution_screen.dart';

class ComplaintDetailsScreen extends StatefulWidget{
  final String id;
  const ComplaintDetailsScreen({super.key,required this.id});
  @override State<ComplaintDetailsScreen> createState()=>_ComplaintDetailsScreenState();
}
class _ComplaintDetailsScreenState extends State<ComplaintDetailsScreen>{
  final service=ComplaintService();late final stream=service.watch(widget.id);bool busy=false;
  Future<void> arrive()async{
    setState(()=>busy=true);
    try{final p=await LocationService().getCurrentPosition();
      await service.action(widget.id,'arrive',LocationService.body(p));
      if(mounted)notifyUser(context,'Arrival verified. You can now complete the work.');
    }catch(e){if(mounted)notifyUser(context,e.toString());}finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> reject()async{
    final reason=await requestReason(context,'Reject complaint');
    if(reason==null||!mounted)return;
    setState(()=>busy=true);
    try{await service.action(widget.id,'reject',{'reason':reason});if(mounted)notifyUser(context,'Complaint rejected and citizen notified.');}
    catch(e){if(mounted)notifyUser(context,e.toString());}finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> changeCase(String action,String heading)async{
    final reason=await requestReason(context,heading);
    if(reason==null||!mounted)return;
    setState(()=>busy=true);
    try{await service.action(widget.id,action,{'reason':reason});
      if(mounted)notifyUser(context,action=='reopen'?'Complaint reopened and public post hidden.':'Complaint escalated.');
    }catch(e){if(mounted)notifyUser(context,e.toString());}finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> feedback(Complaint c)async{
    var rating=(c.data['rating'] as num?)?.toInt()??5;
    final comment=TextEditingController(text:c.data['feedback']?.toString()??'');
    final accepted=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,change)=>AlertDialog(
      title:const Text('Rate the resolution'),content:Column(mainAxisSize:MainAxisSize.min,children:[
        Wrap(children:[for(int i=1;i<=5;i++)IconButton(onPressed:()=>change(()=>rating=i),icon:Icon(i<=rating?Icons.star_rounded:Icons.star_outline_rounded,color:Colors.amber.shade800))]),
        TextField(controller:comment,maxLength:500,maxLines:3,decoration:const InputDecoration(labelText:'Your feedback (optional)'))
      ]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Save feedback'))])));
    final value=comment.text.trim();comment.dispose();
    if(accepted!=true||!mounted)return;
    setState(()=>busy=true);
    try{await service.action(widget.id,'feedback',{'rating':rating,'comment':value});
      if(mounted)notifyUser(context,'Thank you for sharing your feedback.');
    }catch(e){if(mounted)notifyUser(context,e.toString());}finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> directions(Complaint c)async{
    final uri=Uri.https('www.google.com','/maps/dir/',{'api':'1','destination':'${c.latitude},${c.longitude}'});
    try{if(!await launchUrl(uri,mode:LaunchMode.externalApplication)&&mounted)notifyUser(context,'Could not open maps.');}
    catch(e){if(mounted)notifyUser(context,'Could not open maps.');}
  }
  @override Widget build(BuildContext context){
    final role=context.watch<AuthService>().role;
    return Scaffold(appBar:AppBar(title:const Text('Complaint details')),body:StreamBuilder<Complaint?>(stream:stream,builder:(context,s){
      if(s.hasError)return PageBody(children:[ErrorState(s.error!)]);
      if(s.connectionState==ConnectionState.waiting)return const Busy();
      final c=s.data;if(c==null)return const PageBody(children:[EmptyState(Icons.search_off,'Not found','This complaint is no longer available.')]);
      return PageBody(children:[
        Row(children:[Expanded(child:Text('CASE • ${c.id.substring(0,c.id.length<8?c.id.length:8).toUpperCase()}',style:const TextStyle(color:muted,fontWeight:FontWeight.w700,fontSize:12))),StatusPill(c.status)]),const Space(10),
        Heading(c.title,subtitle:'${c.category} • Submitted ${c.dateLabel}'),const Space(),
        if(c.status==ComplaintStatus.resolved)...[const DarkHero(title:'Successfully resolved',subtitle:'Work has been reviewed and approved by the administrator.',icon:Icons.verified_rounded),const Space()],
        if(c.data['reviewReason']!=null && [ComplaintStatus.rework,ComplaintStatus.rejected].contains(c.status))...[
          Panel(color:const Color(0xFFFFE9E3),child:Text('Admin feedback: ${c.data['reviewReason']}')),const Space()],
        Panel(color:c.overdue?const Color(0xFFFFE9DF):const Color(0xFFE4F2E8),child:Row(children:[Icon(c.overdue?Icons.timer_off_outlined:Icons.schedule,color:c.overdue?Colors.deepOrange:teal),const SizedBox(width:10),Expanded(child:Text('${c.priority} priority • ${c.slaLabel}',style:const TextStyle(fontWeight:FontWeight.w700)))])),const Space(),
        Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text('Issue details',style:Theme.of(context).textTheme.titleLarge),const Space(8),Text(c.description),
          if(role!='citizen')...[
            const Space(10),Text('Reporter: ${c.reporter}',style:const TextStyle(color:muted)),
            if(c.data['priority']!=null)Text('Priority: ${c.data['priority']} • AI suggested: ${c.data['aiCategory']??c.category}',style:const TextStyle(color:muted)),
            if(role=='admin'&&c.data['possibleDuplicateId']!=null)...[
              const Text('Possible duplicate within 50 m — review before assigning.',style:TextStyle(color:Colors.deepOrange,fontWeight:FontWeight.w600)),
              if(c.data['duplicateDetails'] is Map)Text('Distance ${c.data['duplicateDetails']['distanceM']} m • text similarity ${((c.data['duplicateDetails']['textSimilarity'] as num)*100).round()}%',style:const TextStyle(color:muted)),
              TextButton.icon(onPressed:()=>openPage(context,ComplaintDetailsScreen(id:c.data['possibleDuplicateId'] as String)),icon:const Icon(Icons.compare_arrows),label:const Text('Review possible matching report'))
            ],
            if(role=='admin'&&c.data['rating']!=null)...[const Space(7),Text('Citizen rating: ${c.data['rating']}/5 • ${c.data['feedback']??''}')],
            if(c.data['escalationReason']!=null)Text('Escalation: ${c.data['escalationReason']}',style:const TextStyle(color:Colors.deepOrange)),
          ],
          if(c.officer.isNotEmpty)...[const Space(12),Row(children:[const Icon(Icons.engineering_outlined,color:teal),const SizedBox(width:8),Expanded(child:Text('Assigned to ${c.officer}',style:const TextStyle(fontWeight:FontWeight.w700)))])],
        ])),const Space(),StatusStepper(report:c),const Space(),
        Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text('Location',style:Theme.of(context).textTheme.titleLarge),const Space(7),
          Text(c.location.isNotEmpty?c.location:c.hasLocation?'${c.latitude!.toStringAsFixed(5)}, ${c.longitude!.toStringAsFixed(5)}':'Location not available'),
          if(c.hasLocation)...[const Space(9),OutlinedButton.icon(onPressed:()=>directions(c),icon:const Icon(Icons.directions_outlined),label:const Text('Get directions'))],
        ])),const Space(),
        if(c.beforePath!=null||c.oldBeforeUrl!=null)...[Panel(child:PrivatePhoto(complaintId:c.id,kind:'before',label:'Reported photo',path:c.beforePath,legacyUrl:c.oldBeforeUrl)),const Space()],
        if(c.afterPath!=null && (role!='citizen'||c.status==ComplaintStatus.resolved))...[
          Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
            PrivatePhoto(complaintId:c.id,kind:'after',label:'After photo',path:c.afterPath),const Space(10),Text(c.data['officerRemarks']?.toString()??'') ])),const Space()],
        if(role=='citizen'&&c.status==ComplaintStatus.resolved)...[
          FilledButton.icon(onPressed:busy?null:()=>feedback(c),icon:const Icon(Icons.star_outline_rounded),label:Text(c.data['rating']==null?'Rate resolution':'Edit rating (${c.data['rating']}/5)')),
          if((c.data['reopenCount']??0)==0)...[const Space(8),OutlinedButton.icon(onPressed:busy?null:()=>changeCase('reopen','Why does this issue need further work?'),icon:const Icon(Icons.replay),label:const Text('Reopen complaint'))],
          const Space(),
        ],
        if(role=='admin')...[
          if(![ComplaintStatus.resolved,ComplaintStatus.rejected].contains(c.status))...[OutlinedButton.icon(onPressed:busy?null:()=>changeCase('escalate','Escalate priority'),icon:const Icon(Icons.priority_high),label:const Text('Escalate to critical')),const Space(8)],
          if([ComplaintStatus.pending,ComplaintStatus.assigned,ComplaintStatus.rework].contains(c.status))FilledButton.icon(onPressed:()=>openPage(context,AssignOfficerScreen(complaint:c)),icon:const Icon(Icons.person_add_alt_1),label:Text(c.status==ComplaintStatus.pending?'Assign officer':'Reassign officer')),
          if(c.status==ComplaintStatus.pending)...[const Space(8),OutlinedButton(onPressed:busy?null:reject,child:const Text('Reject complaint'))],
          if(c.status==ComplaintStatus.review)FilledButton.icon(onPressed:()=>openPage(context,VerifyResolutionScreen(complaint:c)),icon:const Icon(Icons.fact_check_outlined),label:const Text('Review photo proof')),
        ],
        if(role=='officer')...[
          if([ComplaintStatus.assigned,ComplaintStatus.rework].contains(c.status))FilledButton.icon(onPressed:busy||!c.hasLocation?null:arrive,icon:const Icon(Icons.my_location_rounded),label:Text(busy?'Checking GPS…':'I have arrived')),
          if(c.status==ComplaintStatus.onSite)FilledButton.icon(onPressed:()=>openPage(context,SubmitResolutionScreen(complaint:c)),icon:const Icon(Icons.add_a_photo_outlined),label:const Text('Capture resolution proof')),
          if(c.status==ComplaintStatus.review)const Panel(color:Color(0xFFE3F0E7),child:Text('Your proof is waiting for admin verification.')),
          if(!c.hasLocation)const Text('This legacy complaint has no GPS location. Ask the administrator to review it.',style:TextStyle(color:muted)),
        ]
      ]);
    }));
  }
}
