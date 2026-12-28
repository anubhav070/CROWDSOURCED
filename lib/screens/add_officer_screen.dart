import 'package:flutter/material.dart';
import '../models/complaint_model.dart';
import '../services/api_service.dart';
import '../widgets/civic_ui.dart';

class AddOfficerScreen extends StatefulWidget{
  const AddOfficerScreen({super.key});
  @override State<AddOfficerScreen> createState()=>_AddOfficerScreenState();
}
class _AddOfficerScreenState extends State<AddOfficerScreen>{
  final form=GlobalKey<FormState>();
  final name=TextEditingController(),email=TextEditingController(),password=TextEditingController(),phone=TextEditingController(),area=TextEditingController();
  String department=ComplaintCategories.categories.first; bool busy=false,hidden=true;
  @override void dispose(){for(final c in [name,email,password,phone,area]){c.dispose();}super.dispose();}
  Future<void> submit()async{
    if(!form.currentState!.validate())return;setState(()=>busy=true);
    try{await ApiService.post('/officers',{'name':name.text.trim(),'email':email.text.trim(),'password':password.text,'phone':phone.text.trim(),'area':area.text.trim(),'department':department});
      if(mounted){notifyUser(context,'Officer account created. Share credentials privately.');Navigator.pop(context,true);}
    }catch(e){if(mounted)notifyUser(context,e.toString());}finally{if(mounted)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Add officer')),body:Form(key:form,child:PageBody(children:[
    const DarkHero(title:'Expand your field team',subtitle:'Create an officer login and assign a department and service area.',icon:Icons.engineering_rounded),const Space(),
    TextFormField(controller:name,maxLength:80,decoration:const InputDecoration(labelText:'Full name',counterText:''),validator:(v)=>v!.trim().length<2?'Enter name':null),const Space(12),
    TextFormField(controller:email,keyboardType:TextInputType.emailAddress,decoration:const InputDecoration(labelText:'Work email'),validator:(v)=>!v!.contains('@')?'Enter email':null),const Space(12),
    TextFormField(controller:password,obscureText:hidden,decoration:InputDecoration(labelText:'Temporary password',suffixIcon:IconButton(onPressed:()=>setState(()=>hidden=!hidden),icon:Icon(hidden?Icons.visibility_outlined:Icons.visibility_off_outlined))),validator:(v)=>v!.length<8?'Use 8 or more characters':null),const Space(12),
    TextFormField(controller:phone,keyboardType:TextInputType.phone,maxLength:20,decoration:const InputDecoration(labelText:'Phone (optional)',counterText:'')),const Space(12),
    DropdownButtonFormField<String>(value:department,isExpanded:true,decoration:const InputDecoration(labelText:'Department'),items:ComplaintCategories.categories.map((c)=>DropdownMenuItem(value:c,child:Text(c))).toList(),onChanged:(v)=>setState(()=>department=v!)),const Space(12),
    TextFormField(controller:area,maxLength:100,decoration:const InputDecoration(labelText:'Ward / service area',counterText:''),validator:(v)=>v!.trim().length<2?'Enter area':null),
    const Space(22),FilledButton.icon(onPressed:busy?null:submit,icon:const Icon(Icons.person_add_alt_1),label:Text(busy?'Creating…':'Create officer account')),
    const Space(8),const Text('This account has the officer role. It cannot create other officers or approve complaints.',style:TextStyle(color:muted)),
  ])));
}
