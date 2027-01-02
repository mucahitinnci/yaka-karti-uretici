# Yaka Kartı Üretici — Kullanım Notu

İsimsiz bir kart tasarımını ve Excel listesini alıp tüm yaka kartlarını tek seferde,
baskıya hazır tek bir PDF olarak üretir. Çalışmak için internet, hesap
ya da abonelik gerekmez. macOS 13 ve üzeri, Apple Silicon ve Intel Mac'lerde çalışır.

## Kurulum

1. `Yaka Kartı Üretici.dmg` dosyasına çift tıklayın.
2. Açılan pencerede **Yaka Kartı Üretici** simgesini **Applications (Uygulamalar)** klasörüne
   sürükleyin.
3. Uygulamayı Uygulamalar klasöründen açın.

Uygulama Apple'a kayıtlı bir geliştirici sertifikasıyla imzalanmadığı için, başka bir Mac'te
ilk açılışta macOS uyarı verir. Bir kez izin vermek yeterlidir:

- **macOS 15 ve üzeri:** uyarıyı **Bitti** ile kapatın. **Sistem Ayarları › Gizlilik ve Güvenlik**
  sayfasını açın, aşağı inin, "Yaka Kartı Üretici" yazısının yanındaki **Yine de Aç**'a tıklayın
  ve Mac parolanızla onaylayın.
- **macOS 13 ve 14:** uygulamaya **sağ tıklayın → Aç**, çıkan pencerede yine **Aç**'ı seçin.

## Ekran

- **Solda üç adım:** 1 Tasarım · 2 Liste · 3 Yazı. Bir adıma tıklayınca yalnızca o adımın
  ayarları görünür. Tamamlanan adımlar yeşil onay işaretiyle gösterilir.
- **Ortada büyük önizleme:** üstteki çubukta isim arama ve kartlar arasında geçiş okları,
  altta o kartın **Ad Soyad** ve **Unvan** kutuları var.
- **Sağda Sayfalar:** tüm kartların küçük görselleri. Her görselin altındaki **PDF** ve
  **JPG** düğmeleri yalnızca o kartı kaydeder. Üstteki **Yeni Sayfa** elle doldurulacak boş bir
  kart ekler.
- **Sol alttaki düğme:** sıradaki adıma götürür (İsim listesi → Yazı ayarları). Son adımda **Üret** olur ve
  tüm kartları PDF ya da JPG olarak kaydeder. Liste yüklenmeden yazı ayarlarına geçilemez.
- **Üst çubukta:** **Şablonlar** menüsü, **Nasıl kullanılır?** ve **Açık / Koyu** görünüm düğmesi
  (seçim hatırlanır).

Dosyaları (tasarım, Excel ya da şablon) pencereye sürükleyip bırakarak da açabilirsiniz.

## Adım adım

1. **Tasarım** — İsimsiz tasarımı seçin ya da sürükleyin (PNG, JPG ya da PDF).
   Genişlik, yükseklik (mm) ya da DPI'dan birini girip Enter'a basın; diğerleri görselin
   piksel boyutuna göre kendiliğinden hesaplanır.
2. **Liste** — Excel (.xlsx) dosyasını seçin: 1. sütun Ad Soyad, 2. sütun Unvan, varsa
   3. sütun **Kurum**. Üçüncü sütun yoksa ya da boşsa kartta yalnızca isim ve unvan görünür.
   Unvan ya da kurum hücresi boşsa veya yalnızca "-" gibi bir işaret varsa o satır karta hiç basılmaz.
   Üçüncü sütunda telefon, e-posta ya da numara varsa karta basılmaz.
   Başlık satırı ("Ad Soyad", "Unvan", "الاسم" vb.), üstündeki liste adı ve boş satırlar otomatik atlanır.
3. **Yazı**
   - **Metin alanı:** önizlemedeki kesikli mavi kutuyu sürükleyin, köşelerinden boyutlandırın.
     **Yatay** (Sola / Ortala / Sağa) ve **Dikey** (Üste / Ortala / Alta) hizayı seçin.
     **Alanı ortala** kutuyu kartın tam yatay ortasına getirir.
   - **Ayarlanan alan:** stilini değiştireceğiniz alanı (İsim / Unvan / Kurum) seçin.
   - **Stil:** Font (bütün alanlara birlikte), Kalınlık, Punto (en büyük boyut; sığmazsa
     küçülür), Renk (renk çarkı, Siyah/Beyaz kısayolu, renk kodu ya da damlalıkla tasarımdan seçme), Harfler,
     Harf aralığı ve "Sığmazsa iki satıra böl".
4. **Tek karta düzeltme / yeni kişi** — Önizlemenin altındaki **Ad Soyad**, **Unvan**
   ve **Kurum** kutularına yazılan yalnızca o karta uygulanır. Seçili harf dönüşümü yazarken de uygulanır
   ("TÜMÜ BÜYÜK" seçiliyse küçük yazsanız da kartta büyük görünür). Listede olmayan biri için
   sağdaki **Yeni Sayfa**'ya tıklayın, adını ve unvanını yazın. Elle eklenen sayfalar çöp
   kutusu düğmesiyle silinebilir, yeni bir Excel yüklendiğinde de korunur. Boş bırakılan
   yeni sayfalar PDF'e eklenmez.
5. **Üret** — Düğmeye basın, türü seçin, sonra kaydedileceği yeri gösterin.
   - **PDF · Baskı için:** matbaa için tek PDF. Tasarım ve yazılar baskı renklerine (CMYK) çevrilir, siyah ve
     gri yazılar yalnızca siyah mürekkeple basılır. Tasarım tam çözünürlükte kalır.
   - **PDF · Dijital için:** WhatsApp ve e-posta için küçük, ekran renklerinde (RGB) tek PDF. Tasarımın uzun
     kenarı en çok 2000 piksel olur.
   - Bitince sol altta dosyanın adı ve kaydedildiği yer yazar; klasör açılmaz.
   - **JPG:** seçtiğiniz yerde yeni bir klasör açılır, her kart kişinin adıyla ayrı resim olarak
     kaydedilir. Aynı isimler "Ad 2" diye numaralanır.
   - Tek bir kart için sağdaki görselin altındaki **PDF** (Baskı ya da Dijital) veya **JPG**
     düğmesini kullanın.

### Baskı PDF'i hakkında

- Renk profili FOGRA39'dur (Avrupa'da ve Türkiye'de yaygın kuşe baskı standardı). Bu profil Adobe
  uygulamalarıyla gelir; Mac'te yoksa macOS'un genel CMYK profili kullanılır.
- Çok parlak ekran renkleri (canlı mavi, yeşil, pembe) baskıda daha mat çıkar; bu CMYK'nın sınırıdır.
- Zaten CMYK olan görseller ve PDF olarak yüklenen tasarımlar kendi renkleriyle kalır.
- Kesim için taşma payı eklenmez. Matbaa isterse (genelde her kenardan 3 mm) tasarımı o payla
  hazırlayın.

## Harf dönüşümü ve yabancı isimler

"TÜMÜ BÜYÜK" seçildiğinde her kelimenin Türkçe mi yabancı mı olduğuna bakılır:

| Listede            | Kartta             |
|--------------------|--------------------|
| ismail ışık        | İSMAİL IŞIK        |
| Ali Demirci        | ALİ DEMİRCİ        |
| William Smith      | WILLIAM SMITH      |
| Jennifer Yılmaz    | JENNIFER YILMAZ    |
| Senior Director    | SENIOR DIRECTOR    |

Karar şu sırayla verilir: Türkçeye özgü harfler (ç, ğ, ı, ş, İ); yaklaşık 1500 Türkçe ve
1500 yabancı ad, soyad ve unvan kelimesi; Türkçede olmayan harfler (w, q, x, é, ñ…) ve
gruplar (th, ch, sh, ck…); sözlükte olmayan kelimeler için harf dizilimine bakan bir tahmin;
son olarak aynı satırdaki diğer kelimeler. Sözlükteki Türkçe isimlerde i/ı noktası da
düzeltilir ("Ismail" → "İSMAİL", "Irmak" → "IRMAK").

Hiç görmediği isimlerle yapılan testte Türkçe kelimelerin tamamı, yabancı kelimelerin
yaklaşık %90'ı doğru çıktı. Yanlış tahmin edilen bir isim olursa önizlemenin altındaki
**Ad Soyad** kutusundan o kartı düzeltin.

## Şablonlar

- **⌘S** (ya da Şablonlar › Şablonu Kaydet) nereye kaydedileceğini sorar:
  - **Şablonlarım:** uygulamanın kendi şablon klasöründe durur (Belgeler › Yaka Kartı
    Şablonları).
  - **Masaüstü** ya da **Başka klasör…**
  - Bir şablon açıksa **Açık şablonu güncelle** (Enter) onu olduğu yerde günceller.
- Nereye kaydedilirse kaydedilsin son şablonlar açılış ekranında ve Şablonlar menüsünde görünür.
- **Şablonlar › Şablon Aç…** Şablonlarım klasöründen başlar. Menüde ve açılış ekranında son şablonlar
  da listelenir; tek tıkla açılır.
- Finder'da bir `.yakakarti` dosyasına **çift tıklayınca** uygulama açılır ve şablon yüklenir.
- Şablonda tasarım, ölçü, DPI, metin alanı, hizalama, tüm stiller, **isim listesi, tek karta
  yapılan düzeltmeler ve elle eklenen sayfalar** saklanır. Şablonu açınca kaldığınız yerden
  devam edersiniz. Sonradan yaptığınız değişiklikler için şablonu yeniden kaydedin.
- Yeni bir etkinlikte şablonu açıp yeni Excel'i yükleyin; eski liste onunla değişir (elle
  eklenen sayfalar kalır, istemediğinizi çöp kutusuyla silin).
- Şablon dosyası isimleri de içerir; başkasına gönderirken bunu göz önünde bulundurun.
- 1.2'den önce kaydedilen şablonlarda liste yoktur: şablonu açın, Excel'i yükleyin ve bir kez
  yeniden kaydedin.
- Kısayollar: ⌘O şablon aç, ⌘S şablonu kaydet.

## Güncellemeler

- Uygulama açılırken internet varsa GitHub'daki son sürüm numarasına bakar. Yeni sürüm varsa
  pencerenin üstünde **Yeni sürüm var** şeridi çıkar; yoksa ya da internet yoksa bir şey görünmez.
- **İndir**'e tıklayın, çalışmanızı kaydedip uygulamayı kapatın, inen DMG'deki uygulamayı
  Applications (Uygulamalar) klasörüne sürükleyip **Değiştir** deyin. Şablonlarınız silinmez.
- Bu kontrolde isim listesi, tasarım ya da şablon gönderilmez.
- Bildirim 1.3 sürümüyle geldi; daha eski sürümlerin bir kez elle güncellenmesi gerekir.

## Bilinmesi gerekenler

- Metin hiçbir kartta metin alanının dışına taşmaz; isim, unvan ve kurum üst üste binmez.
  Unvan ismin en çok %60'ı, kurum unvanın en çok %80'i kadar olur; uzun isim küçülürse onlar da aynı oranda küçülür.
- PDF'te metin vektördür, font dosyaya gömülür; Türkçe karakterler aranabilir ve
  kopyalanabilir. Arka plan dosyaya bir kez gömülür, 500 kartlık PDF bile küçük kalır.
- PDF tasarım yüklerseniz yalnızca ilk sayfası kullanılır ve vektör olarak kalır.
- Şablondaki font başka bir Mac'te yoksa uyarı verilir ve Helvetica Neue kullanılır.
- Eski `.xls` dosyaları desteklenmez; Excel'de **Farklı Kaydet → .xlsx** ile dönüştürün.

## Geliştiriciler için

- `YakaKarti.xcodeproj` Xcode ile açılıp derlenebilir (Swift + SwiftUI, hedef macOS 13).
- Xcode olmadan derlemek için: `./build.sh` → `dist/Yaka Kartı Üretici.app`
  (arm64 + x86_64 evrensel ikili, yalnızca Command Line Tools gerekir).
- Hiçbir harici kütüphane kullanılmaz.
