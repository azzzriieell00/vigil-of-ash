extends Node
## Headless test runner.
##   godot --headless --path . res://tests/test_runner.tscn [-- --filter=name --junit=path]
## Discovers tests/unit/test_*.gd and tests/integration/test_*.gd, runs every
## test_* method, prints a report and exits with code 0 (all pass) or 1.

const DIRS := ["res://tests/unit/", "res://tests/integration/"]

var _filter := ""
var _junit := ""
var _verbose := false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--verbose":
			_verbose = true
		elif a.begins_with("--filter="):
			_filter = a.substr(9)
		elif a.begins_with("--junit="):
			_junit = a.substr(8)
	# isolate saves/settings from a real player profile
	SaveManager.save_dir = "user://test_saves/"
	_run.call_deferred()


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	var total := 0
	var failed := 0
	var asserts := 0
	var lines: Array[String] = []
	var cases: Array = []
	for dir in DIRS:
		var d := DirAccess.open(dir)
		if d == null:
			continue
		var files := d.get_files()
		files.sort()
		for f in files:
			f = f.trim_suffix(".remap")
			if not (f.begins_with("test_") and f.ends_with(".gd")):
				continue
			if _filter != "" and not f.contains(_filter):
				continue
			var script: GDScript = load(dir + f)
			if script == null or not script.can_instantiate():
				print("FAIL  %s does not compile (see SCRIPT ERROR above)" % f)
				lines.append("LOAD FAIL  %s" % f)
				failed += 1
				total += 1
				continue
			var tc: TestCase = script.new()
			tc.name = f.get_basename()
			add_child(tc)
			for m in tc.get_method_list():
				var mn: String = m["name"]
				if not mn.begins_with("test_"):
					continue
				total += 1
				tc.current_test = "%s::%s" % [f.get_basename(), mn]
				var before := tc.failures.size()
				var ts := Time.get_ticks_msec()
				if _verbose:
					print("RUN   ", tc.current_test)
				await tc.before_each()
				await tc.call(mn)
				await tc.after_each()
				var ms := Time.get_ticks_msec() - ts
				var ok := tc.failures.size() == before
				if not ok:
					failed += 1
				var line := "%s  %-62s %5d ms" % ["PASS" if ok else "FAIL", tc.current_test, ms]
				print(line)
				for i in range(before, tc.failures.size()):
					print("      -> ", tc.failures[i])
				lines.append(line)
				cases.append({"name": tc.current_test, "ok": ok, "ms": ms, "errors": tc.failures.slice(before)})
			asserts += tc.assertions
			tc.queue_free()
			await get_tree().process_frame
	var secs := (Time.get_ticks_msec() - t0) / 1000.0
	print("\n==== %d tests, %d failed, %d assertions, %.1fs ====" % [total, failed, asserts, secs])
	if _junit != "":
		_write_junit(cases, secs)
	AudioManager.quit_game(1 if failed > 0 else 0)


func _write_junit(cases: Array, secs: float) -> void:
	var xml := '<?xml version="1.0" encoding="UTF-8"?>\n<testsuite name="vigil-of-ash" tests="%d" failures="%d" time="%.2f">\n' % [cases.size(), cases.filter(func(c): return not c["ok"]).size(), secs]
	for c in cases:
		xml += '  <testcase name="%s" time="%.3f">' % [str(c["name"]).xml_escape(), c["ms"] / 1000.0]
		for e in c["errors"]:
			xml += '<failure message="%s"/>' % str(e).xml_escape()
		xml += "</testcase>\n"
	xml += "</testsuite>\n"
	var f := FileAccess.open(_junit, FileAccess.WRITE)
	if f:
		f.store_string(xml)
