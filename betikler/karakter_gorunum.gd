extends RefCounted
## TEK GÖRÜNÜM KAYNAĞI (G12, 30 Kasım) — kaptanın, mürettebatın ve AI korsan kaptanlarının nasıl çizileceğine
## YALNIZ bu dosya karar verir. Tüm sahneler (kasaba/liman, gemi içi, Match-3 savaş portresi ve kadro paneli,
## dükkân önizlemesi, karşılaşma konuşması, korsanlar tablosu) karakteri buradan kurar; sahneye özel sabit kıyafet yok.
##
## Kural:
##  - Oyuncu kaptanı her zaman parçalı (composite) kod çizimidir: palet "kaptan_oyuncu" + kuşanılan eşyaların kıyafet
##    katmanları (dukkan.gd giyim). Böylece dükkânda alınan şapka/ceket/silah her sahnede aynı görünür.
##  - Mürettebat ve AI korsanlar: hiç kıyafet kuşanmamışsa ve Sprite Atölye chibi sayfası varsa o sayfa (her sahnede);
##    kıyafet kuşanınca kod çizimine geçer (sayfa kıyafet gösteremez) — yine her sahnede aynı.

const Karakter := preload("res://betikler/karakter.gd")
const Dukkan := preload("res://betikler/dukkan.gd")

const KAPTAN_PALET := "kaptan_oyuncu"


## Görünüm kaydı: {sayfa: sprite sayfası id'si ("" = kod çizimi), palet, ton, giyim}
static func gorunum(u: Dictionary, oyuncu_kaptani := false) -> Dictionary:
	var giy := Dukkan.giyim(u)
	var palet := str(u.get("palet", ""))
	if oyuncu_kaptani or bool(u.get("oyuncu_kaptani", false)):
		palet = KAPTAN_PALET
	if palet == "" or not Karakter.PALETLER.has(palet):
		palet = "korsan"
	var sayfa := ""
	var gor := str(u.get("gorunus", ""))
	if not oyuncu_kaptani and not bool(u.get("oyuncu_kaptani", false)) and giy.is_empty() and gor != "" and Karakter.sayfa(gor) != null:
		sayfa = gor
	return {"sayfa": sayfa, "palet": palet, "ton": float(u.get("ton", 0.0)), "giyim": giy}


## Görünümün karşılaştırılabilir özeti (denemeler: her sahnede aynı katmanlar mı?).
static func imza(u: Dictionary, oyuncu_kaptani := false) -> String:
	var g := gorunum(u, oyuncu_kaptani)
	var parca: Array = [g.sayfa, g.palet, "%.3f" % g.ton]
	var anah: Array = (g.giyim as Dictionary).keys()
	anah.sort()
	for k in anah:
		parca.append("%s=%s" % [k, str(g.giyim[k])])
	return "|".join(parca)


## Karakteri tek kaynaktan çizer. Sahneler Karakter.ciz yerine bunu çağırır.
static func ciz(ci: CanvasItem, u: Dictionary, p: Vector2, yon: Vector2, adim := 0.0, yuruyor := false, olcek := 1.0,
		zaman := 0.0, anim := "", oyuncu_kaptani := false) -> void:
	var g := gorunum(u, oyuncu_kaptani)
	Karakter.ciz(ci, str(g.sayfa), p, yon, adim, yuruyor, olcek, zaman, anim, str(g.palet), float(g.ton), g.giyim)


## Yatan (baygın/ölü) figür — aynı palet ve kıyafet.
static func yatik_ciz(ci: CanvasItem, u: Dictionary, p: Vector2, olcek := 1.0, olu := false, oyuncu_kaptani := false) -> void:
	var g := gorunum(u, oyuncu_kaptani)
	Karakter.yatik_ciz(ci, p, str(g.palet), olcek, olu, g.giyim)


## Sahnelerin hangi görünümü kullandığı (deneme kaydı): sahne adı → imza.
static var son_cizilen := {}


static func kaydet(sahne: String, u: Dictionary, oyuncu_kaptani := false) -> void:
	son_cizilen[sahne] = imza(u, oyuncu_kaptani)
