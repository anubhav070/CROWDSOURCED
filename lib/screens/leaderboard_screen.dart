import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../widgets/civic_ui.dart';
class LeaderboardScreen extends StatefulWidget{
  const LeaderboardScreen({super.key});
  @override State<LeaderboardScreen> createState()=>_LeaderboardScreenState();
}
class _LeaderboardScreenState extends State<LeaderboardScreen>{
  String role='citizen';late Future<List> future=fetch();
  Future<List> fetch() async=>await ApiService.get('/leaderboard/$role') as List;
  void refresh()=>setState(()=>future=fetch());
  @override Widget build(BuildContext context)=>PageBody(children:[
    const Heading('Civic champions',subtitle:'Recognising verified contributions and service.'),
    const Space(),const DarkHero(title:'Every good action counts.',subtitle:'Earn points when a complaint is verified. Community appreciation adds recognition.',icon:Icons.emoji_events_rounded),
    const Space(),SegmentedButton<String>(segments:const[
      ButtonSegment(value:'citizen',label:Text('Citizens')),ButtonSegment(value:'officer',label:Text('Officers')),ButtonSegment(value:'admin',label:Text('Admins'))],
      selected:{role},onSelectionChanged:(s)=>setState((){role=s.first;future=fetch();}),showSelectedIcon:false),
    const Space(),Row(children:[Expanded(child:Text('Top contributors',style:Theme.of(context).textTheme.titleLarge)),IconButton(onPressed:refresh,icon:const Icon(Icons.refresh))]),
    FutureBuilder<List>(future:future,builder:(context,s){
      if(s.hasError)return ErrorState(s.error!,retry:refresh);
      if(s.connectionState==ConnectionState.waiting)return const Busy();
      final rows=s.data??[];
      if(rows.isEmpty)return const EmptyState(Icons.emoji_events_outlined,'No champions yet','Points appear after admin-verified resolutions.');
      return Column(children:[for(int i=0;i<rows.length;i++)...[
        Panel(color:rows[i]['isMe']==true?const Color(0xFFE4F2E7):null,child:Row(children:[
          Container(width:42,height:42,alignment:Alignment.center,decoration:BoxDecoration(color:i==0?const Color(0xFFFFE6A0):i==1?const Color(0xFFE0E6EA):i==2?const Color(0xFFF3D9BF):paper,borderRadius:BorderRadius.circular(14)),
            child:Text('${i+1}',style:const TextStyle(fontWeight:FontWeight.w900,fontSize:18))),
          const SizedBox(width:11),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text('${rows[i]['name']??'Contributor'}${rows[i]['isMe']==true?' (you)':''}',style:const TextStyle(fontWeight:FontWeight.w800),maxLines:2,overflow:TextOverflow.ellipsis),
            Text('${rows[i]['badge']} • ${rows[i]['resolvedCount']} resolved',style:const TextStyle(color:muted,fontSize:12))
          ])),const SizedBox(width:8),Column(crossAxisAlignment:CrossAxisAlignment.end,children:[Text('${rows[i]['points']}',style:const TextStyle(fontWeight:FontWeight.w900,fontSize:21,color:teal)),const Text('points',style:TextStyle(color:muted,fontSize:11))])
        ])),const Space(8),
      ]]);
    }),
    const Space(),const Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text('How points work',style:TextStyle(fontWeight:FontWeight.w800,fontSize:16)),Space(8),
      Text('Verified complaint: citizen +30\nResolved field work: officer +45\nAdmin verification: admin +35\nOne community appreciation: reporter +2, officer +3',style:TextStyle(height:1.65,color:muted)),
    ])),
  ]);
}
