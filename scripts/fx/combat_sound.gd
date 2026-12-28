extends RefCounted
## 每种短音最多两声并发，避免群体命中时叠加爆音。

const HIT := preload("res://assets/audio/moonwood/hit.wav")
const PICKUP := preload("res://assets/audio/moonwood/pickup.wav")


static func play(parent: Node, clip: AudioStream) -> void:
	if parent == null or DisplayServer.get_name() == "headless":
		return
	var group := &"pickup_sound" if clip == PICKUP else &"impact_sound"
	if parent.get_tree().get_node_count_in_group(group) >= 2:
		return
	var audio := AudioStreamPlayer.new()
	audio.stream = clip
	audio.volume_db = -12.0
	audio.pitch_scale = 0.97 + 0.06 * float(Time.get_ticks_msec() % 97) / 96.0
	audio.add_to_group(group)
	parent.add_child(audio)
	audio.finished.connect(audio.queue_free)
	audio.play()
