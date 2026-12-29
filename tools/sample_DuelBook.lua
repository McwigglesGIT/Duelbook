-- Sample SavedVariables for tools/extract_bugs.py.
-- This is not a live player file.

DuelBookDB = {
	["schemaVersion"] = 6,
	["settings"] = {
		["transport"] = "addon",
		["debug"] = false,
	},
	["eventLog"] = {
		{
			["time"] = 1767000000,
			["kind"] = "bug",
			["text"] = "captured #1 DuelBook/Core.lua:561",
		}, -- [1]
	},
	["bugs"] = {
		["schema"] = 1,
		["nextId"] = 3,
		["list"] = {
			{
				["id"] = 1,
				["count"] = 2,
				["firstSeen"] = 1767000000,
				["lastSeen"] = 1767000060,
				["version"] = "0.7.0",
				["build"] = "1.60.1 / 60000 / 16001",
				["message"] = "DuelBook debug throw: deliberate test error",
				["location"] = "DuelBook/Core.lua:561",
				["stack"] = "DuelBook/Core.lua:561: in function <DuelBook/Core.lua:560>",
				["kind"] = "error",
				["log"] = {
					"2026-12-29 10:00:00 [bug] captured #1 DuelBook/Core.lua:561", -- [1]
				},
				["context"] = {
					["tab"] = "open",
					["transport"] = "addon",
					["testSeason"] = true,
					["version"] = "0.7.0",
				},
			}, -- [1]
		},
		["reports"] = {
			{
				["id"] = 2,
				["time"] = 1767000120,
				["text"] = "Rated Sign up stayed on Waiting after the round started.",
				["version"] = "0.7.0",
				["build"] = "1.60.1 / 60000 / 16001",
				["log"] = {
					"2026-12-29 10:00:00 [bug] captured #1 DuelBook/Core.lua:561", -- [1]
				},
			}, -- [1]
		},
	},
}
