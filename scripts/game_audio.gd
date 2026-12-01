extends Node

signal audio_state_changed(is_muted: bool)

const SAMPLE_RATE := 22050
const MUSIC_DURATION := 4.0
const MUSIC_VOLUME_DB := -13.0
const DEATH_DURATION := 2.8
const VICTORY_DURATION := 2.5

var muted := false
var has_started_after_input := false
var music_player: AudioStreamPlayer
var jump_player: AudioStreamPlayer
var coin_player: AudioStreamPlayer
var deposit_player: AudioStreamPlayer
var death_player: AudioStreamPlayer
var victory_player: AudioStreamPlayer
var death_jingle_active := false
var victory_jingle_active := false
var immediate_restart_requested := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	music_player = _make_player("BackgroundMusic", _make_music_stream(), MUSIC_VOLUME_DB)
	jump_player = _make_player("JumpSound", _make_tone_stream(0, 0.14), -4.0)
	coin_player = _make_player("CoinSound", _make_tone_stream(1, 0.20), -3.5)
	deposit_player = _make_player("DepositSound", _make_tone_stream(2, 0.34), -4.0)
	death_player = _make_player("DeathJingle", _make_death_stream(), -3.0)
	victory_player = _make_player("VictoryJingle", _make_victory_stream(), -5.0)
	death_player.finished.connect(_on_death_jingle_finished)

func _input(event: InputEvent) -> void:
	var is_first_press := false
	if event is InputEventKey:
		var key_event := event as InputEventKey
		is_first_press = key_event.pressed and not key_event.echo
	elif event is InputEventMouseButton:
		is_first_press = (event as InputEventMouseButton).pressed
	elif event is InputEventScreenTouch:
		is_first_press = (event as InputEventScreenTouch).pressed
	elif event is InputEventJoypadButton:
		is_first_press = (event as InputEventJoypadButton).pressed
	if not is_first_press:
		return
	if event is InputEventKey and (event as InputEventKey).keycode == KEY_M:
		_set_muted(not muted)

func unlock_audio_after_start() -> void:
	has_started_after_input = true
	death_jingle_active = false
	victory_jingle_active = false
	if death_player != null:
		death_player.stop()
	if victory_player != null:
		victory_player.stop()
	if not muted and music_player != null:
		music_player.volume_db = MUSIC_VOLUME_DB
		music_player.play()

func request_immediate_restart() -> void:
	immediate_restart_requested = true

func consume_immediate_restart_request() -> bool:
	var requested := immediate_restart_requested
	immediate_restart_requested = false
	return requested

func play_death() -> void:
	if death_jingle_active:
		return
	death_jingle_active = true
	if music_player != null and music_player.playing:
		var fade := create_tween()
		fade.tween_property(music_player, "volume_db", -50.0, 0.12)
		fade.tween_callback(func() -> void:
			music_player.stop()
			music_player.volume_db = MUSIC_VOLUME_DB
			if has_started_after_input and not muted and death_player != null:
				death_player.play()
		)
	elif has_started_after_input and not muted and death_player != null:
		death_player.play()

func play_victory() -> void:
	if victory_jingle_active:
		return
	victory_jingle_active = true
	if music_player != null:
		music_player.stop()
	if death_player != null:
		death_player.stop()
	if has_started_after_input and not muted and victory_player != null:
		victory_player.play()

func _on_death_jingle_finished() -> void:
	death_jingle_active = false

func _set_muted(value: bool) -> void:
	muted = value
	var master_bus := AudioServer.get_bus_index("Master")
	if master_bus >= 0:
		AudioServer.set_bus_mute(master_bus, muted)
	audio_state_changed.emit(muted)

func is_muted() -> bool:
	return muted

func play_jump() -> void:
	if has_started_after_input and not muted and jump_player != null:
		jump_player.play()

func play_coin() -> void:
	if has_started_after_input and not muted and coin_player != null:
		coin_player.play()

func play_deposit() -> void:
	if has_started_after_input and not muted and deposit_player != null:
		deposit_player.play()

func _make_player(player_name: String, stream: AudioStream, volume_db: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = player_name
	player.stream = stream
	player.volume_db = volume_db
	add_child(player)
	return player

func _make_tone_stream(effect: int, duration: float) -> AudioStreamWAV:
	var sample_count := int(SAMPLE_RATE * duration)
	var samples := PackedByteArray()
	samples.resize(sample_count * 2)
	for index in sample_count:
		var time := float(index) / float(SAMPLE_RATE)
		var progress := time / duration
		var envelope := pow(maxf(0.0, 1.0 - progress), 2.0)
		var frequency := 440.0
		var wave := 0.0
		match effect:
			0: # short rounded upward jump chirp
				frequency = lerpf(440.0, 610.0, progress)
				wave = sin(TAU * frequency * time) * 0.72 + sin(TAU * frequency * 2.0 * time) * 0.12
			1: # bright two-part pickup ping
				frequency = 660.0 if progress < 0.48 else 990.0
				wave = sin(TAU * frequency * time) * 0.78 + sin(TAU * frequency * 1.5 * time) * 0.16
			2: # warm two-note deposit confirmation
				frequency = 784.0 if progress < 0.48 else 1046.5
				wave = sin(TAU * frequency * time) * 0.72 + sin(TAU * frequency * 2.0 * time) * 0.12
		var amplitude := clampf(wave * envelope * 0.48, -1.0, 1.0)
		samples.encode_s16(index * 2, int(amplitude * 32767.0))
	return _make_wav(samples, sample_count)

func _make_music_stream() -> AudioStreamWAV:
	var sample_count := int(SAMPLE_RATE * MUSIC_DURATION)
	var samples := PackedByteArray()
	samples.resize(sample_count * 2)
	for index in sample_count:
		var time := float(index) / float(SAMPLE_RATE)
		var slow_breath := 0.78 + 0.22 * sin(TAU * time / MUSIC_DURATION)
		var pad := sin(TAU * 110.0 * time) * 0.48
		pad += sin(TAU * 165.0 * time) * 0.24
		pad += sin(TAU * 220.0 * time) * 0.12
		pad += sin(TAU * 277.18 * time) * 0.05
		var amplitude := pad * slow_breath * 0.18
		samples.encode_s16(index * 2, int(clampf(amplitude, -1.0, 1.0) * 32767.0))
	var stream := _make_wav(samples, sample_count)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = sample_count
	return stream

func _make_death_stream() -> AudioStreamWAV:
	var sample_count := int(SAMPLE_RATE * DEATH_DURATION)
	var samples := PackedByteArray()
	samples.resize(sample_count * 2)
	var notes := PackedFloat32Array([587.33, 523.25, 466.16, 392.0, 349.23, 293.66, 261.63])
	var note_duration := DEATH_DURATION / float(notes.size())
	for index in sample_count:
		var time := float(index) / float(SAMPLE_RATE)
		var note_index := mini(int(time / note_duration), notes.size() - 1)
		var note_time := fposmod(time, note_duration)
		var note_fade := minf(note_time / 0.025, clampf((note_duration - note_time) / 0.09, 0.0, 1.0))
		var whole_fade := clampf((DEATH_DURATION - time) / 0.18, 0.0, 1.0)
		var frequency := notes[note_index]
		var melody := sin(TAU * frequency * time) * 0.75 + sin(TAU * frequency * 0.5 * time) * 0.18
		var amplitude := melody * note_fade * whole_fade * 0.38
		samples.encode_s16(index * 2, int(clampf(amplitude, -1.0, 1.0) * 32767.0))
	return _make_wav(samples, sample_count)

func _make_victory_stream() -> AudioStreamWAV:
	var sample_count := int(SAMPLE_RATE * VICTORY_DURATION)
	var samples := PackedByteArray()
	samples.resize(sample_count * 2)
	var notes := PackedFloat32Array([523.25, 659.25, 783.99, 1046.5, 1318.51, 1567.98])
	var note_duration := VICTORY_DURATION / float(notes.size())
	for index in sample_count:
		var time := float(index) / float(SAMPLE_RATE)
		var note_index := mini(int(time / note_duration), notes.size() - 1)
		var note_time := fposmod(time, note_duration)
		var note_fade := minf(note_time / 0.025, clampf((note_duration - note_time) / 0.13, 0.0, 1.0))
		var whole_fade := clampf((VICTORY_DURATION - time) / 0.2, 0.0, 1.0)
		var frequency := notes[note_index]
		var melody := sin(TAU * frequency * time) * 0.72 + sin(TAU * frequency * 2.0 * time) * 0.16
		var amplitude := melody * note_fade * whole_fade * 0.34
		samples.encode_s16(index * 2, int(clampf(amplitude, -1.0, 1.0) * 32767.0))
	return _make_wav(samples, sample_count)

func _make_wav(samples: PackedByteArray, sample_count: int) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = samples
	return stream
