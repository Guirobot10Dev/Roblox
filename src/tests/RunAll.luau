--!strict
-- Runs every spec and prints a summary. Studio play sessions run this on the server automatically.

local Harness = require(script.Parent.Harness)

return function(): (number, { string })
	local harness = Harness.new()
	for _, spec in
		{
			require(script.Parent.CatalogSpec),
			require(script.Parent.PlacementSpec),
			require(script.Parent.HistorySpec),
			require(script.Parent.RequestSpec),
			require(script.Parent.EditorSpec),
		}
	do
		spec(harness)
	end
	print(`[BrickWorks] self-test: {harness.passed} passed, {#harness.failures} failed`)
	for _, failure in harness.failures do
		warn("[BrickWorks] FAILED " .. failure)
	end
	return harness.passed, harness.failures
end
