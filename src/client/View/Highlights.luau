--!strict
-- Cyan outlines on eligible, visible hosts while targeting. Occluded depth mode means
-- nothing shows through walls.

local Debris = game:GetService("Debris")

local CYAN = Color3.fromRGB(67, 217, 230)
local PULSE_SECONDS = 0.35

local Highlights = {}
Highlights.__index = Highlights

type Entry = { highlight: Highlight, marker: BillboardGui }
type Fields = { _entries: { [Model]: Entry } }
export type Highlights = typeof(setmetatable({} :: Fields, Highlights))

function Highlights.new(): Highlights
	return setmetatable({ _entries = {} } :: Fields, Highlights)
end

local function create(model: Model): Entry
	local highlight = Instance.new("Highlight")
	highlight.Adornee = model
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.OutlineColor = CYAN
	highlight.FillColor = CYAN
	highlight.Parent = workspace.CurrentCamera

	-- A shape cue for the selected host, so selection does not rely on color.
	local marker = Instance.new("BillboardGui")
	marker.Adornee = (model:FindFirstChild("Head") :: any) or model
	marker.Size = UDim2.fromOffset(28, 28)
	marker.StudsOffsetWorldSpace = Vector3.new(0, 2, 0)
	marker.AlwaysOnTop = false
	local arrow = Instance.new("TextLabel")
	arrow.BackgroundTransparency = 1
	arrow.Size = UDim2.fromScale(1, 1)
	arrow.Font = Enum.Font.GothamBold
	arrow.TextScaled = true
	arrow.TextColor3 = CYAN
	arrow.Text = "▼"
	arrow.Parent = marker
	marker.Parent = workspace.CurrentCamera
	return { highlight = highlight, marker = marker }
end

local function destroy(entry: Entry)
	entry.highlight:Destroy()
	entry.marker:Destroy()
end

-- urgent makes candidates stand out more, for the few seconds of an emergency.
function Highlights.show(self: Highlights, models: { Model }, selected: Model?, urgent: boolean?)
	local wanted: { [Model]: boolean } = {}
	for _, model in models do
		wanted[model] = true
		local entry = self._entries[model] or create(model)
		self._entries[model] = entry
		local isSelected = model == selected
		if urgent then
			entry.highlight.FillTransparency = if isSelected then 0.4 else 0.8
			entry.highlight.OutlineTransparency = 0
		else
			entry.highlight.FillTransparency = if isSelected then 0.7 else 1
			entry.highlight.OutlineTransparency = if isSelected then 0 else 0.4
		end
		local size = if urgent then 44 else 28
		entry.marker.Size = UDim2.fromOffset(size, size)
		entry.marker.Enabled = isSelected
	end
	for model, entry in table.clone(self._entries) do
		if not wanted[model] then
			destroy(entry)
			self._entries[model] = nil
		end
	end
end

-- Brief link between the old and new body.
function Highlights.pulse(_self: Highlights, from: Model?, to: Model?)
	local a = from and from:FindFirstChild("UpperTorso")
	local b = to and to:FindFirstChild("UpperTorso")
	if not a or not b then
		return
	end
	local start = Instance.new("Attachment")
	start.Parent = a
	local finish = Instance.new("Attachment")
	finish.Parent = b
	local beam = Instance.new("Beam")
	beam.Attachment0 = start
	beam.Attachment1 = finish
	beam.Color = ColorSequence.new(CYAN)
	beam.Transparency = NumberSequence.new(0.4)
	beam.Width0 = 0.3
	beam.Width1 = 0.3
	beam.FaceCamera = true
	beam.Parent = start
	Debris:AddItem(start, PULSE_SECONDS)
	Debris:AddItem(finish, PULSE_SECONDS)
end

return Highlights
