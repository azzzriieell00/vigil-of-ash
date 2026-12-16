extends TestCase
## Health, stamina, poise/posture meters and status build-up.


func test_health() -> void:
	var h := HealthComponent.new()
	add_child(h)
	h.setup(100)
	var died_count := [0]
	h.died.connect(func(): died_count[0] += 1)
	assert_eq(h.apply_damage(30), 30.0, "damage applied")
	assert_eq(h.current, 70.0)
	h.heal(100)
	assert_eq(h.current, 100.0, "heal clamps to max")
	assert_eq(h.apply_damage(250), 100.0, "overkill reports actual damage dealt")
	assert_true(h.is_dead)
	h.apply_damage(10)
	assert_eq(died_count[0], 1, "death fires exactly once")
	h.heal(50)
	assert_eq(h.current, 0.0, "cannot heal the dead")
	h.revive(0.5)
	assert_false(h.is_dead)
	assert_eq(h.current, 50.0, "revive restores ratio")
	h.queue_free()


func test_stamina() -> void:
	var s := StaminaComponent.new()
	add_child(s)
	s.setup(100)
	assert_true(s.spend(80))
	assert_true(s.can_act(), "can act with stamina left")
	assert_true(s.spend(80), "Souls rule: an action may start with any stamina > 0")
	assert_eq(s.current, 0.0, "stamina floors at zero")
	assert_false(s.can_act())
	assert_false(s.spend(5), "no actions at zero stamina")
	s.tick(0.3)
	assert_eq(s.current, 0.0, "regen waits for its delay")
	s.tick(0.5)
	s.tick(1.0)
	assert_gt(s.current, 40.0, "regen resumes after delay")
	var before := s.current
	s.guarding = true
	s.tick(0.5)
	var guard_gain := s.current - before
	s.guarding = false
	before = s.current
	s.tick(0.5)
	assert_gt(s.current - before, guard_gain, "guarding slows regen")
	s.queue_free()


func test_poise_and_posture() -> void:
	var poise := BalanceMeter.new()
	add_child(poise)
	poise.setup(40, false)
	assert_false(poise.apply(25), "poise holds")
	assert_true(poise.apply(20), "poise breaks when depleted")
	assert_eq(poise.value, 40.0, "poise resets after breaking")
	var posture := BalanceMeter.new()
	add_child(posture)
	posture.setup(100, true)
	assert_eq(posture.value, 0.0, "posture starts empty")
	assert_false(posture.apply(60))
	posture.tick(3.0)
	assert_lt(posture.value, 60.0, "posture recovers after delay")
	posture.apply(30)
	assert_true(posture.apply(200), "posture breaks when full")
	poise.queue_free()
	posture.queue_free()


func test_burn_status() -> void:
	var st := StatusComponent.new()
	add_child(st)
	var dmg := [0.0]
	st.damage_callback = func(a: float): dmg[0] += a
	assert_false(st.add_buildup(StatusComponent.BURN, 60))
	st.tick(1.0)
	assert_lt(st.burn_buildup, 60.0, "build-up decays")
	assert_true(st.add_buildup(StatusComponent.BURN, 60), "build-up procs at threshold")
	assert_true(st.is_burning())
	for i in 60:
		st.tick(0.1)
	assert_false(st.is_burning(), "burn ends")
	assert_almost(dmg[0], st.burn_dps * st.burn_duration, 1.0, "burn deals dps x duration")
	st.resistance = 0.5
	st.add_buildup(StatusComponent.BURN, 100)
	assert_almost(st.burn_buildup, 50.0, 0.01, "resistance reduces build-up")
	st.queue_free()
