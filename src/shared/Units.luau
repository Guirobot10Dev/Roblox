--!strict
-- The only place that converts between blueprint ticks and Roblox studs.

local Units = {
	TICKS_PER_PITCH = 12,
	STUDS_PER_PITCH = 1,
	PLATE_TICKS = 4,
	BRICK_TICKS = 12,
	STUD_HEIGHT_TICKS = 2,
	STUD_HALF_WIDTH_TICKS = 4,
	-- Working volume of one bay: 96 x 64 x 96 pitches.
	PLOT_TICKS = table.freeze({ 96 * 12, 64 * 12, 96 * 12 }) :: { number },
	PLOT_SPACING_STUDS = 160,
}

function Units.toStuds(ticks: number): number
	return ticks / Units.TICKS_PER_PITCH * Units.STUDS_PER_PITCH
end

function Units.toTicks(studs: number): number
	return studs / Units.STUDS_PER_PITCH * Units.TICKS_PER_PITCH
end

return table.freeze(Units)
