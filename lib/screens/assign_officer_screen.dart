import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../models/complaint_model.dart';
import '../services/complaint_service.dart';
import '../services/api_service.dart';
import '../widgets/civic_ui.dart';
import 'add_officer_screen.dart';

class AssignOfficerScreen extends StatefulWidget {
  final Complaint complaint;
  const AssignOfficerScreen({super.key,required this.complaint});
  @override State<AssignOfficerScreen> createState()=>_AssignOfficerScreenState();
}
class _AssignOfficerScreenState extends State<AssignOfficerScreen>{
  final service=ComplaintService();
  late final stream=service.officers();
  String? selected;bool busy=false,ranking=false;
  List<Map<String,dynamic>> recommended=[];
  Future<void> recommend()async{
    setState(()=>ranking=true);
    try{final items=await ApiService.get('/complaints/${widget.complaint.id}/recommendations') as List;
      if(mounted)setState(()=>recommended=items.map((v)=>Map<String,dynamic>.from(v as Map)).toList());
    }catch(e){if(mounted)notifyUser(context,e.toString());}finally{if(mounted)setState(()=>ranking=false);}
  }
  Future<void> assign()async{
    if(selected==null)return;setState(()=>busy=true);
    try{await service.action(widget.complaint.id,'assign',{'officerId':selected});
      if(mounted){notifyUser(context,'Task assigned. Citizen and officer notified.');Navigator.pop(context,true);}
    }catch(e){if(mounted)notifyUser(context,e.toString());}finally{if(mounted)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Assign officer')),body:StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(stream:stream,builder:(context,s){
    final officers=s.data?.docs.where((d)=>d.data()['isActive']!=false).toList()??[];
    officers.sort((a,b){final aMatch=a.data()['department']==widget.complaint.category?0:1;final bMatch=b.data()['department']==widget.complaint.category?0:1;return aMatch.compareTo(bMatch);});
    return PageBody(children:[
      Heading(widget.complaint.title,subtitle:'Choose an active officer. Matching departments appear first.'),const Space(),
      Panel(color:const Color(0xFFE4F2E8),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        const Text('Smart officer recommendation',style:TextStyle(fontWeight:FontWeight.w800)),
        const Text('Ranks department, assigned workload and service area. Admin makes the final choice.',style:TextStyle(color:muted)),
        const Space(8),OutlinedButton.icon(onPressed:busy||ranking?null:recommend,icon:const Icon(Icons.auto_awesome),label:Text(ranking?'Calculating…':'Recommend officers')),
        for(final r in recommended.take(3))ListTile(contentPadding:EdgeInsets.zero,title:Text('${r['name']} • ${r['score']}/100'),subtitle:Text((r['reasons'] as List).join(' • ')),trailing:const Icon(Icons.chevron_right),onTap:()=>setState(()=>selected=r['id'] as String))
      ])),const Space(),
      if(s.hasError)ErrorState(s.error!) else if(s.connectionState==ConnectionState.waiting)const Busy() else if(officers.isEmpty)
        const EmptyState(Icons.engineering_outlined,'No officers available','Create an officer account to assign this complaint.'),
      for(final d in officers) Padding(padding:const EdgeInsets.only(bottom:10),child:Panel(padding:EdgeInsets.zero,
        child:RadioListTile<String>(value:d.id,groupValue:selected,onChanged:busy?null:(v)=>setState(()=>selected=v),
          title:Text(d.data()['name']?.toString()??'Officer',style:const TextStyle(fontWeight:FontWeight.w800)),
          subtitle:Text('${d.data()['department']??''} • ${d.data()['area']??''}'),
          secondary:const CircleAvatar(backgroundColor:lime,child:Icon(Icons.engineering_outlined,color:ink))))),
      OutlinedButton.icon(onPressed:busy?null:()=>openPage(context,const AddOfficerScreen()),icon:const Icon(Icons.person_add_alt),label:const Text('Add new officer')),
      const Space(),FilledButton(onPressed:busy||!officers.any((d)=>d.id==selected)?null:assign,child:Text(busy?'Assigning…':'Confirm assignment')),
    ]);
  }));
}
