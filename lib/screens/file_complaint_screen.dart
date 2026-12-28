import 'dart:convert';
import 'dart:typed_data';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import '../models/complaint_model.dart';
import '../services/api_service.dart';
import '../services/location_service.dart';
import '../widgets/civic_ui.dart';
import '../widgets/ai_result_panel.dart';

class FileComplaintScreen extends StatefulWidget {
  final Map<String,dynamic>? draft; final String language;
  const FileComplaintScreen({super.key,this.draft,this.language="en"});
  @override State<FileComplaintScreen> createState()=>_FileComplaintScreenState();
}
class _FileComplaintScreenState extends State<FileComplaintScreen> {
  final form=GlobalKey<FormState>();
  final title=TextEditingController(), description=TextEditingController(), address=TextEditingController();
  String category=ComplaintCategories.categories.first;
  Position? position;
  Uint8List? photo;
  bool busy=false, locating=false, picking=false,analyzing=false;
  late String language=widget.language;
  Map<String,dynamic>? analysis;
  final String requestId='${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(1<<30)}';
  @override void initState(){
    super.initState();final d=widget.draft;
    if(d!=null){title.text=d['title']?.toString()??'';description.text=d['description']?.toString()??'';
      if(ComplaintCategories.categories.contains(d['category']))category=d['category'] as String;analysis=d;}
  }
  Future<void> analyze()async{
    final text=description.text.trim();
    if(text.length<5){notifyUser(context,'Add a description before analyzing.');return;}
    setState(()=>analyzing=true);
    try{final d=await ApiService.post('/ai/analyze',{'text':text,'language':language,if(photo!=null)'photo':base64Encode(photo!)});
      if(mounted)setState(()=>analysis=Map<String,dynamic>.from(d as Map));
    }catch(e){if(mounted)notifyUser(context,e.toString());}finally{if(mounted)setState(()=>analyzing=false);}
  }
  void applySuggestion(){
    final d=analysis;if(d==null)return;
    setState((){if(title.text.trim().isEmpty)title.text=d['title']?.toString()??'';
      if(ComplaintCategories.categories.contains(d['category'])) category=d['category'] as String;});
  }
  @override void dispose(){title.dispose();description.dispose();address.dispose();super.dispose();}
  Future<void> locate() async {
    setState(()=>locating=true);
    try{final p=await LocationService().getCurrentPosition();
      if(p.accuracy>100)throw Exception('GPS accuracy is low. Try again outdoors.');
      final place=await LocationService().getAddressFromLatLng(p.latitude,p.longitude);
      if(mounted)setState((){position=p;address.text=place;});
    }catch(e){if(mounted)notifyUser(context,e.toString());}finally{if(mounted)setState(()=>locating=false);}
  }
  Future<void> pick(ImageSource source) async {
    setState(()=>picking=true);
    try{
      final file=await ImagePicker().pickImage(source:source,maxWidth:1280,maxHeight:1280,imageQuality:75);
      if(file==null)return;
      final bytes=await file.readAsBytes();
      if(bytes.length>3*1024*1024)throw Exception('Photo too large. Capture another image.');
      if(mounted)setState(()=>photo=bytes);
    }catch(e){if(mounted)notifyUser(context,e.toString());}finally{if(mounted)setState(()=>picking=false);}
  }
  Future<void> submit()async{
    if(!form.currentState!.validate())return;
    if(position==null){notifyUser(context,'Capture the problem location first.');return;}
    setState(()=>busy=true);
    try{
      await ApiService.post('/complaints',{'title':title.text.trim(),'description':description.text.trim(),
        'category':category,'location':address.text.trim(),'language':language,'requestId':requestId,...LocationService.body(position!),
        if(photo!=null)'photo':base64Encode(photo!)});
      if(mounted){notifyUser(context,'Complaint sent privately to the admin.');Navigator.pop(context,true);}
    }catch(e){if(mounted)notifyUser(context,e.toString());}finally{if(mounted)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('New complaint')),body:Form(key:form,child:PageBody(children:[
    const Heading('Report an issue',subtitle:'Tell us what needs fixing and where it is happening.'),
    const Space(),const Panel(color:Color(0xFFE3F0E7),child:Row(children:[Icon(Icons.lock_outline,color:teal),SizedBox(width:10),Expanded(child:Text('Private until verified. Only you and authorized staff can see your complaint.'))])),
    const Space(),TextFormField(controller:title,maxLength:100,decoration:const InputDecoration(labelText:'Issue title',hintText:'e.g. Pothole near school'),validator:(v)=>v!.trim().length<3?'Enter an issue title':null),
    const Space(12),DropdownButtonFormField<String>(value:category,isExpanded:true,decoration:const InputDecoration(labelText:'Category'),
      items:ComplaintCategories.categories.map((c)=>DropdownMenuItem(value:c,child:Text(c))).toList(),onChanged:busy?null:(v)=>setState(()=>category=v!)),
    const Space(15),TextFormField(controller:description,maxLines:4,maxLength:2000,decoration:const InputDecoration(labelText:'Describe the issue',alignLabelWithHint:true),validator:(v)=>v!.trim().length<5?'Add a short description':null),
    const Space(),Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Row(children:[const Icon(Icons.location_on_outlined,color:teal),const SizedBox(width:8),Text('Complaint location',style:Theme.of(context).textTheme.titleMedium)]),
      const Space(10),Text(position==null?'Visit the issue location and capture GPS.':'GPS captured • ~${position!.accuracy.round()} m accuracy',style:const TextStyle(color:muted)),
      const Space(10),OutlinedButton.icon(onPressed:locating||busy?null:locate,icon:const Icon(Icons.my_location),label:Text(locating?'Locating…':position==null?'Capture GPS location':'Capture again')),
      if(position!=null)...[const Space(10),TextFormField(controller:address,maxLength:300,decoration:const InputDecoration(labelText:'Landmark / address',counterText:''))],
    ])),
    const Space(),Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Text('Before photo (optional)',style:Theme.of(context).textTheme.titleMedium),const Space(10),
      if(photo!=null)ClipRRect(borderRadius:BorderRadius.circular(14),child:Image.memory(photo!,height:190,fit:BoxFit.cover)),
      if(photo==null)const EmptyState(Icons.add_a_photo_outlined,'Add evidence','A clear photo helps the officer understand the problem.'),
      const Space(10),Row(children:[Expanded(child:OutlinedButton.icon(onPressed:busy||picking?null:()=>pick(ImageSource.camera),icon:const Icon(Icons.camera_alt_outlined),label:const Text('Camera'))),const SizedBox(width:8),
        Expanded(child:OutlinedButton.icon(onPressed:busy||picking?null:()=>pick(ImageSource.gallery),icon:const Icon(Icons.photo_library_outlined),label:const Text('Gallery')))]),
      if(photo!=null)TextButton(onPressed:busy?null:()=>setState(()=>photo=null),child:const Text('Remove photo')),
    ])),
    const Space(),Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Row(children:[const Icon(Icons.auto_awesome,color:teal),const SizedBox(width:8),Expanded(child:Text('CivicAI analysis',style:Theme.of(context).textTheme.titleMedium))]),
      const Space(8),DropdownButtonFormField<String>(value:language,decoration:const InputDecoration(labelText:'Report language'),items:const [DropdownMenuItem(value:'en',child:Text('English')),DropdownMenuItem(value:'hi',child:Text('हिंदी')),DropdownMenuItem(value:'mr',child:Text('मराठी'))],onChanged:busy||analyzing?null:(v)=>setState(()=>language=v!)),
      const Space(10),OutlinedButton.icon(onPressed:busy||analyzing||picking?null:analyze,icon:const Icon(Icons.auto_awesome),label:Text(analyzing?'Analyzing…':'Analyze text & photo')),
      if(analysis!=null)...[const Space(10),AiResultPanel(result:analysis!),const Space(8),TextButton(onPressed:busy?null:applySuggestion,child:const Text('Use suggested category'))]
    ])),
    const Space(22),FilledButton.icon(onPressed:busy||locating||picking||analyzing?null:submit,icon:const Icon(Icons.send_rounded),label:Text(busy?'Submitting…':'Submit complaint')),
  ])));
}
