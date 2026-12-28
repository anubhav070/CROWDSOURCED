import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../services/location_service.dart';
import '../widgets/civic_ui.dart';

class CommunityFeedScreen extends StatefulWidget{
  const CommunityFeedScreen({super.key});
  @override State<CommunityFeedScreen> createState()=>_CommunityFeedScreenState();
}
class _CommunityFeedScreenState extends State<CommunityFeedScreen>{
  String? mode; Map<String,dynamic>? center;
  List<Map<String,dynamic>> posts=[];
  bool busy=false;Object? error;Timer? timer;
  @override void initState(){super.initState();timer=Timer.periodic(const Duration(seconds:30),(_){if(center!=null&&!busy&&mounted&&ModalRoute.of(context)?.isCurrent==true)load(mode!,silent:true);});}
  @override void dispose(){timer?.cancel();super.dispose();}
  Future<void> load(String next,{bool silent=false})async{
    if(busy)return;
    setState((){busy=true;error=null;if(mode!=next||!silent){posts=[];center=null;}mode=next;});
    try{
      Map<String,dynamic> location={'mode':next};
      // Only foreground GPS requests while this tab is open.
      if(next=='live'){
        final p=await LocationService().getCurrentPosition();
        if(p.accuracy>100)throw Exception('GPS accuracy is low. Try outside or use your saved home.');
        location.addAll({'latitude':p.latitude,'longitude':p.longitude});
      }
      final result=await ApiService.post('/community',location) as List;
      if(mounted)setState((){center=location;posts=result.map((x)=>Map<String,dynamic>.from(x as Map)).toList();});
    }catch(e){if(mounted)setState((){error=e;posts=[];center=null;});}finally{if(mounted)setState(()=>busy=false);}
  }
  Future<bool> appreciate(String id)async{
    final loc=center;if(loc==null)return false;
    try{
      final result=await ApiService.post('/community/$id/appreciate',loc) as Map;
      if(!mounted)return false;
      if(result['added']==true){
        setState((){for(final p in posts){if(p['id']==id)p['appreciationCount']=(p['appreciationCount']??0)+1;}});
        notifyUser(context,'Thank you! Appreciation points awarded.');
      } else {notifyUser(context,'You already appreciated this resolution.');}
      return true;
    }catch(e){if(mounted)notifyUser(context,e.toString());return false;}
  }
  @override Widget build(BuildContext context)=>PageBody(children:[
    const Heading('Our neighbourhood',subtitle:'Verified improvements within a 5 km radius.'),
    const Space(),const DarkHero(title:'Good work, closer\nto home.',subtitle:'Only admin-approved resolutions appear here. Your own reports stay private until verified.',icon:Icons.groups_2_outlined),
    const Space(),Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Row(children:[const Icon(Icons.location_on_outlined,color:teal),const SizedBox(width:8),Text('Community location',style:Theme.of(context).textTheme.titleMedium)]),
      const Space(10),Row(children:[
        Expanded(child:mode=='live'?FilledButton.icon(onPressed:busy?null:()=>load('live'),icon:const Icon(Icons.my_location,size:18),label:const Text('Live GPS')):OutlinedButton.icon(onPressed:busy?null:()=>load('live'),icon:const Icon(Icons.my_location,size:18),label:const Text('Live GPS'))),
        const SizedBox(width:8),Expanded(child:mode=='home'?FilledButton.icon(onPressed:busy?null:()=>load('home'),icon:const Icon(Icons.home_outlined,size:18),label:const Text('Saved home')):OutlinedButton.icon(onPressed:busy?null:()=>load('home'),icon:const Icon(Icons.home_outlined,size:18),label:const Text('Saved home')))
      ]),const Space(8),
      Text(center!=null?'Showing approved work within 5 km • refreshes automatically':'Choose current location or set your home in Profile.',style:const TextStyle(color:muted,fontSize:12)),
    ])),const Space(),
    Row(children:[Expanded(child:Text('Nearby resolutions',style:Theme.of(context).textTheme.titleLarge)),IconButton(tooltip:'Refresh nearby feed',onPressed:busy||mode==null?null:()=>load(mode!),icon:const Icon(Icons.refresh))]),
    const Space(6),
    if(busy&&posts.isEmpty)const Busy()
    else if(error!=null)ErrorState(error!,retry:()=>load(mode!))
    else if(center==null)const EmptyState(Icons.location_searching,'Choose your location','Use live GPS or a saved home to discover nearby improvements.')
    else if(posts.isEmpty)const EmptyState(Icons.eco_outlined,'No nearby verified work yet','Newly approved resolutions will appear here.')
    else for(final p in posts) Padding(padding:const EdgeInsets.only(bottom:14),child:_CommunityCard(key:ValueKey('${p['id']}-${center.toString()}'),post:p,center:center!,appreciate:()=>appreciate(p['id'] as String))),
  ]);
}
class _CommunityCard extends StatefulWidget{
  final Map<String,dynamic> post,center;final Future<bool> Function() appreciate;
  const _CommunityCard({super.key,required this.post,required this.center,required this.appreciate});
  @override State<_CommunityCard> createState()=>_CommunityCardState();
}
class _CommunityCardState extends State<_CommunityCard>{
  late final Future<Uint8List>? photo=widget.post['hasPhoto']==true?ApiService.photo(widget.post['id'] as String,widget.center):null;
  bool busy=false,liked=false;
  @override Widget build(BuildContext context)=>Panel(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Row(children:[const CircleAvatar(backgroundColor:lime,child:Icon(Icons.verified_outlined,color:ink)),
      const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(widget.post['category']?.toString()??'Civic issue',style:const TextStyle(fontWeight:FontWeight.w800)),
        Text('${widget.post['distanceKm']} km away',style:const TextStyle(color:muted,fontSize:12))])),const StatusPill('Resolved')]),
    const Space(13),Text(widget.post['title']?.toString()??'',style:Theme.of(context).textTheme.titleLarge),const Space(5),Text(widget.post['summary']?.toString()??''),
    if(photo!=null)...[const Space(14),ClipRRect(borderRadius:BorderRadius.circular(15),child:AspectRatio(aspectRatio:1.75,child:ColoredBox(color:const Color(0xFFE5F0E8),child:FutureBuilder<Uint8List>(future:photo,builder:(context,s){
      if(s.hasError)return const Center(child:Text('Photo unavailable'));
      if(!s.hasData)return const Busy();
      return Image.memory(s.data!,fit:BoxFit.cover);
    })))),const Space(7),const Text('Verified after-work photo',style:TextStyle(color:muted,fontSize:11))],
    const Space(10),Text('Field officer: ${widget.post['officerName']??'Municipal team'}',style:const TextStyle(color:muted,fontSize:12)),
    const Divider(height:24,color:line),Row(children:[Expanded(child:Text('${widget.post['appreciationCount']??0} appreciations',style:const TextStyle(color:muted,fontWeight:FontWeight.w600))),OutlinedButton.icon(onPressed:busy||liked?null:()async{
      setState(()=>busy=true);final result=await widget.appreciate();if(mounted)setState((){busy=false;liked=result;});
    },icon:Icon(liked?Icons.favorite:Icons.favorite_border_rounded,size:18),label:Text(liked?'Appreciated':busy?'Sending…':'Appreciate'))]),
  ]));
}
