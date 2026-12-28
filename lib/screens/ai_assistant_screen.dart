import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import '../services/api_service.dart';
import '../widgets/civic_ui.dart';
import 'file_complaint_screen.dart';
import '../widgets/ai_result_panel.dart';

class AiAssistantScreen extends StatefulWidget{
  const AiAssistantScreen({super.key});
  @override State<AiAssistantScreen> createState()=>_AiAssistantScreenState();
}
class _AiAssistantScreenState extends State<AiAssistantScreen>{
  final input=TextEditingController();
  final speech=stt.SpeechToText();
  String language='en';bool busy=false,listening=false;
  Map<String,dynamic>? result;Object? error;
  static const languages={'en':'English','hi':'हिंदी','mr':'मराठी'};
  static const hints={
    'en':'Describe your issue, e.g. a big pothole near my school.',
    'hi':'अपनी समस्या बताएँ, जैसे सड़क पर बड़ा गड्ढा है।',
    'mr':'आपली समस्या सांगा, उदा. रस्त्यावर मोठा खड्डा आहे.'
  };
  @override void dispose(){speech.cancel();input.dispose();super.dispose();}
  Future<void> mic()async{
    if(listening){await speech.stop();if(mounted)setState(()=>listening=false);return;}
    try{
      final ready=await speech.initialize(onStatus:(status){if(mounted&&['done','notListening'].contains(status))setState(()=>listening=false);},onError:(e){if(mounted){setState(()=>listening=false);notifyUser(context,'Speech recognition: ${e.errorMsg}');}});
      if(!ready){if(mounted)notifyUser(context,'Speech recognition is unavailable. Type instead.');return;}
      final locales=await speech.locales();
      final matches=locales.where((l)=>l.localeId.toLowerCase().startsWith(language)).toList();
      if(matches.isEmpty){if(mounted)notifyUser(context,'Install this speech language on your device, or type instead.');return;}
      if(!mounted)return;setState(()=>listening=true);
      await speech.listen(localeId:matches.first.localeId,onResult:(r){if(mounted){input.text=r.recognizedWords;input.selection=TextSelection.collapsed(offset:input.text.length);}});
    }catch(e){if(mounted){setState(()=>listening=false);notifyUser(context,e.toString());}}
  }
  Future<void> analyze()async{
    if(input.text.trim().length<5){notifyUser(context,'Describe the civic issue first.');return;}
    if(listening)await speech.stop();
    if(!mounted)return;
    setState((){busy=true;error=null;result=null;listening=false;});
    try{final value=await ApiService.post('/ai/analyze',{'text':input.text.trim(),'language':language});
      if(mounted)setState(()=>result=Map<String,dynamic>.from(value as Map));
    }catch(e){if(mounted)setState(()=>error=e);}
    finally{if(mounted)setState(()=>busy=false);}
  }
  String faq(int index){
    const answers={
      'en':['Open My reports, capture GPS, add a description and optionally an image. Submit privately to admin.','Open your report to view the progress timeline. The admin verifies the officer’s after-photo before publication.','Open a resolved report, leave a rating or request one reopening if the issue persists.'],
      'hi':['My reports खोलें, GPS, विवरण और वैकल्पिक फोटो जोड़ें। शिकायत एडमिन को भेजें।','अपनी शिकायत में प्रगति देखें। एडमिन फोटो सत्यापित करने के बाद शिकायत हल होने की पुष्टि करेगा।','हल हुई शिकायत खोलें, रेटिंग दें या समस्या जारी रहने पर एक बार फिर खोलें।'],
      'mr':['My reports उघडा, GPS, वर्णन आणि ऐच्छिक फोटो जोडा. तक्रार प्रशासकाला पाठवा.','तक्रारीची प्रगती पहा. अधिकाऱ्याचा फोटो तपासल्यानंतर प्रशासक तक्रार मंजूर करेल.','निकाली तक्रार उघडा, रेटिंग द्या किंवा समस्या कायम असल्यास एकदा पुन्हा उघडा.']
    };
    return answers[language]![index];
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('CivicAI Assistant')),body:PageBody(children:[
    const DarkHero(title:'Tell us what’s wrong.',subtitle:'Speak or type naturally. Local civic NLP drafts a report for your review.',icon:Icons.auto_awesome_rounded),
    const Space(),Wrap(spacing:8,children:[for(final entry in languages.entries)ChoiceChip(label:Text(entry.value),selected:language==entry.key,onSelected:busy||listening?null:(_)=>setState(()=>language=entry.key))]),
    const Space(),Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      TextField(controller:input,maxLength:2000,maxLines:5,decoration:InputDecoration(labelText:'Your issue',hintText:hints[language])),
      const Space(10),OutlinedButton.icon(onPressed:busy?null:mic,icon:Icon(listening?Icons.stop_circle_outlined:Icons.mic_none_rounded),label:Text(listening?'Stop listening':'Speak your complaint')),
      const Space(5),const Text('Speech uses your device’s recognition service, which may require Internet. Only reviewed text is submitted to CivicAI.',style:TextStyle(color:muted,fontSize:12)),
      const Space(12),FilledButton.icon(onPressed:busy?null:analyze,icon:const Icon(Icons.auto_awesome),label:Text(busy?'Analyzing…':'Create smart draft'))
    ])),const Space(),
    if(error!=null)ErrorState(error!,retry:analyze),
    if(result!=null)...[
      AiResultPanel(result:result!),
      const Space(),FilledButton.icon(onPressed:()=>openPage(context,FileComplaintScreen(draft:result!,language:language)),icon:const Icon(Icons.edit_note_rounded),label:const Text('Review & file complaint')),
      const Space(),
    ],
    Text('Quick help',style:Theme.of(context).textTheme.titleLarge),const Space(10),
    for(var i=0;i<3;i++)Padding(padding:const EdgeInsets.only(bottom:8),child:Panel(padding:EdgeInsets.zero,child:ExpansionTile(
      title:Text((language=='hi'?['शिकायत कैसे भेजें?','स्थिति कैसे देखें?','दोबारा कैसे खोलें?']:language=='mr'?['तक्रार कशी पाठवावी?','प्रगती कशी पहावी?','तक्रार पुन्हा कशी उघडावी?']:['How do I report an issue?','How do I track it?','How do I reopen it?'])[i]),children:[Padding(padding:const EdgeInsets.all(14),child:Text(faq(i)))]))),
  ]));
}
