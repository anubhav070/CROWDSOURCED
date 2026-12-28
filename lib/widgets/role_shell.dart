import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../services/complaint_service.dart';
import '../screens/notification_screen.dart';
import 'civic_ui.dart';

class RoleShell extends StatefulWidget{
  final List<Widget> pages;
  final List<NavigationDestination> destinations;
  final String role;
  const RoleShell({super.key,required this.pages,required this.destinations,required this.role});
  @override State<RoleShell> createState()=>_RoleShellState();
}
class _RoleShellState extends State<RoleShell>{
  int selected=0;
  late final stream=ComplaintService().notifications();
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:Row(children:[
      Container(width:36,height:36,decoration:BoxDecoration(color:ink,borderRadius:BorderRadius.circular(12)),child:const Icon(Icons.location_city_rounded,color:lime,size:22)),const SizedBox(width:10),
      const Flexible(child:Text('CivicAI',maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(fontSize:19,fontWeight:FontWeight.w900))),
    ]),actions:[
      StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(stream:stream,builder:(context,s){
        final count=s.data?.docs.where((d)=>d.data()['read']!=true).length??0;
        return IconButton(tooltip:'Notifications',onPressed:()=>openPage(context,const NotificationScreen()),icon:Badge(isLabelVisible:count>0,label:Text('$count'),child:const Icon(Icons.notifications_none_rounded)));
      }),const SizedBox(width:8)
    ]),
    body:SafeArea(top:false,bottom:false,child:KeyedSubtree(key:ValueKey(selected),child:widget.pages[selected])),
    bottomNavigationBar:NavigationBar(selectedIndex:selected,onDestinationSelected:(i)=>setState(()=>selected=i),destinations:widget.destinations));
}
