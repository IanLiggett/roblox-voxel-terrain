--!native
--!strict

--[[
Description:
	Circular buffer queue that resizes as necessary, attempted to optimize for very hot code
]]

local module = {}

local DynamicBuffers = require(script.Parent)
type DynamicBuffer = DynamicBuffers.DynamicBuffer

export type DynamicQueue = DynamicBuffer & {
	firstIndex:number,
	usedBytes:number
}

export type DynamicU8Queue = DynamicQueue
export type DynamicU16Queue = DynamicQueue
export type DynamicU32Queue = DynamicQueue

local U8_SIZE = 1
local U16_SIZE = 2
local U32_SIZE = 4

local readu8 = buffer.readu8
local readu16 = buffer.readu16
local readu32 = buffer.readu32

local writeu8 = buffer.writeu8
local writeu16 = buffer.writeu16
local writeu32 = buffer.writeu32

------------------------------------ PRIVATE functions

-- resizes the buffer by taking everything from the first index to the end of the buffer and putting it at the beginning of the new buffer, and then putting the rest remaining after that
local function resize(dynamicQueue:DynamicQueue, newBuffer:buffer)
	local firstIndex:number = dynamicQueue.firstIndex
	dynamicQueue.nextIndex = dynamicQueue.capacity
	buffer.copy(newBuffer, 0, dynamicQueue.buffer, dynamicQueue.firstIndex)
	buffer.copy(newBuffer, math.max(dynamicQueue.capacity, dynamicQueue.nextIndex) - firstIndex, dynamicQueue.buffer, 0, firstIndex)
end


------------------------------------ PUBLIC functions

function module.newDynamicU8Queue(initialCapacity:number):DynamicU8Queue
	initialCapacity = math.max(initialCapacity, DynamicBuffers.minBufferSize)
	return {
		buffer = buffer.create(initialCapacity),
		capacity = initialCapacity,
		firstIndex = 0,
		nextIndex = 0,
		usedBytes = 0
	}
end

function module.newDynamicU16Queue(initialCapacity:number):DynamicU16Queue
	initialCapacity = math.max(initialCapacity, DynamicBuffers.minBufferSize)
	return {
		buffer = buffer.create(initialCapacity * U16_SIZE),
		capacity = initialCapacity * U16_SIZE,
		firstIndex = 0,
		nextIndex = 0,
		usedBytes = 0
	}
end

function module.newDynamicU32Queue(initialCapacity:number):DynamicU32Queue
	initialCapacity = math.max(initialCapacity, DynamicBuffers.minBufferSize)
	return {
		buffer = buffer.create(initialCapacity * U32_SIZE),
		capacity = initialCapacity * U32_SIZE,
		firstIndex = 0,
		nextIndex = 0,
		usedBytes = 0
	}
end

function module.getU8Size(dynamicQueue:DynamicU8Queue):number
	return dynamicQueue.usedBytes
end

function module.popU8(dynamicQueue:DynamicU8Queue):number?
	if (dynamicQueue.usedBytes == 0) then
		return nil
	end
	
	local popped:number = readu8(dynamicQueue.buffer, dynamicQueue.firstIndex)
	dynamicQueue.firstIndex += U8_SIZE
	if dynamicQueue.firstIndex >= dynamicQueue.capacity then
		dynamicQueue.firstIndex = 0
	end
	dynamicQueue.usedBytes -= U8_SIZE
	return popped
end

function module.pushU8(dynamicQueue:DynamicU8Queue, number:number)
	-- check if buffer needs to resize
	local capacity:number = dynamicQueue.capacity
	if (capacity == dynamicQueue.usedBytes) then
		DynamicBuffers.resize(dynamicQueue, capacity * 2, resize)
	end
	
	-- wrap nextIndex
	local nextIndex:number = dynamicQueue.nextIndex
	if (nextIndex >= capacity) then
		nextIndex = 0
	end
	
	-- write to buffer
	writeu8(dynamicQueue.buffer, nextIndex, number)
	-- increment next index / used bytes
	dynamicQueue.usedBytes += U8_SIZE
	dynamicQueue.nextIndex = nextIndex + U8_SIZE
end


function module.getU16Size(dynamicQueue:DynamicU8Queue):number
	return dynamicQueue.usedBytes / U16_SIZE
end

function module.popU16(dynamicQueue:DynamicU8Queue):number?
	if (dynamicQueue.usedBytes == 0) then
		return nil
	end
	
	local popped:number = readu16(dynamicQueue.buffer, dynamicQueue.firstIndex)
	dynamicQueue.firstIndex += U16_SIZE
	if dynamicQueue.firstIndex >= dynamicQueue.capacity then
		dynamicQueue.firstIndex = 0
	end
	dynamicQueue.usedBytes -= U16_SIZE
	return popped
end

function module.pushU16(dynamicQueue:DynamicU8Queue, number:number)
	-- check if buffer needs to resize
	local capacity:number = dynamicQueue.capacity
	if (capacity == dynamicQueue.usedBytes) then
		DynamicBuffers.resize(dynamicQueue, capacity * 2, resize)
	end

	-- wrap nextIndex
	local nextIndex:number = dynamicQueue.nextIndex
	if (nextIndex >= capacity) then
		nextIndex = 0
	end

	-- write to buffer
	writeu16(dynamicQueue.buffer, nextIndex, number)
	-- increment next index / used bytes
	dynamicQueue.usedBytes += U16_SIZE
	dynamicQueue.nextIndex = nextIndex + U16_SIZE
end


function module.getU132Size(dynamicQueue:DynamicU8Queue):number
	return dynamicQueue.usedBytes / U32_SIZE
end

function module.popU32(dynamicQueue:DynamicU8Queue):number?
	if (dynamicQueue.usedBytes == 0) then
		return nil
	end

	local popped:number = readu32(dynamicQueue.buffer, dynamicQueue.firstIndex)
	dynamicQueue.firstIndex += U32_SIZE
	if dynamicQueue.firstIndex >= dynamicQueue.capacity then
		dynamicQueue.firstIndex = 0
	end
	dynamicQueue.usedBytes -= U32_SIZE
	return popped
end

function module.pushU32(dynamicQueue:DynamicU8Queue, number:number)
	-- check if buffer needs to resize
	local capacity:number = dynamicQueue.capacity
	if (capacity == dynamicQueue.usedBytes) then
		DynamicBuffers.resize(dynamicQueue, capacity * 2, resize)
	end

	-- wrap nextIndex
	local nextIndex:number = dynamicQueue.nextIndex
	if (nextIndex >= capacity) then
		nextIndex = 0
	end

	-- write to buffer
	writeu32(dynamicQueue.buffer, nextIndex, number)
	-- increment next index / used bytes
	dynamicQueue.usedBytes += U32_SIZE
	dynamicQueue.nextIndex = nextIndex + U32_SIZE
end


return module
