extends Control
## SANAL JOYSTICK — sol alt köşede. Denizde gemiyi, karada korsanı yönlendirir.
## Çoklu dokunuşu destekler (diğer parmak tuşlara basabilir). Kenney Onscreen Controls (CC0) görselleri.

const V := preload("res://betikler/varlik.gd")
const YARICAP := 78.0
const ALAN := 170.0          # merkezden bu uzaklıktaki dokunuş joystick'i yakalar

var yon := Vector2.ZERO      # -1..1 aralığında, uzunluk = itme gücü
var etkin := true
var merkez := Vector2(140, 580)
var _parmak := -1
var _topuz := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func basili_mi() -> bool:
	return _parmak >= 0


func _input(event: InputEvent) -> void:
	if not etkin or not is_visible_in_tree():
		_birak()
		return
	if event is InputEventScreenTouch:
		if event.pressed and _parmak < 0 and event.position.distance_to(merkez) < ALAN:
			_parmak = event.index
			_guncelle(event.position)
			get_viewport().set_input_as_handled()
		elif not event.pressed and event.index == _parmak:
			_birak()
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index == _parmak:
		_guncelle(event.position)
		get_viewport().set_input_as_handled()


func _guncelle(p: Vector2) -> void:
	var f := p - merkez
	if f.length() > YARICAP:
		f = f.normalized() * YARICAP
	_topuz = f
	yon = f / YARICAP
	if yon.length() < 0.15:
		yon = Vector2.ZERO


func _birak() -> void:
	_parmak = -1
	_topuz = Vector2.ZERO
	yon = Vector2.ZERO


func _process(_d: float) -> void:
	var ekran := get_viewport_rect().size
	merkez = Vector2(140, ekran.y - 140)
	queue_redraw()


func _draw() -> void:
	var a := 0.85 if basili_mi() else 0.5
	var taban: Texture2D = V.doku("kontrol/joystick_taban.png")
	var topuz: Texture2D = V.doku("kontrol/joystick_topuz.png")
	var tb := Vector2(YARICAP, YARICAP) * 2.1
	draw_texture_rect(taban, Rect2(merkez - tb / 2.0, tb), false, Color(1, 1, 1, a))
	var ts := Vector2(70, 70)
	draw_texture_rect(topuz, Rect2(merkez + _topuz - ts / 2.0, ts), false, Color(1, 1, 1, a + 0.1))
