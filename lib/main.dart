import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:provider/provider.dart';
import 'firebase_options.dart';
import 'services/auth_service.dart';
import 'services/language_service.dart';
import 'screens/login_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/admin_dashboard_screen.dart';
import 'screens/officer_dashboard_screen.dart';
import 'widgets/civic_ui.dart';
import 'generated/app_localizations.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options:DefaultFirebaseOptions.currentPlatform);
  runApp(const MyApp());
}
class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override Widget build(BuildContext context)=>MultiProvider(providers:[
    ChangeNotifierProvider(create:(_)=>AuthService()),
    ChangeNotifierProvider(create:(_)=>LanguageService()),
  ],child: Consumer<LanguageService>(builder:(context,language,_)=>MaterialApp(
    title:'Crowdsourced Civic',debugShowCheckedModeBanner:false,theme:civicTheme(),locale:language.currentLocale,
    supportedLocales:LanguageService.supportedLocales,localizationsDelegates:const[
      AppLocalizations.delegate,GlobalMaterialLocalizations.delegate,GlobalWidgetsLocalizations.delegate,GlobalCupertinoLocalizations.delegate],
    home:const AuthWrapper())));
}
class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});
  @override Widget build(BuildContext context) {
    final auth=context.watch<AuthService>();
    // Keep the login form mounted while a sign-in request is running.
    if(auth.user==null) return const LoginScreen();
    if(auth.isLoading) return const Scaffold(body:Center(child:Busy()));
    if(auth.error!=null) return Scaffold(body:SafeArea(child:PageBody(children:[
      const Heading('Account unavailable'),const Space(),ErrorState(auth.error!,retry:auth.retry),
      const Space(),OutlinedButton(onPressed:auth.signOut,child:const Text('Sign out'))])));
    if(auth.role=='admin')return const AdminDashboardScreen();
    if(auth.role=='officer')return const OfficerDashboardScreen();
    return const DashboardScreen();
  }
}
