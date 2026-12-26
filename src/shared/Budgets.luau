--!strict
-- Starting limits from section 9 of the plan. These are experiments, not measured capacities.

return table.freeze({
	MAX_PIECES = 300,
	MAX_LINKS = 600,
	MAX_HISTORY = 100,
	MAX_SELECTION = 300,
	-- Edits per player: a burst allowance that refills steadily.
	EDIT_BURST = 20,
	EDIT_REFILL_PER_SECOND = 10,
	SYNC_BURST = 5,
	SYNC_REFILL_PER_SECOND = 0.5,
	-- Accepted and refused outcomes kept so that a retry never edits twice.
	REMEMBERED_REQUESTS = 64,
	MAX_PAYLOAD_DEPTH = 5,
	MAX_PAYLOAD_NODES = 700,
	MAX_STRING_BYTES = 64,
	MAX_ID_NUMBER = 999999999,
})
