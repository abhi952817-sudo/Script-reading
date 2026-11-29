import 'dart:async';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import '../../controllers/reader_session_controller.dart';
import '../widgets/settings_filter_sheet.dart';
class SimpleReadingScreen extends StatefulWidget {
 const SimpleReadingScreen({super.key});
 @override State<SimpleReadingScreen> createState()=>_SimpleReadingScreenState();
}
class _SimpleReadingScreenState extends State<SimpleReadingScreen>{
 final ReaderSessionController _session=ReaderSessionController();
 final TextEditingController _editor=TextEditingController();
 final ScrollController _scroll=ScrollController();
 Timer? _timer; bool _running=false;
 @override void initState(){super.initState();_restore();}
 Future<void> _restore() async {await _session.initialize();if(!mounted)return;_editor.text=_session.lastScriptText;setState((){});if(_session.settings.autoScrollEnabled&&_session.tokens.isNotEmpty)WidgetsBinding.instance.addPostFrameCallback((_)=>_start());}
 Future<void> _pick() async {final r=await FilePicker.platform.pickFiles(type:FileType.custom,allowedExtensions:['txt']);if(r==null||r.files.isEmpty)return;final p=r.files.first.path;if(p!=null){await _session.loadScriptFromPath(p);_editor.text=_session.lastScriptText;_pause();if(_session.settings.autoScrollEnabled)WidgetsBinding.instance.addPostFrameCallback((_)=>_start());}}
 Future<void> _load() async {await _session.loadScriptFromText(_editor.text);_pause();if(_scroll.hasClients)_scroll.jumpTo(0);if(_session.settings.autoScrollEnabled)WidgetsBinding.instance.addPostFrameCallback((_)=>_start());}
 void _start(){if(!_scroll.hasClients||_session.tokens.isEmpty||_running)return;setState(()=>_running=true);_timer=Timer.periodic(const Duration(milliseconds:40),(_){if(!_scroll.hasClients)return;final n=_scroll.offset+_session.settings.autoScrollSpeed/25;if(n>=_scroll.position.maxScrollExtent){_scroll.jumpTo(_scroll.position.maxScrollExtent);_pause();}else{_scroll.jumpTo(n);}});}
 void _pause(){_timer?.cancel();_timer=null;if(mounted&&_running)setState(()=>_running=false);}
 void _settings()=>showModalBottomSheet<void>(context:context,isScrollControlled:true,builder:(_)=>AnimatedBuilder(animation:_session,builder:(c,_)=>SettingsFilterSheet(settings:_session.settings,onChanged:_session.updateSettings,showCameraSettings:false,showVoiceSettings:false)));
 @override void dispose(){_timer?.cancel();_timer=null;_session.dispose();_editor.dispose();_scroll.dispose();super.dispose();}
 @override Widget build(BuildContext context)=>AnimatedBuilder(animation:_session,builder:(context,_)=>Scaffold(appBar:AppBar(title:const Text('Simple Reading'),actions:[IconButton(onPressed:_settings,icon:const Icon(Icons.tune))]),
 body:SafeArea(child:Column(children:[
 Padding(padding:const EdgeInsets.all(12),child:Column(children:[
 TextField(controller:_editor,minLines:2,maxLines:4,decoration:const InputDecoration(hintText:'Paste book text or script',border:OutlineInputBorder())),
 const SizedBox(height:8),Row(children:[
 Expanded(child:OutlinedButton.icon(onPressed:_pick,icon:const Icon(Icons.file_open),label:const Text('Open TXT'))),
 const SizedBox(width:8),Expanded(child:FilledButton.icon(onPressed:_load,icon:const Icon(Icons.menu_book),label:const Text('Load text')))])])),
 Expanded(child:_session.tokens.isEmpty?const Center(child:Text('Paste text or open a TXT file to begin')):
 SingleChildScrollView(controller:_scroll,padding:const EdgeInsets.all(22),child:SelectableText(_session.lastScriptText,style:TextStyle(fontSize:_session.settings.fontSize,height:_session.settings.lineHeight)))),
 Padding(padding:const EdgeInsets.all(12),child:Row(children:[
 Expanded(child:Text('Speed: ${_session.settings.autoScrollSpeed.toStringAsFixed(0)}')),
 IconButton(onPressed:()=>_session.updateSettings(_session.settings.copyWith(autoScrollSpeed:(_session.settings.autoScrollSpeed-5).clamp(5,100).toDouble())),icon:const Icon(Icons.remove)),
 IconButton(onPressed:()=>_session.updateSettings(_session.settings.copyWith(autoScrollSpeed:(_session.settings.autoScrollSpeed+5).clamp(5,100).toDouble())),icon:const Icon(Icons.add)),
 FilledButton.icon(onPressed:_running?_pause:_start,icon:Icon(_running?Icons.pause:Icons.play_arrow),label:Text(_running?'Pause':'Auto-scroll'))]))
 ]))));
}