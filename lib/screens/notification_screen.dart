import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../services/complaint_service.dart';
import '../widgets/civic_ui.dart';
import 'complaint_details_screen.dart';
class NotificationScreen extends StatelessWidget{
  const NotificationScreen({super.key});
  @override Widget build(BuildContext context){
    final service=ComplaintService();
    return Scaffold(appBar:AppBar(title:const Text('Notifications')),body:StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(stream:service.notifications(),builder:(context,s){
      if(s.hasError)return PageBody(children:[ErrorState(s.error!)]);
      if(s.connectionState==ConnectionState.waiting)return const Busy();
      final docs=s.data?.docs??[];
      return PageBody(children:[
        const Heading('Activity updates',subtitle:'Assignments, decisions and verified work.'),const Space(),
        if(docs.isEmpty)const EmptyState(Icons.notifications_none,'All caught up','Updates about your complaints will appear here.'),
        for(final doc in docs) Padding(padding:const EdgeInsets.only(bottom:10),child:Panel(color:doc.data()['read']==true?null:const Color(0xFFE6F3E9),padding:EdgeInsets.zero,
          child:ListTile(contentPadding:const EdgeInsets.all(13),leading:CircleAvatar(backgroundColor:lime,child:Icon(doc.data()['read']==true?Icons.notifications_none:Icons.notifications_active_outlined,color:ink)),
            title:Text(doc.data()['title']?.toString()??'Update',style:const TextStyle(fontWeight:FontWeight.w800)),
            subtitle:Text(doc.data()['message']?.toString()??''),trailing:const Icon(Icons.chevron_right),onTap:()async{
              try{await service.markRead(doc.id);}catch(_){}
              if(context.mounted && doc.data()['complaintId']!=null)openPage(context,ComplaintDetailsScreen(id:doc.data()['complaintId'] as String));
            }))),
      ]);
    }));
  }
}
