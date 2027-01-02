# Yaka Kartı Üretici

İsimsiz bir kart tasarımını ve Excel listesini alıp tüm yaka kartlarını baskıya hazır tek bir
PDF olarak üreten macOS uygulaması. İnternet gerekmez; bağlantı varsa
yalnızca açılışta yeni sürüm olup olmadığına bakar.

![Uygulamanın ekran görüntüsü](Ornekler/ekran-goruntusu.png)

## Özellikler

- PNG, JPG ya da PDF tasarım; mm ve DPI olarak kart ölçüsü
- Excel (.xlsx) listesinden Ad Soyad, Unvan ve isteğe bağlı Kurum
- Taşmayan, gerektiğinde iki satıra bölünen ve kendiliğinden küçülen metin
- Türkçe büyük harf kuralları (İ/I) ve yabancı isimleri ayırt etme
- Baskı için CMYK PDF, dijital için küçük RGB PDF ya da her kart için ayrı JPG
- Elle sayfa ekleme, tek kart düzeltme, tek kartı PDF ya da JPG kaydetme
- Tasarımı, ayarları ve isim listesini birlikte saklayan `.yakakarti` şablonları

## Kurulum

macOS 13 ve üzeri gerekir; Apple Silicon ve Intel Mac'ler desteklenir.

1. Bu sayfadaki **Releases** bölümünden `Yaka-Karti-Uretici.dmg` dosyasını indirin.
2. DMG'yi açıp uygulamayı **Applications (Uygulamalar)** klasörüne sürükleyin.
3. İlk açılıştaki macOS uyarısı ve kullanım için [KULLANIM.md](KULLANIM.md) dosyasına bakın.

## Kaynaktan derleme

Yalnızca Xcode Command Line Tools gerekir, harici kütüphane kullanılmaz:

```bash
./build.sh
```

Çıktı: `dist/Yaka Kartı Üretici.app`

## Örnek dosyalar

`Ornekler` klasöründeki tasarım ve Excel listesi denemek içindir; isimler uydurmadır.
