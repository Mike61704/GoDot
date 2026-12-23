extends RefCounted

const BUSES := ["Master", "Music", "Effects", "Dialogue", "Ambience"]

static func setup() -> void:
	for bus in BUSES:
		var index := AudioServer.get_bus_index(bus)
		if index < 0:
			index = AudioServer.bus_count
			AudioServer.add_bus()
			AudioServer.set_bus_name(index, bus)
			AudioServer.set_bus_send(index, "Master")
	apply(SettingsStore.current())

static func apply(values:Dictionary) -> void:
	for bus in BUSES:
		var gain:=clampf(float(values.get('audio/'+bus,100)),0,100)/100.0
		AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(bus),gain)
	AudioServer.set_bus_mute(0,bool(values.get('audio/mute',false)))
