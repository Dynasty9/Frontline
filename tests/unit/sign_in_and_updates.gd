extends UnitTest
## Staying signed in, website links reaching the open game, and restarting
## into an update (scripts/autoload/online.gd, links.gd, updater.gd).

const OnlineScript := preload("res://scripts/autoload/online.gd")
const LinksScript := preload("res://scripts/autoload/links.gd")
const UpdaterScript := preload("res://scripts/autoload/updater.gd")


func _account(keeps := true) -> Node:
	var o: Node = OnlineScript.new()
	o.account_path = "user://account-test-%d.cfg" % Time.get_ticks_usec()
	o.keeps_account = keeps
	return o


func _forget(o: Node) -> void:
	for path in [o.account_path, o.account_path + ".new"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	o.free()


func test_the_sign_in_is_kept_sealed_and_read_back() -> void:
	var o := _account()
	o._refresh = "refresh-1"
	o._access = "access-1"
	o._access_until = 2000000000.0
	o.callsign = "Tester"
	o._save_account()
	var text := FileAccess.get_file_as_string(o.account_path)
	check(text != "" and not text.contains("refresh-1"), "The saved sign-in must not be plain text")
	check(not FileAccess.file_exists(o.account_path + ".new"), "The staging file must be moved over the saved one")
	var again := _account()
	again.account_path = o.account_path
	again._load_account()
	check(again._refresh == "refresh-1", "The next launch must start signed in")
	check(again._access == "access-1" and again._access_until == 2000000000.0, "A still-valid access token must be kept, so a restart spends no refresh token")
	check(again.callsign == "Tester", "The callsign must come back with the sign-in")
	again.free()
	_forget(o)


func test_a_plain_sign_in_from_an_older_game_still_counts() -> void:
	var o := _account()
	var cf := ConfigFile.new()
	cf.set_value("account", "refresh_token", "legacy")
	cf.set_value("account", "callsign", "Old")
	cf.save(o.account_path)
	o._load_account()
	check(o._refresh == "legacy" and o.callsign == "Old", "An update must not sign the player out")
	_forget(o)


func test_the_games_helper_copies_leave_the_sign_in_alone() -> void:
	var o := _account()
	o._refresh = "player-token"
	o._save_account()
	var helper := _account(false)
	helper.account_path = o.account_path
	helper._load_account()
	check(helper._refresh == "", "A helper copy must not read (and so spend) the player's refresh token")
	helper._refresh = "helper-token"
	helper._save_account()
	check(o._saved_refresh() == "player-token", "A helper copy must not overwrite the saved sign-in")
	helper.free()
	_forget(o)


func test_the_scheme_starts_a_headless_copy() -> void:
	var exe := "C:/Users/José/AppData/Local/Programs/Frontline/Frontline.exe"
	var now := "@=\"\\\"C:\\\\Users\\\\José\\\\AppData\\\\Local\\\\Programs\\\\Frontline\\\\Frontline.exe\\\" --headless -- \\\"%1\\\"\""
	var before := "@=\"\\\"C:\\\\Users\\\\José\\\\AppData\\\\Local\\\\Programs\\\\Frontline\\\\Frontline.exe\\\" \\\"%1\\\"\""
	var export := func(line: String) -> PackedByteArray:
		var b := PackedByteArray([0xFF, 0xFE])
		b.append_array(("Windows Registry Editor Version 5.00\r\n\r\n[HKEY_CURRENT_USER\\Software\\Classes\\frontline\\shell\\open\\command]\r\n" + line + "\r\n").to_utf16_buffer())
		return b
	check(LinksScript.windows_claimed(export.call(now), exe), "The game must recognise its own headless command")
	check(not LinksScript.windows_claimed(export.call(before), exe), "The old command must be claimed again, headless")
	var desktop := "[Desktop Entry]\nExec=\"/opt/frontline/Frontline.x86_64\" --headless -- %u\n"
	check(LinksScript.linux_claimed("frontline-links.desktop\n", desktop, "/opt/frontline/Frontline.x86_64"), "Linux must recognise its headless entry")


func test_an_installed_update_restarts_only_when_the_menu_is_free() -> void:
	var u: Node = UpdaterScript.new()
	u.state = u.State.DOWNLOADING
	check(not u.should_auto_restart(true), "Nothing to restart into until it's installed")
	u.state = u.State.READY
	check(u.should_auto_restart(true), "An installed update restarts by itself from an idle menu")
	check(not u.should_auto_restart(false), "Never out of a battle, a lobby or a join")
	u.auto_restart = false
	check(not u.should_auto_restart(true), "Later holds it off")
	u.free()
