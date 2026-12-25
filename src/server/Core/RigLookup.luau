--!strict
-- Finds the rig a hit part belongs to, through accessories and nested models.

local RigLookup = {}

local MAX_DEPTH = 16

-- The nearest ancestor carrying the body attribute, and its value.
function RigLookup.find(instance: any, attribute: string): (any, string?)
	local node = instance
	for _ = 1, MAX_DEPTH do
		if not node then
			break
		end
		local value = node:GetAttribute(attribute)
		if type(value) == "string" then
			return node, value
		end
		node = node.Parent
	end
	return nil, nil
end

return RigLookup
