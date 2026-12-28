import 'package:flutter/material.dart';
import '../models/complaint_model.dart';
import '../services/complaint_service.dart';
import '../widgets/civic_ui.dart';

class VerifyResolutionScreen extends StatefulWidget{
  final Complaint complaint;
  const VerifyResolutionScreen({super.key,required this.complaint});
  @override State<VerifyResolutionScreen> createState()=>_VerifyResolutionScreenState();
}
class _VerifyResolutionScreenState extends State<VerifyResolutionScreen>{
  final form=GlobalKey<FormState>();final title=TextEditingController(),summary=TextEditingController();bool busy=false,checked=false;
  @override void initState(){super.initState();title.text='${widget.complaint.category} resolved';}
  @override void dispose(){title.dispose();summary.dispose();super.dispose();}
  Future<void> approve()async{
    if(!form.currentState!.validate()||!checked)return;
    setState(()=>busy=true);
    try{await ComplaintService().action(widget.complaint.id,'approve',{'confirmed':checked,'title':title.text.trim(),'summary':summary.text.trim()});
      if(mounted){notifyUser(context,'Approved! Citizen notified and community post published.');Navigator.pop(context,true);}
    }catch(e){if(mounted)notifyUser(context,e.toString());}finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> rework() async {
    final reason=await requestReason(context,'Send back to officer');
    if(reason==null||!mounted)return;setState(()=>busy=true);
    try{await ComplaintService().action(widget.complaint.id,'rework',{'reason':reason});
      if(mounted){notifyUser(context,'Sent back for rework.');Navigator.pop(context,true);}
    }catch(e){if(mounted)notifyUser(context,e.toString());}finally{if(mounted)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Verify resolution')),body:Form(key:form,child:PageBody(children:[
    Heading(widget.complaint.title,subtitle:'Confirm the work and check the photo before approving.'),const Space(),
    Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      PrivatePhoto(complaintId:widget.complaint.id,kind:'before',label:'Before',path:widget.complaint.beforePath,legacyUrl:widget.complaint.oldBeforeUrl),const Space(),
      PrivatePhoto(complaintId:widget.complaint.id,kind:'after',label:'After • officer proof',path:widget.complaint.afterPath),const Space(),
      Text('Officer: ${widget.complaint.officer}',style:const TextStyle(fontWeight:FontWeight.w700)),const Space(5),
      Text(widget.complaint.data['officerRemarks']?.toString()??'No remarks'),const Space(6),
      Text('GPS accuracy: ${widget.complaint.data['proofAccuracy']??'—'} m',style:const TextStyle(color:muted)),
    ])),const Space(),Panel(color:const Color(0xFFE4F2E8),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Text('Smart evidence screening',style:TextStyle(fontWeight:FontWeight.w800,fontSize:16)),const Space(7),
      Text(widget.complaint.data['proofHashDistance']==null?'Before/after similarity unavailable.':(widget.complaint.data['proofHashDistance'] as num)<=8?'Similar photos detected — check whether the work actually changed.':'Photo fingerprints differ. Visual change alone does not prove resolution.'),
      if((widget.complaint.data['proofWarnings'] as List?)?.isNotEmpty==true)Text('Quality: ${(widget.complaint.data['proofWarnings'] as List).join(', ')}'),
      const Space(5),const Text('AI screening does not approve or reject evidence. Manually inspect both photos and the actual work.',style:TextStyle(color:muted,fontSize:12))
    ])),const Space(),const Heading('Community update',subtitle:'Write a public summary without names, phone numbers or private addresses.'),
    const Space(),TextFormField(controller:title,maxLength:100,decoration:const InputDecoration(labelText:'Public title'),validator:(v)=>v!.trim().length<3?'Enter a title':null),
    const Space(10),TextFormField(controller:summary,maxLines:3,maxLength:1000,decoration:const InputDecoration(labelText:'Public resolution summary',alignLabelWithHint:true),validator:(v)=>v!.trim().length<5?'Add a public summary':null),
    CheckboxListTile(contentPadding:EdgeInsets.zero,value:checked,onChanged:busy?null:(v)=>setState(()=>checked=v??false),title:const Text('I verified the work and confirm the after-photo and summary do not expose personal information.')),
    const Space(10),FilledButton.icon(onPressed:busy||!checked||widget.complaint.afterPath==null?null:approve,icon:const Icon(Icons.verified_rounded),label:Text(busy?'Processing…':'Approve & publish')),
    const Space(10),OutlinedButton.icon(onPressed:busy?null:rework,icon:const Icon(Icons.assignment_return_outlined),label:const Text('Return for rework')),
  ])));
}
Future<String?> requestReason(BuildContext context,String title)async{
  final c=TextEditingController();
  final result=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(title:Text(title),content:TextField(controller:c,maxLines:3,maxLength:1000,decoration:const InputDecoration(labelText:'Reason')),
    actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),FilledButton(onPressed:(){if(c.text.trim().length>=5)Navigator.pop(ctx,c.text.trim());else notifyUser(ctx,'Enter at least 5 characters.');},child:const Text('Confirm'))]));
  c.dispose();return result;
}
