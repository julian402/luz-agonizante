extends Node

const NUM_CANALES_SFX: int = 12
const MUSICA_BASE_DB: float = -3.0
const ATENUACION_DB: float = -5.5
const RUTA_AUDIO: String = "res://Assets/Audio"

const MUSICA_ARCHIVOS: Dictionary = {
	"menu": "musica_menu.wav",
	"ruinas": "musica_ruinas.wav",
	"jefe": "musica_jefe.wav",
}

const SFX_CLAVES: Array[String] = [
	"paso",
	"salto",
	"doble_salto",
	"aterrizar",
	"esquiva",
	"ataque1",
	"ataque_remate",
	"golpe_enemigo",
	"estallido",
	"poder_listo",
	"dano_ceniza",
	"muerte_ceniza",
	"enemigo_aviso",
	"coloso_golpe",
	"escupir",
	"proyectil_romper",
	"espectro_picada",
	"enemigo_muerte",
	"orbe",
	"llave",
	"sello_romper",
	"cofre",
	"trampa_pinchos",
	"trampa_chorro",
	"luz_entrar",
	"ui_mover",
	"ui_confirmar",
	"ui_cancelar",
	"victoria",
	"derrota",
]

var _musicas: Dictionary = {}
var _sfx: Dictionary = {}
var _ultimo_uso_ms: Dictionary = {}

var _mus_a: AudioStreamPlayer
var _mus_b: AudioStreamPlayer
var _mus_activa: AudioStreamPlayer = null
var _clave_musica: String = ""

var _nivel_a: float = 0.0
var _nivel_b: float = 0.0
var _atenuacion_factor: float = 1.0
var _musica_atenuada: bool = false

var _tween_musica: Tween = null
var _tween_atenuacion: Tween = null

var _canales_sfx: Array[AudioStreamPlayer] = []
var _canal_inicio_usec: PackedInt64Array = PackedInt64Array()

var _silenciado: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_crear_reproductores()
	_cargar_recursos()


func _crear_reproductores() -> void:
	_mus_a = AudioStreamPlayer.new()
	_mus_a.name = "MusicaA"
	_mus_a.bus = &"Master"
	_mus_a.volume_db = -80.0
	add_child(_mus_a)

	_mus_b = AudioStreamPlayer.new()
	_mus_b.name = "MusicaB"
	_mus_b.bus = &"Master"
	_mus_b.volume_db = -80.0
	add_child(_mus_b)

	_canal_inicio_usec.resize(NUM_CANALES_SFX)
	for i in range(NUM_CANALES_SFX):
		var p := AudioStreamPlayer.new()
		p.name = "SFX_%02d" % i
		p.bus = &"Master"
		add_child(p)
		_canales_sfx.append(p)
		_canal_inicio_usec[i] = 0


func _cargar_recursos() -> void:
	for clave in MUSICA_ARCHIVOS.keys():
		var ruta: String = "%s/%s" % [RUTA_AUDIO, MUSICA_ARCHIVOS[clave]]
		if not ResourceLoader.exists(ruta):
			push_warning("Sonido: falta pista de musica: " + ruta)
			continue
		var res := load(ruta)
		if res is AudioStreamWAV:
			var wav := res as AudioStreamWAV
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			wav.loop_end = _calcular_loop_end(wav)
			_musicas[clave] = wav
		elif res is AudioStream:
			_musicas[clave] = res

	for clave in SFX_CLAVES:
		var ruta: String = "%s/sfx_%s.wav" % [RUTA_AUDIO, clave]
		if not ResourceLoader.exists(ruta):
			push_warning("Sonido: falta SFX: " + ruta)
			continue
		var res := load(ruta)
		if res is AudioStream:
			_sfx[clave] = res


func _calcular_loop_end(wav: AudioStreamWAV) -> int:
	if wav.format == AudioStreamWAV.FORMAT_16_BITS:
		return int(wav.data.size() / 2)
	if wav.format == AudioStreamWAV.FORMAT_8_BITS:
		return wav.data.size()
	return maxi(1, int(round(wav.get_length() * float(wav.mix_rate))))


func reproducir_musica(clave: String, fade: float = 1.0) -> void:
	if clave == "":
		_detener_musica(fade)
		return

	if not _musicas.has(clave):
		push_warning("Sonido: clave de musica desconocida '%s'" % clave)
		return

	if _clave_musica == clave and _mus_activa != null and _mus_activa.playing:
		return

	var stream: AudioStream = _musicas[clave]
	var entrante: AudioStreamPlayer = _mus_b if _mus_activa == _mus_a else _mus_a
	var saliente: AudioStreamPlayer = _mus_a if entrante == _mus_b else _mus_b

	_clave_musica = clave
	_mus_activa = entrante

	entrante.stream = stream
	entrante.play()

	if _tween_musica != null and _tween_musica.is_valid():
		_tween_musica.kill()

	if fade <= 0.01:
		_set_nivel(entrante, 1.0)
		_set_nivel(saliente, 0.0)
		saliente.stop()
		_actualizar_volumen_musica()
		return

	_set_nivel(entrante, 0.0)
	_actualizar_volumen_musica()

	_tween_musica = create_tween()
	_tween_musica.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween_musica.set_parallel(true)

	if entrante == _mus_a:
		_tween_musica.tween_method(_set_nivel_a, _nivel_a, 1.0, fade)
		_tween_musica.tween_method(_set_nivel_b, _nivel_b, 0.0, fade)
	else:
		_tween_musica.tween_method(_set_nivel_b, _nivel_b, 1.0, fade)
		_tween_musica.tween_method(_set_nivel_a, _nivel_a, 0.0, fade)

	_tween_musica.chain().tween_callback(func() -> void:
		if saliente != _mus_activa and saliente.playing:
			saliente.stop()
	)


func _detener_musica(fade: float) -> void:
	_clave_musica = ""
	_mus_activa = null

	if _tween_musica != null and _tween_musica.is_valid():
		_tween_musica.kill()

	if fade <= 0.01:
		_nivel_a = 0.0
		_nivel_b = 0.0
		_mus_a.stop()
		_mus_b.stop()
		_actualizar_volumen_musica()
		return

	_tween_musica = create_tween()
	_tween_musica.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween_musica.set_parallel(true)
	_tween_musica.tween_method(_set_nivel_a, _nivel_a, 0.0, fade)
	_tween_musica.tween_method(_set_nivel_b, _nivel_b, 0.0, fade)
	_tween_musica.chain().tween_callback(func() -> void:
		if _mus_activa == null:
			_mus_a.stop()
			_mus_b.stop()
	)


func atenuar_musica(si: bool) -> void:
	if _musica_atenuada == si:
		return
	_musica_atenuada = si
	var destino: float = db_to_linear(ATENUACION_DB) if si else 1.0

	if _tween_atenuacion != null and _tween_atenuacion.is_valid():
		_tween_atenuacion.kill()

	_tween_atenuacion = create_tween()
	_tween_atenuacion.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween_atenuacion.tween_method(_set_atenuacion_factor, _atenuacion_factor, destino, 0.25)


func _set_nivel(player: AudioStreamPlayer, valor: float) -> void:
	if player == _mus_a:
		_nivel_a = valor
	else:
		_nivel_b = valor


func _set_nivel_a(valor: float) -> void:
	_nivel_a = valor
	_actualizar_volumen_musica()


func _set_nivel_b(valor: float) -> void:
	_nivel_b = valor
	_actualizar_volumen_musica()


func _set_atenuacion_factor(valor: float) -> void:
	_atenuacion_factor = valor
	_actualizar_volumen_musica()


func _actualizar_volumen_musica() -> void:
	_mus_a.volume_db = -80.0 if _nivel_a <= 0.0005 else MUSICA_BASE_DB + linear_to_db(_nivel_a * _atenuacion_factor)
	_mus_b.volume_db = -80.0 if _nivel_b <= 0.0005 else MUSICA_BASE_DB + linear_to_db(_nivel_b * _atenuacion_factor)


func _canal_libre() -> int:
	for i in range(NUM_CANALES_SFX):
		if not _canales_sfx[i].playing:
			return i

	var mejor_idx: int = 0
	var menor_tiempo: int = _canal_inicio_usec[0]
	for i in range(1, NUM_CANALES_SFX):
		if _canal_inicio_usec[i] < menor_tiempo:
			menor_tiempo = _canal_inicio_usec[i]
			mejor_idx = i
	return mejor_idx


func tocar(clave: String, volumen_db: float = 0.0, pitch_var: float = 0.06, min_intervalo: float = 0.04) -> void:
	var k: String = clave.trim_prefix("sfx_")
	if not _sfx.has(k):
		push_warning("Sonido: SFX desconocido '%s'" % clave)
		return

	var ahora_ms: int = Time.get_ticks_msec()
	if min_intervalo > 0.0 and _ultimo_uso_ms.has(k):
		var delta_ms: int = ahora_ms - int(_ultimo_uso_ms[k])
		if delta_ms < int(round(min_intervalo * 1000.0)):
			return
	_ultimo_uso_ms[k] = ahora_ms

	var idx: int = _canal_libre()
	var canal: AudioStreamPlayer = _canales_sfx[idx]
	if canal.playing:
		canal.stop()
	canal.stream = _sfx[k]
	canal.volume_db = volumen_db
	canal.pitch_scale = maxf(0.25, 1.0 + randf_range(-pitch_var, pitch_var)) if pitch_var > 0.0 else 1.0
	_canal_inicio_usec[idx] = Time.get_ticks_usec()
	canal.play()


func tocar_3d(clave: String, pos_mundo: Vector3, pos_oyente: Vector3, max_dist: float = 18.0, volumen_db: float = 0.0, pitch_var: float = 0.06) -> void:
	var dist: float = pos_mundo.distance_to(pos_oyente)
	if dist > max_dist:
		return
	var t: float = clampf(dist / maxf(0.01, max_dist), 0.0, 1.0)
	var atenuacion_dist_db: float = lerpf(0.0, -20.0, t)
	tocar(clave, volumen_db + atenuacion_dist_db, pitch_var)


func alternar_silencio() -> bool:
	poner_silencio(not _silenciado)
	return _silenciado


func esta_silenciado() -> bool:
	return _silenciado


func poner_silencio(si: bool) -> void:
	_silenciado = si
	var bus_idx: int = AudioServer.get_bus_index(&"Master")
	if bus_idx >= 0:
		AudioServer.set_bus_mute(bus_idx, si)
	else:
		AudioServer.set_bus_mute(0, si)


func obtener_musica(clave: String) -> AudioStream:
	return _musicas.get(clave, null)


func obtener_sfx(clave: String) -> AudioStream:
	return _sfx.get(clave.trim_prefix("sfx_"), null)
