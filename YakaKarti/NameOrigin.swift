import Foundation

/// Bir kelimenin Türkçe mi yabancı mı olduğunu tahmin eder (harf dönüşümünde i/İ ve ı/I kararı için).
///
/// Sırasıyla bakılan ipuçları:
/// 1. Türkçeye özgü harfler (ç, ğ, ı, ş, İ) → Türkçe
/// 2. Sözlük: ~1500 yaygın Türkçe ad, soyad ve unvan kelimesi; ~1500 yaygın yabancı ad, soyad ve unvan kelimesi
/// 3. Türkçede olmayan harfler/gruplar (w, q, x, é, th, ph, ck…) → yabancı
/// 4. Sözlükte olmayan kelimeler için iki dilin harf üçlülerinden öğrenilmiş bir model
/// 5. Aynı satırdaki diğer kelimeler (ad Türkçeyse soyadı büyük olasılıkla Türkçe)
enum NameOrigin {

    // MARK: Karar

    /// Her kelime için Türkçe (true) / yabancı (false) kararı.
    static func resolve(_ words: [String]) -> [Bool] {
        let scores = words.map(score(of:))
        let total = scores.reduce(0, +)
        return scores.map { own in
            let context = total - own
            return own + 0.4 * context >= 0
        }
    }

    /// Pozitif: Türkçe, negatif: yabancı, 0: bilgi yok.
    static func score(of word: String) -> Double {
        let core = coreOf(word)
        let key = TurkishText.searchKey(core).filter { $0.isLetter }
        guard !key.isEmpty else { return 0 }

        if core.contains(where: { turkishOnly.contains($0) }) { return 10 }

        let inTR = canonical[key] != nil
        let inFR = foreign.contains(key)
        if inTR && !inFR { return 8 }
        if inFR && !inTR { return -8 }

        if core.lowercased().contains(where: { $0.isLetter && !$0.isASCII && !"çğıiöşüâîûİ".contains($0) }) {
            return -7   // é, ñ, ß, ø, å …
        }
        if strongForeign(key) { return -6 }
        if core.contains(where: { "öüÖÜ".contains($0) }) { return 4 }

        if inTR && inFR { return 0.5 }
        // Etkinlikler Türkiye'de olduğu için belirsiz kelimelerde hafif Türkçe eğilimi.
        return model.score(key) + 0.6
    }

    /// Türkçe kelimede i/ı noktasını sözlükteki yazılışa göre düzeltir.
    /// ("Ismail" → "İsmail", "Isik" → "Isık"); sözlükte yoksa dokunmaz.
    static func fixDotting(_ word: String) -> String {
        let core = coreOf(word)
        let key = TurkishText.searchKey(core)
        guard let canon = canonical[key.filter { $0.isLetter }], key.allSatisfy({ $0.isLetter }),
              canon.count == core.count else { return word }
        var out = ""
        for (src, c) in zip(core, canon) {
            if "iIıİ".contains(src), "iı".contains(c) {
                let upper = src == "I" || src == "İ"
                out += upper ? (c == "i" ? "İ" : "I") : String(c)
            } else {
                out.append(src)
            }
        }
        return out + word.dropFirst(core.count)
    }

    // MARK: Yardımcılar

    /// Kesme işaretinden sonrası ek kabul edilir ("Smith'in" → "Smith").
    private static func coreOf(_ word: String) -> String {
        word.split(whereSeparator: { "'’".contains($0) }).first.map(String.init) ?? word
    }

    private static let turkishOnly = Set("çğışÇĞİŞ")

    private static func strongForeign(_ k: String) -> Bool {
        if k.contains(where: { "qwx".contains($0) }) { return true }
        return ["th", "ph", "ck", "sch", "tz", "gh", "ee", "oo", "ou", "ae", "sh", "ch", "ie", "eau", "ll", "ss", "tt"]
            .contains { k.contains($0) } && !turkishDoubles.contains { k.contains($0) }
    }

    private static let turkishDoubles = ["billur", "hilal", "allah", "ullah", "settar", "zerrin", "berrin",
                                         "serra", "hurrem", "ferruh", "muhammed", "muammer", "muttalip",
                                         "hassa", "kassab", "illi", "elli", "silla", "sülley"]

    // MARK: Sözlükler

    /// Sadeleştirilmiş biçim (ör. "isik") → doğru Türkçe yazılış (ör. "ışık").
    static let canonical: [String: String] = {
        var map: [String: String] = [:]
        for w in turkishWords.split(whereSeparator: { $0 == " " || $0 == "\n" }) {
            let word = String(w)
            let key = TurkishText.searchKey(word)
            if map[key] == nil { map[key] = word }
        }
        return map
    }()

    static let foreign: Set<String> = Set(
        foreignWords.split(whereSeparator: { $0 == " " || $0 == "\n" })
            .map { TurkishText.searchKey(String($0)) })

    private static let model = TrigramModel(
        turkish: Array(canonical.keys),
        foreign: Array(foreign))

    // Doğru Türkçe yazılışlarıyla (küçük harf) yaygın adlar, soyadlar ve unvan kelimeleri.
    private static let turkishWords = """
    ahmet mehmet mustafa ali hüseyin hasan ibrahim ismail osman yusuf murat ömer ramazan halil süleyman abdullah mahmut \
    recep salih fatih kadir emre hakan adem kemal yaşar bayram serkan orhan burak gökhan uğur erkan tolga volkan sinan \
    erdem cem can onur barış emin özgür okan kenan levent tuncay ferhat ercan engin selçuk metin tamer cengiz kaan berk \
    berkay arda kerem efe ege alp alper alperen baran batuhan doğukan enes furkan hamza harun yunus yasin eren emir mert \
    umut oğuz oğuzhan ozan serdar sedat şükrü nihat necati nevzat bülent cemal cevdet cihan cüneyt devrim deniz doğan \
    erol ertuğrul fikret gürkan hikmet ilhan ilker irfan kamil kazım koray kürşat mesut mithat muammer muharrem nail \
    nazım necmettin nurettin rıza rıdvan sabri sadık sami selim semih şahin şenol taner tarık tayfun tevfik turgut veli \
    yavuz yılmaz zafer zeki ziya abdulkadir abdurrahman adnan akif aydın aykut ayhan battal bekir bilal cafer celal cemil \
    cihat dursun ekrem erhan ersin eyüp faruk feridun fevzi fuat gazi haydar hayati hilmi idris ilyas iskender isa izzet \
    kubilay latif lütfi mahir melih mümin münir nadir naci nazif necip nedim nuri ömür rahmi refik reşat sadettin saffet \
    sait seyfi şaban şakir şemsettin şerif talat tahsin talha tekin timur tuğrul turan ümit vedat vehbi yahya yakup yiğit \
    zekeriya zübeyir aras atlas aybars çınar doruk egehan eymen göktuğ kayra mirza poyraz rüzgar tuna yağız çağan çağrı \
    çağatay ilkay ilkin ilgaz ırmak ismet nusret hamdi hami hidayet hulusi ihsan ilhami kemalettin necdet nejat niyazi \
    orhun ozgür rüştü saim sezai şevket şinasi tacettin tahir tayyar teoman tufan ufuk ulaş ulvi utku vahit yalçın \
    yaşar yener yurdakul zihni zülfü arif asım atilla avni aziz baki bedri behçet bekir bora bünyamin celil dilaver \
    durmuş edip emrah ender enver erdinç erkut ersoy esat ethem fahri faik fazıl ferit fethi gani hacı hakkı halit \
    hamit haşim hazım ilkan ilteriş imran kaya kayhan kenan kudret kutay mazhar memduh mesut mücahit müslüm nafiz namık \
    nebi nezih nizamettin oktay onat özer özkan rafet ragıp raşit remzi rifat sabit sadi sedat seçkin selahattin serhat \
    sertaç seyit sıtkı sinan suat şefik şeref tamer tanju tarkan tunç turgay ulvi ünal vural yekta yüksel zeynel \
    ayşe fatma emine hatice zeynep elif meryem şerife zehra sultan hanife merve özlem yasemin esra büşra kübra sevgi \
    songül gülsüm hülya hacer leyla dilek derya ebru ece eda ela elçin esin feyza filiz funda gamze gizem gonca gül \
    gülay gülcan gülden güler gülşen gülten hande havva ilknur ipek irem ışıl işil kader lale melek melike meltem mine \
    nazlı nergis neslihan nesrin nil nilay nilüfer nur nuray nurcan nurten pelin pınar rabia rukiye saadet sabahat seda \
    sedef selin selma sema semra serap serpil sevda sevil sevim sevinç sibel simge sinem şeyma şule tuba tuğba tülay \
    tülin türkan ümran yeşim yıldız zerrin zuhal zülal aslı aslıhan ayla aylin aynur aysel aysun aygül azra bahar başak \
    belgin belma berna beril betül beyza bilge buket burcu canan ceren ceyda damla defne derin didem dilara duygu ecem \
    ekin elvan esma feride fidan gönül gülsen halime hamiyet handan hayriye hilal hira huriye ilayda inci iclal kevser \
    leman mehtap mihriban mukaddes müzeyyen nebahat necla nefise nermin neşe nevin nihal nimet nisa reyhan rümeysa \
    saliha saniye sanem sena serra sevtap sıla şebnem şenay şirin tijen ülkü yaprak yonca zekiye zümrüt asya ada duru \
    eylül nehir öykü miray ecrin zümra idil dicle dilber dilşad ebrar elçin emel esengül fadime fehime gülizar gülnur \
    gülsüm hafize hanım hediye ikbal ilkim jale kamile kıymet lütfiye makbule mediha melahat münevver naciye nadide \
    nagehan nazife necibe nesibe nezihe nuran nurhan nursel nurşen perihan pervin rahime rana refika rezzan sabiha \
    sadiye safiye sakine semiha serpil sevgül sıdıka suna sükran şaziye şermin şükran tansu tuncay ümmühan vesile \
    yasemin yeliz yüksel zahide zeliha zübeyde zühal alev aysu begüm berfin beste bihter cansu çiğdem deniz dilan \
    eda elanur esila esma gülbahar gülru hazal ilke ılgın iraz ıtır kardelen kumsal lara melis mısra naz nazan \
    nida pınar seren sevilay simay şeyda tuana tülin yağmur zerda zeren \
    yılmaz kaya demir şahin çelik yıldız yıldırım öztürk aydın özdemir arslan doğan kılıç aslan çetin kara koç kurt \
    özkan şimşek polat özcan korkmaz çakır erdoğan yavuz acar şen aktaş güler yalçın güneş bozkurt bulut keskin ünal \
    turan gül özer ışık kaplan avcı sarı taş koçak ateş akın tekin çınar kahraman karaca öz demirci bilgin bilgiç ekinci \
    erdem sezgin gezgin gökçe tuncer tunç tiryaki dikmen divan ince ilhan işcan kıraç kırcı aksoy altun altın aydemir \
    bayrak biçer çiçek dursun durmaz ekici erbaş eren ergin ersoy gök gündüz güven ilgaz inan kalkan kandemir karabulut \
    karakaya kaymaz kılınç kiraz kocabaş köse öztekin pehlivan soylu taşdemir temiz toprak türkmen uysal yazıcı yüksel \
    zengin akbulut akgül akyıldız alkan alkış altıntaş arıkan atasoy aydoğan bakır başkaya başaran bilici bozdağ \
    çiftçi çolak dağ demirtaş dinç dinçer duman efe elmas erdil erkol evren genç güçlü gürbüz güzel kabadayı kalaycı \
    karataş keleş kesik kızıl kuzu özbek özbey özdil özkaya özmen özsoy savaş şentürk sezer tokgöz ülker yiğit yurt \
    aktepe akbaş akdağ akdemir akgün akkaya akkuş aksu aktürk alemdar altay altınok arı arıcı atalay ay aydınlı ayhan \
    baş başar baysal bektaş berber bilgili bingöl birinci boz bozdoğan bozkaya cebeci ceylan cömert coşkun çakmak \
    çalışkan çam çavuş çetinkaya demirel dere dirik doğru duran durmuş eker erbil erçetin ertürk esen eser gedik \
    göktaş gökmen gülen güleç gümüş gündoğdu güngör gürel gürsoy hacıoğlu ılgaz kahveci kalın kaptan karabacak \
    karadağ karadeniz karagöz karahan karakuş karaman kartal kayacan kaynak keçeci kılıçarslan kırmızı kızılkaya \
    koçer konak koyuncu kozan kuru kuş kutlu kuzucu mert oral oruç ocak öcal önal öner özbay özel özgen özkök özlü \
    öztaş özyurt peker pekmez sağlam saka sancak sarıkaya sayın seçkin selvi sevindik sönmez sungur süzer şeker şener \
    şimşir tan tanrıverdi taşkın taşçı tatlı tok topal topçu torun tosun türk tüfekçi uçar ulu uslu uyar uzun ünlü \
    varol yalın yaman yazgan yetkin yolcu yücel zorlu gündoğan karaoğlu yılmazer aksakal akyüz albayrak altınbaş \
    arıkan aslantaş ayaz aygün aytaç babacan bahçeci balcı balkan baykal bayram bayraktar bilgiç biçen boyacı bölükbaşı \
    büyük cansız çağlar çağlayan çakar çalık çankaya çatal çelebi çevik çoban dalgıç demircan demiröz dikici doğanay \
    dumlu dündar ekmekçi elibol emir erim erkoç ertem ertuğ esmer evcil fidan gençer gezer gökalp gökdemir göksu \
    güldüren gülsoy gümüştaş gündüzalp günay güney gürcan güvenç hamarat ilgün ilter ırmak işler kabak kalender \
    kalkavan kandil karabağ karakoç karakurt karaduman karabey kavak kaygusuz kayıkçı keser kılıçoğlu kınacı kırbaş \
    koçyiğit kocaman kocatürk korkut köksal kurtuluş kuzey manav mutlu nalbant okumuş olgun onay orak ozan özbilgin \
    özçelik özdoğan özgür özkara öztürkmen pala parlak pektaş sağır sakarya saraç sarıgül sarp sav selçuk sevgi \
    sezen sinanoğlu soyer sunay suner şahbaz şanlı şengül şenol şirin taşdelen taşpınar tekeli temel tepe tez \
    tilki tokat toksoy tuğrul tümer turgut tütüncü uğurlu uluç ulusoy ural uyanık uzel yalçınkaya yaşar yayla yazar \
    yeşil yıldızhan yılmazoğlu yörük yurdakul yüce zeybek dalkılıç karabıyık kocaoğlu ilbey irgin inanç ışıklı \
    genel müdür müdürü yardımcısı yönetici yöneticisi başkan başkanı başkanlığı uzman uzmanı kıdemli sorumlu \
    sorumlusu koordinatör koordinatörü mühendis mühendisi öğretmen öğretmeni öğretim üyesi görevlisi araştırma \
    doktor avukat temsilci temsilcisi satış pazarlama insan kaynakları direktör direktörü şef şefi asistan asistanı \
    danışman danışmanı kurucu kurucusu ortak ortağı sahibi işletme müdürlüğü bölüm bölümü daire dairesi kurum \
    kurumsal iletişim yazılım geliştirme geliştirici bilgi işlem teknolojileri teknolojisi mali işler muhasebe \
    finans halkla ilişkiler basın misafir konuşmacı katılımcı gönüllü organizasyon protokol eczacı hemşire öğrenci \
    memur şube il ilçe belediye bakanlık bakanı milletvekili vali kaymakam rektör dekan ekip lideri birim proje \
    ürün tasarımcı tasarım grafik yaratıcı editör yazar muhabir fotoğrafçı yapımcı yönetmen sanatçı mimar mimarı \
    hukuk müşaviri başhekim hekim hekimi uzmanı satın alma lojistik üretim kalite planlama operasyon operasyonları \
    müşteri hizmetleri ilişkileri yönetim kurulu üyesi ve ile genel sekreter sekreteri teknik idari icra \
    tıp ilaç sağlık fakültesi üniversitesi üniversite enstitü enstitüsü merkezi merkez vakfı vakıf derneği dernek odası \
    ticaret sanayi şirketi holding anonim limited grubu bölge bölgesi müdürlüğü şefliği uzman yardımcısı stajyer
    """

    // Yaygın yabancı adlar, soyadlar ve İngilizce unvan kelimeleri.
    private static let foreignWords = """
    aaron abigail adam alan albert alex alexis alice alicia allison amanda amber amy andrea andrew angela anna anne \
    anthony ashley austin barbara benjamin beth betty beverly billy bobby brandon brenda brian brittany bruce bryan \
    caleb cameron carl carlos carol caroline catherine charles charlotte cheryl chloe christian christine christina \
    christopher cindy claire cody connor courtney craig crystal cynthia dale dana daniel danielle darren david dean \
    deborah dennis derek diana diane dominic donald donna dorothy douglas dylan edward eleanor elijah elizabeth ella \
    ellie emily emma eric erik ethan eugene evelyn faith frances francis frank fred frederick gary george gerald \
    gloria grace gregory hailey hannah harold harry heather helen henry holly ian isaac isabel isabella isabelle jack \
    jacob jacqueline jake james jamie janet janice jared jason jean jeffrey jennifer jeremy jerry jesse jessica joan \
    joe joel john johnny jonathan jordan joseph joshua joyce juan judith judy julia julian julie justin karen \
    katherine kathleen kathryn katie kayla keith kelly kenneth kevin kimberly kyle larry laura lauren lawrence leah \
    linda lisa logan lori louis lucas luke madison margaret maria marie marilyn marissa mark martin mason matthew \
    megan melissa michael michelle mildred molly morgan nancy natalie nathan nicholas nick nicole noah olivia oscar \
    pamela patricia patrick paul peter philip rachel ralph randy raymond rebecca richard rick riley robert robin \
    roger ronald rose ruth ryan sabrina samantha samuel sandra sara sarah scott sean sharon shirley simon sophia \
    sophie stephanie stephen steve steven susan sylvia taylor teresa terry theresa thomas tiffany tim timothy tina \
    tony travis tyler valerie vanessa victoria vincent virginia walter wayne whitney william willie wilson zachary zoe \
    alessia beatrice bianca chiara elisa federica francesca giada giulia ilaria irene lucia martina silvia sofia \
    valentina vittoria antonio davide emanuele fabio filippo gianluca giorgio giovanni giuseppe jacopo leonardo luca \
    luigi manuel marco massimo matteo mattia michele nicola paolo pietro riccardo simone stefano tommaso vincenzo \
    alessandro francesco lorenzo enrico amelie camille clemence elise ines juliette lea lucie manon margaux mathilde \
    oceane pauline antoine arthur baptiste clement damien florian guillaume hugo julien mathieu maxime nicolas \
    olivier quentin romain thibault valentin jacques pierre philippe michel francois anja birgit claudia doris elke \
    heike ingrid jutta katrin monika petra sabine silke ulrike ute andreas bernd dieter dirk jan jens jorg juergen \
    klaus lars markus matthias oliver ralf stefan sven tobias uwe wolfgang hans heinrich friedrich dietrich ulrich \
    carmen elena isabel marta nuria pilar rocio adrian alejandro alvaro diego fernando ignacio javier jorge pablo raul \
    sergio miguel luis anastasia ekaterina irina natalia olga svetlana tatiana yulia aleksandr andrei dmitri dmitry \
    igor ivan maxim nikita pavel sergey sergei viktor yuri nikolai vladimir mikhail alexei alexander alexandra priya \
    anjali deepika ravi rahul vikram arjun sanjay amit nikhil wei ming hiroshi yuki kenji takashi akira haruki \
    sakura hyun seo jun kim li liu singh chen wang zhang zhao wu zhou xu sun huang lin \
    smith johnson williams brown jones miller davis garcia rodriguez martinez hernandez lopez gonzalez perez sanchez \
    ramirez rivera wilson anderson taylor thomas moore jackson martin lee thompson white harris clark lewis robinson \
    walker young allen king wright scott hill green adams baker nelson carter mitchell roberts turner phillips \
    campbell parker evans edwards collins stewart morris rogers reed cook morgan bell murphy bailey cooper richardson \
    cox howard ward peterson gray james watson brooks kelly sanders price bennett wood barnes ross henderson coleman \
    jenkins perry powell long patterson hughes flores washington butler simmons foster bryant russell griffin diaz \
    hayes myers ford hamilton graham sullivan wallace woods cole west owens reynolds fisher ellis harrison gibson \
    mcdonald cruz marshall ortiz gomez murray freeman wells webb simpson stevens tucker porter hunter hicks crawford \
    boyd mason morales kennedy warren dixon ramos reyes burns gordon shaw holmes rice robertson hunt black daniels \
    palmer mills nichols grant knight ferguson stone hawkins dunn perkins hudson spencer gardner stephens payne \
    pierce berry matthews arnold wagner willis watkins olson carroll duncan snyder hart cunningham bradley lane \
    andrews ruiz harper fox riley armstrong carpenter weaver greene elliott chavez sims austin peters kelley franklin \
    lawson fields gutierrez schmidt carr vasquez castillo wheeler chapman montgomery richards williamson johnston \
    banks meyer bishop mccoy howell alvarez morrison hansen fernandez garza harvey little burton stanley nguyen \
    jacobs reid fuller lynch gilbert garrett romero welch larson frazier burke hanson mendoza moreno bowman medina \
    fowler brewer hoffman carlson silva pearson holland douglas fleming jensen vargas byrd davidson hopkins herrera \
    wade soto walters curtis neal caldwell lowe jennings barnett graves jimenez horton shelton barrett obrien castro \
    sutton gregory mckinney miles craig chambers holt lambert fletcher watts bates rhodes beck newman haynes \
    mcdaniel mendez bush vaughn parks dawson santiago norris hardy steele curry powers schultz barker guzman page \
    munoz ball keller chandler weber leonard walsh lyons ramsey wolfe schneider mullins benson sharp bowen barber \
    cummings hines baldwin griffith valdez hubbard salazar reeves warner stevenson burgess santos tate cross garner \
    mann mack moss thornton mcgee farmer delgado aguilar vega glover manning cohen harmon rodgers robbins newton \
    todd blair higgins ingram reese cannon strickland townsend potter goodwin walton rowe hampton ortega patton \
    swanson goodman maldonado yates becker erickson hodges rios conner adkins webster norman malone hammond flowers \
    cobb moody quinn blake maxwell pope floyd osborne mccarthy guerrero lindsey estrada sandoval gibbs gross \
    fitzgerald stokes doyle sherman saunders wise colon gill alvarado greer padilla waters nunez ballard schwartz \
    mcbride houston christensen klein pratt briggs parsons mclaughlin zimmerman french buchanan moran copeland pittman \
    brady mccormick holloway brock poole logan owen bass marsh drake wong jefferson park morton abbott sparks norton \
    huff clayton massey lloyd figueroa carson bowers roberson barton tran lamb harrington casey boone cortez clarke \
    mathis singleton wilkins cain underwood hogan mckenzie collier luna phelps mcguire allison bridges wilkerson nash \
    summers atkins wilcox pitts conley marquez burnett cochran chase davenport hood gates clay ayala sawyer vazquez \
    dickerson hodge acosta flynn espinoza nicholson monroe wolf morrow kirk randall whitaker oconnor skinner ware \
    molina kirby huffman bradford gilmore dominguez oneal bruce lang combs kramer heath hancock gallagher gaines \
    shaffer wiggins mathews mcclain fischer wall melton hensley bond dyer grimes contreras wyatt baxter snow mosley \
    shepherd larsen hoover beasley glenn petersen whitehead meyers garrison shields horn savage olsen schroeder \
    hartman woodard mueller kemp deleon booth patel calhoun wiley eaton cline navarro harrell lester humphrey parrish \
    duran hutchinson hess dorsey bullock robles beard dalton avila vance rich blackwell york johns blankenship \
    trevino salinas campos pruitt moses callahan golden montoya hardin guerra mcdowell carey stafford gallegos henson \
    wilkinson booker merritt miranda atkinson orr decker hobbs preston tanner knox pacheco stephenson glass rojas \
    serrano marks hickman english sweeney strong prince mcclure conway roth maynard farrell lowery hurst nixon weiss \
    trujillo ellison sloan juarez winters mclean randolph leon boyer villarreal mccall gentry carrillo kent ayers \
    shannon sexton pace hull leblanc browning velasquez leach chang house sellers herring noble foley bartlett \
    mercado landry durham walls barr mckee bauer rivers everett bradshaw pugh velez rush estes dodson morse sheppard \
    weeks camacho bean barron livingston middleton spears branch blevins kerr mcconnell hatfield harding solis \
    herman frost giles blackburn pennington woodward finley mcintosh koch best solomon mccullough dudley nolan \
    blanchard rivas brennan mejia kane benton joyce buckley haley valentine maddox russo mcknight buck moon mcmillan \
    crosby berg dotson mays roach church chan richmond meadows faulkner oneill knapp kline barry ochoa jacobson avery \
    hendricks horne shepard hebert cherry cardenas mcintyre waller holman donaldson cantu terrell morin gillespie \
    fuentes tillman sanford bentley peck salas rollins gamble dickson cabrera cervantes howe hinton hurley spence \
    zamora yang mcneil suarez petty gould mcfarland sampson carver bray rosario macdonald stout hester melendez \
    dillon farley hopper galloway potts bernard joyner stein aguirre osborn mercer bender franco rowland sykes \
    pickett crane sears mayo dunlap hayden wilder mckay coffey mccarty ewing cooley vaughan bonner cotton holder \
    stark ferrell cantrell fulton lynn calderon pollard hooper burch mullen fry riddle levy duke odonnell britt \
    daugherty berger dillard alston jarvis frye riggs chaney odom duffy fitzpatrick valenzuela merrill mayer alford \
    mcpherson acevedo donovan barrera cote reilly compton mooney mcgowan craft cleveland clemons wynn nielsen baird \
    stanton snider rosales bright witt stuart hays holden rutledge kinney clements castaneda slater hahn emerson \
    conrad burks delaney pate lancaster sweet tyson sharpe whitfield talley macias irwin burris ratliff mccray madden \
    kaufman goff bolton mcfadden levine byers kirkland kidd workman carney mcleod holcomb finch burt hendrix sosa \
    haney franks sargent nieves downs rasmussen bird hewitt lindsay foreman valencia vinson dejesus hyde forbes \
    gilliam guthrie wooten huber barlow boyle mcmahon buckner rocha puckett langley knowles cooke velazquez whitley \
    rossi bianchi ricci romano colombo greco bruno ferrari esposito martini russo gallo costa fontana conti marino \
    giordano rizzo lombardi moretti barbieri dupont durand dubois lefebvre leroy moreau laurent simon michel petit \
    lambert bonnet girard roux fournier morel mercier blanc guerin muller schmitt schulz hoffmann koch richter \
    klein wolf schroder neumann schwarz zimmermann braun kruger hofmann hartmann lange werner krause meier lehmann \
    maier ivanov ivanova petrov petrova smirnov smirnova sokolov popov kuznetsov novak horvat kowalski nowak \
    wisniewski jansen janssen devries bakker visser smit meijer mulder bos vos peters hendriks dekker brouwer \
    nielsen hansen pedersen andersen johansson karlsson nilsson eriksson larsson olsson persson svensson gustafsson \
    director engineer manager chief officer executive president vice senior junior specialist consultant marketing \
    design designer finance financial international business communications communication digital editor principal \
    analyst assistant associate administrator architect artist scientist technical technology partner founder \
    cofounder ceo cfo cto coo cmo cio vp head lead product project sales strategy strategic operations development \
    developer software research relations public investor creative content media social client customer success \
    information intelligence engineering services service solutions global regional country general deputy advisor \
    adviser board member chairman chairwoman chair committee professor lecturer visiting fellow editorial writer \
    speaker guest keynote panelist moderator volunteer staff press attendee delegate organizer sponsor team leader \
    officer coordinator supervisor intern trainee owner managing account accounting human resources talent legal \
    counsel compliance risk security data science scientist physician nurse teacher student university institute \
    foundation association company group limited inc ltd llc corporation of and the for
    """
}

/// İki dilin harf üçlülerinden (trigram) öğrenilmiş basit bir olasılık modeli.
private struct TrigramModel {
    private var tr: [String: Double] = [:]
    private var fr: [String: Double] = [:]
    private var trTotal = 0.0
    private var frTotal = 0.0
    private let vocab = 30.0 * 30.0 * 30.0

    init(turkish: [String], foreign: [String]) {
        for w in turkish { for g in TrigramModel.grams(w) { tr[g, default: 0] += 1; trTotal += 1 } }
        for w in foreign { for g in TrigramModel.grams(w) { fr[g, default: 0] += 1; frTotal += 1 } }
    }

    static func grams(_ w: String) -> [String] {
        let chars = Array("^" + w + "$")
        guard chars.count >= 3 else { return [] }
        return (0...(chars.count - 3)).map { String(chars[$0..<($0 + 3)]) }
    }

    /// Pozitif: Türkçeye benziyor, negatif: yabancıya. -4…4 aralığında.
    func score(_ key: String) -> Double {
        let gs = TrigramModel.grams(key)
        guard !gs.isEmpty else { return 0 }
        var sum = 0.0
        for g in gs {
            let pt = ((tr[g] ?? 0) + 0.5) / (trTotal + 0.5 * vocab)
            let pf = ((fr[g] ?? 0) + 0.5) / (frTotal + 0.5 * vocab)
            sum += log(pt / pf)
        }
        let avg = sum / Double(gs.count)
        return max(-4, min(4, avg * 2.5))
    }
}
