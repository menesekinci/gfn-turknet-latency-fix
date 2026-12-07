# GeForce NOW Türkiye: TurkNet üzerinden yüksek ping sorunu ve split-tunnel çözümü

**TL;DR:** Türkiye'de GeForce NOW (Turkcell GAME+) sunucularına TurkNet hattından giden trafik, İstanbul'da kısa yol yerine Avrupa üzerinden dönüyordu (~70ms). İstanbul çıkışlı bir WireGuard VPN + split tunnel (yalnızca GFN akış trafiğini tünellemek) ile oyun içi gecikme **~12ms**'e indi.

## Ortam

- ISS: TurkNet (fiber, Ethernet bağlantı)
- GeForce NOW: Türkiye (Turkcell GAME+), Ankara/İstanbul sunucuları
- İşletim sistemi: Windows 11
- Ölçüm tarihi: Aralık 2026

## Belirti

GeForce NOW'un kendi Network Test'i ve oyun içi istatistiklerde **~70ms** ping. Aynı hat üzerinde diğer servisler gayet iyi (aşağıdaki tabloya bakın), yani ev ağı ve genel internet çıkışı sorunsuz.

## Teşhis ölçümleri

| Hedef | Ölçüm | Sonuç |
|---|---|---|
| `8.8.8.8` | ping | 12ms, %0 kayıp |
| `1.1.1.1` | ping | 2ms, %0 kayıp |
| `gameplus.com.tr` (Turkcell) | TCP bağlantı süresi | ~61ms |
| GeForce NOW data center | uygulama içi ping | ~70ms |

`tracert gameplus.com.tr` çıktısında İstanbul'dan çıkan paketlerin **~45ms'lik bir sıçrama** yapıp tekrar 12ms'e döndüğü görüldü (Avrupa değişim noktalarına işaret eden IP'ler). Yani TurkNet → Turkcell trafiği doğrudan değil, Avrupa üzerinden dolanıyordu.

Ek olarak GeForce NOW loglarından (`%LOCALAPPDATA%\NVIDIA Corporation\GeForceNOW\geronimo.log`) akış sunucusunun adresi çıkarıldı:

```
[NVST:NattHolePunch] Send src ping version 6 on port 49006 to dest 85.29.33.37:5004
```

Yani medya akışı, Turkcell Superonline bloğundaki (`85.29.0.0/16`) bir sunucuya UDP 5004 üzerinden gidiyor.

## Çözüm

1. İstanbul çıkışlı ücretsiz bir WireGuard VPN sunucusuna bağlandık (VPN sunucusuna ping: 2-3ms, %0 kayıp).
2. GeForce NOW ping'i yeniden ölçtük: **~70ms → ~12ms**.
3. Güvenlik ve performans için **split tunnel** uyguladık: WireGuard'da `AllowedIPs = 85.29.0.0/16` ile yalnızca GFN akış trafiği tünelden geçiyor; geri kalan tüm trafik normal hattından çıkıyor.

Örnek config: [`configs/wireguard-split-tunnel.example.conf`](configs/wireguard-split-tunnel.example.conf)

Rota doğrulaması:

```powershell
Get-NetRoute -DestinationPrefix '85.29.0.0/16'
# 85.29.0.0/16  NextHop: 0.0.0.0  InterfaceAlias: <wireguard-tunnel>
```

## Sonuçlar

| Senaryo | GFN ping |
|---|---|
| VPN'siz (TurkNet doğrudan) | ~70ms |
| VPN (tam tünel) | ~12ms |
| VPN (split tünel, yalnızca 85.29.0.0/16) | ~12ms |

Battlefield 6 gibi hızlı bir oyunda belirgin şekilde akıcı bir deneyim elde edildi (anekdot). Ara sıra küçük takılmalar gözlemlendi; kaynağı (paylaşımlı VPN sunucusu yoğunluğu / GFN rig yükü / hat doygunluğu) henüz ayrıştırılmadı.

## Ne kanıtlandı, ne çıkarım

- **Kanıtlandı:** Sorun ev ağında değil; GFN'e giden yol TurkNet üzerinden uzun (~70ms); İstanbul çıkışlı bir VPN ile aynı hedefe ~12ms ulaşılabiliyor.
- **Çıkarım:** Uzun yolun nedeni TurkNet ↔ Turkcell arasındaki peering/transit tercihleri olabilir. Dışarıdan kesin neden bilinemez.
- **Bilinmeyen:** Aralıklı takılmaların kaynağı; GFN sunucu aralıkları değişirse config güncellenmelidir.

## Sınırlamalar ve uyarılar

- Bu bir **geçici çözümdür**; TurkNet'in rotasını düzeltmez. Kalıcı çözüm için ISS'e peering kaydı açılabilir.
- Kazanç, VPN sunucusunun peering'ine bağlıdır; her VPN aynı sonucu vermeyebilir. Sunucu değişirse ping yeniden ölçülmelidir.
- Ücretsiz VPN sağlayıcıları trafik meta verilerini görebilir. Split tunnel bunu GFN trafiğiyle sınırlar; yine de bankacılık/kişisel hesaplar için kullanılmamalıdır.
- Ücretsiz hesaplar genelde kısa ömürlüdür (birkaç gün); yenilenmesi gerekir.
- `85.29.0.0/16` aralığı gözleme dayalıdır; GFN altyapısı değişirse güncellenmelidir.

## Nasıl yeniden ölçülür

1. GFN açıkken uç noktaları yakala: `scripts/capture-gfn-endpoints.ps1`
2. Logda `NattHolePunch ... dest <IP>:5004` satırını bul.
3. IP'nin bulunduğu /16 bloğunu `AllowedIPs`'e yaz, tüneli etkinleştir.
4. GFN Network Test ile ping'i karşılaştır.
