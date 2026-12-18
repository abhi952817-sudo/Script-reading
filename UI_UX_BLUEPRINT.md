# Voice Reader — UI/UX Blueprint

**स्थिति:** APPROVED UI BASELINE — 11-page PDF reference translated into the active app implementation  
**Repository:** `abhi952817-sudo/Script-reading`  
**Branch:** `task/SR-2026-12-16-new-ui-feature-completion`  
**Source audit:** branch HEAD `bf293629adf74d5a1f29ccf6e2775d99a3767d51` (2026-12-06)  
**नियम:** 11-page AK Teleprompter V3 Glass Concept PDF is the only visual authority; Gallery images are comparison only. Adapt verified behavior into this layout; do not restore legacy Home/navigation/screens or duplicate controllers. Keep `main` and Integration read-only.

---

## Current implementation rule — 2026-12-16

- New UI visual baseline is the current Integration Home/Script Book design. The older screens are feature references only, not a replacement layout.
- Existing shared reading, speech, camera, media and storage engines should be reused where contracts match.
- Camera Reading now has a Line/Word highlight selector backed by the existing `ScrollingScriptView`; default remains Word to preserve the current camera gold-highlight presentation.
- Both reading screens label their `.txt` file-picker action `Import TXT`; they do not imply image-gallery OCR.
- The Home sponsored panel no longer displays placeholder ad copy; the real consent-gated banner remains subject to test-ID replacement before release.
- Home Simple Reading and Camera Reading cards open their named screens directly; only Script Book Play opens the Simple Reading / Create Video chooser.
- New-design-only controls may be added when backed by a real behavior and capability check. Do not expose placeholder actions as working features.
- Feature-card completion requires functional taps/routes, correct shared script state, persistence and failure states, plus automated tests; visual presence alone is insufficient.

## Approved 11-page PDF reference map — 2026-12-16

Primary visual reference: `AK Teleprompter V3 Glass Concept - Reference UI (1).pdf` (11 pages). The 9-image Gallery branch is a secondary comparison set, not a replacement design.

| PDF page | New-UI responsibility | Implementation rule |
|---|---|---|
| 1 | Home: four cards, sponsored panel, 3-item bottom navigation | Keep the new card layout; every card must open its intended flow |
| 2 | Script Book: Paste, Type, Import TXT; saved scripts Play/Edit/Delete | One saved script must continue into either reading mode |
| 3 | Settings: local profile, remote controls, reading/camera settings, data actions | Bluetooth HID pairing remains in Android system settings; never imply in-app pairing |
| 4 | App Info: version, What's New, guide, FAQ, support, privacy/terms | Use the actual build version and real support/privacy destinations; no placeholder links |
| 5–6 | Teleprompter/reading view, Style 1 line and Style 2 word highlight | Shared renderer now powers both Simple and Camera Reading; Camera defaults to Style 2 and exposes the two-style selector |
| 7 | Camera script editor: paste, format, load, import text | TXT-only picker must be labelled accurately; preserve the shared script session |
| 8 | Camera teleprompter view and capture controls | Preserve photo/video, voice match, auto-scroll, pause/resume and camera switching |
| 9 | Filter presets and Background Blur control | Existing color filters are supported; Background Blur is not currently supported and must not be faked |
| 10 | Audio level meter | Reuse the existing input-level path; do not open a second microphone stream |
| 11 | Advanced camera settings | Self Timer, focus/exposure, aspect ratio, flash, grid, stabilization and quality/FPS exist; HDR, RAW/JPEG, Night Vision, Background Blur, manual white balance and manual mic-source controls are not currently supported |

PDF labels such as app version `2.4.0` are reference content, not proof of the installed package version. The new UI remains the layout baseline; feature behavior may be adapted from verified legacy code.

## 1. UI का मुख्य लक्ष्य

ऐप खोलने के बाद user को सबसे पहले वही controls दिखें जिनकी जरूरत बार-बार पड़ती है। जो settings कभी-कभार बदलती हैं, वे ऊपर के Settings icon के अंदर रहें। Camera preview और पढ़े जा रहे script पर अनावश्यक cards, labels या buttons की भीड़ नहीं होनी चाहिए।

UI का क्रम यह रहेगा:

1. **काम शुरू करने के लिए मुख्य action** — Script खोलें/पेस्ट करें, पढ़ना शुरू करें, Voice Matching शुरू करें या Video record करें।
2. **बार-बार बदलने वाली settings** — एक टैप में खुलने वाले Quick Controls।
3. **कम इस्तेमाल होने वाली Advanced settings** — ऊपर के Settings icon में।
4. **तकनीकी/जानकारी वाले controls** — capability के अनुसार दिखें; unsupported या अधूरे feature का fake button न दिखे।

यह Android phone-first UI है। चार GB RAM वाले फोन पर भी animation, blur और camera preview हल्के रहने चाहिए।

## 2. Navigation और मौजूदा project tree

वर्तमान source में मुख्य navigation यह है:

```text
Splash
  └── Home
      ├── Reading Workspace
      │   ├── Simple Reading
      │   └── Voice Reading
      ├── Camera Recording
      │   └── Teleprompter / Camera Preview
      └── Saved Library
          ├── Video Recordings
          ├── Voice Recordings
          └── Clean Audio
```

इस structure को बनाए रखना है। UI redesign में screen names/routes या recording/reading services को बिना कारण फिर से नहीं बनाना है।

### मौजूदा source files — जिम्मेदारी

| Project path | UI की जिम्मेदारी | इस redesign में काम |
|---|---|---|
| `lib/ui/screens/home_screen.dart` | Home और तीन मुख्य navigation cards | Home hierarchy और card consistency |
| `lib/ui/screens/reading_modes_screen.dart` | Simple / Voice mode चुनना | दो स्पष्ट mode cards |
| `lib/ui/screens/simple_reading_screen.dart` | Auto-scroll reading और optional local voice recording | Common Script Loader और compact reading controls |
| `lib/ui/screens/voice_reading_screen.dart` | Voice Matching | Common Script Loader और mode-specific controls |
| `lib/ui/screens/teleprompter_camera_screen.dart` | Camera preview, script overlay और video recording | मुख्य camera layout, side panels और quick camera controls |
| `lib/ui/screens/saved_recordings_screen.dart` | Videos, Voice Recordings और Clean Audio | साफ recording cards और playback actions |
| `lib/ui/widgets/session_control_bar.dart` | Reading / recording के मुख्य actions | Duplicate और कम उपयोग वाले buttons हटाकर action hierarchy |
| `lib/ui/widgets/quick_reader_controls_sheet.dart` | तेज़ी से बदलने वाली reading settings | इसे Reading Quick Controls की जगह रखना |
| `lib/ui/widgets/settings_filter_sheet.dart` | Reading और Camera की advanced settings | Advanced sections में साफ grouping |
| `lib/ui/widgets/scrolling_script_view.dart` | Script rendering और focus/highlight | Font clarity और focus readability |
| `lib/ui/widgets/camera_background_view.dart` | Camera preview और visual filter | Preview के ऊपर readable overlays |
| `lib/ui/widgets/script_format_dialog.dart` | Script formatting | इसे loader के secondary action में रखना |

### मौजूदा architecture की सीमा

Business logic पहले से `lib/controllers`, `lib/models` और `lib/services` में अलग है। UI redesign में camera capture, speech recognition, script matching, file storage या export logic को screen widget में न ले जाएँ। UI केवल existing controller/service के actions को call करे।

## 3. Feature priority — कहाँ क्या दिखेगा

### P0 — हमेशा तुरंत मिलने वाले controls

ये मुख्य task के लिए जरूरी हैं। इन्हें deep Settings में नहीं छिपाना है।

| Feature | कहाँ दिखेगा |
|---|---|
| Script लिखना / पेस्ट करना | Script Loader arrow खोलने पर |
| Clipboard Paste | Script Loader के सबसे पहले action में |
| Supported text file खोलना | Paste के साथ उसी panel में |
| Load on Screen | Script Loader का स्पष्ट primary action |
| Auto-scroll Play / Pause | Simple Reading के bottom control area में |
| Voice Matching Start / Pause | Voice Reading में primary action |
| Video Record / Stop | Camera screen में सबसे प्रमुख button |
| Recording Pause / Resume | केवल active recording के दौरान |
| Recording timer / लाल recording status | Recording के दौरान लगातार दिखे |
| Front / Rear camera switch | Camera preview के पास direct icon |
| Rear torch | केवल rear camera और supported device पर |
| Current zoom value | Camera preview पर छोटा `1.0×` जैसे control |
| Script text / focus highlight | Reading preview के भीतर, स्पष्ट contrast के साथ |

P0 का मतलब यह नहीं कि हर control बड़ा button बने। Main action बड़ा हो; बाकी controls छोटे लेकिन 48dp के usable touch target वाले icons/chips हों।

### P1 — Quick Controls: एक टैप में बदलने योग्य

इनका इस्तेमाल सामान्यतः बार-बार होगा। इन्हें camera preview या reading screen के पास Quick panel / side panel से खोलें।

| Feature | Quick UI |
|---|---|
| Video frame / aspect ratio | `Original`, `16:9`, `9:16`, `1:1` की compact chip row |
| Fit / Fill | Frame ratio के साथ छोटा toggle |
| Zoom | वर्तमान magnification दिखाने वाला `1.0×` chip; tap पर circular scrub / compact slider |
| Exposure compensation | Sun/Exposure icon; tap पर छोटा EV slider |
| Camera effects | Horizontal, scrollable chips: None, Vivid, Warm, Cool, Mono |
| Script font size | छोटा slider या `A− / A+` quick controls |
| Reading speed | Auto-scroll mode में visible slider |
| Focus words / highlight | Focus Line mode में ही दिखें |
| Highlight position | Top / Center / Bottom या compact position control |
| Focus lines | 1 / 2 / 3 line chips |
| Presenter profile | Quick preset selector: Standard, YouTube Long, Reels/Shorts, Vlog, Video Podcast |
| Focus point | Preview पर tap करके focus / exposure metering |

**Zoom नियम:** Minimum और maximum zoom active camera/lens से पढ़ें। 20x को hard-code या हर फोन पर promise न करें। जिस device में 20x उपलब्ध हो, वहीं तक जाने दें; अन्य फोन पर वास्तविक supported range दिखाएँ। Center tap / double-tap से 1.0x reset उपलब्ध रखें। Slider को circular scrub design में बदलने पर भी screen-reader और सामान्य slider semantics बनाए रखें।

**Frame नियम:** Camera sensor preview का आकार और final exported video का aspect ratio अलग चीजें हैं। Control का नाम `Video Frame` या `Output Frame` रखें, केवल `Camera Size` नहीं। User को साफ बताएं कि aspect ratio final saved video पर लागू होता है; यह live camera sensor को जबरन stretch नहीं करता।

### P2 — ऊपर के Settings icon में Advanced settings

ये कभी-कभार बदलती हैं या technical configuration हैं। इन्हें main preview पर स्थायी जगह न दें।

**Reading**
- Font weight: Light / Normal / Medium / Bold
- Line spacing
- Default Auto-scroll preference
- Default Focus Line preference और saved focus behavior
- Advanced timing / pre-roll / post-roll settings, जहाँ संबंधित mode में लागू हों

**Camera output**
- Video quality: 480p / 720p / 1080p / 4K / Maximum available
- Frame rate: Auto और केवल device द्वारा advertised FPS
- Video stabilization: केवल active camera द्वारा supported modes
- Maximum recording duration
- Strict Matched Clips mode और उससे जुड़ी explanatory details
- Keep original full recording
- Device-dependent Dual Camera layout: Split / PiP; PiP size और position

**Voice / recognition**
- Automatic script-language detection की जानकारी
- Allow network speech recognition — default OFF, स्पष्ट privacy explanation के साथ; यह switch केवल Voice Matching context में दिखाई दे
- Speech-service / offline language-pack troubleshooting

**App / privacy**
- UMP privacy options / consent entry केवल तब जब provider इसे required बताए
- App की privacy और technical information

Settings screen को एक लंबी असंगठित list न बनाएँ। Sections को expandable headings दें और हर section में संबंधित controls ही रखें।

### P3 — केवल जरूरत पड़ने पर

- Permission recovery: Camera / Microphone की permission block होने पर contextual message और Open App Settings action।
- Loading, export, storage या playback failures पर Retry / recovery।
- Device capability warning: unsupported camera mode को silently selectable न रखें।
- Photo capture: वर्तमान active branch के camera source में `ImageCapture` या `takePicture` implementation नहीं मिला। अभी Photo/Video toggle को functional control की तरह न दिखाएँ। Photo capture अलग से implement और verify होने के बाद ही ऐसा switch जोड़ा जाए।

## 4. Camera Screen — प्रस्तावित layout

Camera preview सबसे बड़ा क्षेत्र रहेगा। Text और controls preview को ढकें नहीं; जरूरी जगह पर हल्का translucent dark backing रखें ताकि सफेद text हर background पर पढ़ा जा सके।

### A. Top row

- Left: Back / screen navigation.
- Center/left: recording status और elapsed time; recording शुरू होते ही लाल dot और MM:SS।
- Right: Flash (केवल rear lens और supported device), Camera switch, Settings icon।
- Share Script को AppBar से हटाकर Script Loader के expanded panel में रखें।
- Dual Camera को हमेशा top row में जगह न दें। केवल device capability उपलब्ध होने पर Camera Quick panel / mode selector में रखें।

### B. Preview के किनारे

- **बायाँ arrow:** Effects panel खोले — filters की horizontal chip row और आवश्यकता पड़ने पर exposure control।
- **दायाँ arrow:** Reading / Teleprompter Quick panel खोले — text size, focus line, speed और script display controls।
- एक समय में एक edge panel खुले। दूसरा panel खोलने पर पहला बंद हो।
- दोनों arrows छोटे, transparent handles हों। इनका anchor position स्थिर रहे।
- Panel खुलने पर हल्का slide/fade animation हो; भारी blur या opaque full-screen card न बने।
- बाहर tap या उसी arrow पर tap करने से panel बंद हो।

### C. Script preview और Script Loader

Script preview को camera preview पर साफ पढ़ा जा सके। केवल active focus line को highlight करें; बाकी script की contrast इतनी कम न हो कि पढ़ना कठिन हो।

Script Loader का shared व्यवहार:

**Collapsed state**
- केवल एक छोटा transparent chevron/arrow दिखे।
- Editor, buttons, background card, border और खाली placeholder layout से हट जाएँ।
- कोई बड़ा blank box या छिपा हुआ card height न छोड़े।
- Arrow का touch target कम-से-कम 48dp रहे; tooltip/semantic label `Open Script Loader` हो।

**Expanded state**
- वही arrow उसी anchor पर रहे और ऊपर/नीचे की दिशा से expanded/collapsed state स्पष्ट करे।
- हल्का translucent dark surface और borderless editor।
- पहले row में: `Paste`, `Open text file`, `Load on Screen`।
- secondary actions में: Save Script, Format for Speaking, Clear Script और Share Script।
- `Load on Screen` सफल होने पर panel अपने-आप collapse हो।
- अगर text empty / invalid हो तो panel बंद न करें; error उसी panel में स्पष्ट दिखाएँ।
- Recording या Voice Matching active होने पर script बदलने वाले actions disable हों और कारण बताया जाए।
- Keyboard खुलने पर Load/Paste actions keyboard के पीछे न दबें।

यही Script Loader pattern Camera, Simple Reading और Voice Reading — तीनों screens में साझा होना चाहिए। अभी camera में collapsible loader है, जबकि Simple/Voice screens के editor अलग तरीके से दिखते हैं; इस inconsistency को हटाना है।

### D. Camera quick controls

- Zoom chip हमेशा पहचान में आए; tap पर compact circular scrub खुले।
- Exposure slider केवल उसके icon/control को खोलने पर दिखे।
- Filter chips horizontal scroll हों; हर filter का छोटा नाम और selected state दिखे।
- Video Frame chip से Original / 16:9 / 9:16 / 1:1 चुन सकें।
- Fit / Fill उसी frame panel में रहे।
- Control capability unavailable होने पर छिपे या disabled reason दिखाए; गलत maximum values न दिखाए।
- Encoding configuration बदलने वाले controls recording के दौरान disabled हों। User की active recording को setting बदलने के नाम पर अपने-आप stop न करें।

### E. Bottom action area

मुख्य action का क्रम:

1. **Record / Stop** — सबसे स्पष्ट और बड़ा।
2. **Pause / Resume** — केवल जब मौजूदा recording mode इसका समर्थन करे और recording active हो।
3. **Quick Controls** — compact tune/sliders icon।
4. **Saved Recordings** — छोटा library icon।

Timing Scroll और Voice Matching actions केवल संबंधित mode में दिखें। Script file picker Script Loader के अंदर रहे, ताकि एक ही काम के लिए bottom bar और editor में दो अलग buttons न हों। Settings का duplicate button bottom bar से हटे; main Settings icon एक ही जगह रहे।

## 5. Reading Screens — एक जैसा अनुभव

### Reading Workspace

- Simple Reading और Voice Reading के लिए दो स्पष्ट navigation cards।
- Card में एक साफ title, एक short description और एक arrow/CTA।
- तीन से अधिक छोटे benefit points न जोड़ें; card को paragraph से न भरें।
- User को पहले mode का अंतर समझ आए: Simple = speed-based Auto-scroll; Voice = speech-confirmed Voice Matching।

### Simple Reading

- ऊपर छोटा screen title और एक Quick Controls entry point।
- Common collapsed Script Loader।
- बीच में बड़ा reading preview; font, spacing और highlight स्पष्ट रहें।
- Bottom पर Auto-scroll Play/Pause प्राथमिक; Record Voice secondary।
- Optional local Voice Recording को Voice Matching के नाम से न दिखाएँ; दोनों अलग features हैं।
- Record Voice active हो तो red status + elapsed duration और स्पष्ट Stop action दिखे।

### Voice Reading

- वही Script Loader और reading preview layout जो Simple Reading में है।
- Primary action: Start Voice Matching / Pause Voice Matching।
- Microphone / matching status और recognition error को छोटे status area में दिखाएँ।
- Voice-only settings तभी दिखें जब Voice Matching mode active हो।
- Script खाली होने पर microphone permission न माँगें; पहले script load करने का निर्देश दें।
- Permanent permission denial पर Open App Settings recovery रखें।

## 6. Home और Saved Library cards

### Home

वर्तमान तीन मुख्य navigation destinations बनाए रखें:

1. Reading Workspace
2. Camera Recording
3. Saved Library

तीनों cards की height, corner radius, padding, icon size और title style एक समान हों। Card में:
- Leading icon
- 18–20sp title
- 14–16sp description, जरूरत पर wrap
- Trailing arrow
- पूरी card tappable

Home navigation cards को Script Loader वाले “केवल arrow” collapse behavior में न बदलें। Navigation card का काम feature ढूँढने देना है; collapse pattern केवल expandable panels/action groups पर लागू होगा।

Saved Recordings का AppBar shortcut रह सकता है, लेकिन Home card और icon का action एक ही destination पर जाए।

### Saved Library

तीन content groups स्पष्ट रूप से अलग रहें:
- Video Recordings
- Voice Recordings
- Clean Audio

हर row/card में filename, duration/date/size (जहाँ उपलब्ध), और primary Play action दिखे। Share और Delete secondary overflow/icons हों। Delete से पहले confirmation रहे। Empty state, loading state और error+Retry state अलग दिखें।

## 7. सभी cards, fonts और touch controls के साझा नियम

- Screen side padding: सामान्यतः 16dp; cards के बीच 12–16dp।
- Card corner radius: 14–18dp; एक ही design token से नियंत्रित करें।
- Card title: 18–20sp, semibold/bold।
- Body/description: 14–16sp; helper text सामान्यतः 12–13sp से छोटा न हो।
- Script text: user adjustable range 16–42sp; default reading position पर स्पष्ट दिखे।
- सभी महत्वपूर्ण text dynamic system font scaling का सम्मान करें।
- Hindi और English दोनों में text wrap हो; fixed-height card या hard-coded single-line truncation से जरूरी जानकारी न काटें।
- Icon-only control का tooltip और semantic label हो।
- Touch target कम-से-कम 48×48dp रहे, चाहे icon छोटा हो।
- Camera preview पर text के पीछे पर्याप्त translucent contrast हो; preview की detail पूरी तरह ढकने वाले बड़े opaque cards न हों।
- कोई control केवल रंग से selected / recording state न बताए; icon, text या shape भी बदले।
- एक screen पर एक ही action की duplicate entry न रखें।
- App language के अनुसार labels consistently दिखें; Hindi/English strings अनावश्यक रूप से mix न हों।

## 8. Shared arrow / expandable panel behavior

एक common interaction standard लागू होगा:

1. Chevron/arrow हर expandable panel का स्थायी handle है।
2. Closed state में panel का content पूरी तरह layout से हटे; केवल handle बचे।
3. Open state में content उसी anchor से smoothly खुले।
4. Open और close दोनों में वही handle मौजूद रहे।
5. Arrow direction और semantic label state के अनुसार बदले।
6. सभी expandable panels का hit target, animation duration, padding और transparency समान हों।
7. एक ही screen पर कई panels हों तो एक समय में एक ही expanded रहे, जब तक उनके स्वतंत्र रहना जरूरी न हो।
8. Navigation cards इस नियम के अंतर्गत नहीं आते।

लक्ष्य: user को पता रहे कि panel कहाँ से खुलेगा, और बंद होने पर स्क्रीन खाली/साफ हो जाए — कोई खाली box न बचे।

## 9. Project tree में प्रस्तावित UI components

ये **प्रस्तावित नए files** हैं; अभी repository में मौजूद होने का दावा नहीं है। Implementation के समय पहले existing widgets reuse/extend करें, duplicate widget न बनाएँ।

```text
voice_reader_camera/lib/ui/
├── screens/
│   ├── home_screen.dart
│   ├── reading_modes_screen.dart
│   ├── simple_reading_screen.dart
│   ├── voice_reading_screen.dart
│   ├── teleprompter_camera_screen.dart
│   └── saved_recordings_screen.dart
├── widgets/
│   ├── expandable_script_panel.dart       # Proposed: तीनों reading routes का shared loader
│   ├── expandable_edge_panel.dart         # Proposed: left/right chevron + slide panel
│   ├── quick_camera_controls.dart         # Proposed: zoom, exposure, frame, fit/fill
│   ├── camera_filter_strip.dart           # Proposed: horizontal filter chips
│   ├── feature_navigation_card.dart       # Proposed: Home/mode cards की common style
│   ├── recording_status_pill.dart         # Proposed: red dot + elapsed time
│   ├── session_control_bar.dart           # Existing: main actions, simplified
│   ├── quick_reader_controls_sheet.dart   # Existing: reading Quick Controls
│   ├── settings_filter_sheet.dart         # Existing: Advanced settings, regrouped
│   └── scrolling_script_view.dart         # Existing: script preview
└── theme/
    └── app_design_tokens.dart             # Proposed: spacing, typography, radius, colors
```

यदि shared widgets के लिए नया file जरूरी न हो, तो existing widget को extend करें। एक ही script loader के लिए तीन अलग implementations न रखें। Camera / Reading services और models को इस UI folder में न ले जाएँ।

## 10. Current code observations — redesign के लिए जरूरी

यह table inspected source पर आधारित है, final visual QA का दावा नहीं है।

| निरीक्षण | वर्तमान स्थिति | Design निर्णय |
|---|---|---|
| Home | तीन मुख्य cards मौजूद | Structure रखें, card design साझा करें |
| Reading Modes | दो mode cards मौजूद | स्पष्ट Simple बनाम Voice description रखें |
| Camera Script Loader | Collapsible arrow मौजूद; default collapsed; Paste, Open text file, Load, Save, Format, Clear actions | इसे shared component बनाकर Simple/Voice में भी उपयोग करें |
| Zoom / Exposure | Camera preview के नीचे sliders मौजूद | हमेशा खुले sliders की जगह compact chips + on-demand scrub |
| Camera aspect ratio / Fit-Fill | Advanced Settings में मौजूद | Camera Quick panel में एक टैप की पहुँच |
| Filters | Presets मौजूद, selection Advanced Settings में | Preview edge से horizontal filter strip |
| Top Camera AppBar | Dual Camera, Flash, lens switch, Share Script, Settings actions | केवल camera essentials; Share Script loader में; Dual Camera conditional Quick panel में |
| Session Control Bar | File, timing, listen, pause, record, recordings, Quick, Settings actions | Duplicate file/settings actions हटाकर mode-specific actions |
| Reading Quick Controls | Profile, progression, text size, speed, focus controls और voice-only settings मौजूद | P1 controls यहीं रहें; mode-specific visibility बनाए रखें |
| Advanced Settings | Font, voice, quality, FPS, stabilization, output frame, duration, PiP और recording options एक sheet में हैं | स्पष्ट expandable sections और P2 grouping |
| Simple / Voice Script Editor | Camera loader जैसा shared collapse pattern नहीं | Common Script Loader लगाएँ |
| Photo capture | Camera source search में ImageCapture/takePicture नहीं मिला | Photo toggle अभी न दिखाएँ; feature implementation अलग decision है |
| Dual Camera | Capability checks और native service code मौजूद; कुछ settings copy अभी “under development” कहती है | UI label से पहले service status और device QA reconcile करें |

**विशेष inconsistency जाँच:** `CAMERA_FEATURES.md` native Dual Camera composition pipeline को implemented बताता है, जबकि `settings_filter_sheet.dart` में explanatory copy इसे अभी under development कहती है। UI में इसे fully ready घोषित करने से पहले code path और physical-device test को reconcile करें।

## 11. Branch comparison और merge rules

यह blueprint UI के लिए common source of truth होगा। दूसरी branches को इस file के आधार पर compare करना है, न कि केवल यह देखकर कि उनमें screen दिखने में नई लगती है।

हर branch पर इन paths की file-level तुलना करें:
- `home_screen.dart`
- `reading_modes_screen.dart`
- `simple_reading_screen.dart`
- `voice_reading_screen.dart`
- `teleprompter_camera_screen.dart`
- `saved_recordings_screen.dart`
- `session_control_bar.dart`
- `quick_reader_controls_sheet.dart`
- `settings_filter_sheet.dart`
- `scrolling_script_view.dart`

हर change को इनमें से एक दर्जा दें: **KEEP**, **ADOPT**, **DUPLICATE**, **CONFLICT**, **NOT IMPLEMENTED**, या **DEVICE-DEPENDENT**।

Merge sequence:
1. पहले सभी branch versions का file-level inventory लें।
2. Newer commit को अपने-आप बेहतर न मानें; feature completeness, tests और service compatibility भी compare करें।
3. Duplicate UI को merge करने के बजाय एक shared component रखें।
4. पहले इस branch में चुने गए UI architecture के अनुसार एक feature group integrate करें।
5. उसके बाद Flutter analyze, widget tests, release APK और device QA जाँचें।
6. एक समय में एक branch merge करें; failing/unverified branch को ready न मानें।
7. `main` तब तक untouched रहे जब तक user अलग से merge approval न दे।

## 12. Implementation phases

**Phase 0 — UI blueprint approval**
- इस file की priority, navigation और arrow behavior को design baseline मानना।
- Existing behavior और feature status को verify करना।

**Phase 1 — Common design foundation**
- Shared typography/spacing/card tokens।
- Common expandable Script Loader।
- Common arrow/edge panel behavior।
- Existing navigation cards की common styling।

**Phase 2 — Camera priority layout**
- AppBar और SessionControlBar से duplicate/low-priority actions हटाना।
- Camera Quick panel: Zoom, Exposure, Output Frame, Fit/Fill।
- Left Effects strip और right Reading controls panel।
- Recording status और primary Record/Pause/Stop hierarchy।

**Phase 3 — Reading screens**
- Simple और Voice Reading में common Script Loader।
- Simple Auto-scroll और local Record Voice hierarchy।
- Voice Matching primary action और voice-specific controls।
- Mode-specific visibility tests।

**Phase 4 — Library और consistency**
- Saved Library sections और row hierarchy।
- Loading, empty, error, retry, delete confirmation।
- Font scaling, Hindi/English long-text layout और accessibility tests।

**Phase 5 — Cross-branch integration**
- Branch comparison table पूरा करना।
- Feature-by-feature integration और sequential merges।
- हर integration के बाद CI और regression tests।

## 13. Acceptance checklist

UI को complete तभी माना जाए जब:

- [ ] Home में तीन मुख्य destinations साफ और समान cards में मिलें।
- [ ] Simple और Voice Reading के बीच अंतर बिना लंबा पढ़े समझ आए।
- [ ] तीनों reading routes में Script Loader का arrow/expand/collapse behavior समान हो।
- [ ] Closed Script Loader में केवल arrow रहे; कोई empty box/blank height न रहे।
- [ ] Paste, Open text file और Load on Screen actions सीधे मिलें।
- [ ] Camera AppBar और bottom control bar में duplicate actions न हों।
- [ ] Record / Pause / Stop और recording timer स्पष्ट हों।
- [ ] Zoom actual device range से नियंत्रित हो; 20x hard-code न हो।
- [ ] Output frame ratio और Fit/Fill एक टैप में मिलें और उनका असर स्पष्ट बताया जाए।
- [ ] Filter strip horizontal scroll करे और selected filter दिखाए।
- [ ] Reading speed, font size, focus words, focus position और 1–3 lines Quick Controls में मिलें।
- [ ] Rare technical settings ऊपर के Settings icon में grouped हों।
- [ ] Hindi और English के लंबे शब्द/text काटे न जाएँ; system font scaling पर layout न टूटे।
- [ ] सभी icon-only actions के semantic labels और बड़े touch targets हों।
- [ ] Loading/error/empty/permission-recovery states स्पष्ट हों।
- [ ] Recording के दौरान unsafe configuration changes disable हों और कोई session अनजाने में interrupt न हो।
- [ ] Widget tests, CI, release APK और physical-device checks अलग-अलग दर्ज हों।
- [ ] Main branch merge से पहले हर candidate branch की file-level comparison complete हो।

---

**आखिरी नियम:** पहले UI hierarchy और reusable interactions को स्थिर करें। इसके बाद ही अलग-अलग branches के UI changes अपनाएँ। एक ही काम के कई buttons, तीन अलग script loaders या हर feature को main screen पर रखने से बचें।

## 15. Response-image comparison and current Home baseline — 2026-12-16

- The images embedded in the 2026-12-16 ChatGPT response are external web examples (third-party teleprompter/communication UI and generic camera/phone references), not uploaded Script Reading assets. Do not copy them into the approved gallery or treat them as the app's target design.
- Approved app references remain the 9 files listed in Section 14 on `docs/ui-reference-gallery-2026-12-10`. The two deleted overview images were separate superseded repository files; they were not the external images embedded in that response.
- Current Integration source has 4 Home cards: Simple Reading, Camera Reading, Audio Only, Final Library; bottom tabs are Home, Script Book, Info. Script Book stores scripts; Final Library opens saved media, so these are different responsibilities.
- Script Book Play flow is intentional: `_playSavedScript()` loads the saved text into `ReaderSessionController.shared`, then opens `ReadingModesScreen`; the user chooses **Simple Reading** (`SimpleReadingScreen`) or **Create Video** (`TeleprompterCameraScreen`). This preserves both ways to use the same saved script. `ReadingModesScreen` is therefore not duplicate camera code.
- Home card routing is not fully consistent: Simple Reading also opens `ReadingModesScreen`, while Camera Reading opens `TeleprompterCameraScreen` directly. Keep the Script Book chooser; decide separately whether the Home Simple Reading card should go directly to Simple Reading or keep the chooser. Do not remove the chooser without product approval.
- `home_screen_test.dart` verifies the four cards and bottom navigation. Older Blueprint text describing three Home cards is stale; this section records the current source baseline. No app source change or image deletion was made.
- Additional stale finding corrected for this branch: photo capture is present in source. `CameraRecorderService.takePhoto()` calls the initialized camera controller's `takePicture()`, then `RecordingFileStore.persistPhoto()`. Keep the UI control, but label it source-present/device-unverified until handset capture and saved-file playback are tested.
