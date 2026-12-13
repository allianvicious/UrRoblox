-- All inputs are Unix seconds. Modern US DST changes at 2am local on Sundays.
local Clock = {}
Clock.interval = 180
Clock.worlds = 7

local function sunday(year, month, n)
	local first = os.time({ year = year, month = month, day = 1, hour = 0 })
	return first + ((1 - os.date("!*t", first).wday) % 7 + (n - 1) * 7) * 86400
end

function Clock.at(now)
	local year = os.date("!*t", now).year
	local spring = sunday(year, 3, 2) + 10 * 3600
	local fall = sunday(year, 11, 1) + 9 * 3600
	local localTime = now - (if now >= spring and now < fall then 7 else 8) * 3600
	local day = math.floor(localTime / 86400)
	local weekday = (day + 4) % 7 -- Sunday = 0
	return {
		day = day,
		world = day % Clock.worlds + 1,
		open = weekday == 0 or weekday == 6,
		slot = math.floor(now / Clock.interval),
		untilNext = Clock.interval - now % Clock.interval,
	}
end

return Clock
