# ArtCraft Android — App Catalog / دليل التطبيقات

**[English](#english) · [العربية](#العربية)**

---

## English

**ArtCraft Launcher + 47 apps** (`1` Launcher + `17` Official / Core + `23` Community built in-tree + `7` External community pre-built APKs)  
**Last updated:** `2026-12-19 ~20:13 +03:00`  
**Source of truth:** `launcher/apps/artcraft-launcher-android/app-catalog.json` & `about.json`

> **Note:**  
> The 15 Storytold core apps without individual `about.json` blurbs (as well as `Coiman IDE Tablet`, `Coiman IDE Mobile`, and `RSCode`) use their standard desktop equivalents and shared suite-wide Rust/Android advantages (`arm64-v8a`, API 31+, 120Hz tablet display, Vulkan/GLES 3.2, SAF file access, touch/stylus/keyboard/mouse support, and local-first offline workflows).

### Launcher

| App | Replaces | Description | Extra / Standout Features |
| --- | --- | --- | --- |
| **ArtCraft Launcher** | Adobe Creative Cloud | Central Android dashboard to install, launch, and update ArtCraft apps. | Built-in self-updater (`Settings → Updates → Check for Launcher Update`), Obtainium config support, changelog notifications, persistent release signing, and full 47-app catalog. |

### Official / Core Suite (17)

| App | Replaces | Description | Extra / Standout Features |
| --- | --- | --- | --- |
| **PhotoCraft** | Adobe Photoshop | Image editing and retouching. | Pure-Rust GPU canvas, desktop UI preserved on Android, SAF document open/save, stylus pressure/hover, and offline local editing. |
| **VectorCraft** | Adobe Illustrator | Vector illustration and path design. | Crisp high-DPI vector rendering, desktop tools & shortcuts, SAF import/export, stylus precision, and offline workflows. |
| **FilmCraft** | Adobe Premiere Pro | Video editing, color grading, and sound. | Tiered `AMediaCodec` hardware decode/encode + pure-Rust codec fallback, `craft::host::Files` SAF media picker, 120Hz timeline, and local storage access. |
| **LightCraft** | Adobe Lightroom | Photo library management and RAW development. | Non-destructive RAW pipeline in Rust, GPU-accelerated preview rendering, SAF import/export, and tablet high-DPI scaling. |
| **PdfCraft** | Adobe Acrobat | Reading, organizing, annotating, and protecting PDFs. | Native Rust PDF engine, fast local rendering, SAF open/save, and bundled OCR model support. |
| **EffectCraft** | Adobe After Effects | Image effects, filters, and motion graphics. | `AMediaCodec` H.264 hardware support, GPU compositing, custom font import, and desktop-grade timeline on Android. |
| **DesignCraft** | Adobe InDesign | Graphic design, page layout, and editorial publishing. | Multi-page layout tools, system/user font loading, SAF workflows, and desktop keyboard/mouse parity. |
| **FigCraft** | Figma | Diagramming, whiteboarding, and UI prototyping. | Fast Rust/GPU canvas, collaborative-style UI tools running locally, touch/mouse/stylus support. |
| **WordCraft** | Microsoft Word | Writing, typography, and word processing. | Local-first documents, Android IME soft-keyboard integration, system font discovery, and Android print support. |
| **SoundCraft** | Adobe Audition | Multi-track audio recording, editing, and mixing. | Low-latency Android `AAudio` (`cpal`) backend with `RECORD_AUDIO` permission and pure-Rust DSP. |
| **DeckCraft** | Microsoft PowerPoint | Presentations, slide decks, and speaker notes. | Desktop slide design tools on Android, custom/system font loading, and SAF document handling. |
| **CadCraft** | AutoCAD | 2D and 3D CAD drawings. | GPU-accelerated drafting viewport, full keyboard/mouse precision, and SAF file open/save. |
| **GridCraft** | Microsoft Excel | Spreadsheets, formulas, and data analysis. | Fast Rust calculation engine, keyboard navigation, SAF open/save, and Android print integration. |
| **MaterialCraft** | Adobe Substance 3D Designer | Procedural 3D materials and PBR textures. | Node-based material authoring with GPU previews and Android SAF export. |
| **TextureCraft** | Adobe Substance 3D Painter | 3D texture painting and surface sculpting. | Real-time 3D viewport on Vulkan/GLES 3.2, pressure-sensitive stylus painting, and SAF import/export. |
| **AniCraft** | Adobe Animate | 2D vector animation studio, rebuilt in Rust. | Classic & shape tweens with 8 easing presets, layers/folders/masks, symbols & scenes, opens `.fla`/`.xfl`/SVG, exports PNG/GIF/SVG/Lottie/WebM/MP4; agent-native (`CLI` & `MCP`). |
| **NoteCraft** | Microsoft OneNote | Clean-room notebooks and notes on local files. | Local-first file storage with your own sync workflow and full desktop editing capabilities. |

### Community Apps — Built In-Tree (23)

| App | Replaces | Description | Extra / Standout Features |
| --- | --- | --- | --- |
| **SubCraft** | Substance Painter | 3D texture painting directly on models with layered PBR materials. | 32 blend modes, generators & smart materials, 9 GPU mesh map bakes, opens `.spp`/OBJ/glTF/GLB/FBX/USD/Alembic/PLY/STL, presets for Unreal/Unity/Godot 4. |
| **SolidCraft** | SolidWorks / Fusion 360 | Parametric 3D CAD with editable sketches and solids. | Constraint-based sketching, feature history, STEP/STL/3MF/DXF/OBJ workflows, and embedded scripting (`rquickjs`). |
| **BIMCraft** | Autodesk Revit | Open-source, clean-room Building Information Modeling. | Revit-inspired architectural modeling workflow, local-first projects, and desktop UI on Android. |
| **CapsuleCraft** | Email-based PKM / Notes | Knowledge base stored as plain `.eml` files. | Every note is a portable `.eml` archive file — zero lock-in, works offline with SAF folder access. |
| **DiagramCraft** | Microsoft Visio | Visio-style technical diagrams and stencils, rebuilt in Rust. | Technical diagramming stencils, flowchart connectors, and high-DPI rendering on Android tablets. |
| **EarthCraft** | Google Earth | Interactive 3D globe explorer. | Smooth GPU 3D globe navigation with touch/pinch gestures and desktop controls. |
| **HumanMotionCraft** | Mixamo / Cascadeur | Humanoid posing and keyframe animation for games and film. | Skeletal kinematics, keyframe timeline, and animation export workflows. |
| **MapCraft** | Valve Hammer / TrenchBroom | Brush-based 3D level editor. | Geometric environment design inspired by classic brush-based game level editors. |
| **PaintCraft** | Clip Studio / Krita / Photoshop | Painting, raster sketching, and image editing. | Familiar drawing workspace with stylus pressure/hover and multi-touch navigation. |
| **PicassoSuite** | DaVinci Resolve | Cross-platform video editor in the shape of DaVinci Resolve. | Resolve-style page workflow with `AMediaCodec` hardware-accelerated video decoding. |
| **ProWave** | Apple Logic Pro | Digital audio workstation (DAW) and music production. | Logic Pro-inspired arrangement, synthesizers, and multi-track mixing on Android. |
| **RustGIS** | QGIS / ArcGIS | Fast, free GIS for mapping, analyzing, and sharing geospatial data. | Geospatial vector/raster mapping and analysis in native Rust *(note: also publishes external release APKs in `app-catalog.json`)*. |
| **TraceDraw** | CorelDRAW / Inkscape | Vector illustration, page layout, and print design. | Bezier tracing, vector illustration, and print-ready layout tools. |
| **Transit** | Ableton / Reaper / DAWs | Digital audio workstation for sequencing and arrangement. | Focused sequencing workflow designed for low-latency audio monitoring. |
| **Coiman IDE Tablet** | VS Code / Desktop IDEs | Code editor with LSP language servers, Git, and Termux bridge (tablet UI). | Full multi-pane desktop layout tailored for wide tablet displays with external keyboards. |
| **Coiman IDE Mobile** | Mobile Code Editors | Code editor with LSP language servers, Git, and Termux bridge (phone UI). | Compact mobile layout with the same LSP, Git, and Termux capabilities as Tablet edition. |
| **RSCode** | Visual Studio Code | VS Code rebuilt in pure Rust (`gpui`). | High-speed GPU-rendered editor with integrated Termux terminal shim and desktop extensions model. |
| **PCBCraft** | KiCad / Altium | Modern printed circuit board design and layout, local-first. | Schematic & PCB layout tools running locally in Rust on Android. |
| **FieldCraft** | ANSYS / COMSOL | Finite element analysis (FEA) and physics simulation. | On-device physics simulation supporting `.fieldcraft`, `.solidcraft`, `.3mf`, and `.msh`. |
| **PaperCraft** | Figma / Sketch / Penpot | Local design canvas built in Rust and `egui`. | Lightweight offline canvas for rapid UI and graphic ideation. |
| **Ferrite** | Typora / Notepad++ | Fast, lightweight text editor for Markdown and JSON. | Instant startup, syntax awareness, and low memory footprint. |
| **PixelCraft** | Aseprite | Fast, native pixel art editor and animator. | Frame-by-frame pixel animation, sprite workflows, and responsive touch/stylus controls. |
| **ClothCraft** | Marvelous Designer / CLO | Native garment editor and CPU FEM drape simulation. | Pattern authoring and physics-based 3D cloth draping locally on device. |

### External Community Apps — Pre-built APKs (7)

> Fetched directly from their authors' own GitHub Releases as configured in `app-catalog.json`.

| App | Replaces | Description | Extra / Standout Features |
| --- | --- | --- | --- |
| **Keydeck** | Apple Keynote | Open and edit Keynote and PowerPoint presentations. | Native `.key`/`.pptx` presentation support via `app.bramble.keydeck`. |
| **Values** | Apple Numbers | Open and edit Numbers and Excel spreadsheets. | Native `.numbers`/`.xlsx` spreadsheet support via `app.bramble.values`. |
| **Letters** | Apple Pages | Word processing and page layout for Pages documents. | Native `.pages` document editing via `app.bramble.letters`. |
| **ProCraft** | Procreate | Digital painting and illustration for tablets. | Pressure-sensitive brushes, layers, and animation powered by its own Rust engine. |
| **CapCraft** | CapCut | Mobile video editing with filters, effects, transitions, and captions. | Open-source mobile-first CapCut workflow (`bearcraft-studios/capcraft-android`). |
| **Concat** | CapCut / Kdenlive | Free, open-source, local-first video editor. | Scriptable through JSON-RPC automation (`jub0t/Concat`). |
| **ShapeCraft** | Shapr3D | Direct-modeling 3D CAD, local-first. | Opens and edits `STEP`, `IGES`, `STL`, `OBJ`, and `.shapr` files (`jackharvest/shapecraft`). |

---

<div dir="rtl" align="right">

## العربية

**مشغّل ArtCraft + 47 تطبيقًا** (`1` مشغّل + `17` تطبيقًا رسميًا / أساسيًا + `23` تطبيق مجتمع مدمج في البناء + `7` تطبيقات مجتمع خارجية بملفات APK جاهزة)  
**آخر تحديث:** `2026-12-19 ~20:13 +03:00`  
**المصدر الأساسي:** `launcher/apps/artcraft-launcher-android/app-catalog.json` و`about.json`

> **ملاحظة:**  
> التطبيقات الأساسية الـ 15 التي لا تملك نصوصًا فردية في `about.json` (بالإضافة إلى `Coiman IDE Tablet` و`Coiman IDE Mobile` و`RSCode`) تعتمد على بدائلها المكتبية القياسية ومزايا الحزمة المشتركة على Android وRust (`arm64-v8a`، API 31+، شاشات 120Hz، Vulkan/GLES 3.2، الوصول للملفات عبر SAF، دعم اللمس والقلم ولوحة المفاتيح والفأرة، والعمل المحلي دون إنترنت).

### المشغّل

| التطبيق | البديل لـ | الوصف | الميزات الإضافية / الفارقة |
| --- | --- | --- | --- |
| **ArtCraft Launcher** | Creative Cloud | لوحة تحكم مركزية على Android لتثبيت تطبيقات ArtCraft وتشغيلها وتحديثها. | مُحدّث ذاتي مدمج (`Settings → Updates → Check for Launcher Update`)، دعم إعداد Obtainium، إشعارات سجل التغييرات، توقيع إصدار ثابت، ودليل كامل لـ 47 تطبيقًا. |

### الحزمة الرسمية / الأساسية (17)

| التطبيق | البديل لـ | الوصف | الميزات الإضافية / الفارقة |
| --- | --- | --- | --- |
| **PhotoCraft** | Adobe Photoshop | تحرير الصور وتنقيحها. | مساحة عمل GPU مبنية بـ Rust، واجهة سطح المكتب الكاملة على Android، فتح/حفظ عبر SAF، دعم ضغط وحوم القلم، وتحرير محلي دون إنترنت. |
| **VectorCraft** | Adobe Illustrator | الرسم المتجهي وتصميم المسارات. | عرض متجهي حاد بدقة عالية، أدوات واختصارات سطح المكتب، استيراد/تصدير عبر SAF، دقة القلم، وعمل دون إنترنت. |
| **FilmCraft** | Adobe Premiere Pro | تحرير الفيديو وتصحيح الألوان والصوت. | تسريع عتادي عبر `AMediaCodec` مع بديل Rust نقي، منتقي وسائط SAF عبر `craft::host::Files`، خط زمني بسرعة 120Hz، ووصول للتخزين المحلي. |
| **LightCraft** | Adobe Lightroom | إدارة مكتبات الصور وتطوير ملفات RAW. | معالجة RAW غير إتلافية بـ Rust، معاينات مسرّعة بـ GPU، استيراد/تصدير عبر SAF، وملاءمة شاشات الأجهزة اللوحية عالية الكثافة. |
| **PdfCraft** | Adobe Acrobat | قراءة ملفات PDF وتنظيمها والتعليق عليها وحمايتها. | محرك PDF أصلي بـ Rust، عرض محلي سريع، فتح/حفظ عبر SAF، ودعم نماذج OCR المدمجة. |
| **EffectCraft** | Adobe After Effects | المؤثرات البصرية والمرشحات والرسوم المتحركة. | دعم عتادي لـ H.264 عبر `AMediaCodec`، تركيب بـ GPU، استيراد الخطوط المخصصة، وخط زمني بمستوى سطح المكتب على Android. |
| **DesignCraft** | Adobe InDesign | التصميم الجرافيكي وتخطيط الصفحات والنشر. | أدوات تخطيط متعددة الصفحات، تحميل خطوط النظام والمستخدم، عمل عبر SAF، وتكافؤ كامل مع لوحة المفاتيح والفأرة. |
| **FigCraft** | Figma | رسم المخططات والسبورة البيضاء وتصميم نماذج UI. | لوحة Rust/GPU سريعة، أدوات تصميم واجهات تعمل محليًا، ودعم اللمس والفأرة والقلم. |
| **WordCraft** | Microsoft Word | الكتابة والطباعة ومعالجة النصوص. | مستندات محلية أولًا، تكامل لوحة مفاتيح Android الافتراضية IME، اكتشاف خطوط النظام، ودعم الطباعة على Android. |
| **SoundCraft** | Adobe Audition | تسجيل الصوت وتحريره ومزجه متعدد المسارات. | محرك صوت Android `AAudio` (`cpal`) منخفض الكمون مع إذن `RECORD_AUDIO` ومعالجة DSP بـ Rust. |
| **DeckCraft** | Microsoft PowerPoint | العروض التقديمية والشرائح وملاحظات المتحدث. | أدوات تصميم شرائح سطح المكتب على Android، تحميل خطوط النظام والمستخدم، وإدارة المستندات عبر SAF. |
| **CadCraft** | AutoCAD | رسومات CAD ثنائية وثلاثية الأبعاد. | عارض رسم مسرّع بـ GPU، دقة كاملة للوحة المفاتيح والفأرة، وفتح/حفظ الملفات عبر SAF. |
| **GridCraft** | Microsoft Excel | الجداول الحسابية والصيغ وتحليل البيانات. | محرك حسابات سريع بـ Rust، تنقل بلوحة المفاتيح، فتح/حفظ عبر SAF، وتكامل الطباعة على Android. |
| **MaterialCraft** | Adobe Substance 3D Designer | تصميم الخامات ثلاثية الأبعاد الإجرائية ونُقُش PBR. | إنشاء خامات بالعُقد مع معاينات GPU وتصدير عبر SAF على Android. |
| **TextureCraft** | Adobe Substance 3D Painter | رسم نُقُش النماذج ثلاثية الأبعاد ونحت الأسطح. | عارض ثلاثي الأبعاد فوري على Vulkan/GLES 3.2، رسم بالقلم الحساس للضغط، واستيراد/تصدير عبر SAF. |
| **AniCraft** | Adobe Animate | استوديو تحريك متجهي ثنائي الأبعاد مبني بـ Rust. | تحريك كلاسيكي وشكلي مع 8 منحنيات تسارع، طبقات ومجلدات وأقنعة، رموز ومشاهد، فتح `.fla`/`.xfl`/SVG، تصدير PNG/GIF/SVG/Lottie/WebM/MP4، ودعم الوكلاء (`CLI` و`MCP`). |
| **NoteCraft** | Microsoft OneNote | دفاتر ملاحظات وملاحظات على ملفات محلية. | تخزين محلي أولًا مع إمكانية المزامنة الخاصة بك وكامل قدرات التحرير المكتبية. |

### تطبيقات المجتمع — مدمجة في البناء (23)

| التطبيق | البديل لـ | الوصف | الميزات الإضافية / الفارقة |
| --- | --- | --- | --- |
| **SubCraft** | Substance Painter | رسم نُقُش ثلاثية الأبعاد مباشرة على النماذج بخامات PBR متعددة الطبقات. | 32 نمط دمج، مولدات وخامات ذكية، خبز 9 خرائط GPU، فتح `.spp`/OBJ/glTF/GLB/FBX/USD/Alembic/PLY/STL، وإعدادات جاهزة لـ Unreal/Unity/Godot 4. |
| **SolidCraft** | SolidWorks / Fusion 360 | تصميم CAD ثلاثي الأبعاد بارامتري مع رسوم تخطيطية ومجسمات قابلة للتحرير. | رسم تخطيطي بالقيود، سجل ميزات، دعم ملفات STEP/STL/3MF/DXF/OBJ، وبرمجة نصية مدمجة (`rquickjs`). |
| **BIMCraft** | Autodesk Revit | نمذجة معلومات المباني (BIM) مفتوحة المصدر. | سير عمل معماري مستوحى من Revit، مشاريع محلية أولًا، وواجهة سطح المكتب على Android. |
| **CapsuleCraft** | Email-based PKM / Notes | قاعدة معرفية تُحفظ كملفات `.eml` نصية بسيطة. | كل ملاحظة هي ملف `.eml` قابل للنقل — دون احتكار، ويعمل دون إنترنت عبر SAF. |
| **DiagramCraft** | Microsoft Visio | مخططات تقنية وقوالب بأسلوب Visio مبنية بـ Rust. | قوالب مخططات تقنية، موصلات انسيابية، وعرض عالي الدقة على الأجهزة اللوحية. |
| **EarthCraft** | Google Earth | مستكشف كرة أرضية ثلاثية الأبعاد تفاعلي. | تنقل سلس بكرة ثلاثية الأبعاد عبر GPU مع إيماءات اللمس والتكبير وتحكم سطح المكتب. |
| **HumanMotionCraft** | Mixamo / Cascadeur | تحريك ووضعيات الشخصيات البشرية للألعاب والأفلام. | حركة هيكلية، خط زمني للإطارات المفتاحية، وسير عمل لتصدير الرسوم المتحركة. |
| **MapCraft** | Valve Hammer / TrenchBroom | محرر مستويات ثلاثية الأبعاد مبني على الفرش. | تصميم بيئات هندسية مستوحى من محررات المستويات الكلاسيكية المبنية على الفرش. |
| **PaintCraft** | Clip Studio / Krita / Photoshop | الرسم والتخطيط النقطي وتحرير الصور. | بيئة رسم مألوفة مع دعم ضغط وحوم القلم والتنقل متعدد اللمس. |
| **PicassoSuite** | DaVinci Resolve | محرر فيديو متعدد المنصات على غرار DaVinci Resolve. | تنظيم صفحات بأسلوب Resolve مع تسريع عتادي لفك ترميز الفيديو عبر `AMediaCodec`. |
| **ProWave** | Apple Logic Pro | محطة عمل صوتية رقمية (DAW) وإنتاج موسيقي. | ترتيب ومؤثرات ومزج متعدد المسارات مستوحى من Logic Pro على Android. |
| **RustGIS** | QGIS / ArcGIS | نظام معلومات جغرافية GIS سريع ومجاني للخرائط والتحليل. | رسم خرائط وتحليل جغرافي متجهي ونقطي بـ Rust أصلي *(ملاحظة: ينشر أيضًا ملفات APK خارجية في `app-catalog.json`)*. |
| **TraceDraw** | CorelDRAW / Inkscape | الرسم المتجهي وتخطيط الصفحات وتصميم الطباعة. | تتبع منحنيات Bezier، رسم متجهي، وأدوات تخطيط جاهزة للطباعة. |
| **Transit** | Ableton / Reaper / DAWs | محطة عمل صوتية رقمية للتسلسل والترتيب الموسيقي. | سير عمل تسلسلي مخصص للمراقبة الصوتية منخفضة الكمون. |
| **Coiman IDE Tablet** | VS Code / Desktop IDEs | محرر شيفرات مع خوادم LSP وGit وجسر Termux (واجهة الأجهزة اللوحية). | تخطيط سطح مكتب متعدد الأجزاء مخصص للشاشات العريضة ولوحات المفاتيح الخارجية. |
| **Coiman IDE Mobile** | Mobile Code Editors | محرر شيفرات مع خوادم LSP وGit وجسر Termux (واجهة الهواتف). | تخطيط مدمج للهواتف بنفس قدرات LSP وGit وTermux الموجودة في نسخة الأجهزة اللوحية. |
| **RSCode** | Visual Studio Code | إعادة بناء VS Code بـ Rust نقي (`gpui`). | محرر فائق السرعة بعرض GPU مع طرفية Termux مدمجة ونموذج إضافات مكتبي. |
| **PCBCraft** | KiCad / Altium | تصميم وتخطيط لوحات الدوائر المطبوعة PCB محليًا أولًا. | أدوات مخططات وتخطيط PCB تعمل محليًا بـ Rust على Android. |
| **FieldCraft** | ANSYS / COMSOL | تحليل العناصر المحدودة (FEA) ومحاكاة الفيزياء. | محاكاة فيزيائية على الجهاز مع دعم `.fieldcraft` و`.solidcraft` و`.3mf` و`.msh`. |
| **PaperCraft** | Figma / Sketch / Penpot | مساحة تصميم محلية مبنية بـ Rust و`egui`. | مساحة عمل خفيفة دون إنترنت لتصميم الواجهات والأفكار بسرعة. |
| **Ferrite** | Typora / Notepad++ | محرر نصوص سريع وخفيف لملفات Markdown وJSON. | تشغيل فوري، دعم تمييز الصياغة، واستهلاك منخفض للذاكرة. |
| **PixelCraft** | Aseprite | محرر ورسام فنون بكسل وتحريك أصلي سريع. | تحريك بكسل إطارًا بإطار، سير عمل sprites، وتحكم سريع باللمس والقلم. |
| **ClothCraft** | Marvelous Designer / CLO | محرر ملابس أصلي ومحاكاة انسدال القماش (CPU FEM). | تصميم باترونات ومحاكاة انسدال الأقمشة ثلاثي الأبعاد محليًا على الجهاز. |

### تطبيقات مجتمع خارجية — ملفات APK جاهزة (7)

> تُجلب مباشرةً من إصدارات مطوريها على GitHub كما هو مهيأ في `app-catalog.json`.

| التطبيق | البديل لـ | الوصف | الميزات الإضافية / الفارقة |
| --- | --- | --- | --- |
| **Keydeck** | Apple Keynote | فتح وتحرير عروض Keynote وPowerPoint التقديمية. | دعم أصلي لعروض `.key`/`.pptx` عبر `app.bramble.keydeck`. |
| **Values** | Apple Numbers | فتح وتحرير جداول Numbers وExcel الحسابية. | دعم أصلي لجداول `.numbers`/`.xlsx` عبر `app.bramble.values`. |
| **Letters** | Apple Pages | معالجة النصوص وتخطيط الصفحات لمستندات Pages. | تحرير أصلي لمستندات `.pages` عبر `app.bramble.letters`. |
| **ProCraft** | Procreate | الرسم الرقمي والتوضيح للأجهزة اللوحية. | فرش حساسة للضغط وطبقات وتحريك بمحرك Rust خاص. |
| **CapCraft** | CapCut | تحرير فيديو للهواتف مع مرشحات ومؤثرات وانتقالات وترجمات. | سير عمل مفتوح المصدر موجه للهواتف على غرار CapCut (`bearcraft-studios/capcraft-android`). |
| **Concat** | CapCut / Kdenlive | محرر فيديو مجاني ومفتوح المصدر ومحلي أولًا. | قابل للبرمجة والأتمتة عبر JSON-RPC (`jub0t/Concat`). |
| **ShapeCraft** | Shapr3D | تصميم CAD ثلاثي الأبعاد بالنمذجة المباشرة محليًا أولًا. | يفتح ويحرر ملفات `STEP` و`IGES` و`STL` و`OBJ` و`.shapr` (`jackharvest/shapecraft`). |

</div>
