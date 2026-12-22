extends Node

@export_range(-40.0, 6.0, 0.5) var volume_db := -8.0
@export var sample_rate := 22050.0
@export var default_octave := 4
@export var default_bpm := 120.0
@export_range(1, 16) var max_voices := 8

@export_group("Crunch")
@export_range(0.0, 1.0) var explosion_threshold := 0.35
@export_range(4.0, 16.0) var start_bit_depth := 9.0
@export_range(2.0, 12.0) var min_bit_depth := 3.0
@export_range(1.0, 12.0) var max_sample_hold := 5.0
@export_range(0.01, 1.0) var crunch_fade_in := 0.25
@export var max_drive := 6.0

@export_group("Channels")
@export_range(-40.0, 6.0, 0.5) var music_volume_db := -12.0
@export_range(0.03, 0.3) var sfx_lead := 0.06
@export_range(0.05, 0.3) var music_lead := 0.25

const SEMITONES := {
	"C": 0,
	"D": 2,
	"E": 4,
	"F": 5,
	"G": 7,
	"A": 9,
	"B": 11,
}

enum WaveType {
	TRIANGLE,
	SINE,
	SQUARE,
	PULSE,
	SAW,
}

var _wall_samples: PackedVector2Array
var _paddle_samples: PackedVector2Array
var _score_samples: PackedVector2Array

var _channels := {}
var _current_channel := "sfx"

func _ready() -> void:
	_add_channel("sfx", volume_db, sfx_lead)
	_add_channel("music", music_volume_db, music_lead)
	_add_channel("ui", volume_db, 0.3) 

	_wall_samples = make_sweep_wave(0.075, "A3", "D3", WaveType.TRIANGLE, 0.5, 0.55)
	_paddle_samples = make_sweep_wave(0.085, "E3", "D4", WaveType.TRIANGLE, 0.5, 0.65)
	_score_samples = make_arpeggio(["C5", "E5", "G5", "C6"], 0.075, WaveType.SQUARE, 0.5, 0.4)

func _process(_delta: float) -> void:
	_pump_audio_queue()

func set_channel(channel_name: String) -> void:
	if not _channels.has(channel_name):
		push_warning("Chiptune: unknown channel '%s'." % channel_name)
		return
	_current_channel = channel_name

func stop_channel(channel_name: String) -> void:
	if _channels.has(channel_name):
		_channels[channel_name]["voices"].clear()

func stop_all() -> void:
	for channel_name in _channels:
		stop_channel(channel_name)

# Wall, paddle and score always use the sfx channel.
func play_wall() -> void:
	_play_sfx(_wall_samples, "sfx")

func play_paddle() -> void:
	_play_sfx(_paddle_samples, "sfx")

func play_score(intensity := 0.0, big := false) -> void:
	if intensity <= 0.0 and !big:
		_play_sfx(_score_samples, "sfx")
	else:
		_play_sfx(make_score(intensity, big), "sfx")

func play_samples(samples: PackedVector2Array) -> void:
	_play_sfx(samples)

func play_note(
	note: Variant,
	duration := 0.25,
	wave_type: Variant = WaveType.SQUARE,
	duty := 0.5,
	amp := 0.35,
	crunch := 0.0,
	fallback_octave := -1
) -> void:
	_play_sfx(make_note(note, duration, wave_type, duty, amp, crunch, fallback_octave))

func play_chord(
	notes: Array,
	duration := 0.4,
	wave_type: Variant = WaveType.SQUARE,
	duty := 0.5,
	amp := 0.35,
	crunch := 0.0,
	fallback_octave := -1
) -> void:
	_play_sfx(make_chord(notes, duration, wave_type, duty, amp, crunch, fallback_octave))

func play_sequence(
	steps: Array,
	bpm := -1.0,
	wave_type: Variant = WaveType.SQUARE,
	duty := 0.5,
	amp := 0.35,
	crunch := 0.0,
	gate := 0.9,
	fallback_octave := -1
) -> void:
	_play_sfx(make_sequence(steps, bpm, wave_type, duty, amp, crunch, gate, fallback_octave))

func play_tracks(
	tracks: Array,
	bpm := -1.0,
	gate := 0.9,
	fallback_octave := -1
) -> void:
	_play_sfx(make_tracks(tracks, bpm, gate, fallback_octave))

func play_sweep(
	duration: float,
	start_note: Variant,
	end_note: Variant,
	wave_type: Variant = WaveType.TRIANGLE,
	duty := 0.5,
	amp := 0.5,
	crunch := 0.0
) -> void:
	_play_sfx(make_sweep_wave(duration, start_note, end_note, wave_type, duty, amp, crunch))

func play_arpeggio(
	notes: Array,
	note_duration := 0.075,
	wave_type: Variant = WaveType.SQUARE,
	duty := 0.5,
	amp := 0.4,
	default_oct := -1
) -> void:
	_play_sfx(make_arpeggio(notes, note_duration, wave_type, duty, amp, default_oct))

func play_explosion(duration := 0.8, intensity := 1.0, crunch := 0.8) -> void:
	_play_sfx(make_explosion(duration, intensity, crunch))

func make_note(
	note: Variant,
	duration := 0.25,
	wave_type: Variant = WaveType.SQUARE,
	duty := 0.5,
	amp := 0.35,
	crunch := 0.0,
	fallback_octave := -1
) -> PackedVector2Array:
	var total := maxi(1, int(duration * sample_rate))
	var out := PackedVector2Array()
	out.resize(total)

	if _is_rest(note):
		return out

	var freq := note_to_hz(note, fallback_octave)
	var resolved_wave := _parse_wave_type(wave_type)
	var phase := 0.0
	var attack := maxi(1, int(0.005 * sample_rate))
	var release := maxi(1, int(0.02 * sample_rate))

	for i in range(total):
		var wave := _sample_wave(phase, resolved_wave, duty)
		var attack_env := minf(float(i + 1) / float(attack), 1.0)
		var release_env := minf(float(total - i) / float(release), 1.0)
		var s := wave * attack_env * release_env * amp
		out[i] = Vector2(s, s)
		phase = fmod(phase + freq / sample_rate, 1.0)

	return apply_crunch(out, crunch)

func make_chord(
	notes: Array,
	duration := 0.4,
	wave_type: Variant = WaveType.SQUARE,
	duty := 0.5,
	amp := 0.35,
	crunch := 0.0,
	fallback_octave := -1
) -> PackedVector2Array:
	if notes.is_empty():
		return PackedVector2Array()

	var per_note_amp := amp / sqrt(float(notes.size()))
	var mixed := PackedVector2Array()
	for n in notes:
		if _is_rest(n):
			continue
		var voice := make_note(n, duration, wave_type, duty, per_note_amp, 0.0, fallback_octave)
		mixed = _mix(mixed, voice, 1.0, 1.0)

	return apply_crunch(mixed, crunch)

func make_sequence(
	steps: Array,
	bpm := -1.0,
	wave_type: Variant = WaveType.SQUARE,
	duty := 0.5,
	amp := 0.35,
	crunch := 0.0,
	gate := 0.9,
	fallback_octave := -1
) -> PackedVector2Array:
	if steps.is_empty():
		return PackedVector2Array()

	var effective_bpm := bpm if bpm > 0.0 else default_bpm
	var seconds_per_beat := 60.0 / effective_bpm
	var clamped_gate := clampf(gate, 0.05, 1.0)

	return _render_sequence_exact(
		steps,
		seconds_per_beat,
		wave_type,
		duty,
		amp,
		crunch,
		clamped_gate,
		fallback_octave
	)

func make_tracks(
	tracks: Array,
	bpm := -1.0,
	gate := 0.9,
	fallback_octave := -1
) -> PackedVector2Array:
	if tracks.is_empty():
		return PackedVector2Array()

	var effective_bpm := bpm if bpm > 0.0 else default_bpm
	var seconds_per_beat := 60.0 / effective_bpm
	var clamped_gate := clampf(gate, 0.05, 1.0)

	var rendered_tracks: Array[PackedVector2Array] = []
	var max_frames := 0

	for track in tracks:
		if !(track is Dictionary):
			push_warning("Chiptune: each track in play_tracks() should be a Dictionary.")
			continue

		var steps: Array = track.get("steps", [])
		var wave_type: Variant = track.get("wave", WaveType.SQUARE)
		var duty := float(track.get("duty", 0.5))
		var amp := float(track.get("amp", 0.35))
		var crunch := float(track.get("crunch", 0.0))
		var track_gate := clampf(float(track.get("gate", clamped_gate)), 0.05, 1.0)
		var track_oct := int(track.get("octave", fallback_octave))

		var buf := _render_sequence_exact(
			steps,
			seconds_per_beat,
			wave_type,
			duty,
			amp,
			crunch,
			track_gate,
			track_oct
		)
		rendered_tracks.append(buf)
		if buf.size() > max_frames:
			max_frames = buf.size()

	var mixed := PackedVector2Array()
	mixed.resize(max_frames)
	for buf in rendered_tracks:
		for i in range(buf.size()):
			mixed[i] += buf[i]

	for i in range(max_frames):
		var v := mixed[i]
		mixed[i] = Vector2(tanh(v.x), tanh(v.y))

	return mixed

func _render_sequence_exact(
	steps: Array,
	seconds_per_beat: float,
	wave_type: Variant,
	duty: float,
	amp: float,
	crunch: float,
	gate: float,
	fallback_octave: int
) -> PackedVector2Array:
	var total_beats := 0.0
	for step in steps:
		if step is Array and step.size() >= 2:
			total_beats += maxf(0.0, float(step[1]))

	var total_frames := maxi(1, int(round(total_beats * seconds_per_beat * sample_rate)))
	var out := PackedVector2Array()
	out.resize(total_frames)

	var beat_cursor := 0.0
	for step in steps:
		if !(step is Array) or step.size() < 2:
			continue

		var pitch: Variant = step[0]
		var beats := maxf(0.0, float(step[1]))
		if beats <= 0.0:
			continue

		var start_frame := int(round(beat_cursor * seconds_per_beat * sample_rate))
		var end_frame := int(round((beat_cursor + beats) * seconds_per_beat * sample_rate))
		var step_frames := maxi(1, end_frame - start_frame)
		var note_frames := maxi(1, int(float(step_frames) * gate))
		var note_dur := float(note_frames) / sample_rate

		var step_wave: Variant = wave_type
		var step_amp := amp
		var step_crunch := crunch
		if step.size() >= 3 and step[2] is Dictionary:
			var opts: Dictionary = step[2]
			step_wave = opts.get("wave", wave_type)
			step_amp = float(opts.get("amp", amp))
			step_crunch = float(opts.get("crunch", crunch))

		var note_samples: PackedVector2Array
		if pitch is Array:
			note_samples = make_chord(pitch, note_dur, step_wave, duty, step_amp, step_crunch, fallback_octave)
		else:
			note_samples = make_note(pitch, note_dur, step_wave, duty, step_amp, step_crunch, fallback_octave)

		var limit := mini(note_frames, mini(note_samples.size(), total_frames - start_frame))
		for i in range(limit):
			out[start_frame + i] += note_samples[i]

		beat_cursor += beats

	return out

func make_sweep_wave(
	duration: float,
	start_note: Variant,
	end_note: Variant,
	wave_type: Variant = WaveType.TRIANGLE,
	duty := 0.5,
	amp := 0.5,
	crunch := 0.0
) -> PackedVector2Array:
	var start_hz := note_to_hz(start_note)
	var end_hz := note_to_hz(end_note)
	var resolved_wave := _parse_wave_type(wave_type)

	var total := maxi(1, int(duration * sample_rate))
	var out := PackedVector2Array()
	out.resize(total)

	var phase := 0.0
	var attack := maxi(1, int(0.008 * sample_rate))

	for i in range(total):
		var t := float(i) / float(total)
		var freq := lerpf(start_hz, end_hz, t)
		phase = fmod(phase + freq / sample_rate, 1.0)

		var wave := _sample_wave(phase, resolved_wave, duty)
		var attack_env := minf(float(i + 1) / float(attack), 1.0)
		var decay_env := 1.0 - t
		var s := wave * attack_env * decay_env * amp
		out[i] = Vector2(s, s)

	return apply_crunch(out, crunch)

func make_arpeggio(
	notes: Array,
	note_duration := 0.075,
	wave_type: Variant = WaveType.SQUARE,
	duty := 0.5,
	amp := 0.4,
	default_oct := -1
) -> PackedVector2Array:
	var resolved_wave := _parse_wave_type(wave_type)
	var per_note := maxi(1, int(note_duration * sample_rate))
	var total := per_note * notes.size()
	var out := PackedVector2Array()
	out.resize(total)

	var phase := 0.0
	for n in range(notes.size()):
		var freq := note_to_hz(notes[n], default_oct)
		for i in range(per_note):
			var t := float(i) / float(per_note)
			var wave := _sample_wave(phase, resolved_wave, duty)
			var env := 1.0 - t * 0.65
			var s := wave * env * amp
			out[n * per_note + i] = Vector2(s, s)
			phase = fmod(phase + freq / sample_rate, 1.0)

	return out

func make_explosion(duration := 0.8, intensity := 1.0, crunch := 0.8) -> PackedVector2Array:
	var total := maxi(1, int(duration * sample_rate))
	var out := PackedVector2Array()
	out.resize(total)

	var rng := RandomNumberGenerator.new()
	rng.randomize()

	var lp := 0.0
	var phase := 0.0
	var attack := maxi(1, int(0.002 * sample_rate))

	for i in range(total):
		var t := float(i) / float(total)

		var noise := rng.randf_range(-1.0, 1.0)
		var coeff := lerpf(0.9, 0.04, pow(t, 0.5))
		lp += (noise - lp) * coeff

		var freq := lerpf(110.0, 28.0, pow(t, 0.4))
		phase = fmod(phase + freq / sample_rate, 1.0)
		var thump := sin(phase * TAU)

		var noise_env := pow(1.0 - t, 1.6)
		var thump_env := pow(1.0 - t, 1.2)
		var attack_env := minf(float(i + 1) / float(attack), 1.0)

		var s := (lp * 1.4 * noise_env + thump * 0.9 * thump_env) * attack_env * intensity
		out[i] = Vector2(s, s)

	return apply_crunch(out, crunch)

func make_score(intensity := 0.0, big := false) -> PackedVector2Array:
	intensity = clampf(intensity, 0.0, 1.0)

	var arp_amp := lerpf(0.4, 0.28, intensity)
	var arp := make_arpeggio(["C5", "E5", "G5", "C6"], 0.075, WaveType.SQUARE, 0.5, arp_amp)
	arp = apply_crunch(arp, intensity)

	var boom_intensity := clampf(intensity + (0.25 if big else 0.0), 0.0, 1.0)
	if boom_intensity <= explosion_threshold:
		return arp

	var e := inverse_lerp(explosion_threshold, 1.0, boom_intensity)
	var duration := lerpf(0.45, 1.0, e) * (1.5 if big else 1.0)
	var boom := make_explosion(duration, lerpf(0.4, 1.0, e), lerpf(0.3, 0.9, e))

	return _mix(boom, arp, 1.0, lerpf(1.0, 0.3, e))

func apply_crunch(samples: PackedVector2Array, amount: float) -> PackedVector2Array:
	amount = clampf(amount, 0.0, 1.0)
	if amount <= 0.001 or samples.is_empty():
		return samples

	var out := PackedVector2Array()
	out.resize(samples.size())

	var wet_mix := clampf(amount / crunch_fade_in, 0.0, 1.0)
	var levels := pow(2.0, lerpf(start_bit_depth, min_bit_depth, amount))
	var step := lerpf(1.0, max_sample_hold, amount)
	var drive := lerpf(1.0, max_drive, amount)
	var makeup := lerpf(1.0, 0.7, amount)

	var held := Vector2.ZERO
	var acc := step
	for i in range(samples.size()):
		acc += 1.0
		if acc >= step:
			acc -= step
			held = samples[i]
		var wet := Vector2(
			_crush(held.x, drive, levels, amount),
			_crush(held.y, drive, levels, amount)
		) * makeup
		out[i] = samples[i].lerp(wet, wet_mix)

	return out

func note_to_hz(note: Variant, fallback_octave := -1) -> float:
	if note is float:
		return note
	if note is int:
		var midi_num: int = note
		if midi_num >= 0 and midi_num <= 127:
			return 440.0 * pow(2.0, (float(midi_num) - 69.0) / 12.0)
		return float(midi_num)

	var s := str(note).strip_edges()
	if s.is_empty():
		return 440.0

	var letter := s.substr(0, 1).to_upper()
	if !SEMITONES.has(letter):
		push_warning("Chiptune: unknown note '%s', defaulting to A4." % s)
		return 440.0

	var idx := 1
	var accidental := 0
	if idx < s.length():
		var acc := s.substr(idx, 1)
		if acc == "#" or acc == "♯":
			accidental = 1
			idx += 1
		elif acc == "b" or acc == "♭":
			accidental = -1
			idx += 1

	var oct: int = fallback_octave if fallback_octave >= 0 else default_octave
	if idx < s.length():
		var oct_str := s.substr(idx)
		if oct_str.is_valid_int():
			oct = oct_str.to_int()

	var semitone: int = SEMITONES[letter]
	var midi: int = (oct + 1) * 12 + semitone + accidental
	return 440.0 * pow(2.0, (float(midi) - 69.0) / 12.0)

func _is_rest(note: Variant) -> bool:
	if note == null:
		return true
	if note is String:
		var s: String = (note as String).strip_edges().to_lower()
		return s.is_empty() or s == "rest" or s == "-" or s == "_"
	return false

func _crush(v: float, drive: float, levels: float, amount: float) -> float:
	var d := v * drive
	var s := lerpf(tanh(d), clampf(d, -1.0, 1.0), amount)
	return roundf(s * levels) / levels

func _mix(a: PackedVector2Array, b: PackedVector2Array, gain_a: float, gain_b: float) -> PackedVector2Array:
	var total := maxi(a.size(), b.size())
	var out := PackedVector2Array()
	out.resize(total)
	for i in range(total):
		var v := Vector2.ZERO
		if i < a.size():
			v += a[i] * gain_a
		if i < b.size():
			v += b[i] * gain_b
		out[i] = Vector2(tanh(v.x), tanh(v.y))
	return out

func _parse_wave_type(wave_type: Variant) -> WaveType:
	if wave_type is WaveType:
		return wave_type
	if wave_type is int:
		var idx: int = clampi(wave_type, 0, WaveType.size() - 1)
		return idx as WaveType

	var name := str(wave_type).strip_edges().to_lower()
	match name:
		"triangle", "tri":
			return WaveType.TRIANGLE
		"sine", "sin":
			return WaveType.SINE
		"square", "sqr":
			return WaveType.SQUARE
		"pulse", "pwm":
			return WaveType.PULSE
		"saw", "sawtooth":
			return WaveType.SAW
		_:
			push_warning("Chiptune: unknown wave type '%s', defaulting to triangle." % wave_type)
			return WaveType.TRIANGLE

func _sample_wave(phase: float, wave_type: WaveType, duty: float) -> float:
	match wave_type:
		WaveType.TRIANGLE:
			return 1.0 - 4.0 * absf(phase - 0.5)
		WaveType.SINE:
			return sin(phase * TAU)
		WaveType.PULSE:
			return 1.0 if phase < clampf(duty, 0.05, 0.95) else -1.0
		WaveType.SAW:
			return phase * 2.0 - 1.0
		_:
			return 1.0 if phase < 0.5 else -1.0

func _add_channel(channel_name: String, db: float, lead: float) -> void:
	var generator := AudioStreamGenerator.new()
	generator.mix_rate = sample_rate
	generator.buffer_length = 0.35

	var player := AudioStreamPlayer.new()
	player.stream = generator
	player.volume_db = db
	add_child(player)
	player.play()

	var playback := player.get_stream_playback() as AudioStreamGeneratorPlayback
	var voices: Array[Dictionary] = []
	_channels[channel_name] = {
		"playback": playback,
		"voices": voices,
		"capacity": playback.get_frames_available(),
		"lead_frames": int(lead * sample_rate),
	}

func _play_sfx(samples: PackedVector2Array, channel_name := "") -> void:
	if channel_name.is_empty():
		channel_name = _current_channel
	if samples.is_empty() or not _channels.has(channel_name):
		return

	var voices: Array = _channels[channel_name]["voices"]
	if voices.size() >= max_voices:
		voices.pop_front()
	voices.append({ "samples": samples, "index": 0 })
	_pump_channel(_channels[channel_name])

func _pump_audio_queue() -> void:
	for channel in _channels.values():
		_pump_channel(channel)

func _pump_channel(channel: Dictionary) -> void:
	var playback: AudioStreamGeneratorPlayback = channel["playback"]
	var voices: Array = channel["voices"]
	if voices.is_empty():
		return

	var avail := playback.get_frames_available()
	var queued: int = channel["capacity"] - avail
	var room := mini(avail, channel["lead_frames"] - queued)
	if room <= 0:
		return

	var max_remaining := 0
	for voice in voices:
		max_remaining = maxi(max_remaining, voice["samples"].size() - voice["index"])

	for _f in range(mini(room, max_remaining)):
		var mix := Vector2.ZERO
		for voice in voices:
			var idx: int = voice["index"]
			var samples: PackedVector2Array = voice["samples"]
			if idx < samples.size():
				mix += samples[idx]
				voice["index"] = idx + 1
		playback.push_frame(Vector2(tanh(mix.x), tanh(mix.y)))
		
	for i in range(voices.size() - 1, -1, -1):
		if voices[i]["index"] >= voices[i]["samples"].size():
			voices.remove_at(i)
