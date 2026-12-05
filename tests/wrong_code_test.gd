extends SceneTree
var msg := ""
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var net = root.get_node("Net")
	var args := OS.get_cmdline_user_args()
	if args[0] == "host":
		net.host()
		var f := FileAccess.open(args[1], FileAccess.WRITE); f.store_string(net.code); f.close()
		await create_timer(14.0).timeout
		print("[host] partner_ready=%s (esperado false)" % net.partner_ready)
		quit()
		return
	await create_timer(1.0).timeout
	var code := FileAccess.get_file_as_string(args[1]).strip_edges()
	var wrong := code.substr(0, 3) + str((int(code[3]) + 1) % 10)
	net.failed.connect(func(m: String) -> void: msg = m)
	net.join(wrong)
	await create_timer(10.0).timeout
	print("[client] código %s -> fallo: '%s' · coop=%s" % [wrong, msg, net.is_coop()])
	quit()
