--!strict
-- Bounds retries for assets that fail to load, and reports each one only once. Pure logic.

local AssetBudget = {}
AssetBudget.__index = AssetBudget

type Entry = { attempts: number, nextAt: number, disabled: boolean }
type Fields = {
	_maxAttempts: number,
	_backoff: number,
	_report: (key: string, reason: string) -> (),
	_entries: { [string]: Entry },
}
export type AssetBudget = typeof(setmetatable({} :: Fields, AssetBudget))

function AssetBudget.new(
	maxAttempts: number,
	backoff: number,
	report: (key: string, reason: string) -> ()
): AssetBudget
	return setmetatable(
		{ _maxAttempts = maxAttempts, _backoff = backoff, _report = report, _entries = {} } :: Fields,
		AssetBudget
	)
end

local function entryFor(self: AssetBudget, key: string): Entry
	local entry = self._entries[key]
	if not entry then
		entry = { attempts = 0, nextAt = 0, disabled = false }
		self._entries[key] = entry
	end
	return entry
end

function AssetBudget.canTry(self: AssetBudget, key: string, now: number): boolean
	local entry = entryFor(self, key)
	return not entry.disabled and now >= entry.nextAt
end

function AssetBudget.disable(self: AssetBudget, key: string, reason: string)
	local entry = entryFor(self, key)
	if not entry.disabled then
		entry.disabled = true
		self._report(key, reason)
	end
end

function AssetBudget.failed(self: AssetBudget, key: string, now: number, reason: string)
	local entry = entryFor(self, key)
	entry.attempts += 1
	entry.nextAt = now + self._backoff * 2 ^ (entry.attempts - 1)
	if entry.attempts >= self._maxAttempts then
		self:disable(key, reason)
	end
end

function AssetBudget.succeeded(self: AssetBudget, key: string)
	entryFor(self, key).attempts = 0
end

return AssetBudget
