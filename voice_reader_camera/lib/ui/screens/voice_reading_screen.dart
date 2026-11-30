import 'dart:async';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../controllers/reader_session_controller.dart';
import '../../models/reader_settings.dart';
import '../../services/speech_controller_service.dart';
import '../widgets/scrolling_script_view.dart';
import '../widgets/settings_filter_sheet.dart';
class VoiceReadingScreen extends StatefulWidget{const VoiceReadingScreen({super.key});@override State<VoiceReadingScreen> createState()=>_VoiceReadingScreenState();}
class _VoiceReadingScreenState extends State<VoiceReadingScreen> with WidgetsBindingObserver{
 final ReaderSessionController _session=ReaderSessionController();final SpeechControllerService _speech=SpeechControllerService();final TextEditingController _editor=TextEditingController();bool _restarting=false;DateTime? _lastSpeechRestartAt;Timer? _scriptEditDebounce;
 @override void initState(){super.initState();WidgetsBinding.instance.addObserver(this);_restore();}
 @override void didChangeAppLifecycleState(AppLifecycleState state){
  if(state==AppLifecycleState.inactive||state==AppLifecycleState.paused||state==AppLifecycleState.hidden){
   if(_session.isListening){_session.setListeningState(false,status:'Voice matching paused while app is in background');unawaited(_speech.stopListening());}
  }
 }
 Future<void> _restore() async{await _session.initialize();if(!mounted)return;_editor.text=_session.lastScriptText;setState((){});}
 Future<void> _pick() async{final r=await FilePicker.platform.pickFiles(type:FileType.custom,allowedExtensions:['txt']);if(!mounted||r==null||r.files.isEmpty)return;final p=r.files.first.path;if(p==null){_session.setStatusMessage('Could not access the selected TXT file');return;}await _commitPendingScript();if(!mounted)return;await _session.loadScriptFromPath(p);if(!mounted)return;_editor.text=_session.lastScriptText;}
 Future<void> _listen() async{final ok=await _speech.startListening(localeId:_session.settings.localeId,allowNetworkRecognition:_session.settings.allowNetworkRecognition,onResult:(t,isFinal)=>_session.onSpeechTranscript(t,isFinal:isFinal),onStatus:(s){if(SpeechControllerService.isSessionEndedStatus(s)&&mounted&&_session.isListening)unawaited(_restart());if(mounted&&(s.startsWith('Speech error:')||s.startsWith('Speech recognition unavailable:')||s.startsWith('Speech recognition could not start')||s.startsWith('On-device recognition unavailable')))_session.setListeningState(false,status:s);});if(!ok&&mounted){final previous=_session.statusMessage;_session.setListeningState(false,status:previous.startsWith('Starting')?'Voice recognition unavailable. Check microphone permission, installed speech services and selected language support.':previous);}}
 Future<void> _restart() async{if(_restarting||!mounted||!_session.isListening)return;final now=DateTime.now();if(_lastSpeechRestartAt!=null&&now.difference(_lastSpeechRestartAt!)<const Duration(milliseconds:900))return;_lastSpeechRestartAt=now;_restarting=true;try{await Future<void>.delayed(const Duration(milliseconds:250));if(mounted&&_session.isListening)await _listen();}finally{_restarting=false;}}
 Future<void> _commitPendingScript() async{_scriptEditDebounce?.cancel();if(_editor.text!=_session.lastScriptText)await _session.loadScriptFromText(_editor.text);}
 Future<void> _toggle() async{await _commitPendingScript();if(!mounted)return;if(_session.isListening){_session.setListeningState(false,status:'Voice matching paused');await _speech.stopListening();return;}final p=await Permission.microphone.request();if(!p.isGranted){_session.setStatusMessage('Microphone permission is required');return;}_session.setListeningState(true,status:'Starting voice matching…');await _listen();}
 Future<void> _onSettingsChanged(ReaderSettings updated) async {
  final previous = _session.settings;
  final restartSpeech = _session.isListening &&
      (previous.localeId != updated.localeId ||
       previous.allowNetworkRecognition != updated.allowNetworkRecognition);
  if (restartSpeech) {
    _session.setListeningState(false, status: 'Updating voice recognition settings…');
    await _speech.stopListening();
  }
  await _session.updateSettings(updated);
  if (restartSpeech && mounted) {
    _session.setListeningState(true, status: 'Restarting voice recognition…');
    await _listen();
  }
 }
 void _settings()=>showModalBottomSheet<void>(context:context,isScrollControlled:true,builder:(_)=>AnimatedBuilder(animation:_session,builder:(c,_)=>SettingsFilterSheet(settings:_session.settings,onChanged:_onSettingsChanged,showCameraSettings:false)));
 @override void dispose(){
  _scriptEditDebounce?.cancel();
  if (_editor.text != _session.lastScriptText) {
   unawaited(_session.persistScriptText(_editor.text));
  }
  _speech.stopListening();_session.dispose();_editor.dispose();super.dispose();
 }
 @override Widget build(BuildContext context)=>AnimatedBuilder(animation:_session,builder:(context,_)=>Scaffold(appBar:AppBar(title:const Text('Voice Reading'),actions:[IconButton(onPressed:_settings,icon:const Icon(Icons.tune))]),
 body:SafeArea(child:Column(children:[
 Padding(padding:const EdgeInsets.all(12),child:Column(children:[
 TextField(controller:_editor,minLines:2,maxLines:3,decoration:const InputDecoration(hintText:'Paste your script here',border:OutlineInputBorder()),onChanged:(v){_scriptEditDebounce?.cancel();_scriptEditDebounce=Timer(const Duration(milliseconds:450),(){if(mounted)_session.loadScriptFromText(v);});},onEditingComplete:(){_scriptEditDebounce?.cancel();_session.loadScriptFromText(_editor.text);}),
 const SizedBox(height:8),Row(children:[OutlinedButton.icon(onPressed:_pick,icon:const Icon(Icons.file_open),label:const Text('Open TXT')),const Spacer(),FilledButton.icon(onPressed:_toggle,icon:Icon(_session.isListening?Icons.pause:Icons.mic),label:Text(_session.isListening?'Pause voice':'Start voice match'))])])),
 Padding(padding:const EdgeInsets.symmetric(horizontal:12),child:Text(_session.statusMessage,maxLines:2,overflow:TextOverflow.ellipsis)),
 if(_session.liveTranscript.isNotEmpty)
  Padding(padding:const EdgeInsets.fromLTRB(12,4,12,8),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   Text('Heard: ${_session.liveTranscript}',maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:13)),
   Text((_session.isLiveMatchPreview||_session.confirmedIndex>0)?'${_session.isLiveMatchPreview?'Live match':'Matched'}: ${_session.tokens[_session.currentIndex].rawText}':'No script word matched yet',maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:12,color:Colors.lightBlueAccent)),
  ])),
 Expanded(child:ScrollingScriptView(tokens:_session.tokens,currentIndex:_session.currentIndex,settings:_session.settings,onTapWord:_session.jumpToIndex))
 ]))));
}