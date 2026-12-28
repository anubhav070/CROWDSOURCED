import 'package:flutter/material.dart';
import '../models/complaint_model.dart';
import 'civic_ui.dart';

class StatusStepper extends StatelessWidget {
  final Complaint report;
  const StatusStepper({super.key,required this.report});
  @override Widget build(BuildContext context){
    final stages=['Complaint submitted','Officer assigned','Officer at location','Photo proof submitted','Verified & resolved'];
    final times=['createdAt','assignedAt','arrivedAt','proofSubmittedAt','resolvedAt'];
    int stage= switch(report.status){
      ComplaintStatus.assigned=>1,ComplaintStatus.onSite=>2,ComplaintStatus.review=>3,ComplaintStatus.resolved=>4,
      ComplaintStatus.rework=>2,_=>0};
    if(report.status==ComplaintStatus.rejected)stage=0;
    return Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text('Progress timeline',style:Theme.of(context).textTheme.titleLarge),const Space(15),
      for(int i=0;i<stages.length;i++) Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Column(children:[Container(width:27,height:27,decoration:BoxDecoration(shape:BoxShape.circle,color:i<=stage?teal:line),child:Icon(i<=stage?Icons.check_rounded:Icons.circle_outlined,color:i<=stage?Colors.white:muted,size:16)),
          if(i<stages.length-1)Container(width:2,height:30,color:i<stage?teal:line)]),
        const SizedBox(width:12),Expanded(child:Padding(padding:const EdgeInsets.only(top:4),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(stages[i],style:TextStyle(fontWeight:i<=stage?FontWeight.w700:FontWeight.w400,color:i<=stage?ink:muted)),
          if(i<=stage && report.data[times[i]] is num)Text(_date((report.data[times[i]] as num).toInt()),style:const TextStyle(fontSize:11,color:muted))
        ]))),
      ])
    ]));
  }
  String _date(int ms){final d=DateTime.fromMillisecondsSinceEpoch(ms);return '${d.day}/${d.month}/${d.year}  ${d.hour.toString().padLeft(2,'0')}:${d.minute.toString().padLeft(2,'0')}';}
}
