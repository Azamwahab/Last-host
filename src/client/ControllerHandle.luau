--!strict
-- The one possession controller of this client, shared so that no other script creates a
-- second request sequence.

local PossessionClient = require("./Core/PossessionClient")

local ControllerHandle: { controller: PossessionClient.PossessionClient? } = { controller = nil }

return ControllerHandle
