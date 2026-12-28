import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../models/complaint_model.dart';

const ink = Color(0xFF183A34);
const teal = Color(0xFF087D68);
const paper = Color(0xFFF4F7F3);
const muted = Color(0xFF63756D);
const line = Color(0xFFDDE6DF);
const lime = Color(0xFFD4F19A);

ThemeData civicTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: teal).copyWith(primary: teal, secondary: ink, surface: Colors.white, onSurface: ink);
  return ThemeData(useMaterial3:true, colorScheme:scheme, scaffoldBackgroundColor:paper,
    appBarTheme:const AppBarTheme(backgroundColor:paper, foregroundColor:ink, elevation:0, centerTitle:false, titleTextStyle:TextStyle(color:ink,fontSize:20,fontWeight:FontWeight.w800)),
    textTheme:const TextTheme(headlineMedium:TextStyle(fontSize:29,fontWeight:FontWeight.w800,letterSpacing:-1,color:ink),
      headlineSmall:TextStyle(fontSize:23,fontWeight:FontWeight.w800,letterSpacing:-.5,color:ink),
      titleLarge:TextStyle(fontSize:19,fontWeight:FontWeight.w800,color:ink),
      titleMedium:TextStyle(fontSize:16,fontWeight:FontWeight.w700,color:ink),
      bodyMedium:TextStyle(fontSize:14,height:1.4,color:ink)),
    inputDecorationTheme:InputDecorationTheme(filled:true,fillColor:Colors.white, contentPadding:const EdgeInsets.symmetric(horizontal:16,vertical:17),
      border:OutlineInputBorder(borderRadius:BorderRadius.circular(15),borderSide:const BorderSide(color:line)),
      enabledBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(15),borderSide:const BorderSide(color:line)),
      focusedBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(15),borderSide:const BorderSide(color:teal,width:2)),
      labelStyle:const TextStyle(color:muted)),
    filledButtonTheme:FilledButtonThemeData(style:FilledButton.styleFrom(minimumSize:const Size(0,52),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(14)),textStyle:const TextStyle(fontWeight:FontWeight.w700,fontSize:15))),
    outlinedButtonTheme:OutlinedButtonThemeData(style:OutlinedButton.styleFrom(minimumSize:const Size(0,48),side:const BorderSide(color:line),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(14)))),
    navigationBarTheme:const NavigationBarThemeData(backgroundColor:Colors.white,indicatorColor:lime,height:70),
    snackBarTheme:SnackBarThemeData(behavior:SnackBarBehavior.floating,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(14))),
  );
}

void notifyUser(BuildContext context, String msg) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(msg.replaceFirst('Exception: ',''))));
Future<T?> openPage<T>(BuildContext context, Widget page) => Navigator.of(context).push<T>(MaterialPageRoute(builder:(_)=>page));

class PageBody extends StatelessWidget {
  final List<Widget> children;
  const PageBody({super.key,required this.children});
  @override Widget build(BuildContext context) => LayoutBuilder(builder:(context,c) => SingleChildScrollView(
    padding:const EdgeInsets.fromLTRB(20,12,20,30),child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:800),
      child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:children)))));
}
class Panel extends StatelessWidget {
  final Widget child; final EdgeInsetsGeometry padding; final Color? color;
  const Panel({super.key,required this.child,this.padding=const EdgeInsets.all(16),this.color});
  @override Widget build(BuildContext context) => Container(padding:padding,decoration:BoxDecoration(color:color ?? Colors.white,borderRadius:BorderRadius.circular(20),
    border:Border.all(color:color ?? line)),child:child);
}
class Heading extends StatelessWidget {
  final String title; final String? subtitle;
  const Heading(this.title,{super.key,this.subtitle});
  @override Widget build(BuildContext context) => Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text(title,style:Theme.of(context).textTheme.headlineMedium),
    if(subtitle!=null) Padding(padding:const EdgeInsets.only(top:5),child:Text(subtitle!,style:const TextStyle(color:muted,fontSize:14,height:1.4))),
  ]);
}
class Space extends StatelessWidget { final double size; const Space([this.size=16]); @override Widget build(BuildContext context)=>SizedBox(height:size); }
class StatusPill extends StatelessWidget {
  final String status; const StatusPill(this.status,{super.key});
  @override Widget build(BuildContext context) { final c=ComplaintStatus.color(status);
    return Container(padding:const EdgeInsets.symmetric(horizontal:10,vertical:5),decoration:BoxDecoration(color:c.withValues(alpha:.10),borderRadius:BorderRadius.circular(30)),
      child:Text(ComplaintStatus.label(status),style:TextStyle(color:c,fontWeight:FontWeight.w700,fontSize:11))); }
}
class EmptyState extends StatelessWidget {
  final IconData icon; final String title,detail;
  const EmptyState(this.icon,this.title,this.detail,{super.key});
  @override Widget build(BuildContext context) => Panel(child:Padding(padding:const EdgeInsets.symmetric(vertical:24),child:Column(children:[
    CircleAvatar(radius:30,backgroundColor:const Color(0xFFE4F1E9),child:Icon(icon,size:29,color:teal)),
    const Space(12),Text(title,style:Theme.of(context).textTheme.titleLarge,textAlign:TextAlign.center),
    const Space(6),Text(detail,style:const TextStyle(color:muted),textAlign:TextAlign.center)])));
}
class ErrorState extends StatelessWidget {
  final Object error; final VoidCallback? retry;
  const ErrorState(this.error,{super.key,this.retry});
  @override Widget build(BuildContext context)=>Panel(child:Column(children:[
    const Icon(Icons.error_outline_rounded,color:Colors.redAccent,size:30),const Space(10),
    Text(error.toString().replaceFirst('Exception: ',''),textAlign:TextAlign.center),
    if(retry!=null) TextButton.icon(onPressed:retry,icon:const Icon(Icons.refresh),label:const Text('Try again'))]));
}
class Busy extends StatelessWidget { const Busy({super.key}); @override Widget build(BuildContext context)=>const Padding(padding:EdgeInsets.all(30),child:Center(child:CircularProgressIndicator())); }
class StatCard extends StatelessWidget {
  final String label; final int value; final IconData icon; final Color tint;
  const StatCard(this.label,this.value,this.icon,{super.key,this.tint=const Color(0xFFE3F0E7)});
  @override Widget build(BuildContext context)=>Panel(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Container(padding:const EdgeInsets.all(8),decoration:BoxDecoration(color:tint,borderRadius:BorderRadius.circular(12)),child:Icon(icon,color:ink,size:20)),
    const Space(10),Text('$value',style:const TextStyle(fontSize:25,fontWeight:FontWeight.w800)),Text(label,style:const TextStyle(fontSize:12,color:muted),maxLines:2)]));
}
class StatRow extends StatelessWidget {
  final List<StatCard> cards; const StatRow(this.cards,{super.key});
  @override Widget build(BuildContext context)=>Row(crossAxisAlignment:CrossAxisAlignment.start,children:[for(var i=0;i<cards.length;i++) ...[if(i>0) const SizedBox(width:8),Expanded(child:cards[i])]]);
}
class ComplaintTile extends StatelessWidget {
  final Complaint report; final VoidCallback onTap;
  const ComplaintTile(this.report,{super.key,required this.onTap});
  @override Widget build(BuildContext context)=>Padding(padding:const EdgeInsets.only(bottom:10),child:Material(color:Colors.white,borderRadius:BorderRadius.circular(18),child:InkWell(borderRadius:BorderRadius.circular(18),onTap:onTap,
    child:Container(padding:const EdgeInsets.all(13),decoration:BoxDecoration(borderRadius:BorderRadius.circular(18),border:Border.all(color:line)),child:Row(children:[
      Container(width:46,height:46,decoration:BoxDecoration(color:const Color(0xFFE6F3EC),borderRadius:BorderRadius.circular(14)),child:Icon(ComplaintCategories.getCategoryIcon(report.category),color:teal)),
      const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(report.title,style:const TextStyle(fontWeight:FontWeight.w800,fontSize:15),maxLines:2,overflow:TextOverflow.ellipsis),
        const Space(3),Text('${report.category} • ${report.dateLabel}',style:const TextStyle(color:muted,fontSize:12),maxLines:2,overflow:TextOverflow.ellipsis),
        const Space(7),Wrap(spacing:6,runSpacing:4,children:[StatusPill(report.status),if(report.data['priority']!=null)Text(report.overdue?'OVERDUE':report.priority,style:TextStyle(color:report.overdue||report.priority=='Critical'?Colors.deepOrange:muted,fontWeight:FontWeight.w800,fontSize:11))])])),const Icon(Icons.chevron_right,color:muted)])))));
}
class DarkHero extends StatelessWidget {
  final String title, subtitle; final IconData icon; final Widget? action;
  const DarkHero({super.key,required this.title,required this.subtitle,required this.icon,this.action});
  @override Widget build(BuildContext context)=>Container(padding:const EdgeInsets.all(22),decoration:BoxDecoration(color:ink,borderRadius:BorderRadius.circular(25),
    gradient:const LinearGradient(colors:[Color(0xFF173B35),Color(0xFF146D58)],begin:Alignment.topLeft,end:Alignment.bottomRight)),
    child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[Expanded(child:Text(title,style:const TextStyle(color:Colors.white,fontSize:25,fontWeight:FontWeight.w800,height:1.15,letterSpacing:-.5))),
        const SizedBox(width:12),Container(width:60,height:60,decoration:BoxDecoration(color:lime,borderRadius:BorderRadius.circular(20)),child:Icon(icon,color:ink,size:34))]),
      const Space(10),Text(subtitle,style:const TextStyle(color:Color(0xFFD7EDE3),fontSize:14,height:1.4)),
      if(action!=null)...[const Space(18),action!]
    ]));
}
class PrivatePhoto extends StatefulWidget {
  final String complaintId, kind, label;
  final String? path, legacyUrl;
  const PrivatePhoto({super.key,required this.complaintId,required this.kind,
    required this.label,this.path,this.legacyUrl});
  @override State<PrivatePhoto> createState()=>_PrivatePhotoState();
}
class _PrivatePhotoState extends State<PrivatePhoto> {
  Future<Uint8List>? future;
  bool get hasCloudinary => widget.path?.startsWith('cloudinary:')==true;
  bool get hasLegacy => !hasCloudinary && (widget.path?.isNotEmpty==true || widget.legacyUrl?.isNotEmpty==true);
  void load() {
    future=hasCloudinary?ApiService.complaintPhoto(widget.complaintId,widget.kind):null;
  }
  @override void initState(){super.initState();load();}
  @override void didUpdateWidget(covariant PrivatePhoto old){
    super.didUpdateWidget(old);
    if(old.path!=widget.path || old.complaintId!=widget.complaintId || old.kind!=widget.kind) load();
  }
  @override Widget build(BuildContext context)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text(widget.label,style:const TextStyle(fontWeight:FontWeight.w800)),const Space(8),
    ClipRRect(borderRadius:BorderRadius.circular(14),child:AspectRatio(aspectRatio:1.65,child:ColoredBox(color:const Color(0xFFE9F1EA),child:
      future!=null ? FutureBuilder<Uint8List>(future:future,builder:(context,s){
        if(s.connectionState==ConnectionState.waiting)return const Busy();
        if(s.hasError)return Center(child:TextButton.icon(onPressed:()=>setState(load),icon:const Icon(Icons.refresh),label:const Text('Photo unavailable • Retry')));
        if(!s.hasData)return const Center(child:Text('No photo'));
        return Image.memory(s.data!,fit:BoxFit.cover);
      }) : hasLegacy ? const Center(child:Padding(padding:EdgeInsets.all(16),child:Text('Legacy photo not migrated to Cloudinary',textAlign:TextAlign.center))) :
        const Center(child:Icon(Icons.image_outlined,size:35,color:muted)))))
  ]);
}
