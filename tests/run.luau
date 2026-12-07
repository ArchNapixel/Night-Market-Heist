--!strict
-- Lune test runner: `lune run tests/run`. Each spec returns { [testName]: () -> () }.
local process = require("@lune/process")

local specs: { [string]: { [string]: () -> () } } = {
	Format = require("./Format.spec"),
	Economy = require("./Economy.spec"),
	Odds = require("./Odds.spec"),
	Chase = require("./Chase.spec"),
	Config = require("./Config.spec"),
}

local passed, failed = 0, 0
for specName, tests in specs do
	local names = {}
	for name in tests do
		table.insert(names, name)
	end
	table.sort(names)
	for _, name in names do
		local ok, err = pcall(tests[name])
		if ok then
			passed += 1
			print(`  PASS  {specName}: {name}`)
		else
			failed += 1
			print(`  FAIL  {specName}: {name}\n        {err}`)
		end
	end
end

print(`\n{passed} passed, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
