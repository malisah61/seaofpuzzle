extends RefCounted
## YETENEKLER (G20) — karakter güçlerinin veri ve kural katmanı (çizimsiz; savaşın kendisi savas_yoneticisi.gd'de).
## Veri: veri/yetenekler.json. Her mürettebat sınıfının bir AKTİF yeteneği (enerji barı dolunca, ardından bekleme),
## bir PASİF bonusu ve 3 dallı YETENEK AĞACI vardır; kaptanın ayrıca ÖZEL GÜCÜ (büyük düğme) vardır.
## Üye kaydına eklenen alanlar (kayda yazılır): deneyim, seviye, puan, agac {dal_id: kademe}, agac_ek {stat: değer}.
## Kaptan kaydında: guc (kaptan_gucleri anahtarı).

const Rpg := preload("res://betikler/durum/rpg.gd")
const RENKLER := ["kirmizi", "mavi", "yesil", "sari", "mor"]


static func veri() -> Dictionary:
	return Rpg.veri("yetenekler")


static func aktif(sinif: String) -> Dictionary:
	return veri().get("aktif", {}).get(sinif, {})


static func pasif(sinif: String) -> Dictionary:
	return veri().get("pasif", {}).get(sinif, {})


static func dallar(sinif: String) -> Array:
	return veri().get("agac", {}).get(sinif, [])


static func kaptan_gucu(id: String) -> Dictionary:
	return veri().get("kaptan_gucleri", {}).get(id, {})


## Kaptanın özel gücünün kimliği: kayıttaki "guc", yoksa kişilikten (AI korsan) ya da varsayılan.
static func kaptan_gucu_sec(kaptan: Dictionary, kisilik := "") -> String:
	var g := str(kaptan.get("guc", ""))
	if g != "" and not kaptan_gucu(g).is_empty():
		return g
	var es: Dictionary = veri().get("kisilik_guc", {})
	return str(es.get(kisilik, es.get("varsayilan", "kaptan_emri")))


## Yetenek ikonu (Sprite Atölye; yoksa null → kod çizimi).
static func ikon_yolu(id: String) -> String:
	return "yetenek/%s.png" % id


# --- Yetenek ağacı ve deneyim -------------------------------------------------------------

static func seviye_esigi(sv: int) -> int:
	var e: Array = veri().get("seviye", {}).get("esik", [0])
	return int(e[clampi(sv - 1, 0, e.size() - 1)])


static func max_seviye() -> int:
	return int(veri().get("seviye", {}).get("max", 10))


## Deneyim ekler; atlanan seviye sayısını döndürür (her seviye 1 yetenek puanı).
static func deneyim_ekle(u: Dictionary, miktar: int) -> int:
	if not u.has("seviye"):
		u.seviye = 1
	u.deneyim = int(u.get("deneyim", 0)) + miktar
	var atlanan := 0
	while int(u.seviye) < max_seviye() and int(u.deneyim) >= seviye_esigi(int(u.seviye) + 1):
		u.seviye = int(u.seviye) + 1
		u.puan = int(u.get("puan", 0)) + int(veri().get("seviye", {}).get("puan", 1))
		atlanan += 1
	return atlanan


## Savaş sonu deneyimi (veri: seviye.deneyim).
static func savas_deneyimi(sonuc: String, rakip_guc: int) -> int:
	var d: Dictionary = veri().get("seviye", {}).get("deneyim", {})
	match sonuc:
		"zafer":
			return int(d.get("zafer", 30)) + int(d.get("zafer_guc_basina", 10)) * maxi(1, rakip_guc)
		"yenilgi":
			return int(d.get("yenilgi", 10))
	return int(d.get("kacis", 4))


static func agac_sinifi(u: Dictionary) -> String:
	var s := str(u.get("sinif", "tayfa"))
	return s if veri().get("agac", {}).has(s) else "tayfa"


## Bir dala puan harcanabilir mi? Boş metin = evet.
static func harca_engel(u: Dictionary, dal_id: String) -> String:
	var dal := _dal(u, dal_id)
	if dal.is_empty():
		return "dal yok"
	if int(u.get("puan", 0)) <= 0:
		return "puan yok"
	if int(u.get("agac", {}).get(dal_id, 0)) >= (dal.kademeler as Array).size():
		return "dal dolu"
	return ""


static func puan_harca(u: Dictionary, dal_id: String) -> bool:
	if harca_engel(u, dal_id) != "":
		return false
	if not u.has("agac"):
		u.agac = {}
	u.agac[dal_id] = int(u.agac.get(dal_id, 0)) + 1
	u.puan = int(u.puan) - 1
	agac_yenile(u)
	return true


static func _dal(u: Dictionary, dal_id: String) -> Dictionary:
	for d in dallar(agac_sinifi(u)):
		if str(d.id) == dal_id:
			return d
	return {}


## Ağaçta açılmış kademelerin toplam bonusu (sözlük).
static func agac_bonusu(u: Dictionary) -> Dictionary:
	var t := {}
	var ag: Dictionary = u.get("agac", {})
	for d in dallar(agac_sinifi(u)):
		var n := mini(int(ag.get(str(d.id), 0)), (d.kademeler as Array).size())
		for k in n:
			var b: Dictionary = d.kademeler[k]
			for a in b:
				t[a] = float(t.get(a, 0.0)) + float(b[a])
	return t


## u.agac_ek'i (rpg.stat'ın okuduğu saldiri/savunma/hiz) yeniler.
static func agac_yenile(u: Dictionary) -> void:
	var b := agac_bonusu(u)
	u.agac_ek = {"saldiri": float(b.get("saldiri", 0.0)), "savunma": float(b.get("savunma", 0.0)), "hiz": float(b.get("hiz", 0.0))}


## AI üyesi (düşman/AI korsan tayfası): seviyeye göre puanları kendiliğinden dağıtır (ilk dal öncelikli, sonra sırayla).
static func ai_agac(u: Dictionary, seviye: int, rng: RandomNumberGenerator = null) -> void:
	u.seviye = clampi(seviye, 1, max_seviye())
	u.puan = int(u.seviye) - 1
	u.agac = {}
	var ds := dallar(agac_sinifi(u))
	if ds.is_empty():
		return
	var bas := rng.randi() % ds.size() if rng != null else 0
	var i := 0
	while int(u.puan) > 0 and i < ds.size():
		if not puan_harca(u, str(ds[(bas + i) % ds.size()].id)):
			i += 1   # dal doldu: sıradakine geç
	agac_yenile(u)


# --- Savaş içi yardımcılar -------------------------------------------------------------------

## Tarafın pasif + ağaç renk bonusları (ayakta üyeler; aynı sınıftan ikinci üyenin pasifi yarım).
## Kaptanın ağacı da sayılır. Her renk en çok +0,5.
static func taraf_renk_bonusu(kaptan: Dictionary, kadro: Array) -> Dictionary:
	var t := {}
	for r in RENKLER:
		t[r] = 0.0
	var gorulen := {}
	for u in kadro:
		if not Rpg.ayakta(u):
			continue
		var s := str(u.get("sinif", "tayfa"))
		var pay := 0.5 if gorulen.has(s) else 1.0
		gorulen[s] = true
		var pr: Dictionary = pasif(s).get("renk", {})
		for r in pr:
			t[r] = float(t.get(r, 0.0)) + float(pr[r]) * pay
		var ab := agac_bonusu(u)
		for r in RENKLER:
			t[r] = float(t[r]) + float(ab.get(r, 0.0))
	var kb := agac_bonusu(kaptan)
	for r in RENKLER:
		t[r] = minf(0.5, float(t[r]) + float(kb.get(r, 0.0)))
	return t


## Üyenin aktif yetenek bilgisi + ağaçtan güç/bekleme/ek taş.
static func uye_aktif(u: Dictionary) -> Dictionary:
	var a := aktif(str(u.get("sinif", "tayfa")))
	if a.is_empty():
		a = aktif("tayfa")
	var b := agac_bonusu(u)
	var d := a.duplicate()
	d.guc = 1.0 + float(b.get("aktif", 0.0))
	d.bekleme = maxf(3.0, float(a.get("bekleme", 8)) - float(b.get("bekleme", 0.0)))
	d.ek_tas = int(b.get("ek_tas", 0.0))
	return d


## AI: hazır yeteneği ŞİMDİ kullanmalı mı? durum: {baygin, can_oran, rakip_tehdit, rakip_kalkan, rakip_kritik, kendi_kalkan, tut (bekletilen sn)}
## Yetenek boşa harcanmaz: koşulu oluşana kadar tutulur, ai.tutma_sn sonra yine de kullanılır.
static func ai_kullan(sinif: String, durum: Dictionary) -> bool:
	if float(durum.get("tut", 0.0)) >= float(veri().get("ai", {}).get("tutma_sn", 6.0)):
		return true
	return ai_kosul(sinif, durum)


static func ai_kosul(sinif: String, durum: Dictionary) -> bool:
	match sinif:
		"cerrah":
			return int(durum.get("baygin", 0)) > 0 or float(durum.get("can_oran", 1.0)) < 0.6
		"kilic_ustasi":
			return bool(durum.get("rakip_tehdit", false)) or float(durum.get("can_oran", 1.0)) < 0.5 or float(durum.get("rakip_kritik", 0.0)) >= 0.3
		"casus":
			return bool(durum.get("rakip_tehdit", false))
		"topcu":
			return float(durum.get("rakip_kalkan", 0.0)) < 10.0
		"dumenci":
			return bool(durum.get("rakip_tehdit", false)) or float(durum.get("rakip_kritik", 0.0)) >= 0.3 or float(durum.get("can_oran", 1.0)) < 0.45
	return true


## AI kaptan gücünü şimdi kullanmalı mı?
static func ai_kaptan_kullan(guc: String, durum: Dictionary) -> bool:
	if float(durum.get("tut", 0.0)) >= float(veri().get("ai", {}).get("kaptan_tutma_sn", 9.0)):
		return true
	match guc:
		"sifali_el":
			return float(durum.get("can_oran", 1.0)) < 0.55 or int(durum.get("baygin", 0)) > 0
		"demir_irade":
			return bool(durum.get("rakip_tehdit", false)) or float(durum.get("can_oran", 1.0)) < 0.5
		"korsan_ofkesi":
			return float(durum.get("rakip_kalkan", 0.0)) < 8.0
		"kaptan_emri":
			return int(durum.get("hazir_uye", 0)) == 0 and int(durum.get("ayakta", 0)) >= 2
	return true
