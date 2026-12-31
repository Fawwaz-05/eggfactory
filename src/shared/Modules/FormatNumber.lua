-- FormatNumber.lua
-- V8 FIX: accurate large-number formatting without stripping integer trailing zeros
-- (fixes $100M -> "$1M", $180Qa -> "$18Qa", and 999.99T -> "$1T" bugs),
-- plus realistic freight weight formatting (kg / t).

local FormatNumber = {}
local SUFFIXES = {"","K","M","B","T","Qa","Qi","Sx","Sp","Oc","No","Dc","Ud","Dd","Td","Qad","Qid","Sxd","Spd","Ocd","Nod","Vg"}

local function trimDecimalZeros(s: string): string
	if s:find(".", 1, true) then
		s = s:gsub("0+$", ""):gsub("%.$", "")
	end
	return s
end

function FormatNumber.fmt(n: number): string
	n = tonumber(n) or 0
	if n ~= n then return "0" end
	if n == math.huge then return "INF" end
	if n == -math.huge then return "-INF" end
	local neg = n < 0
	n = math.abs(n)
	if n < 999.95 then
		local s
		if math.abs(n - math.floor(n + 0.5)) < 1e-6 then
			s = tostring(math.floor(n + 0.5))
		else
			s = trimDecimalZeros(string.format("%.1f", n))
		end
		if s == "0" then neg = false end
		return (neg and "-" or "") .. s
	end

	-- Step by powers of 1000 cleanly to avoid IEEE-754 log(1e9, 1000) = 2.9999999999999996 drift
	local idx = 0
	local scaled = n
	while scaled >= 999.5 and idx < (#SUFFIXES - 1) do
		scaled /= 1000
		idx += 1
	end

	local s
	if scaled >= 100 then
		s = string.format("%.0f", scaled)
		if tonumber(s) and tonumber(s) >= 1000 and idx < (#SUFFIXES - 1) then
			idx += 1
			s = "1"
		end
	elseif scaled >= 10 then
		s = trimDecimalZeros(string.format("%.1f", scaled))
	else
		s = trimDecimalZeros(string.format("%.2f", scaled))
	end
	return (neg and "-" or "") .. s .. SUFFIXES[idx + 1]
end

-- Realistic freight weight units: <1000 kg -> "500 kg", >=1000 kg -> "1.5 t"
function FormatNumber.fmtWeight(kg: number): string
	kg = tonumber(kg) or 0
	if math.abs(kg) >= 1000 then
		return FormatNumber.fmt(kg / 1000) .. " t"
	end
	return FormatNumber.fmt(kg) .. " kg"
end

setmetatable(FormatNumber, { __call = function(_, n) return FormatNumber.fmt(n) end })

return FormatNumber