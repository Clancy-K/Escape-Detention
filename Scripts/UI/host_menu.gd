extends Control

@onready var label_dyn_ip: Label = $VBoxContainer/DynIPAddress

@export var include_iface_name_in_IP_list: bool = false


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	var filtered_ips: PackedStringArray = []
	if include_iface_name_in_IP_list:
		var interfaces := IP.get_local_interfaces()
		for iface in interfaces:
			var ips: Array = iface.get('addresses')
			for ip in ips:
				if len(ip.split('.')) != 4:
					continue
				elif ip.begins_with('127'):
					continue
				filtered_ips.append('%s (%s)' % [ip, iface.get('name')])
	else:
		var ips := IP.get_local_addresses()
		for ip in ips:
			if len(ip.split('.')) != 4:
				continue
			elif ip.begins_with('127'):
				continue
			filtered_ips.append(ip)
	label_dyn_ip.text = '\n'.join(filtered_ips)
	#label_dyn_ip.text = '\n'.join(IP.get_local_addresses())

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
