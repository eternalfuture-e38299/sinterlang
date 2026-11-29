// Sinter website dictionaries — 7 languages, no Traditional Chinese.
// The browser language is detected automatically; the user can switch and the
// choice is remembered in localStorage. Missing keys fall back to English.
const LANGS = ['en', 'zh-CN', 'ja', 'ko', 'de', 'fr', 'es'];

// Native names, shown in the language picker exactly as speakers write them.
const LANG_NAMES = {
  en: 'English',
  'zh-CN': '简体中文',
  ja: '日本語',
  ko: '한국어',
  de: 'Deutsch',
  fr: 'Français',
  es: 'Español',
};

const EN = {
  'install.releases': "Prebuilt packages (13 platforms)",
  'docs.release': "Release notes 1.1.0",
  'action.close': "Close",
  'meta.title': "Sinter — a modern language that compiles to plain C",
  'nav.guide': 'Guide', 'nav.playground': 'Playground', 'nav.install': 'Install', 'nav.docs': 'Docs',
  'lang.label': 'Language',
  'theme.palette': 'Theme color', 'theme.seedTitle': 'Theme color',
  'theme.seedHint': 'Material 3 generates the whole palette from one seed. The theme follows your system light/dark setting.',
  'color.blue': 'Blue', 'color.teal': 'Teal', 'color.green': 'Green', 'color.purple': 'Purple',
  'color.pink': 'Pink', 'color.orange': 'Orange', 'color.red': 'Red',
  'hero.tag': 'A modern language that compiles to plain C',
  'hero.desc': 'Static types, classes, RAII, generics and C interoperability — with no proprietary VM and no garbage collector. The output is ordinary C you can build anywhere.',
  'hero.start': 'Get started', 'hero.try': 'Try online', 'hero.version': 'Version 1.1.0',
  'feat.title': 'Why Sinter',
  'f1.t': 'Real native output', 'f1.d': 'Generates C99 and per-module headers. The C toolchain does the optimization.',
  'f2.t': 'Full-featured libraries', 'f2.d': 'Shared libraries export classes, structs, enums and methods through a declaration-only .sinterlib.',
  'f3.t': 'C, first class', 'f3.d': 'embed C blocks, bind C bindings, and bind C functions with bodies implemented in Sinter.',
  'f4.t': 'Rich standard library', 'f4.d': 'std covers strings, containers, files, net, crypto, MD5 and a dlopen-style dynamic loader.',
  'f5.t': 'Editor support', 'f5.d': 'CLion and Kate plugins: completion, navigation, rename, inspections and build/run actions.',
  'f6.t': 'Portable everywhere', 'f6.d': '13 cross-compile targets; exported projects contain only relative paths.',
  'install.title': 'Install', 'install.desc': 'One script builds the toolchain and installs std plus all built-in packages.',
  'install.copy': 'Copy', 'install.copied': 'Copied', 'install.after': 'Then add to your shell:',
  'play.title': 'Online playground',
  'play.desc': 'The real Sinter compiler, compiled to WebAssembly, runs entirely in your browser. It emits genuine C and shows the exact diagnostics — nothing is uploaded.',
  'play.example': 'Example', 'play.compile': 'Compile', 'play.compiling': 'Compiling…',
  'play.generated': 'Generated C', 'play.diagnostics': 'Diagnostics', 'play.success': 'Compiled',
  'play.failed': 'Failed', 'play.ready': 'Ready. Press Compile to run the compiler.',
  'play.download': 'Download .c', 'play.binary': 'compiler', 'play.note': '', 'play.empty': '(no output)',
  'ex.hello': 'Hello world', 'ex.types': 'Types', 'ex.loops': 'Loops', 'ex.functions': 'Functions',
  'ex.classes': 'Classes', 'ex.interop': 'C interop',
  'guide.title': 'Language at a glance',
  'guide.hello': 'Hello world', 'guide.types': 'Types and variables', 'guide.control': 'Control flow',
  'guide.fun': 'Functions', 'guide.class': 'Classes', 'guide.dl': 'Dynamic library', 'guide.c': 'C interop',
  'docs.title': 'Documentation', 'docs.desc': 'Start with the language guide, then self-hosting and package layout.',
  'docs.lang': 'Language guide', 'docs.selfhost': 'Self-hosting', 'docs.pkg': 'Packages & dynamic libraries',
  'docs.source': 'Source & releases', 'docs.sourceSub': 'github.com/eternalfuture-e38299/sinterlang',
  'footer.note': 'Open source, MIT licensed.',
};

const ZH = {
  'install.releases': "预编译包（13 个平台）",
  'docs.release': "1.1.0 发布说明",
  'action.close': "关闭",
  'meta.title': "Sinter — 生成普通 C 的现代语言",
  'nav.guide': '语言导览', 'nav.playground': '在线体验', 'nav.install': '安装', 'nav.docs': '文档',
  'lang.label': '语言',
  'theme.palette': '主题色', 'theme.seedTitle': '主题色',
  'theme.seedHint': 'Material 3 会从单个种子色生成整套配色，主题跟随系统的浅色 / 深色设置。',
  'color.blue': '蓝色', 'color.teal': '青色', 'color.green': '绿色', 'color.purple': '紫色',
  'color.pink': '粉色', 'color.orange': '橙色', 'color.red': '红色',
  'hero.tag': '生成普通 C 的现代语言',
  'hero.desc': '静态类型、类、RAII、泛型与 C 互操作；没有专有虚拟机，也没有垃圾回收器。产物是普通 C，任何平台都能编译。',
  'hero.start': '快速开始', 'hero.try': '在线体验', 'hero.version': '版本 1.1.0',
  'feat.title': '为什么选择 Sinter',
  'f1.t': '真正的原生输出', 'f1.d': '生成 C99 与逐模块头文件，优化交给 C 工具链。',
  'f2.t': '功能完整的库', 'f2.d': '动态库通过仅含声明的 .sinterlib 导出类、结构体、枚举与方法。',
  'f3.t': 'C 是一等公民', 'f3.d': 'embed C 代码块、bind C 绑定，以及用 Sinter 实现函数体的 bind C。',
  'f4.t': '丰富的标准库', 'f4.d': 'std 覆盖字符串、容器、文件、网络、加密、MD5 与 dlopen 式动态加载器。',
  'f5.t': '编辑器支持', 'f5.d': 'CLion 与 Kate 插件：补全、跳转、重命名、检查以及构建 / 运行动作。',
  'f6.t': '处处可移植', 'f6.d': '13 个交叉编译目标；导出的工程只包含相对路径。',
  'install.title': '安装', 'install.desc': '一个脚本即可构建工具链，并安装 std 与全部内置包。',
  'install.copy': '复制', 'install.copied': '已复制', 'install.after': '然后加入你的 shell：',
  'play.title': '在线 Playground',
  'play.desc': '真实的 Sinter 编译器已编译为 WebAssembly，完全在浏览器中运行：生成真正的 C，并显示与本地完全一致的诊断信息，代码不会上传。',
  'play.example': '示例', 'play.compile': '编译', 'play.compiling': '编译中…',
  'play.generated': '生成的 C', 'play.diagnostics': '诊断', 'play.success': '编译成功',
  'play.failed': '编译失败', 'play.ready': '就绪。点击“编译”运行编译器。',
  'play.download': '下载 .c', 'play.binary': '编译器', 'play.note': '', 'play.empty': '（无输出）',
  'ex.hello': 'Hello world', 'ex.types': '类型', 'ex.loops': '循环', 'ex.functions': '函数',
  'ex.classes': '类', 'ex.interop': 'C 互操作',
  'guide.title': '语言速览',
  'guide.hello': 'Hello world', 'guide.types': '类型与变量', 'guide.control': '控制流',
  'guide.fun': '函数', 'guide.class': '类', 'guide.dl': '动态库', 'guide.c': 'C 互操作',
  'docs.title': '文档', 'docs.desc': '先看语言指南，再看自举与包的结构。',
  'docs.lang': '语言指南', 'docs.selfhost': '自举', 'docs.pkg': '包与动态库',
  'docs.source': '源码与发布', 'docs.sourceSub': 'github.com/eternalfuture-e38299/sinterlang',
  'footer.note': '开源，MIT 许可。',
};

const JA = {
  'install.releases': "ビルド済みパッケージ（13 プラットフォーム）",
  'docs.release': "1.1.0 リリースノート",
  'action.close': "閉じる",
  'meta.title': "Sinter — プレーンな C にコンパイルするモダン言語",
  'nav.guide': 'ガイド', 'nav.playground': 'プレイグラウンド', 'nav.install': 'インストール', 'nav.docs': 'ドキュメント',
  'lang.label': '言語',
  'theme.palette': 'テーマカラー', 'theme.seedTitle': 'テーマカラー',
  'theme.seedHint': 'Material 3 は 1 つのシードカラーから配色全体を生成します。テーマはシステムのライト / ダーク設定に従います。',
  'color.blue': 'ブルー', 'color.teal': 'ティール', 'color.green': 'グリーン', 'color.purple': 'パープル',
  'color.pink': 'ピンク', 'color.orange': 'オレンジ', 'color.red': 'レッド',
  'hero.tag': 'プレーンな C にコンパイルするモダン言語',
  'hero.desc': '静的型付け、クラス、RAII、ジェネリクス、C 相互運用。独自 VM も GC もありません。出力はどこでもビルドできる普通の C です。',
  'hero.start': 'はじめる', 'hero.try': 'オンラインで試す', 'hero.version': 'バージョン 1.1.0',
  'feat.title': 'Sinter を選ぶ理由',
  'f1.t': '本物のネイティブ出力', 'f1.d': 'C99 とモジュール単位のヘッダーを生成。最適化は C ツールチェーンに任せます。',
  'f2.t': '本格的なライブラリ', 'f2.d': '共有ライブラリは宣言のみの .sinterlib でクラス、構造体、列挙、メソッドを公開します。',
  'f3.t': 'C を第一級で', 'f3.d': 'embed C ブロック、bind C バインディング、Sinter で本体を実装する bind C。',
  'f4.t': '充実した標準ライブラリ', 'f4.d': 'std は文字列、コンテナ、ファイル、ネット、暗号、MD5、dlopen 風ローダーを網羅します。',
  'f5.t': 'エディタ対応', 'f5.d': 'CLion / Kate プラグイン：補完、移動、名前変更、検査、ビルド / 実行。',
  'f6.t': 'どこでも移植可能', 'f6.d': '13 のクロスコンパイル対象。書き出したプロジェクトは相対パスのみを含みます。',
  'install.title': 'インストール', 'install.desc': '1 つのスクリプトがツールチェーンをビルドし、std と全内蔵パッケージを導入します。',
  'install.copy': 'コピー', 'install.copied': 'コピーしました', 'install.after': '次にシェルに追加します：',
  'play.title': 'オンラインプレイグラウンド',
  'play.desc': '本物の Sinter コンパイラを WebAssembly 化し、ブラウザだけで動作します。実際の C と、ローカルと同一の診断を表示します。コードは送信されません。',
  'play.example': '例', 'play.compile': 'コンパイル', 'play.compiling': 'コンパイル中…',
  'play.generated': '生成された C', 'play.diagnostics': '診断', 'play.success': '成功',
  'play.failed': '失敗', 'play.ready': '準備完了。「コンパイル」を押してください。',
  'play.download': '.c をダウンロード', 'play.binary': 'コンパイラ', 'play.note': '', 'play.empty': '（出力なし）',
  'ex.hello': 'Hello world', 'ex.types': '型', 'ex.loops': 'ループ', 'ex.functions': '関数',
  'ex.classes': 'クラス', 'ex.interop': 'C 相互運用',
  'guide.title': '言語の概要',
  'guide.hello': 'Hello world', 'guide.types': '型と変数', 'guide.control': '制御フロー',
  'guide.fun': '関数', 'guide.class': 'クラス', 'guide.dl': '動的ライブラリ', 'guide.c': 'C 相互運用',
  'docs.title': 'ドキュメント', 'docs.desc': 'まず言語ガイド、続いてセルフホストとパッケージ構成をご覧ください。',
  'docs.lang': '言語ガイド', 'docs.selfhost': 'セルフホスト', 'docs.pkg': 'パッケージと動的ライブラリ',
  'docs.source': 'ソースとリリース', 'docs.sourceSub': 'github.com/eternalfuture-e38299/sinterlang',
  'footer.note': 'オープンソース、MIT ライセンス。',
};

const KO = {
  'install.releases': "사전 빌드 패키지(13개 플랫폼)",
  'docs.release': "1.1.0 릴리스 노트",
  'action.close': "닫기",
  'meta.title': "Sinter — 평범한 C로 컴파일되는 현대적 언어",
  'nav.guide': '가이드', 'nav.playground': '플레이그라운드', 'nav.install': '설치', 'nav.docs': '문서',
  'lang.label': '언어',
  'theme.palette': '테마 색상', 'theme.seedTitle': '테마 색상',
  'theme.seedHint': 'Material 3는 하나의 시드 색상에서 전체 팔레트를 생성합니다. 테마는 시스템의 라이트/다크 설정을 따릅니다.',
  'color.blue': '파랑', 'color.teal': '청록', 'color.green': '초록', 'color.purple': '보라',
  'color.pink': '분홍', 'color.orange': '주황', 'color.red': '빨강',
  'hero.tag': '평범한 C로 컴파일되는 현대적 언어',
  'hero.desc': '정적 타입, 클래스, RAII, 제네릭, C 상호 운용. 전용 VM도, 가비지 컬렉터도 없습니다. 결과물은 어디서나 빌드할 수 있는 평범한 C입니다.',
  'hero.start': '시작하기', 'hero.try': '온라인에서 사용', 'hero.version': '버전 1.1.0',
  'feat.title': 'Sinter를 선택하는 이유',
  'f1.t': '진짜 네이티브 출력', 'f1.d': 'C99와 모듈별 헤더를 생성합니다. 최적화는 C 툴체인이 담당합니다.',
  'f2.t': '완전한 기능의 라이브러리', 'f2.d': '공유 라이브러리는 선언만 담은 .sinterlib로 클래스, 구조체, 열거형, 메서드를 내보냅니다.',
  'f3.t': '일급 시민 C', 'f3.d': 'embed C 블록, bind C 바인딩, Sinter로 본문을 구현하는 bind C.',
  'f4.t': '풍부한 표준 라이브러리', 'f4.d': 'std는 문자열, 컨테이너, 파일, 네트워크, 암호, MD5, dlopen 방식 로더를 제공합니다.',
  'f5.t': '에디터 지원', 'f5.d': 'CLion 및 Kate 플러그인: 완성, 이동, 이름 변경, 검사, 빌드/실행.',
  'f6.t': '어디서나 이식 가능', 'f6.d': '13개 크로스 컴파일 대상. 내보낸 프로젝트는 상대 경로만 포함합니다.',
  'install.title': '설치', 'install.desc': '스크립트 하나로 툴체인을 빌드하고 std와 모든 내장 패키지를 설치합니다.',
  'install.copy': '복사', 'install.copied': '복사됨', 'install.after': '그다음 셸에 추가하세요:',
  'play.title': '온라인 플레이그라운드',
  'play.desc': '실제 Sinter 컴파일러를 WebAssembly로 빌드해 브라우저에서 전부 실행합니다. 진짜 C와 로컬과 동일한 진단을 보여줍니다. 코드는 업로드되지 않습니다.',
  'play.example': '예제', 'play.compile': '컴파일', 'play.compiling': '컴파일 중…',
  'play.generated': '생성된 C', 'play.diagnostics': '진단', 'play.success': '성공',
  'play.failed': '실패', 'play.ready': '준비됨. 컴파일을 누르세요.',
  'play.download': '.c 다운로드', 'play.binary': '컴파일러', 'play.note': '', 'play.empty': '(출력 없음)',
  'ex.hello': 'Hello world', 'ex.types': '타입', 'ex.loops': '반복', 'ex.functions': '함수',
  'ex.classes': '클래스', 'ex.interop': 'C 상호 운용',
  'guide.title': '언어 한눈에 보기',
  'guide.hello': 'Hello world', 'guide.types': '타입과 변수', 'guide.control': '제어 흐름',
  'guide.fun': '함수', 'guide.class': '클래스', 'guide.dl': '동적 라이브러리', 'guide.c': 'C 상호 운용',
  'docs.title': '문서', 'docs.desc': '언어 가이드부터 보고, 이어서 자체 호스팅과 패키지 구성을 확인하세요.',
  'docs.lang': '언어 가이드', 'docs.selfhost': '자체 호스팅', 'docs.pkg': '패키지와 동적 라이브러리',
  'docs.source': '소스와 릴리스', 'docs.sourceSub': 'github.com/eternalfuture-e38299/sinterlang',
  'footer.note': '오픈 소스, MIT 라이선스.',
};

const DE = {
  'install.releases': "Vorgefertigte Pakete (13 Plattformen)",
  'docs.release': "Versionshinweise 1.1.0",
  'action.close': "Schließen",
  'meta.title': "Sinter — eine moderne Sprache, die zu reinem C kompiliert",
  'nav.guide': 'Anleitung', 'nav.playground': 'Playground', 'nav.install': 'Installation', 'nav.docs': 'Dokumentation',
  'lang.label': 'Sprache',
  'theme.palette': 'Themenfarbe', 'theme.seedTitle': 'Themenfarbe',
  'theme.seedHint': 'Material 3 erzeugt die gesamte Palette aus einer Startfarbe. Das Thema folgt der Hell-/Dunkel-Einstellung des Systems.',
  'color.blue': 'Blau', 'color.teal': 'Türkis', 'color.green': 'Grün', 'color.purple': 'Violett',
  'color.pink': 'Rosa', 'color.orange': 'Orange', 'color.red': 'Rot',
  'hero.tag': 'Eine moderne Sprache, die zu reinem C kompiliert',
  'hero.desc': 'Statische Typen, Klassen, RAII, Generics und C-Interoperabilität – ohne eigene VM und ohne Garbage Collector. Die Ausgabe ist gewöhnliches C, das überall baut.',
  'hero.start': 'Loslegen', 'hero.try': 'Online testen', 'hero.version': 'Version 1.1.0',
  'feat.title': 'Warum Sinter',
  'f1.t': 'Echte native Ausgabe', 'f1.d': 'Erzeugt C99 und Header pro Modul. Die Optimierung übernimmt die C-Toolchain.',
  'f2.t': 'Vollwertige Bibliotheken', 'f2.d': 'Shared Libraries exportieren Klassen, Structs, Enums und Methoden über eine reine Deklarations-.sinterlib.',
  'f3.t': 'C als erster Klasse', 'f3.d': 'embed-C-Blöcke, bind-C-Bindings und bind-C-Funktionen mit in Sinter implementierten Rümpfen.',
  'f4.t': 'Reichhaltige Standardbibliothek', 'f4.d': 'std deckt Strings, Container, Dateien, Netz, Krypto, MD5 und einen dlopen-artigen Lader ab.',
  'f5.t': 'Editor-Unterstützung', 'f5.d': 'CLion- und Kate-Plugins: Vervollständigung, Navigation, Umbenennen, Inspektionen, Build/Run.',
  'f6.t': 'Überall portabel', 'f6.d': '13 Cross-Compile-Ziele; exportierte Projekte enthalten nur relative Pfade.',
  'install.title': 'Installation', 'install.desc': 'Ein Skript baut die Toolchain und installiert std samt aller eingebauten Pakete.',
  'install.copy': 'Kopieren', 'install.copied': 'Kopiert', 'install.after': 'Dann zur Shell hinzufügen:',
  'play.title': 'Online-Playground',
  'play.desc': 'Der echte Sinter-Compiler, zu WebAssembly kompiliert, läuft komplett im Browser. Er erzeugt echtes C und zeigt dieselben Diagnosen wie lokal – nichts wird hochgeladen.',
  'play.example': 'Beispiel', 'play.compile': 'Kompilieren', 'play.compiling': 'Kompiliere…',
  'play.generated': 'Erzeugtes C', 'play.diagnostics': 'Diagnosen', 'play.success': 'Erfolg',
  'play.failed': 'Fehlgeschlagen', 'play.ready': 'Bereit. Auf „Kompilieren“ drücken.',
  'play.download': '.c herunterladen', 'play.binary': 'Compiler', 'play.note': '', 'play.empty': '(keine Ausgabe)',
  'ex.hello': 'Hello world', 'ex.types': 'Typen', 'ex.loops': 'Schleifen', 'ex.functions': 'Funktionen',
  'ex.classes': 'Klassen', 'ex.interop': 'C-Interop',
  'guide.title': 'Die Sprache im Überblick',
  'guide.hello': 'Hello world', 'guide.types': 'Typen und Variablen', 'guide.control': 'Kontrollfluss',
  'guide.fun': 'Funktionen', 'guide.class': 'Klassen', 'guide.dl': 'Dynamische Bibliothek', 'guide.c': 'C-Interop',
  'docs.title': 'Dokumentation', 'docs.desc': 'Beginne mit der Sprachanleitung, dann Self-Hosting und Paketaufbau.',
  'docs.lang': 'Sprachanleitung', 'docs.selfhost': 'Self-Hosting', 'docs.pkg': 'Pakete und dynamische Bibliotheken',
  'docs.source': 'Quellcode und Releases', 'docs.sourceSub': 'github.com/eternalfuture-e38299/sinterlang',
  'footer.note': 'Open Source, MIT-lizenziert.',
};

const FR = {
  'install.releases': "Paquets précompilés (13 plateformes)",
  'docs.release': "Notes de version 1.1.0",
  'action.close': "Fermer",
  'meta.title': "Sinter — un langage moderne qui compile en C pur",
  'nav.guide': 'Guide', 'nav.playground': 'Bac à sable', 'nav.install': 'Installation', 'nav.docs': 'Docs',
  'lang.label': 'Langue',
  'theme.palette': 'Couleur du thème', 'theme.seedTitle': 'Couleur du thème',
  'theme.seedHint': 'Material 3 génère toute la palette à partir d’une couleur de départ. Le thème suit le mode clair/sombre du système.',
  'color.blue': 'Bleu', 'color.teal': 'Turquoise', 'color.green': 'Vert', 'color.purple': 'Violet',
  'color.pink': 'Rose', 'color.orange': 'Orange', 'color.red': 'Rouge',
  'hero.tag': 'Un langage moderne qui compile en C pur',
  'hero.desc': 'Types statiques, classes, RAII, génériques et interopérabilité C — sans VM propriétaire ni ramasse-miettes. La sortie est du C ordinaire, compilable partout.',
  'hero.start': 'Commencer', 'hero.try': 'Essayer en ligne', 'hero.version': 'Version 1.1.0',
  'feat.title': 'Pourquoi Sinter',
  'f1.t': 'Une vraie sortie native', 'f1.d': 'Génère du C99 et des en-têtes par module. L’optimisation revient à la chaîne C.',
  'f2.t': 'Des bibliothèques complètes', 'f2.d': 'Les bibliothèques partagées exportent classes, structures, énumérations et méthodes via un .sinterlib de déclarations.',
  'f3.t': 'C en première classe', 'f3.d': 'Blocs embed C, liaisons bind C et fonctions bind C dont le corps est écrit en Sinter.',
  'f4.t': 'Bibliothèque standard riche', 'f4.d': 'std couvre chaînes, conteneurs, fichiers, réseau, crypto, MD5 et un chargeur façon dlopen.',
  'f5.t': 'Prise en charge des éditeurs', 'f5.d': 'Plugins CLion et Kate : complétion, navigation, renommage, inspections, compilation/exécution.',
  'f6.t': 'Portable partout', 'f6.d': '13 cibles de compilation croisée ; les projets exportés ne contiennent que des chemins relatifs.',
  'install.title': 'Installation', 'install.desc': 'Un script construit la chaîne d’outils et installe std avec tous les paquets intégrés.',
  'install.copy': 'Copier', 'install.copied': 'Copié', 'install.after': 'Puis ajoutez à votre shell :',
  'play.title': 'Bac à sable en ligne',
  'play.desc': 'Le vrai compilateur Sinter, compilé en WebAssembly, s’exécute entièrement dans le navigateur. Il produit du vrai C et affiche les mêmes diagnostics que localement — rien n’est envoyé.',
  'play.example': 'Exemple', 'play.compile': 'Compiler', 'play.compiling': 'Compilation…',
  'play.generated': 'C généré', 'play.diagnostics': 'Diagnostics', 'play.success': 'Réussi',
  'play.failed': 'Échec', 'play.ready': 'Prêt. Appuyez sur « Compiler ».',
  'play.download': 'Télécharger .c', 'play.binary': 'compilateur', 'play.note': '', 'play.empty': '(aucune sortie)',
  'ex.hello': 'Hello world', 'ex.types': 'Types', 'ex.loops': 'Boucles', 'ex.functions': 'Fonctions',
  'ex.classes': 'Classes', 'ex.interop': 'Interop C',
  'guide.title': 'Le langage en un coup d’œil',
  'guide.hello': 'Hello world', 'guide.types': 'Types et variables', 'guide.control': 'Flux de contrôle',
  'guide.fun': 'Fonctions', 'guide.class': 'Classes', 'guide.dl': 'Bibliothèque dynamique', 'guide.c': 'Interop C',
  'docs.title': 'Documentation', 'docs.desc': 'Commencez par le guide du langage, puis l’auto-hébergement et l’organisation des paquets.',
  'docs.lang': 'Guide du langage', 'docs.selfhost': 'Auto-hébergement', 'docs.pkg': 'Paquets et bibliothèques dynamiques',
  'docs.source': 'Sources et versions', 'docs.sourceSub': 'github.com/eternalfuture-e38299/sinterlang',
  'footer.note': 'Open source, licence MIT.',
};

const ES = {
  'install.releases': "Paquetes precompilados (13 plataformas)",
  'docs.release': "Notas de la versión 1.1.0",
  'action.close': "Cerrar",
  'meta.title': "Sinter — un lenguaje moderno que compila a C puro",
  'nav.guide': 'Guía', 'nav.playground': 'Zona de pruebas', 'nav.install': 'Instalación', 'nav.docs': 'Documentación',
  'lang.label': 'Idioma',
  'theme.palette': 'Color del tema', 'theme.seedTitle': 'Color del tema',
  'theme.seedHint': 'Material 3 genera toda la paleta a partir de un color semilla. El tema sigue el modo claro/oscuro del sistema.',
  'color.blue': 'Azul', 'color.teal': 'Turquesa', 'color.green': 'Verde', 'color.purple': 'Morado',
  'color.pink': 'Rosa', 'color.orange': 'Naranja', 'color.red': 'Rojo',
  'hero.tag': 'Un lenguaje moderno que compila a C puro',
  'hero.desc': 'Tipos estáticos, clases, RAII, genéricos e interoperabilidad con C — sin VM propietaria ni recolector de basura. La salida es C normal que se compila en cualquier parte.',
  'hero.start': 'Empezar', 'hero.try': 'Probar en línea', 'hero.version': 'Versión 1.1.0',
  'feat.title': 'Por qué Sinter',
  'f1.t': 'Salida nativa real', 'f1.d': 'Genera C99 y cabeceras por módulo. La optimización la hace la cadena de C.',
  'f2.t': 'Bibliotecas completas', 'f2.d': 'Las bibliotecas compartidas exportan clases, structs, enums y métodos mediante un .sinterlib solo de declaraciones.',
  'f3.t': 'C de primera clase', 'f3.d': 'Bloques embed C, enlaces bind C y funciones bind C con cuerpo implementado en Sinter.',
  'f4.t': 'Biblioteca estándar rica', 'f4.d': 'std cubre cadenas, contenedores, archivos, red, cripto, MD5 y un cargador estilo dlopen.',
  'f5.t': 'Soporte de editores', 'f5.d': 'Plugins para CLion y Kate: autocompletado, navegación, renombrado, inspecciones y compilar/ejecutar.',
  'f6.t': 'Portable en todas partes', 'f6.d': '13 objetivos de compilación cruzada; los proyectos exportados solo contienen rutas relativas.',
  'install.title': 'Instalación', 'install.desc': 'Un script compila la cadena de herramientas e instala std con todos los paquetes integrados.',
  'install.copy': 'Copiar', 'install.copied': 'Copiado', 'install.after': 'Luego añade a tu shell:',
  'play.title': 'Zona de pruebas en línea',
  'play.desc': 'El compilador real de Sinter, compilado a WebAssembly, se ejecuta por completo en el navegador. Produce C auténtico y muestra los mismos diagnósticos que en local — nada se sube.',
  'play.example': 'Ejemplo', 'play.compile': 'Compilar', 'play.compiling': 'Compilando…',
  'play.generated': 'C generado', 'play.diagnostics': 'Diagnósticos', 'play.success': 'Correcto',
  'play.failed': 'Falló', 'play.ready': 'Listo. Pulsa «Compilar».',
  'play.download': 'Descargar .c', 'play.binary': 'compilador', 'play.note': '', 'play.empty': '(sin salida)',
  'ex.hello': 'Hello world', 'ex.types': 'Tipos', 'ex.loops': 'Bucles', 'ex.functions': 'Funciones',
  'ex.classes': 'Clases', 'ex.interop': 'Interop C',
  'guide.title': 'El lenguaje de un vistazo',
  'guide.hello': 'Hello world', 'guide.types': 'Tipos y variables', 'guide.control': 'Flujo de control',
  'guide.fun': 'Funciones', 'guide.class': 'Clases', 'guide.dl': 'Biblioteca dinámica', 'guide.c': 'Interop C',
  'docs.title': 'Documentación', 'docs.desc': 'Empieza por la guía del lenguaje, luego el autoalojamiento y la estructura de paquetes.',
  'docs.lang': 'Guía del lenguaje', 'docs.selfhost': 'Autoalojamiento', 'docs.pkg': 'Paquetes y bibliotecas dinámicas',
  'docs.source': 'Código y versiones', 'docs.sourceSub': 'github.com/eternalfuture-e38299/sinterlang',
  'footer.note': 'Código abierto, licencia MIT.',
};

const I18N = { en: EN, 'zh-CN': ZH, ja: JA, ko: KO, de: DE, fr: FR, es: ES };

function detectLang() {
  const saved = localStorage.getItem('sinter-lang');
  if (saved && LANGS.includes(saved)) return saved;
  const nav = navigator.language || 'en';
  if (nav.startsWith('zh')) return nav.includes('TW') || nav.includes('HK') || nav.startsWith('zh-Hant') ? 'zh-CN' : 'zh-CN';
  for (const l of LANGS) if (nav.startsWith(l.split('-')[0])) return l;
  return 'en';
}

function translate(lang, key) {
  const table = I18N[lang] || EN;
  return table[key] ?? EN[key] ?? key;
}

function applyI18n(lang) {
  document.documentElement.lang = lang;
  localStorage.setItem('sinter-lang', lang);
  const t = (key) => translate(lang, key);
  document.querySelectorAll('[data-i18n]').forEach(el => {
    const key = el.dataset.i18n;
    if (key) el.textContent = t(key);
  });
  document.querySelectorAll('[data-i18n-aria]').forEach(el => {
    el.setAttribute('aria-label', t(el.dataset.i18nAria));
  });
  // Components that render their text from an attribute (chips, fields).
  document.querySelectorAll('[data-i18n-label]').forEach(el => {
    el.setAttribute('label', t(el.dataset.i18nLabel));
  });
  document.title = t('meta.title');
  return t;
}

export { LANGS, LANG_NAMES, I18N, detectLang, applyI18n, translate };
