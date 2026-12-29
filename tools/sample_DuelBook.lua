
DuelBookDB = {
	["schemaVersion"] = 7,
	["settings"] = {
		["transport"] = "addon",
		["windowScale"] = 1,
		["showArmour"] = true,
		["factionTheme"] = "auto",
	},
	["bugs"] = {
		["schema"] = 1,
		["nextId"] = 3,
		["list"] = {
			{
				["id"] = 1,
				["count"] = 2,
				["firstSeen"] = 1700000000,
				["lastSeen"] = 1700000100,
				["version"] = "0.7.0",
				["build"] = "1.60.1 / 71619 / 16001",
				["message"] = "DuelBook debug throw: deliberate test error",
				["location"] = "DuelBook/Core.lua:549",
				["stack"] = "DuelBook/Core.lua:549: DuelBook debug throw: deliberate test error",
				["log"] = {
					"2023-11-14 22:13:20 [bug] captured #1 DuelBook/Core.lua:549",
				},
				["context"] = {
					["tab"] = "open",
					["transport"] = "addon",
					["testSeason"] = true,
					["version"] = "0.7.0",
				},
				["kind"] = "handler",
			},
		},
		["reports"] = {
			{
				["id"] = 2,
				["time"] = 1700000200,
				["text"] = "The options window did not stay open after /reload.",
				["version"] = "0.7.0",
				["build"] = "1.60.1 / 71619 / 16001",
				["context"] = {
					["tab"] = "open",
					["transport"] = "addon",
					["testSeason"] = true,
				},
			},
		},
	},
}
