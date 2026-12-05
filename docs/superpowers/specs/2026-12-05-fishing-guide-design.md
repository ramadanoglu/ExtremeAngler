# Fishing Guide + harita etiketi: tasarım

Tarih: 2026-12-05 · Durum: taslak, onay bekliyor

## Amaç ve neden

Extreme Angler 120-130 indirmeye ulaştı ve olumlu geri dönüşler alıyor. Oyuncular yine de iki soruyu sormak için Wowhead'e gidiyor:

1. Bu zone'da balık tutmak için kaç skill gerekiyor?
2. Bir sonraki skill aralığını hangi zone'da kasmalıyım?

Bu sürümle iki soru da addon'un içinde cevaplanacak. Ayrıca WoW Forever'ın yeni zone'ları (Riverglades, Shen'dralas, Zephras Isle, Mount Hyjal, Valanaar vb.) için ortada neredeyse hiç balıkçılık verisi yok. Wowhead'de de yok. Addon bu boşluğu oyuncunun kendi yakaladıklarından öğrenerek dolduracak.

## Hedefler

- Addon'un içinde bir **Fishing Guide** penceresi olacak:
  - **Zones** sekmesi: her zone'un minimum skill'i, kaçışların bittiği skill ve o zone'da çıkan balıklar. Liste oyuncunun mevcut (efektif) skill'ine göre renklenecek ve "sana uygun" zone'lar öne çıkacak.
  - **Fish** sekmesi: balık adına göre arama yapılacak, sonuçta balığın çıktığı zone'lar ve gereken skill görünecek.
- **Dünya haritasında** her zone için fishing skill bilgisi görünecek.
- **Yeni zone'lar için öğrenme:** zone başına ve skill'e göre yapılan cast, yakalama ve kaçış sayıları tutulacak. Rehber, sabit veri olmayan zone'larda bu öğrenilmiş veriyi gösterecek.

## Kapsam dışı

- Oyuncular arası veri paylaşımı (addon mesajları, sync). Bunu ileriki bir sürüme bırakıyoruz. Veri yapısı paylaşıma uygun kurulacak ama bu sürümde ağ kodu olmayacak.
- Havuz (pool) konumları, harita pinleri, rota çizimi.
- Balıkların saat ve mevsime bağlı olması (Classic'te Raw Summer Bass gibi balıklar var). Bu bilgi sadece balık satırında not olarak yazılabilir, filtre olmayacak.
- Subzone düzeyinde veri. Birkaç istisnası var ama v1 zone düzeyinde kalacak.

## Kesinlikle olmaması gerekenler

- **Hiçbir otomasyon olmayacak.** Rehber sadece bilgi gösterir. Waypoint koymaz, hareket ettirmez, cast atmaz.
- **Yanlış bilgi kesin bilgi gibi gösterilmeyecek.** Öğrenilmiş ya da topluluktan gelen değerler her zaman kaynağıyla birlikte etiketlenecek ("learned from your catches", "community report"). Wowhead'den daha güvensiz bir rehber, rehber olmamasından kötüdür.
- **Performans ve bellek sorunu çıkmayacak.** Veri tablosu küçük olacak. Rehber penceresi açılana kadar hiçbir şey oluşturulmayacak (lazy). Harita hook'u kapalıyken hiç iş yapmayacak.

## Kısıtlar

- Addon metni %100 İngilizce olacak (kullanıcıyla sohbet Türkçe).
- WoW Forever client 1.60.1, Interface 16001, mainline tarzı API.
- Modül yapısı korunacak: `build.sh` içindeki `MODULES` listesi ve `.toc` sırası güncellenecek. Bundled build'de modüller tek dosyada birleşiyor.
- Mevcut olay sistemi kullanılacak: oyun olayları için `ns.On`, modüller arası mesajlar için `ns.Listen`/`ns.Fire`. Sleep mode (`ns.SetEventsActive`) addon kapalıyken öğrenme olaylarını da durdurmalı.
- Sabit veride zone anahtarı `uiMapID` olacak (dile bağlı değil). Mevcut `stats.zones` zone **adıyla** tutuluyor ve olduğu gibi kalacak. Yeni öğrenme verisi `uiMapID` ile tutulacak.
- Yakalamalar `CHAT_MSG_LOOT` ile sayılmaya devam edecek (Leatrix fast loot uyumluluğu).

## Seçilen yaklaşım

Değerlendirilen yaklaşımlar:

1. **Sadece sabit tablo.** Vanilla Wowhead Classic verisi gömülür, yeni zone'lar elle doldurulur ya da "unknown" yazar. En basiti bu, ama oyuncuların en çok ihtiyaç duyduğu yeni zone'lar boş kalır.
2. **Sabit tablo + kişisel öğrenme. SEÇİLDİ.** Vanilla için sabit veri kullanılır. Bütün zone'larda oyuncunun cast, yakalama ve kaçış verisi skill aralığına göre kaydedilir. Sabit veri yoksa ya da eksikse rehber öğrenilmiş veriyi gösterir. Yeni zone'ları kapsayan tek yol bu ve 3. yola geçişe kapı açık bırakıyor.
3. **2 + oyuncular arası paylaşım.** Veri en hızlı bu yolla dolar, ama senkronizasyon, hatalı veri ve kanal spam'i gibi riskleri var. Sonraki bir sürüme ertelendi.

Kullanıcı 2. yolu seçti.

## Tasarım

### 1. Veri: `Data.lua` (yeni modül)

```lua
-- [uiMapID] = { min, clean, fish = { itemID, ... }, src = "wowhead"|"community", note = "..." }
ns.FishData.zones = {
  [1429] = { min = 1,   clean = 25,  fish = { 6291, 6303, ... }, src = "wowhead" }, -- Elwynn Forest
  [1434] = { min = 130, clean = 205, fish = { ... },              src = "wowhead" }, -- Stranglethorn Vale
  ...
}
```

- `min`: zone'da yakalama yapılabilen en düşük skill. Altında her şey kaçar.
- `clean`: kaçışların bittiği skill. Wowhead Classic zone sayfalarındaki "Fishing: X/Y" değerleri.
- `fish`: o zone'da sık çıkan balıkların itemID listesi, en sık çıkandan başlayarak. En fazla 6-8 tane. Çöp eşyalar ve sandıklar dahil edilmeyecek.
- Kaynak: vanilla zone'lar için Wowhead Classic. Instance'lar ve göller gibi zone dışı yerler kapsam dışı (istisna: kullanıcının istediği bir yer olursa).
- Yeni zone'lar: güvenilir bir kaynak yoksa tabloya **girmeyecek**. Rehberde "No data yet" yazacak ve sadece öğrenilmiş veri gösterilecek. Bilinen topluluk raporları (ör. Riverglades / Powderfuse Port "210 + lure") `src = "community"` ve `note` ile girilebilir. UI bunları "community report" diye etiketleyecek.
- **Bilinen yeni zone listesi**: `ns.FishData.newZones = { uiMapID, ... }` tablosu tutulacak, değer içermeyecek. Rehberdeki zone listesi üç kaynağın birleşimi olacak: sabit tablo, `newZones` ve oyuncunun öğrenilmiş verisi olan her zone. Böylece yeni zone'lar oyuncu hiç gitmemiş olsa bile "No data yet" satırıyla görünür. Şehirler ve suyu olmayan zone'lar listeye girmez. `newZones` ID'leri oyunda doğrulanacak.
- Zone adı tabloda tutulmayacak. Çalışma anında `C_Map.GetMapInfo(id).name` ile alınacak (lokalizasyonla da uyumlu olur).
- Balık adı ve ikonu çalışma anında `C_Item` ile alınacak. Item cache'te yoksa `Item:CreateFromItemID(id):ContinueOnItemLoad` ile yüklenecek.

### 2. Öğrenme: `Stats.lua` içinde

Kaydedilen veri:

```lua
ns.db.learn = {
  [uiMapID] = {
    [bucket] = { c = casts, k = catches, e = escapes },  -- bucket = floor(effectiveSkill / 25) * 25
    items = { [itemID] = count },  -- yakalanan eşyalar; gri (çöp) kalite hariç, en fazla 15
  },
}
```

- `effectiveSkill` = rank + modifier (lure ve olta bonusu). Classic'te kaçış kontrolü efektif skill ile yapılıyor.
- **Cast**: mevcut `FISH_START` olayı.
- **Yakalama**: mevcut `CATCH` olayı. Yalnızca cast'in ilk loot mesajı sayılır, mevcut mantık zaten böyle çalışıyor.
- **Kaçış**: oyunun "Your fish got away!" hatası. `UI_ERROR_MESSAGE` olayında `ERR_FISH_ESCAPED` global string'i ile eşleşecek. "No fish are hooked." (`ERR_FISH_NOT_HOOKED`, oyuncu geç bastı) kaçış **sayılmayacak**, çünkü skill'le ilgisi yok.
- Zone kimliği: `C_Map.GetBestMapForUnit("player")` çağrılacak. Sonuç zone tipinde değilse (ör. alt harita ya da micro-dungeon) parent'lara çıkarak zone tipindeki haritaya ulaşılacak.
- Öğrenilmiş verinin yorumu (`Stats.Learned(mapID)`):
  - `observedMin`: yakalama yapılan en düşük bucket.
  - `observedClean`: üzerinde yeterli örnek olan (≥ 10 cast) ve kaçışın 0 olduğu en düşük bucket.
  - Örnek sayısı az olduğunda değer gösterilir ama "few samples" diye işaretlenir.
- Sabit veri ile öğrenilmiş veri çelişirse sabit veri gösterilir, öğrenilmiş veri alt satırda "your data" olarak görünür. Hiçbiri gizlenmez.
- `items`: yeni zone'ların balık listesi buradan gelir. Hover tooltip'i ve Fish sekmesi için kullanılır. Mevcut `stats.zones` (zone adıyla tutulan, reset'le silinen, çöp de içeren tablo) rehberde kullanılmayacak. Fish sekmesi sabit `fish` listeleri ile `learn[*].items` listelerini birleştirir.
- `/ea reset` öğrenilmiş veriyi **silmeyecek**. Reset istatistikleri sıfırlar, rehber bilgisini değil. Öğrenilmiş veri ayrı bir komutla silinir: `/ea reset guide`.

### 3. Fishing Guide penceresi: `Guide.lua` (yeni modül)

Açma yolları: `/ea guide` komutu, stats panelinin başlığına eklenen küçük bir kitap ikonu ve Keybindings menüsünde "Toggle Fishing Guide" (Bindings.xml).

Pencere mevcut panelin görsel dilini kullanacak (aynı backdrop, ACCENT rengi, font'lar). Taşınabilir olacak, ESC ile kapanacak (`UISpecialFrames`).

```
┌─ Fishing Guide ───────────────────────── [Zones] [Fish] ─ x ┐
│ Your skill: 142 (+25 lure = 167)                            │
│ Best for you now: Wetlands, Hillsbrad, Ashenvale            │
├─────────────────────────────────────────────────────────────┤
│ Zone                  Min   No escape   Fish                │
│ ● Elwynn Forest         1     25        [ic][ic][ic]        │ gri: çok kolay
│ ● Wetlands             55    130        [ic][ic][ic][ic]    │ yeşil: rahat
│ ● Stranglethorn Vale  130    205        [ic][ic][ic][ic]    │ sarı: kaçış olur
│ ● Azshara             205    280        [ic][ic][ic]        │ kırmızı: skill yetmez
│ ● Riverglades           ?      ?        your data: 210+ ok  │ öğrenilmiş / bilinmiyor
└─────────────────────────────────────────────────────────────┘
```

- **E'nin tanımı**: E = rank + bu karakterin çantasında ve üstünde bulunan **en iyi olta bonusu + en iyi lure bonusu**. Bunları `Gear.lua` zaten buluyor. Böylece rehber şehirde de balık başında da aynı sonucu verir. Başlıkta dağılım yazar: "Your skill: 142 · with your best pole + lure: 167". Harita satırı da aynı E'yi kullanır.
- **Renk kuralı** (yalnızca `min`/`clean` değeri olan zone'lar, yani sabit tablodaki ya da `community` kaynaklı zone'lar):
  - kırmızı: E < min
  - sarı: min ≤ E < clean
  - yeşil: E ≥ clean ve E < clean + 75
  - gri: daha yüksek
- **Sadece öğrenilmiş verisi olan zone'lar** eşik değeri gibi gösterilmeyecek. Öğrenilmiş sayılar "bu skill'de işe yaradı" demek, eşiğin kendisi değil. Bu zone'larda Min ve No escape sütunlarında "?" yazar, satır mavi "your data" rengiyle gösterilir ve özet olarak "caught at 175+, no escapes at 200+ (your data)" yazar. Kırmızı/sarı/yeşil renk almazlar ve "Best for you now" listesine girmezler. Sıralamada `observedMin` değerine göre yerleşirler ama işaretleri ayrıdır. Harita satırı da "Your data: caught at 175+" der.
- **"Best for you now"**: yeşil zone'lar içinde `clean` değeri en yüksek olan 3 zone. Classic'te skill artış şansı zone'a bağlı değil. Önemli olan kaçışsız tutmak ve daha değerli balıklar, o yüzden en zor "rahat" zone'lar seçiliyor.
- **Sıralama**: `min` değerine göre artan. Verisi olmayan zone'lar en altta. Oyuncunun bulunduğu zone vurgulanacak.
- **Satıra hover**: zone'un tam balık listesini gösteren bir tooltip (isim, kalite rengi), kaynak etiketi ve öğrenilmiş veri özeti ("Your data: 84 casts, 3 escapes at 150-174").
- **Balık ikonuna hover**: standart item tooltip'i.
- **Fish sekmesi**: üstte bir arama kutusu, altta bütün bilinen balıkların listesi (sabit veri + oyuncunun yakaladıkları). Bir balığa tıklanınca çıktığı zone'lar ve her birinin min/clean değeri listelenir.
- Fraksiyon filtresi yok. Bütün zone'lar listelenir.

### 4. Harita etiketi: `Guide.lua` içinde

- **Zone haritası açıkken**: haritanın bir köşesine küçük bir satır eklenir, örneğin "Fishing 130 / 205 · You: 167 (escapes likely)". Satır renk kuralına göre renklenir.
- **Kıta haritasında zone'un üzerine gelince**: oyunun gösterdiği zone ad etiketinin altına fishing satırı eklenir. Builder en uygun hook'u bulacak (area label data provider ya da `C_Map.GetMapInfoAtPosition` ile imlecin altındaki zone). Şart şu: iş sadece imleç hareket ettiğinde yapılacak ve harita kapalıyken hiç kod çalışmayacak.
- Bu davranış ayarlardan kapatılabilecek: "Show fishing skill on the world map" (varsayılan açık).

### 5. Ayarlar ve komutlar

- Options paneline gelecekler: "Show fishing skill on the world map" seçeneği ve bir "Open Fishing Guide" butonu.
- Yeni slash komutları: `/ea guide` ve `/ea reset guide`. Yardım listesi güncellenecek.
- CHANGELOG ve README güncellenecek. Rehber, README'de "Smart Cast"ten sonraki öne çıkan özellik olarak yer alacak.

## Kullanıcının kararları

- Yaklaşım 2 seçildi: sabit veri + kişisel öğrenme, paylaşım yok.
- Zone kapsamı: vanilla zone'lar + WoW Forever'ın yeni zone'ları (Shen'dralas, Riverglades vb.).

## Benim kararlarım (düzeltilebilir)

- Sürüm: **1.2.0**. 1.1.0 kendi içeriğiyle ayrı olarak yayınlanabilsin diye. Kod yine de `dev/1.1.0` üzerinden ayrılan yeni bir branch'te yazılacak.
- Bucket genişliği 25 skill, "clean" eşiği için gereken örnek sayısı ≥ 10 cast.
- Öğrenilmiş veri `/ea reset` ile silinmeyecek.
- Yeni zone'lar `newZones` listesiyle her zaman görünür. Öğrenilmiş verisi olan zone'lar renk ve tavsiye almaz, mavi "your data" etiketiyle gösterilir.
- Yeni zone'ların balık listesi `learn[mapID].items` içinde tutulur (çöp hariç). Mevcut `stats.zones` rehberde kullanılmaz.
- E = rank + sahip olunan en iyi olta ve lure bonusu. Böylece tavsiye, rehberin nerede açıldığına göre değişmez.
- Pencere düzeni ve renk kuralı yukarıdaki gibi.

## Builder'a bırakılanlar

- Wowhead Classic'ten zone verisinin çıkarılması (uiMapID eşleştirmesi dahil) ve sık çıkan balıkların seçimi.
- Harita hook'unun teknik yöntemi.
- Pencerenin piksel düzeyindeki yerleşimi (mevcut panelin stiline uyacak şekilde).
- Oyunda doğrulanması gerekenler: `ERR_FISH_ESCAPED` WoW Forever'da tetikleniyor mu, kıta ve zone `uiMapID` değerleri Classic ile aynı mı, yeni zone'ların harita tipi "Zone" mu. Bu üçü kodlamaya başlamadan önce oyunda küçük bir debug çıktısıyla kontrol edilmeli (`/ea debug`).
