extends RefCounted

# Keep equipment IDs tied to their combat roles. Schools are shop filters,
# independent of the mechanics (guidance, shield, rolling projectile, etc.).
static func definitions(db):
	var magic=JSON.parse_string(FileAccess.get_file_as_string("res://fantasy.json"))
	return {
		"Modern":{
			guns=db.WEAPONS,gear=db.ITEMS,basic="baby",explosion="missile",
			starter={},unit="tank",merchant="Arms Dealer",level="Arms level",
			themes=db.SKY_THEMES,preferences={
				easy=["missile","fuel","leapfrog"],normal=["fuel","missile","babynuke"],
				hard=["shield","fuel","mirv","battery"],expert=["supermag","fuel","nuke","battery"]
			},
			extras=[["roller","napalm"],["sandhog","funky"],["laser","battery"]],
			supplies=["parachute","missile"],excavate=["riotblast","riotcharge","digger"]
		},
		"Fantasy":magic
	}
