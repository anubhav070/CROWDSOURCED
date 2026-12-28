import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/api_service.dart';
import '../widgets/civic_ui.dart';
import 'complaint_details_screen.dart';

class AdminAnalyticsScreen extends StatefulWidget{
  const AdminAnalyticsScreen({super.key});
  @override State<AdminAnalyticsScreen> createState()=>_AdminAnalyticsScreenState();
}
class _AdminAnalyticsScreenState extends State<AdminAnalyticsScreen>{
  late Future<dynamic> future=ApiService.get('/admin/analytics');
  void refresh()=>setState(()=>future=ApiService.get('/admin/analytics'));
  Future<void> map(double lat,double lng)async{
    final uri=Uri.https('www.google.com','/maps/search/',{'api':'1','query':'$lat,$lng'});
    try{if(!await launchUrl(uri,mode:LaunchMode.externalApplication)&&mounted)notifyUser(context,'Maps unavailable.');}
    catch(e){if(mounted)notifyUser(context,e.toString());}
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('City intelligence'),actions:[IconButton(onPressed:refresh,icon:const Icon(Icons.refresh))]),
    body:FutureBuilder<dynamic>(future:future,builder:(context,s){
      if(s.hasError)return PageBody(children:[ErrorState(s.error!,retry:refresh)]);
      if(!s.hasData)return const Busy();
      final a=Map<String,dynamic>.from(s.data as Map);
      final categories=Map<String,dynamic>.from((a['categories'] as Map?)??{});
      final hotspots=(a['hotspots'] as List?)??[];
      final overdue=(a['overdueCases'] as List?)??[];
      final maxCount=categories.values.fold<int>(1,(m,v)=>(v as num).toInt()>m?v.toInt():m);
      return PageBody(children:[
        DarkHero(title:'${a['overdue']??0} cases past target',subtitle:'Live operational snapshot from actual complaint records. Review hotspots and service targets.',icon:Icons.insights_rounded),
        const Space(),StatRow([StatCard('Total',a['total'] as int? ??0,Icons.assignment_outlined),StatCard('Resolved',a['resolved'] as int? ??0,Icons.verified_outlined),StatCard('Open',a['active'] as int? ??0,Icons.pending_actions)]),
        const Space(10),StatRow([StatCard('Overdue',a['overdue'] as int? ??0,Icons.timer_off_outlined,tint:const Color(0xFFFFE8BE)),StatCard('Critical',a['critical'] as int? ??0,Icons.priority_high,tint:const Color(0xFFFFE8BE))]),
        const Space(),Panel(child:Row(children:[
          Expanded(child:_Metric(label:'Avg resolution',value:a['meanResolutionHours']==null?'—':'${a['meanResolutionHours']}h')),
          Expanded(child:_Metric(label:'On time',value:a['onTimePercent']==null?'—':'${a['onTimePercent']}%')),
          Expanded(child:_Metric(label:'Citizen rating',value:a['avgRating']==null?'—':'${a['avgRating']}/5'))
        ])),
        const Space(),Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text('Complaint categories',style:Theme.of(context).textTheme.titleLarge),const Space(10),
          if(categories.isEmpty)const Text('No complaint data yet.'),
          for(final e in categories.entries)Padding(padding:const EdgeInsets.only(bottom:12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Row(children:[Expanded(child:Text(e.key)),Text('${e.value}',style:const TextStyle(fontWeight:FontWeight.w800))]),const Space(5),
            ClipRRect(borderRadius:BorderRadius.circular(10),child:LinearProgressIndicator(value:(e.value as num).toDouble()/maxCount,minHeight:9,backgroundColor:const Color(0xFFE3EDE5),color:teal))
          ]))
        ])),const Space(),
        Text('Hotspot grid',style:Theme.of(context).textTheme.titleLarge),const Space(5),
        const Text('Approximate 0.01° cells; darker cells have more open complaints. Tap a cell to inspect the area in Maps.',style:TextStyle(color:muted)),
        const Space(10),
        if(hotspots.isEmpty)const EmptyState(Icons.map_outlined,'No mapped issues','Locations will appear after complaints are filed.')
        else Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          HotspotGrid(cells:hotspots,onTap:map),const Space(8),
          for(final cell in hotspots.take(5)) ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.location_on_outlined,color:teal),
            title:Text('${cell['open']} open • ${cell['count']} total'),subtitle:Text('${cell['lat']}, ${cell['lng']} • ${cell['overdue']} overdue'),trailing:const Icon(Icons.open_in_new),
            onTap:()=>map((cell['lat'] as num).toDouble(),(cell['lng'] as num).toDouble())),
        ])),const Space(),Text('SLA escalation queue',style:Theme.of(context).textTheme.titleLarge),const Space(8),
        if(overdue.isEmpty)const EmptyState(Icons.timer_outlined,'No overdue cases','All current cases are within their stated targets.')
        else for(final item in overdue)Padding(padding:const EdgeInsets.only(bottom:8),child:Panel(padding:EdgeInsets.zero,child:ListTile(
          leading:const Icon(Icons.warning_amber_rounded,color:Colors.deepOrange),title:Text(item['title'].toString()),subtitle:Text('${item['priority']} • ${item['hoursLate']} hours late'),trailing:const Icon(Icons.chevron_right),
          onTap:()=>openPage(context,ComplaintDetailsScreen(id:item['id'] as String))))),
      ]);
    }));
}
class _Metric extends StatelessWidget{
  final String label,value;const _Metric({required this.label,required this.value});
  @override Widget build(BuildContext context)=>Column(children:[Text(value,style:const TextStyle(fontWeight:FontWeight.w900,fontSize:20,color:teal)),Text(label,textAlign:TextAlign.center,style:const TextStyle(color:muted,fontSize:11))]);
}
class HotspotGrid extends StatelessWidget{
  final List cells;final Future<void> Function(double,double) onTap;
  const HotspotGrid({super.key,required this.cells,required this.onTap});
  @override Widget build(BuildContext context){
    final south=cells.map((x)=>(x['lat'] as num).toDouble()).reduce((a,b)=>a<b?a:b);
    final north=cells.map((x)=>(x['lat'] as num).toDouble()).reduce((a,b)=>a>b?a:b);
    final west=cells.map((x)=>(x['lng'] as num).toDouble()).reduce((a,b)=>a<b?a:b);
    final east=cells.map((x)=>(x['lng'] as num).toDouble()).reduce((a,b)=>a>b?a:b);
    final maxOpen=cells.map((x)=>(x['open'] as num).toDouble()).fold<double>(1,(a,b)=>a>b?a:b);
    return LayoutBuilder(builder:(context,box){
      final width=box.maxWidth;
      return Container(height:240,decoration:BoxDecoration(borderRadius:BorderRadius.circular(14),color:const Color(0xFFE9F2EB)),child:Stack(children:[
        Positioned.fill(child:CustomPaint(painter:_GridPainter())),
        const Positioned(right:8,top:8,child:Text('N ↑',style:TextStyle(color:muted,fontWeight:FontWeight.w800))),
        for(final c in cells)Positioned(
          left:14+(width-64)*(east==west ? 0.5 : ((c['lng'] as num)-west)/(east-west)),
          top:18+170*(north==south ? 0.5 : (north-(c['lat'] as num))/(north-south)),
          child:Tooltip(message:'${c['open']} open cases',child:InkWell(onTap:()=>onTap((c['lat'] as num).toDouble(),(c['lng'] as num).toDouble()),child:Container(width:36,height:36,alignment:Alignment.center,decoration:BoxDecoration(color:Color.lerp(const Color(0xFF96D2A0),const Color(0xFF135346),(c['open'] as num)/maxOpen),shape:BoxShape.circle,border:Border.all(color:Colors.white,width:2)),child:Text('${c['open']}',style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w800)))))
        )
      ]));
    });
  }
}
class _GridPainter extends CustomPainter{
  @override void paint(Canvas canvas,Size size){final p=Paint()..color=const Color(0xFFCADFCE)..strokeWidth=1;for(int i=1;i<8;i++){canvas.drawLine(Offset(size.width*i/8,0),Offset(size.width*i/8,size.height),p);canvas.drawLine(Offset(0,size.height*i/8),Offset(size.width,size.height*i/8),p);}}
  @override bool shouldRepaint(covariant CustomPainter oldDelegate)=>false;
}
