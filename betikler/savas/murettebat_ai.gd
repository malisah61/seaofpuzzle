extends RefCounted
## MÜRETTEBAT AI (CrewAI) — düşman kaptanın hamle seçimi ve hamle hızı.
## Rastgele vurmaz: kendi tahtasındaki 112 komşu takasın hepsini motorla dener (Match3 motoru.olasi_hamleler),
## 5'li > L/T > 4'lü > özel taş yakalayan hamleleri öne alır, duruma göre renk ister (TASARIM.md 4.5).
## Hamle hızı mürettebat gücünden gelen APM'dir (rpg.apm); kolay modda düşük.

const Motor := preload("res://betikler/savas/match3_motoru.gd")


## durum: {can_oran, kalkan, rakip_kalkan, casus, kolay, rakip_tehdit (rakip tahtasında özel taş kurulabiliyor)}. gizli: mürekkepli (rengi gizli) hücreler (G8).
## Dönüş: seçilen hamle {a, b, puan, renk, buyuk, tur} ya da {} (hamle yok).
static func hamle_sec(motor: RefCounted, durum: Dictionary, rng: RandomNumberGenerator, gizli := {}) -> Dictionary:
	var liste: Array = motor.olasi_hamleler(gizli)
	if liste.is_empty() and not gizli.is_empty():
		liste = motor.olasi_hamleler()   # sis her şeyi örttüyse el yordamıyla
	if liste.is_empty():
		return {}
	for h in liste:
		h.skor = float(h.puan) + renk_istegi(int(h.renk), durum) + rng.randf() * 0.5
		if str(durum.get("strateji", "")) == "ozel" and h.buyuk:
			h.skor += 4.0
	liste.sort_custom(func(x, y): return x.skor > y.skor)
	if durum.get("kolay", true) and liste.size() > 1 and rng.randf() < 0.15:
		return liste[1]
	return liste[0]


static func renk_istegi(r: int, durum: Dictionary) -> float:
	var b := 0.0
	match r:
		Motor.YESIL:
			if float(durum.get("can_oran", 1.0)) < 0.5:
				b += 3.0
		Motor.MAVI:
			if float(durum.get("kalkan", 0.0)) < 5.0:
				b += 2.0
		Motor.KIRMIZI:
			if float(durum.get("rakip_kalkan", 0.0)) < 5.0:
				b += 2.0
		Motor.MOR:
			if durum.get("casus", false):
				b += 1.0
			if durum.get("rakip_tehdit", false):
				b += 2.5   # rakip özel taş kurmak üzere: kilitle/sabotajla bozmaya çalış
	if r == Motor.MAVI and durum.get("rakip_tehdit", false):
		b += 1.5       # büyük vuruş gelecek: kalkan kaldır
	# G21(a) denge simülasyonu: strateji politikası (tek renge odak). "dengeli" / "" ek eğilim yok.
	var s := str(durum.get("strateji", ""))
	if STRATEJI_RENK.has(s) and int(STRATEJI_RENK[s]) == r:
		b += STRATEJI_EGILIM
	return b


## G21(a) stratejiler: renk odağı. "ozel" özel taşa (büyük hamle) ek puan verir (hamle_sec'te).
const STRATEJI_RENK := {"kirmizi": Motor.KIRMIZI, "savunma": Motor.MAVI, "iyilestirme": Motor.YESIL, "enerji": Motor.SARI, "sabotaj": Motor.MOR}
const STRATEJI_EGILIM := 3.0


## Bir sonraki hamleye kadar bekleme (sn): 60/APM, kolay modda ±%20 oynama; yavaşlama ve sis uzatır.
## G2: sayaç AI'nin kendi kademesi çözülürken de işler (düşünme kademe sırasında yapılır), böylece tahta
## durulur durmaz hamle gelir; "beklemeden hamle".
static func bekleme(apm: float, rng: RandomNumberGenerator, yavas := false, sisli := false, kolay := true) -> float:
	var t := 60.0 / maxf(apm, 1.0)
	if kolay:
		t *= rng.randf_range(0.8, 1.2)
	if yavas:
		t *= 1.6
	if sisli:
		t *= 1.35
	return t


## Gözcü (Dümenci) uyarısı: rakip şu an özel taş (4'lü, L/T, 5'li) kurabilir mi?
static func ozel_tehdit(motor: RefCounted) -> bool:
	for h in motor.olasi_hamleler():
		if h.buyuk:
			return true
	return false
