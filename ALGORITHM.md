# PHS V0.1 — matematiksel algoritma ve deneysel protokol

## 1. Kullanıcı tarafından belirlenen çekirdek

Orijinal gösterim: A₆₄ + g = C; C₃₂₊₃₂ + S × T₆₄ = E. Alt indisler bit genişliği, kuvvet değildir. A: anlık girdi zamanı, g: girdi, C: dönüşüm, S: dönüşmüş sonuç, T: çıktı hesaplaması, E: mantıklı çıktı. A/B ve AB/BA örnekleri metnin bit bileşimlerini anlatır, sayısal çıkarma olarak dayatılmaz. Zaman farkı öğrenmeyi etkilemez; sabit değerle ilişkilendirilen zaman bir yoldur. Sinirsel işleme önce iki 32 bit alan, gerekiyorsa üçüncü doğrulama uygulanır. En yüksek başarı puanı çıktı olarak seçilir; en yüksek puanın 8 puan altına kadar bütün yollar arka planda öğrenmeye devam eder. İlk sürekli öğrenme prototipinde kopyalama vardır; eski yollar birleşerek evrimleşir. Swift esas, MLX hesaplama hızlandırıcısıdır.

## 2. Deneysel tamamlamalar (kullanıcının kesin aksiyomları değildir)

**PHS-T.** Girdinin UTF-8 baytları 0..255 aralığına atanır. Sıralı çift (a,b) ilk kez öğrenildiğinde 256'dan başlayan benzersiz UInt32 kimliği alır. Sözlükte çiftin sırası saklanır; A⊙B ve B⊙A aynı işlem değildir. Eşit bayt dizisi farklı ağaç yapılarıyla temsil edilebilir; tekillik çift kimliğine aittir, tüm dizinin kanonik temsilini garanti etmez. Komşu çiftler soldan sağa ikişer ikişer taranır; bilinen çiftler birleştirilir, öğrenme açık ise yenileri oluşturulur. Uzunluk azalması durduğunda biter. Ters işlem yığını kullanarak çiftleri yaprak baytlara açar. Her bileşim ağacı önceki kimliklere işaret eder; döngü oluşmaz. Sözlük dahil sıkıştırma oranı henüz ölçülmemiştir. Her token için sabit artan UInt64 mantıksal zaman adresi a atanır. Prototip C=(a << 32)|id biçiminde paketler; adresler 2³²−1 ile sınırlandırılır, taşma yeniden kullanılmaz. İki doğrulama sırasıyla alt ve üst 32 bit alanı güvenilir id ve zamanla karşılaştırır; uyuşmazlık olursa üçüncü alan referanstan yeniden paketler. Bu işlem kendi başına hata düzeltme kodu değildir. Tam A+g ve S×T işlemlerinin aritmetik semantiği hâlâ açık; bu prototip dönüşüm ve fonksiyon uygulamasını gerçekleştirmektedir, literal toplama/çarpma değil.

**PHS-Sync.** Çizimden alınan kodlar eski Swift prototipindeki çerçeveleme ile korunur: up=1, right=01, diagonal=010, back=10, line=0100, double=1010. Uzunluk ve bitler birlikte saklanır; tek başına bit dizisi kendiliğinden ayrıştırılamaz. Deneysel atanan işlevler: sol bileşen, sağ bileşen, ileri birleştirme, ters birleştirme, girdiyi koruma, çıktıyı döndürme. PHS işlevleri şimdilik program yorumlayıcısındadır; tokenizer yönlendirmesi henüz gerçek hareket ağına bağlanmış değildir.

**PHS-O.** Yol N bir PHS komut dizisi ya da bağlama göre alt yol seçen dallanmadır. R_N(x) sonucu verir. Her biri en çok 1000 örnekten oluşan ve boş olmayan üç etiketli küme D1, D2, D3 vardır. Her kümede s_j(N)=100·(doğru örnek sayısı)/(örnek sayısı). Skor tam kesir olarak hesaplanır; 32 bit kayıt alanına taban puanları (0..10000) yazılır, seçim yuvarlanmamış kesirle yapılır. |s1−s2|>8 ise üçüncü alan hesaplanır ve B=(s1+s2+s3)/3; aksi halde B=(s1+s2)/2. Üçüncü alanın bu eşiği ve ortalama formülü deneysel seçimdir. Bmax=max B, K={N:Bmax−B(N)≤8}. E, maksimum skorlu yolun girdiye verdiği sonuçtur; eşitlikte yol adı sırasıyla belirlenir. T64 seçilmiş yolun o anki sıra kimliğidir. Tüm mevcut adaylar tamamlanmadan maksimum garanti edilmez, bu nedenle çıktı bekler. Skor geçmiş örnekler üzerindedir; yeni girdinin gerçek doğruluğunu garantilemez. Bmax=0 iken bile maksimum seçilebilir; mutlak kabul eşiği tanımlanmadığı için bu açık bir sınırlamadır.

**Evrim.** K en az iki yol içeriyorsa değer semantiğiyle kopyalanır. Her eğitim bağlamı için K içinden o bağlamın eğitim örneklerinde en başarılı yol seçilir. Birleştirilmiş yol bir bağlam dallanması ve genel yedek yol tutar. Önceki etkin yollardan herhangi birinin doğru bildiği her etiketli örnek yeni yol tarafından da doğru çözülmelidir. Yeni yolun doğrulama puanı mevcut tüm yolların maksimumundan kesin olarak büyükse etkin yolların yerine tek birleşik yol kurulur ve önceki nesil arşivlenir. Arşiv korunur; toplam belleğin azaldığı iddia edilemez. Eşit puanla bilgi korunumu gibi başka kabul politikaları henüz tanımlı değildir. Bu dallanma biçimi kullanıcı tarafından henüz kesinleştirilmemiş, prototipin açık varsayımıdır.

**PHS-AI.** Tokenize→bit doğrula→çöz→adayları çalıştır→etiketli kanıtla değerlendir→maksimum sonucu döndür→ayrı görevde evrim öner→nesil/kanıt sürümünü doğrula→atomik kabul veya reddet. Çıktı işlemi evrim hesabını beklemez; başka görev başlatmak çağıranın işidir. `Engine.observe` yeni etiketli kanıtı mevcut kanıta ekler; `Engine.offer` mevcut PHS işlemlerinden açıkça verilen aday ekler. Her değişim revizyonu artırır, eski snapshot ile gelen birleşme reddedilir. Bu prototipte yeni adaylar otomatik üretilmez. Eski ve yeni kanıtlar birlikte değerlendirilir. Gerçek anlamsal başarı ölçütü henüz belirlenmemiştir.

## 3. Bütün algoritmanın sözde kodu

```
TOKENIZE(g, learn):
    seq = utf8(g)
    repeat:
        next = []
        for ordered adjacent pair (a,b) in seq, from left to right:
            if pair exists: append id(a,b)
            else if learn: assign id(a,b); save children; append id
            else: append a,b
        append any unmatched final element
        if count(next) == count(seq): break
        seq = next
    for token in seq:
        a = stable logical route(token)
        C = (a << 32) | token
        if lower32(C) != token or upper32(C) != a:
            C = rebuild from trusted reference
    return seq

ANSWER(g):
    tokenIDs = TOKENIZE(g, true)
    g = expand token IDs to original UTF8
    snapshot = active paths + generation + revision
    paths = paths capable of executing g
    if empty(paths): return no result
    for each path:
        D1 = 100 * matches(training examples) / len(training)
        D2 = 100 * matches(validation examples) / len(validation)
        if abs(D1-D2) > 8:
            D3 = 100 * matches(third examples) / len(third)
            B = (D1+D2+D3)/3
        else: B = (D1+D2)/2
    winner = highest B (stable name tie break)
    K = all paths with B >= Bmax-8
    return output(winner, g), K, snapshot

LEARN(answer):
    check snapshot revision
    in separate task:
        if |K| < 2: return no proposal
        copy K
        for each training context:
            pick best copy for that context
        merged = context dispatch of chosen copies + best fallback
        if any previously correct labeled example becomes incorrect: reject
        if score(merged) <= max(score(old paths)): reject
    check snapshot revision again
    if unchanged: archive old paths; activate merged; increment revision

OBSERVE(labeled train, validation, third):
    append to evidence; increment revision
    optionally offer candidate from own PHS primitive set
    next ANSWER/LEARN uses the expanded evidence
```

## 4. MLX hesaplama ve eşdeğerlik

Yolların çalıştırılması ve eşleşme bayraklarının oluşturulması Swift CPU üzerinde gerçekleşir. F[i,j]=1 (doğru) veya 0 (yanlış), yol başına c_i=Σ_j F[i,j]. CPU ve GPU aynı tamsayı toplamını hesaplar. MLX yalnızca `MLXArray(Int32 flags, [paths, examples]).sum(axis:1, stream:.gpu)` çalıştırır. Sonuçlar asArray ile materialize edilir; rasyonel skor, seçme, birleşme ve doğrulama Swift kodunda kalır. GPU'da üçüncü küme sadece gereken yollar için toplanır. GPU modu açıkça seçilir; otomatik hız eşiği henüz konmamıştır. Küçük işlerde GPU maliyeti yüksek olabilir. MLX GPU tam yol yürütücüsü değildir. API kaynağı: https://github.com/ml-explore/mlx-swift/blob/0.29.1/Source/MLX/MLXArray%2BOps.swift .

## 5. Deneyler ve kanıt sınırları

CPU çalışması Swift 6.2.1, Linux x86_64, release. `Reports/` gerçek stdout içerir. 109 temel + 1000 ayrı stres roundtrip testi, 64 tek bit ve 2016 çift bit hata referansla düzeltilmesi, 6 PHS kodu, koşullu üçüncü alan, 8 puan sınırı, zaman kararlılığı, eski revizyonun reddi, iki ardışık birleşme ve aynı girdinin çelişkili etiketleri sınandı. İlk evrim: 10/20→20/20; ikinci: 20/40→40/40. Holdout örnekleri eğitim/kanıt kümelerine eklenmedi; farklı metin değerleri fakat aynı bağlam ve önceden tanımlanmış işlem aileleri kullanıldı. Bunlar genel dil zekâsı testi değildir. Holdout çağrıları öğrenme sözlüğüne yeni çift eklemez, fakat mantıksal adres tablosunu güncelleyebilir. Çelişkili etiketlerde doğruluk %50: beklenen başarısızlık.

Benchmark: 4 matris büyüklüğü, 7 ölçüm medyanı, her çalışmada CPU referansıyla eşitlik. Bayrakların üretilme süresi hariç, array oluşturma/çıktı materialization dahil. GPU testi koşulmadı. Gerçek M5 üzerinde GPU paritesi, hız, enerji, RSS/peak memory, toplam sözlük/arşiv maliyeti, uzun süreli öğrenme henüz ölçülmedi. CPU benchmark matrisleri çekirdek azaltma performansıdır; end-to-end AI throughput değildir. Bu sonuçlar bilimsel özgünlük ispatı değildir.

## 6. V0.1 açık matematiksel kararlar

1. Zaman adresi ve `+`, `×` operatörleri gerçek matematiksel işlev olarak nasıl tanımlanacak?
2. PHS yönleri gerçek işlem ağı içerisinde hangi hareketi oluşturacak?
3. Bağımsız, etiketsiz anlamsal başarı nasıl hesaplanacak? İki alanın rolü ne olacak? Mutlak başarısızlık eşiği olacak mı?
4. Birleşme ortak düğümleri paylaşan yeni bir ağ mı, yoksa yeni bit değeri üreten bir işlem mi? Şu anki bağlam dallanması sadece deneysel tamamlamadır.
5. Yeni yollar otomatik olarak hangi bileşim kurallarıyla keşfedilecek? Arşiv belleği ve yeni adayların değerlendirilmesi nasıl sınırlandırılacak?

Bu noktalar kullanıcıdan kesin onay almadan başka bir hazır algoritmayla doldurulmayacak. V0.1 tamamlanmış üretim sistemi veya V0.2'ye geçiş olarak işaretlenmedi.
