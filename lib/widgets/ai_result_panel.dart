import 'package:flutter/material.dart';
import 'civic_ui.dart';
class AiResultPanel extends StatelessWidget{
  final Map<String,dynamic> result;
  const AiResultPanel({super.key,required this.result});
  @override Widget build(BuildContext context){
    final quality=result['photoQuality'] as Map?;final vision=result['vision'] as Map?;
    final warnings=(quality?['warnings'] as List?)??[];
    return Panel(color:const Color(0xFFE4F2E8),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Row(children:[Icon(Icons.auto_awesome_rounded,color:teal),SizedBox(width:8),Expanded(child:Text('Smart analysis',style:TextStyle(fontWeight:FontWeight.w800,fontSize:17)))]),
      const Space(10),Text(result['title']?.toString()??'',style:Theme.of(context).textTheme.titleLarge),
      const Space(5),Wrap(spacing:8,runSpacing:6,children:[Chip(label:Text(result['category']?.toString()??'Other')),Chip(label:Text('${result['priority']} priority')),Chip(label:Text('Target ${result['slaHours']}h'))]),
      const Space(6),Text('Department: ${result['department']}'),
      Text('Method: ${result['method']}',style:const TextStyle(color:muted,fontSize:12)),
      if(quality!=null)...[const Space(8),Text(warnings.isEmpty?'Photo screening: no obvious quality warning.':'Photo screening: ${warnings.join(', ')}'),
        Text(vision?['mode']=='not-trained'?'Image category model not trained; text analysis is used.':vision?['label']!=null?'Image suggests ${vision!['label']}':'Image category uncertain.',style:const TextStyle(color:muted,fontSize:12))],
      const Space(6),Text(result['guidance']?.toString()??'Review the suggestion before filing.',style:const TextStyle(color:muted))
    ]));
  }
}
