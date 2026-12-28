import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../models/complaint_model.dart';
import '../services/complaint_service.dart';
import '../services/location_service.dart';
import '../widgets/civic_ui.dart';

class SubmitResolutionScreen extends StatefulWidget {
  final Complaint complaint;
  const SubmitResolutionScreen({super.key,required this.complaint});
  @override State<SubmitResolutionScreen> createState()=>_SubmitResolutionScreenState();
}
class _SubmitResolutionScreenState extends State<SubmitResolutionScreen>{
  final form=GlobalKey<FormState>();
  final remarks=TextEditingController();
  Uint8List? photo;Map<String,dynamic>? capturedLocation;bool busy=false,capturing=false;
  @override void dispose(){remarks.dispose();super.dispose();}
  Future<void> capture()async{
    setState(()=>capturing=true);
    try {
      final gps=await LocationService().getCurrentPosition();
      if(gps.accuracy>100)throw Exception('GPS accuracy is low. Try again outdoors.');
      final file=await ImagePicker().pickImage(source:ImageSource.camera,maxWidth:1280,maxHeight:1280,imageQuality:75);
      if(file==null)return;
      final bytes=await file.readAsBytes();
      if(bytes.length>3*1024*1024)throw Exception('Photo exceeds 3 MB.');
      final fresh=await LocationService().getCurrentPosition();
      if(fresh.accuracy>100)throw Exception('GPS accuracy is low. Capture the image again.');
      if(mounted)setState((){photo=bytes;capturedLocation=LocationService.body(fresh);});
    }catch(e){if(mounted)notifyUser(context,e.toString());}finally{if(mounted)setState(()=>capturing=false);}
  }
  Future<void> submit()async{
    if(!form.currentState!.validate())return;
    if(photo==null||capturedLocation==null){notifyUser(context,'Capture a live after-photo first.');return;}
    setState(()=>busy=true);
    try{
      final p=await LocationService().getCurrentPosition();
      await ComplaintService().action(widget.complaint.id,'submit',{...LocationService.body(p),'capture':capturedLocation,'photo':base64Encode(photo!),'remarks':remarks.text.trim()});
      if(mounted){notifyUser(context,'Proof submitted for admin verification.');Navigator.pop(context,true);}
    }catch(e){if(mounted)notifyUser(context,e.toString());}finally{if(mounted)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Submit resolution')),body:Form(key:form,child:PageBody(children:[
    Heading(widget.complaint.title,subtitle:'Complete the work at the site and capture a fresh photo.'),
    const Space(),if(widget.complaint.beforePath!=null||widget.complaint.oldBeforeUrl!=null)Panel(child:PrivatePhoto(complaintId:widget.complaint.id,kind:'before',label:'Before work',path:widget.complaint.beforePath,legacyUrl:widget.complaint.oldBeforeUrl)),
    const Space(),Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Text('After-work photo',style:Theme.of(context).textTheme.titleLarge),const Space(10),
      if(photo!=null)ClipRRect(borderRadius:BorderRadius.circular(15),child:Image.memory(photo!,height:230,fit:BoxFit.cover))
      else const EmptyState(Icons.camera_alt_outlined,'Live camera required','Gallery uploads are not allowed for resolution proof.'),
      const Space(10),OutlinedButton.icon(onPressed:busy||capturing?null:capture,icon:const Icon(Icons.camera_alt_outlined),label:Text(capturing?'Capturing…':photo==null?'Open camera':'Retake photo')),
      if(capturedLocation!=null)const Text('GPS captured. Location will be checked again on submission.',style:TextStyle(color:teal,fontSize:12))
    ])),const Space(),TextFormField(controller:remarks,maxLines:4,maxLength:1000,decoration:const InputDecoration(labelText:'Work completed / remarks',alignLabelWithHint:true),validator:(v)=>v!.trim().length<5?'Describe the work completed':null),
    const Space(8),const Panel(color:Color(0xFFE3F0E7),child:Text('Admin must verify the photo before the complaint becomes resolved or appears in the community.')),
    const Space(20),FilledButton.icon(onPressed:busy||capturing?null:submit,icon:const Icon(Icons.upload_rounded),label:Text(busy?'Submitting…':'Send for verification')),
  ])));
}
