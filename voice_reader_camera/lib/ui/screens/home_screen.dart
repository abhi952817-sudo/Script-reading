import 'package:material_ui/material_ui.dart';
import 'simple_reading_screen.dart';
import 'teleprompter_camera_screen.dart';
import 'voice_reading_screen.dart';
class HomeScreen extends StatelessWidget {
 const HomeScreen({super.key});
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Voice Reader')),
 body:SafeArea(child:ListView(padding:const EdgeInsets.all(20),children:[
 const SizedBox(height:12),const Text('Read your way',style:TextStyle(fontSize:28,fontWeight:FontWeight.bold)),
 const SizedBox(height:8),const Text('Choose a mode. Camera and voice features stay off until needed.'),
 const SizedBox(height:24),
 _ModeCard(icon:Icons.menu_book,title:'Simple Reading',subtitle:'Books and scripts with auto-scrolling. No camera or microphone.',
 onTap:()=>Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>const SimpleReadingScreen()))),
 const SizedBox(height:12),
 _ModeCard(icon:Icons.record_voice_over,title:'Voice Reading',subtitle:'Optional voice matching highlights spoken words and follows the script.',
 onTap:()=>Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>const VoiceReadingScreen()))),
 const SizedBox(height:12),
 _ModeCard(icon:Icons.videocam,title:'Camera Recording',subtitle:'Script overlay, camera, microphone and optional preview effects.',
 onTap:()=>Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>const TeleprompterCameraScreen()))),
 ])));
}
class _ModeCard extends StatelessWidget {
 const _ModeCard({required this.icon,required this.title,required this.subtitle,required this.onTap});
 final IconData icon; final String title,subtitle; final VoidCallback onTap;
 @override Widget build(BuildContext context)=>Card(clipBehavior:Clip.antiAlias,child:InkWell(onTap:onTap,
 child:Padding(padding:const EdgeInsets.all(18),child:Row(children:[
 CircleAvatar(radius:26,child:Icon(icon,size:26)),const SizedBox(width:14),
 Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
 Text(title,style:const TextStyle(fontSize:18,fontWeight:FontWeight.bold)),const SizedBox(height:5),Text(subtitle)])),
 const Icon(Icons.chevron_right)]))));
}