extends "res://betikler/ses.gd"
## SES YÖNETİCİSİ (AudioManager) — hibrit: varliklar/ses/<ad>.ogg varsa dosyayı çalar, yoksa sesi PROSEDÜREL üretir.
## Sentez bir kez yapılıp AudioStreamWAV tamponuna yazılır ve önbelleğe alınır (AudioStreamGenerator'ı her karede
## beslemekle aynı ses, telefonda sıfır kare maliyeti). Kombo arttıkça taş kırılma perdesi yükselir.
## Uyarlanabilir müzik: muzik("deniz") sakin korsan melodisi ↔ muzik("savas") hızlı davul + yaylı, 1,2 sn crossfade.

const ORNEK := 22050
const MUZIK_ORNEK := 16000
const TARIFLER := ["tas_kir", "kilic_sakirti", "top_gurleme", "tahta_parca", "kalkan_darbe", "iksir", "enerji", "sabotaj",
	"bayilma", "rehin", "zafer", "yenilgi", "pusula", "kacinma"]

var _sentez := {}
var _muzik_calar: Array = []
var _muzik_akis := {}
var muzik_acik := true
var aktif_muzik := ""
var _gurultu := RandomNumberGenerator.new()


var _on_gorev := -1   # G22: arka plan sentez görevi (WorkerThreadPool)


func _ready() -> void:
	super._ready()
	_gurultu.seed = 7
	for i in 2:
		var c := AudioStreamPlayer.new()
		c.volume_db = -80.0
		add_child(c)
		_muzik_calar.append(c)
	# G22: tüm prosedürel sesler ve iki müzik açılışta ARKA PLANDA bir kez üretilir (önceden ilk kullanımda ana iş
	# parçacığında üretiliyordu: savaş müziği 37 ms, deniz müziği 90 ms, her efekt 1-6 ms takılma).
	_on_gorev = WorkerThreadPool.add_task(_hepsini_uret, false, "ses sentezi")
	set_process(false)


func _hepsini_uret() -> void:
	var s := {}
	for ad in TARIFLER:
		if not _akislar.has(ad):
			s[ad] = _uret(ad)
	var m := {"savas": _muzik_uret("savas"), "deniz": _muzik_uret("deniz")}
	_sentez.merge(s)
	_muzik_akis.merge(m)


## Arka plan sentezi bitmediyse bekler (yalnız açılışın ilk anında olabilir); bitince önbellek hazırdır.
func _on_uretim_bekle() -> void:
	if _on_gorev >= 0:
		WorkerThreadPool.wait_for_task_completion(_on_gorev)
		_on_gorev = -1


func _exit_tree() -> void:
	_on_uretim_bekle()


## Dosya varsa dosya, yoksa prosedürel. perde: 1 = normal.
func cal(ad: String, ses_db := 0.0, perde_oynama := 0.08) -> void:
	if _akislar.has(ad):
		super.cal(ad, ses_db, perde_oynama)
		return
	cal_perde(ad, 1.0 + randf_range(-perde_oynama, perde_oynama), ses_db)


func cal_perde(ad: String, perde: float, ses_db := 0.0) -> void:
	if not acik:
		return
	var akis: AudioStream = _akislar.get(ad, null)
	if akis == null:
		akis = sentez(ad)
	if akis == null:
		return
	var c: AudioStreamPlayer = _calarlar[_sira]
	_sira = (_sira + 1) % _calarlar.size()
	c.stream = akis
	c.volume_db = ses_db
	c.pitch_scale = perde
	c.play()


## Kademe arttıkça yükselen taş kırılması + 3. kademeden sonra kılıç şakırtısı.
func kombo_cal(kademe: int) -> void:
	cal_perde("tas_kir", minf(2.2, 1.0 + 0.13 * (kademe - 1)), -6.0)
	if kademe >= 3:
		cal_perde("kilic_sakirti", minf(1.6, 0.9 + 0.1 * kademe), -8.0)


func sentez(ad: String) -> AudioStreamWAV:
	_on_uretim_bekle()
	if _sentez.has(ad):
		return _sentez[ad]
	if not ad in TARIFLER:
		return null
	var o := _uret(ad)
	_sentez[ad] = o
	return o


func _wav(ornekler: PackedFloat32Array, oran: int, dongu := false) -> AudioStreamWAV:
	var b := PackedByteArray()
	b.resize(ornekler.size() * 2)
	for i in ornekler.size():
		b.encode_s16(i * 2, int(clampf(ornekler[i], -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = oran
	w.stereo = false
	w.data = b
	if dongu:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = ornekler.size()
	return w


func _bos(sn: float, oran := ORNEK) -> PackedFloat32Array:
	var a := PackedFloat32Array()
	a.resize(int(sn * oran))
	return a


func _g() -> float:
	return _gurultu.randf() * 2.0 - 1.0


## Tarif → örnekler.
func _uret(ad: String) -> AudioStreamWAV:
	var o := ORNEK
	var a: PackedFloat32Array
	match ad:
		"tas_kir":
			a = _bos(0.16)
			for i in a.size():
				var t := float(i) / o
				var z := exp(-t * 32.0)
				a[i] = (sin(TAU * 1050.0 * t) * 0.5 + sin(TAU * 1580.0 * t) * 0.25 + _g() * 0.35 * exp(-t * 70.0)) * z
		"kilic_sakirti":
			a = _bos(0.4)
			for i in a.size():
				var t := float(i) / o
				a[i] = (sin(TAU * 2430.0 * t) * 0.35 + sin(TAU * 3170.0 * t) * 0.25 + sin(TAU * 4710.0 * t) * 0.15) * exp(-t * 9.0) + _g() * 0.4 * exp(-t * 90.0)
		"top_gurleme":
			a = _bos(0.8)
			var lp := 0.0
			for i in a.size():
				var t := float(i) / o
				lp += (_g() - lp) * 0.06
				a[i] = (lp * 1.8 + sin(TAU * (70.0 - 30.0 * t) * t) * 0.6) * exp(-t * 5.0)
		"tahta_parca":
			a = _bos(0.35)
			for i in a.size():
				var t := float(i) / o
				var tik := 1.0 if _gurultu.randf() < 0.004 else 0.0
				a[i] = (_g() * 0.3 * exp(-t * 18.0) + tik * 0.9 + sin(TAU * 320.0 * t) * 0.2 * exp(-t * 25.0))
		"kalkan_darbe":
			a = _bos(0.28)
			for i in a.size():
				var t := float(i) / o
				a[i] = (sin(TAU * (150.0 - 60.0 * t) * t) * 0.8 + _g() * 0.25 * exp(-t * 60.0)) * exp(-t * 14.0)
		"iksir":
			a = _bos(0.5)
			for i in a.size():
				var t := float(i) / o
				var f := 880.0 if t < 0.12 else (1175.0 if t < 0.24 else 1568.0)
				var kab := sin(TAU * (400.0 + 300.0 * sin(t * 60.0)) * t) * 0.12 * exp(-fposmod(t, 0.09) * 30.0)
				a[i] = sin(TAU * f * t) * 0.45 * exp(-fposmod(t, 0.12) * 12.0) * (1.0 - t / 0.5) + kab
		"enerji":
			a = _bos(0.28)
			var faz := 0.0
			for i in a.size():
				var t := float(i) / o
				faz += (300.0 + 3200.0 * t) / o
				a[i] = (0.35 if fposmod(faz, 1.0) < 0.5 else -0.35) * (1.0 - t / 0.28)
		"sabotaj":
			a = _bos(0.4)
			var faz := 0.0
			for i in a.size():
				var t := float(i) / o
				faz += (600.0 - 900.0 * t + 40.0 * sin(t * 50.0)) / o
				a[i] = sin(TAU * faz) * 0.5 * (1.0 - t / 0.4) + _g() * 0.05
		"bayilma":
			a = _bos(0.6)
			for i in a.size():
				var t := float(i) / o
				var f := 520.0 if t < 0.25 else 390.0
				a[i] = (0.3 if sin(TAU * f * t) > 0.0 else -0.3) * (1.0 - fposmod(t, 0.25) * 2.0) * (1.0 if fposmod(t, 0.3) < 0.25 else 0.0)
		"rehin":
			a = _bos(0.9)
			for i in a.size():
				var t := float(i) / o
				var t2 := fposmod(t, 0.3)
				a[i] = (sin(TAU * 1320.0 * t) * 0.3 + sin(TAU * 990.0 * t) * 0.25 + sin(TAU * 2640.0 * t) * 0.08) * exp(-t2 * 9.0)
		"zafer":
			a = _bos(1.0)
			var notalar := [523.25, 659.25, 783.99, 1046.5]
			for i in a.size():
				var t := float(i) / o
				var n := mini(3, int(t / 0.16))
				var tn := t - n * 0.16
				a[i] = (sin(TAU * notalar[n] * t) * 0.35 + sin(TAU * notalar[n] * 2.0 * t) * 0.1) * exp(-tn * (3.0 if n == 3 else 8.0))
		"yenilgi":
			a = _bos(1.0)
			var notalar := [392.0, 349.23, 311.13, 261.63]
			for i in a.size():
				var t := float(i) / o
				var n := mini(3, int(t / 0.22))
				var tn := t - n * 0.22
				a[i] = sin(TAU * notalar[n] * t) * 0.35 * exp(-tn * (2.0 if n == 3 else 6.0))
		"pusula":
			a = _bos(0.7)
			var lp := 0.0
			for i in a.size():
				var t := float(i) / o
				lp += (_g() - lp) * (0.02 + 0.3 * t)
				a[i] = lp * 0.6 * sin(PI * t / 0.7) + sin(TAU * (900.0 + 900.0 * t) * t) * 0.12 * exp(-t * 3.0)
		"kacinma":
			a = _bos(0.22)
			var lp := 0.0
			for i in a.size():
				var t := float(i) / o
				lp += (_g() - lp) * 0.25
				a[i] = lp * 0.5 * sin(PI * t / 0.22)
	return _wav(a, o)


# --- Uyarlanabilir müzik ------------------------------------------------------

var _bekleyen_muzik := "-"


func _process(_d: float) -> void:
	# G22: müzik arka planda üretilirken istenmişse, hazır olunca başlat (ana iş parçacığı beklemez)
	if _bekleyen_muzik != "-" and (_on_gorev < 0 or WorkerThreadPool.is_task_completed(_on_gorev)):
		var m := _bekleyen_muzik
		_bekleyen_muzik = "-"
		muzik(m)
	if _bekleyen_muzik == "-":
		set_process(false)


func muzik(ad: String) -> void:
	if ad == aktif_muzik or not muzik_acik:
		return
	if _on_gorev >= 0 and not WorkerThreadPool.is_task_completed(_on_gorev):
		_bekleyen_muzik = ad
		set_process(true)
		return
	aktif_muzik = ad
	var yeni: AudioStreamPlayer = _muzik_calar[0] if _muzik_calar[1].playing and _muzik_calar[1].volume_db > -40.0 else _muzik_calar[1]
	var eski: AudioStreamPlayer = _muzik_calar[1] if yeni == _muzik_calar[0] else _muzik_calar[0]
	if ad == "":
		_sondur(eski)
		_sondur(yeni)
		return
	_on_uretim_bekle()
	if not _muzik_akis.has(ad):
		_muzik_akis[ad] = _muzik_uret(ad)
	yeni.stream = _muzik_akis[ad]
	yeni.volume_db = -40.0
	yeni.play()
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(yeni, "volume_db", -11.0 if ad == "savas" else -14.0, 1.2)
	if eski.playing:
		tw.tween_property(eski, "volume_db", -60.0, 1.2)
		tw.chain().tween_callback(eski.stop)


func _sondur(c: AudioStreamPlayer) -> void:
	if c.playing:
		var tw := create_tween()
		tw.tween_property(c, "volume_db", -60.0, 1.0)
		tw.tween_callback(c.stop)


func _muzik_uret(ad: String) -> AudioStreamWAV:
	var o := MUZIK_ORNEK
	if ad == "savas":
		# 140 BPM, 2 ölçü: davul (kick/trampet/zil) + yaylı ostinato + bas
		var vurus := 60.0 / 140.0
		var a := _bos(vurus * 8.0, o)
		var ostinato := [220.0, 220.0, 261.63, 220.0, 293.66, 261.63, 246.94, 196.0]
		var bas := [110.0, 110.0, 87.31, 98.0]
		var lp := 0.0
		for i in a.size():
			var t := float(i) / o
			var v := fposmod(t, vurus)
			var vno := int(t / vurus)
			var s := 0.0
			s += sin(TAU * (55.0 + 90.0 * exp(-v * 30.0)) * v) * exp(-v * 9.0) * (0.55 if vno % 2 == 0 else 0.0)
			if vno % 2 == 1:
				s += _g() * 0.28 * exp(-v * 18.0)
			var y := fposmod(t, vurus * 0.5)
			s += _g() * 0.06 * exp(-y * 60.0)
			var on := int(t / (vurus * 0.5)) % ostinato.size()
			var f: float = ostinato[on]
			var yt := fposmod(t, vurus * 0.5)
			var testere := fposmod(f * t, 1.0) * 2.0 - 1.0
			lp += (testere - lp) * 0.25
			s += lp * 0.16 * minf(1.0, yt * 40.0) * exp(-yt * 5.0)
			var bf: float = bas[int(t / (vurus * 2.0)) % bas.size()]
			s += sin(TAU * bf * t) * 0.2
			a[i] = s * 0.8
		return _wav(a, o, true)
	# deniz: 96 BPM, pentatonik arpej (kopuz gibi tıngırtı) + yumuşak bas, 4 ölçü
	var vur := 60.0 / 96.0
	var b := _bos(vur * 16.0, o)
	var melodi := [293.66, 349.23, 392.0, 440.0, 523.25, 440.0, 392.0, 349.23, 293.66, 392.0, 440.0, 392.0, 349.23, 293.66, 261.63, 293.66]
	var bas2 := [73.42, 87.31, 98.0, 73.42]
	for i in b.size():
		var t := float(i) / o
		var n := int(t / vur) % melodi.size()
		var tn := fposmod(t, vur)
		var f: float = melodi[n]
		var s := (sin(TAU * f * t) * 0.3 + sin(TAU * f * 2.0 * t) * 0.08) * exp(-tn * 4.0)
		var bf: float = bas2[int(t / (vur * 4.0)) % bas2.size()]
		s += sin(TAU * bf * t) * 0.18 * (0.6 + 0.4 * sin(PI * fposmod(t, vur * 4.0) / (vur * 4.0)))
		b[i] = s
	return _wav(b, o, true)
