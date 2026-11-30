extends "res://tests/test_case.gd"
## data/balance.tres carries the documented defaults.


func run() -> void:
	var balance: Balance = load("res://data/balance.tres")
	check(balance != null, "balance resource loads")
	if balance == null:
		return
	var defaults := Balance.new()
	for property in Balance.new().get_property_list():
		if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
			var name: String = property["name"]
			var got: Variant = balance.get(name)
			if got is Color:
				check((got as Color).is_equal_approx(defaults.get(name)), "balance.%s" % name)
			else:
				check_eq(got, defaults.get(name), "balance.%s" % name)
	check_eq(balance.player_rgb.r8, 214, "player red")
	check_eq(balance.player_rgb.g8, 110, "player green")
	check_eq(balance.player_rgb.b8, 64, "player blue")
	check_eq(balance.detect_hz, 10, "detect rate")
	check_near(balance.speed_stand, 96.0, 0.0, "stand speed")
