--!native
--!strict

local module = {
	minBufferSize = 3
}

export type DynamicBuffer = {
	buffer:buffer,
	capacity:number,
	nextIndex:number
}

type GenericDynamicBuffer<T> = T & DynamicBuffer

------------------------------------ PRIVATE functions

local function resize<T>(dynamicBuffer:GenericDynamicBuffer<T>, capacity:number, resizeHelper:(GenericDynamicBuffer<T>, buffer)->()?)
	if (capacity < module.minBufferSize) then
		return
	end
	
	local newBuffer:buffer = buffer.create(capacity)
	if resizeHelper then
		resizeHelper(dynamicBuffer, newBuffer)
	else
		buffer.copy(newBuffer, 0, dynamicBuffer.buffer, 0, dynamicBuffer.nextIndex)
	end
	
	dynamicBuffer.buffer = newBuffer
	dynamicBuffer.capacity = capacity
end

------------------------------------ PUBLIC functions

module.resize = resize

function module.upsize<T>(dynamicBuffer:GenericDynamicBuffer<T>)
	resize(dynamicBuffer, dynamicBuffer.capacity * 2)
end
function module.downsize<T>(dynamicBuffer:GenericDynamicBuffer<T>)
	resize(dynamicBuffer, math.floor(dynamicBuffer.capacity * 0.5))
end

return module
