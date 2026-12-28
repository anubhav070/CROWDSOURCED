import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../widgets/civic_ui.dart';

class RewardScreen extends StatelessWidget{
  final String name;final int points,resolved,appreciations;
  const RewardScreen({super.key,required this.name,required this.points,required this.resolved,required this.appreciations});
  @override Widget build(BuildContext context){
    final badge=points>=150?'City Hero':points>=60?'Area Guardian':'Civic Starter';
    final next=points<60?60:points<150?150:points;
    return Scaffold(appBar:AppBar(title:const Text('Civic rewards')),body:PageBody(children:[
      DarkHero(title:badge,subtitle:'Your verified civic contributions make your neighbourhood better.',icon:Icons.emoji_events_rounded),
      const Space(),StatRow([StatCard('Points',points,Icons.stars_outlined),StatCard('Resolved',resolved,Icons.verified_outlined),StatCard('Appreciations',appreciations,Icons.favorite_border)]),const Space(),
      Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('Achievement journey',style:Theme.of(context).textTheme.titleLarge),const Space(12),
        LinearProgressIndicator(value:next>0?(points/next).clamp(0.0,1.0).toDouble():0,color:teal,minHeight:12),const Space(9),
        Text(points>=150?'Top citizen badge unlocked':'$points / $next points toward the next badge'),
        const Space(),for(final item in [('Civic Starter',0),('Area Guardian',60),('City Hero',150)])ListTile(contentPadding:EdgeInsets.zero,leading:Icon(points>=item.$2?Icons.verified:Icons.lock_outline,color:points>=item.$2?teal:muted),title:Text(item.$1),subtitle:Text('${item.$2} points'))
      ])),const Space(),
      if(resolved>0)Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        const Icon(Icons.workspace_premium_rounded,color:teal,size:55),const Space(10),
        const Text('CivicAI Contribution Certificate',textAlign:TextAlign.center,style:TextStyle(fontWeight:FontWeight.w800,fontSize:21)),const Space(10),
        Text(name,textAlign:TextAlign.center,style:Theme.of(context).textTheme.headlineSmall),
        const Space(8),Text('Recognised for $resolved verified civic resolution(s) and $points community points.',textAlign:TextAlign.center),
        const Space(),const Text('In-app recognition • Not an official municipal certificate',textAlign:TextAlign.center,style:TextStyle(color:muted,fontSize:12)),
        const Space(),OutlinedButton.icon(onPressed:()async{await Clipboard.setData(ClipboardData(text:'CivicAI contribution: $name • $resolved verified resolutions • $points points • $badge (in-app recognition)'));if(context.mounted)notifyUser(context,'Certificate summary copied.');},icon:const Icon(Icons.copy),label:const Text('Copy certificate summary'))
      ]))else const EmptyState(Icons.workspace_premium_outlined,'Certificate locked','Resolve your first complaint to unlock the in-app contribution certificate.')
    ]));
  }
}
