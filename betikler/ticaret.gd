extends RefCounted
## TİCARET ROTALARI (Aşama C, 30 Kasım) — limanlar arasında mal alım-satımı. Veri: veri/ekonomi.json "ticaret".
## Her liman (sırasına göre) bir malı ÜRETİR (ucuz) ve bir malı İSTER (pahalı); fiyatlar oyun gününe göre ±%12 dalgalanır.
## Oyuncunun kargosu oyun.durum.kargo {mal: adet}; kapasite = gemi ambarı × 4. Liman ekranındaki "Ticaret" sekmesi kullanır.
## Rota ipucu: her mal için şu an en pahalı satıldığı liman (en_iyi_satis).

const Rpg := preload("res://betikler/durum/rpg.gd")
const Dukkan := preload("res://betikler/dukkan.gd")


static func ayar() -> Dictionary:
	return Rpg.veri("ekonomi").get("ticaret", {})


static func mallar() -> Array:
	return ayar().get("mallar", [])


static func mal(id: String) -> Dictionary:
	for m in mallar():
		if str(m.id) == id:
			return m
	return {}


## Limanın ürettiği / istediği mal (liman listesindeki sırasından, kalıcı ve öngörülebilir).
static func uretim(liman_no: int) -> String:
	var l := mallar()
	return str(l[posmod(liman_no * 2, l.size())].id) if not l.is_empty() else ""


static func talep(liman_no: int) -> String:
	var l := mallar()
	return str(l[posmod(liman_no * 2 + 3, l.size())].id) if not l.is_empty() else ""


## Alış fiyatı (oyuncu limandan alırken öder).
static func alis(mal_id: String, liman_no: int, gun: int) -> int:
	var a := ayar()
	var m := mal(mal_id)
	if m.is_empty():
		return 0
	var k := 1.0
	if uretim(liman_no) == mal_id:
		k = float(a.get("uretim_carpan", 0.65))
	elif talep(liman_no) == mal_id:
		k = float(a.get("talep_carpan", 1.45))
	var dalga := 1.0 + float(a.get("dalga", 0.12)) * sin(gun * 0.7 + liman_no * 1.9 + mal_id.length())
	return maxi(1, int(round(float(m.taban) * k * dalga)))


## Satış fiyatı (oyuncu limana satarken alır).
static func satis(mal_id: String, liman_no: int, gun: int) -> int:
	return maxi(1, int(float(alis(mal_id, liman_no, gun)) * float(ayar().get("satis_orani", 0.9))))


static func kapasite(gemi_veri: Dictionary) -> int:
	return Dukkan.gemi_ambar(gemi_veri) * int(ayar().get("birim_basina_ambar", 4))


static func dolu(kargo: Dictionary) -> int:
	var n := 0
	for k in kargo:
		n += int(kargo[k])
	return n


## Rota ipucu: malın şu an en çok para ettiği liman. limanlar: [{ad}] (sıra = liman_no).
static func en_iyi_satis(mal_id: String, limanlar: Array, gun: int) -> Dictionary:
	var en := {"ad": "", "fiyat": 0}
	for i in limanlar.size():
		var f := satis(mal_id, i, gun)
		if f > int(en.fiyat):
			en = {"ad": str(limanlar[i].ad), "fiyat": f, "no": i}
	return en
