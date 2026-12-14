extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	var ui=load("res://main.tscn").instantiate()
	ui.save_path="user://menu-test.cfg"
	root.add_child(ui)
	for theme_id in ui.THEMES:
		ui.world=theme_id
		ui._home()
		ui._settings()
		await process_frame
		var panel=ui.popup
		var count=0
		for button in panel.find_children("*","Button",true,false):
			if button.toggle_mode:
				var key=["motion","sound","haptic","legal","training","pass"][count]
				var before=button.button_pressed
				button.button_pressed=not before
				if ui.popup!=panel or ui.pref(key,before)==before:
					push_error(theme_id+" toggle "+key)
					quit(1)
					return
				button.button_pressed=before
				count+=1
		if count!=6:
			quit(1)
			return
		ui._armory()
		await process_frame
		ui._cpu_menu()
		await process_frame
		ui._close()
	print("PASS: nine menus and 54 settings round trips")
	quit()
