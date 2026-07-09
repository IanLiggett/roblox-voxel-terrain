--!strict
--!native

--[[ Utility
Description: 
	Various utility functions that don't fit well into any one specific module (doesn't happen very often)

Public API:
	wrapIncrement(number:number, max:number):number
		increments number, wraps to 1 if it exceeds max
		
	roundTo(number:number, base:number):number
		rounds number to base
		
	roundVector3To(vector:Vector3, base:number):Vector3
		rounds vector to base
		
Constraints:
	Shouldn't contain anything that would fit better in a different module
]]

local module = {}

function module.wrapIncrement(number:number, max:number):number
	number += 1
	if (number > max) then
		return 1
	end
	return number
end

function module.roundTo(number:number, base:number):number
	return math.round(number / base) * base
end

local roundTo = module.roundTo
function module.roundVector3To(vector:Vector3, base:number):Vector3
	return Vector3.new(roundTo(vector.X, base), roundTo(vector.Y, base), roundTo(vector.Z, base))
end

return module
