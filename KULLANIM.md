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
- **Sağda Sayfalar:** tüm kartların küçük görselleri. Her görselin yanında **PDF** düğmesi
  yalnızca o sayfayı PDF olarak kaydeder. Üstteki **Yeni Sayfa** elle doldurulacak boş bir
  kart ekler.
- **Sol altta Üret düğmesi:** tüm kartları tek PDF'e kaydeder.
- **Üst çubukta:** **Şablonlar** menüsü, **Nasıl kullanılır?** ve **Açık / Koyu** görünüm düğmesi
  (seçim hatırlanır).

Dosyaları (tasarım, Excel ya da şablon) pencereye sürükleyip bırakarak da açabilirsiniz.

## Adım adım

1. **Tasarım** — İsimsiz tasarımı seçin ya da sürükleyin (PNG, JPG ya da PDF).
   Genişlik, yükseklik (mm) ya da DPI'dan birini girip Enter'a basın; diğerleri görselin
   piksel boyutuna göre kendiliğinden hesaplanır.
2. **Liste** — Excel (.xlsx) dosyasını seçin: 1. sütun Ad Soyad, 2. sütun Unvan.
   İlk satır başlıksa ("Ad Soyad", "Unvan" vb.) ve boş satırlar otomatik atlanır.
3. **Yazı**
   - **Metin alanı:** önizlemedeki kesikli mavi kutuyu sürükleyin, köşelerinden boyutlandırın.
     **Yatay** (Sola / Ortala / Sağa) ve **Dikey** (Üste / Ortala / Alta) hizayı seçin.
     **Alanı ortala** kutuyu kartın tam yatay ortasına getirir.
   - **Ayarlanan alan:** stilini değiştireceğiniz alanı (İsim / Unvan) seçin.
   - **Stil:** Font (isim ve unvana birlikte), Kalınlık, Punto (en büyük boyut; sığmazsa
     küçülür), Renk (renk kutusu, HEX kodu ya da damlalıkla tasarımdan seçme), Harfler,
     Harf aralığı ve "Sığmazsa iki satıra böl".
4. **Tek karta düzeltme / yeni kişi** — Önizlemenin altındaki **Ad Soyad** ve **Unvan**
   kutularına yazılan yalnızca o karta uygulanır. Seçili harf dönüşümü yazarken de uygulanır
   ("TÜMÜ BÜYÜK" seçiliyse küçük yazsanız da kartta büyük görünür). Listede olmayan biri için
   sağdaki **Yeni Sayfa**'ya tıklayın, adını ve unvanını yazın. Elle eklenen sayfalar çöp
   kutusu düğmesiyle silinebilir, yeni bir Excel yüklendiğinde de korunur. Boş bırakılan
   yeni sayfalar PDF'e eklenmez.
5. **Üret** — Önce PDF türünü seçin, sonra kaydedileceği yeri. Her sayfa bir karttır, sayfa
   boyutu kart ölçüsü kadardır. Bitince dosya Finder'da gösterilir.
   - **Baskı:** tasarım yüklediğiniz kalitede kalır; matbaa ve yazıcı için.
   - **Dijital:** WhatsApp ve e-posta için küçük dosya. Tasarım ekrana uygun boyuta (uzun kenar
     en çok 2000 piksel) ve ekran renklerine çevrilir. Dosya adına "- Dijital" eklenir.
   - İsim ve unvan iki türde de vektördür. Sağdaki tek sayfa **PDF** düğmeleri de bu seçimi kullanır.
   - Uygulama her açılışta **Baskı** seçili başlar.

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

- Şablonlar **Belgeler › Yaka Kartı Şablonları** klasörüne kaydedilir; klasör ilk
  kayıtta kendiliğinden oluşur.
- **Şablonlar › Şablon Aç…** bu klasörü açar. Menüde ve açılış ekranında son şablonlar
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

- Metin hiçbir kartta metin alanının dışına taşmaz; isim ile unvan üst üste binmez.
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
