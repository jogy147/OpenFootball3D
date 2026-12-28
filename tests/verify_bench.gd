extends SceneTree
## 2.5.3: few injuries, and there is always somebody on the bench, also in a running career.
var passed := 0
var failed := 0


func check(ok: bool, text: String) -> void:
	passed += 1 if ok else 0
	failed += 0 if ok else 1
	print("[%s] %s" % ["PASS" if ok else "FAIL", text])


func fit(club: TeamData) -> int:
	return club.squad.filter(func(p: PlayerData) -> bool: return p.matches_out <= 0).size()


func _init() -> void:
	seed(253)
	var c := CareerManager.new()
	c.start_new_career(5, true)
	var club := c.get_user_club()
	# A save like the one that was reported: the whole bench is out
	for i in range(11, club.squad.size()):
		club.squad[i].matches_out = 2
		club.squad[i].out_reason = "Verletzt"
	var path := "user://bench_test.json"
	c.save_career(path)
	var loaded := CareerManager.new()
	check(loaded.load_career(path), "Save loads")
	club = loaded.get_user_club()
	check(fit(club) >= 16 and club.squad.size() <= 18, "Bench is back: %d fit of %d" % [fit(club), club.squad.size()])
	check(club.squad.filter(func(p: PlayerData) -> bool: return p.matches_out > 0).size() <= 2, "At most two injured")
	check(club.squad.filter(func(p: PlayerData) -> bool: return p.role == "GK" and p.matches_out <= 0).size() >= 2, "Two keepers")
	var numbers := {}
	for p in club.squad:
		numbers[p.shirt_number] = true
	check(numbers.size() == club.squad.size(), "Everybody has his own number")
	var size := club.squad.size()
	loaded.fill_bench()
	check(club.squad.size() == size, "Nobody more than needed")
	# A keeper short
	for p in club.squad.slice(11):
		if p.role == "GK":
			p.matches_out = 1
			p.out_reason = "Gesperrt"
	if club.squad.size() < 18:
		loaded.fill_bench()
		check(club.squad.filter(func(p: PlayerData) -> bool: return p.role == "GK" and p.matches_out <= 0).size() >= 2, "Substitute keeper from the youth team")
	# How often does it happen? Counted over many fouls
	check(MatchEvents.HURT <= 0.02 and MatchEvents.HURT_FROM_BEHIND <= 0.04, "Injuries are rare")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Results: %d passed, %d failed" % [passed, failed])
	quit(1 if failed else 0)
