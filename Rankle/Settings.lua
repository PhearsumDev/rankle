-- Rankle - Settings.lua
--
-- Starting values for a new character or a fresh install. In-game settings
-- are saved by the client and win over this file, so you only need it if you
-- want different defaults, or if your client forgets addon settings (the
-- September beta did). In that case run /rankle export, copy, and paste over
-- this whole file, then restart the client.
--
-- Delete a line to fall back to the built-in default.

RankleSettings = {

	enabled = true,       -- warn on downranked casts
	sound = false,        -- play a sound with each warning
	quietLogin = false,   -- no chat message at login
	checkBars = true,     -- check bars for old ranks at login
	autoFix = true,       -- auto-replace spells when you learn a rank
	announceFix = true,   -- say in chat when a spell is replaced
	trainAllButton = true, -- show Train all beside class trainers
	throttle = 20,        -- seconds between repeat warnings
	tooltipLine = true,   -- next rank, level and price in spell tooltips
	cityReminder = true,  -- mention waiting ranks at inns and cities
	profCap = true,       -- say when a profession needs its next tier
	trainConfirm = false, -- Train all asks for a second click
	reserve = 0,          -- gold Train all always leaves you with

	-- Training planner (/rankle plan)
	planAlerts = true,         -- on level-up, say what's newly trainable
	planShowTrained = false,   -- list ranks you already have
	planShowTalents = false,   -- list talent ranks you don't have
	planShowHidden = false,    -- list spells you've hidden

	-- Spells you never want the planner to recommend (right-click one in the
	-- planner to hide it). Lowercase, exact spell name.
	planHidden = {
		-- ["explorer imp"] = true,
	},

	-- true = every rank; { [3] = true } = only those ranks
	ignore = {
		-- ["healing wave"] = { [1] = true, [3] = true },
		-- ["frost armor"] = true,
	},
}
