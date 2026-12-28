## Short synthesised bells for the on-screen display, so they cost no download.
extends RefCounted

const RATE := 22050


## Each note follows the one before by 70 ms.
static func make(notes: Array, length := 0.45) -> AudioStreamWAV:
	var samples := int(RATE * (length + 0.07 * (notes.size() - 1)))
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in samples:
		var value := 0.0
		for n in notes.size():
			var t := float(i) / RATE - n * 0.07
			if t >= 0.0:
				var hz: float = notes[n]
				value += (sin(TAU * hz * t) + 0.3 * sin(TAU * hz * 2.0 * t)) * exp(-t * 9.0) * minf(t * 200.0, 1.0)
		data.encode_s16(i * 2, int(clampf(value * 0.22, -1.0, 1.0) * 32000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	return stream


static func play(parent: Node, notes: Array, db := -8.0) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = make(notes)
	player.volume_db = db
	player.finished.connect(player.queue_free)
	parent.add_child(player)
	player.play()
