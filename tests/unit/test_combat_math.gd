extends TestCase
## Damage formula, blocking, progression curves, weapon scaling.


func test_mitigation_bounds_and_monotonic() -> void:
	assert_almost(DamageCalculator.mitigate(100, 0, 0), 100.0, 0.001, "no defence = full damage")
	assert_almost(DamageCalculator.mitigate(100, 0, 0.25), 75.0, 0.001, "absorption is a percentage")
	assert_eq(DamageCalculator.mitigate(0, 50, 0), 0.0, "zero raw stays zero")
	var prev := INF
	for d in [0, 20, 60, 150, 400, 2000]:
		var v := DamageCalculator.mitigate(100, d, 0)
		assert_true(v <= prev, "more defence never increases damage (def %d)" % d)
		assert_true(v >= 100 * DamageCalculator.MIN_THROUGH - 0.001, "floor of %d%% always gets through" % int(DamageCalculator.MIN_THROUGH * 100))
		prev = v
	assert_almost(DamageCalculator.mitigate(100, 0, 2.0), 5.0, 0.001, "absorption is clamped to 95%")


func test_compute_is_deterministic_and_typed() -> void:
	var rating := {"physical": 180.0, "fire": 40.0}
	var def := {"physical": 60.0, "fire": 30.0, "absorb_physical": 0.1, "absorb_fire": 0.2}
	var a := DamageCalculator.compute(rating, 1.2, def)
	var b := DamageCalculator.compute(rating, 1.2, def)
	assert_eq(a.total, b.total, "same inputs -> same damage (no RNG)")
	assert_almost(a.total, a.physical + a.fire, 0.001, "total = sum of types")
	assert_gt(a.fire, 0.0, "fire component present")
	var crit := DamageCalculator.compute(rating, 1.2, def, true)
	assert_gt(crit.total, a.total * 2.0, "critical multiplies damage")
	var tiny := DamageCalculator.compute({"physical": 0.5, "fire": 0.0}, 1.0, {"physical": 999})
	assert_eq(tiny.total, 1.0, "any landed hit deals at least 1")


func test_blocking() -> void:
	var r := DamageCalculator.blocked(100, 0.62, 120, 38)
	assert_almost(float(r["damage"]), 38.0, 0.01, "block absorbs block_absorb fraction")
	assert_gt(float(r["stamina"]), 8.0, "blocking costs stamina")
	var stable := DamageCalculator.blocked(100, 0.62, 120, 80)
	assert_lt(float(stable["stamina"]), float(r["stamina"]), "higher stability = cheaper blocks")


func test_progression_curves() -> void:
	assert_eq(Progression.level_from_attributes(Progression.START_ATTRIBUTES), 1, "starting class is level 1")
	var last := 0
	for l in range(1, 60):
		var c := Progression.level_cost(l)
		assert_gt(c, last, "level cost strictly increases at %d" % l)
		last = c
	assert_gt(Progression.max_health(13), Progression.max_health(12), "vigor raises HP")
	var early := Progression.max_health(21) - Progression.max_health(20)
	var late := Progression.max_health(61) - Progression.max_health(60)
	assert_gt(early, late, "vigor has diminishing returns")
	assert_gt(Progression.max_stamina(20), Progression.max_stamina(10), "endurance raises stamina")
	for s in [0, 10, 40, 99]:
		var f := Progression.stat_factor(s)
		assert_true(f >= 0.0 and f < 1.0, "stat factor bounded for %d" % s)


func test_weapon_scaling() -> void:
	var w := DataRegistry.weapon(&"longsword")
	assert_true(w != null, "longsword exists")
	var base := Progression.START_ATTRIBUTES.duplicate()
	var ar := Progression.attack_rating(w, base)
	var stronger := base.duplicate()
	stronger[&"strength"] = 30
	assert_gt(Progression.attack_rating(w, stronger)["physical"], ar["physical"], "strength scales the longsword")
	var dex := base.duplicate()
	dex[&"dexterity"] = 30
	assert_gt(Progression.attack_rating(w, dex)["physical"], ar["physical"], "dexterity scales the longsword")
	assert_gt(Progression.attack_rating(w, base, 3)["physical"], ar["physical"], "upgrades raise attack")
	var weak := base.duplicate()
	weak[&"strength"] = 5
	assert_lt(Progression.attack_rating(w, weak)["physical"], ar["physical"] * 0.7, "unmet requirement penalises attack")
	var dagger := DataRegistry.weapon(&"penitent_dagger")
	var d_ar := Progression.attack_rating(dagger, dex)
	var d_ar_str := Progression.attack_rating(dagger, stronger)
	assert_gt(d_ar["physical"], d_ar_str["physical"], "dagger favours dexterity over strength")
