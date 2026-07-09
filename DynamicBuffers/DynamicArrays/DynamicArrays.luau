--!strict
--!native

--[[
Description:
	Dynamically resized buffer used as an array, optimized to assume order doesn't matter
	This is only needed because buffers are heavily used in this project and being able to avoid tables entirely is useful
	There are separate functions and types for each sized element that is supported: U8, U16, and U32, however all the types are equal to each other.
	Indices are based on the element count, not byte count, of the buffer.
	
	
Public API:
	newDynamicArray(initalSize:number):DynamicArray
		returns a new dynamic buffer with a newly initialized buffer
		
	getSize(dynamicArray:DynamicArray):number
		returns the number of elements being stored in the buffer
		
	read(dynamicArray:DynamicArray, index:number):number
		reads the number at the given index
		
	push(dynamicArray:DynamicArray, value:number):number
		push a new number onto the buffer
		
	remove(dynamicArray:DynamicArray, index:number):number
		remove the number at the given index and return the number now occupying that index
]]

local module = {}

local DynamicBuffers = require(script.Parent)
type DynamicBuffer = DynamicBuffers.DynamicBuffer
local resize = DynamicBuffers.resize
local upsize = DynamicBuffers.upsize
local downsize = DynamicBuffers.downsize

export type DynamicArray = DynamicBuffer

export type DynamicU8Array = DynamicArray
export type DynamicU16Array = DynamicArray
export type DynamicU32Array = DynamicArray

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

local function checkForUpscale(dynamicArray:DynamicArray, dataSize:number)
	if (dynamicArray.nextIndex + dataSize > dynamicArray.capacity) then
		upsize(dynamicArray)
	end
end
local function checkForDownscale(dynamicArray:DynamicArray)
	if (dynamicArray.nextIndex < dynamicArray.capacity / 20) then
		downsize(dynamicArray)
	end
end

------------------------------------ PUBLIC functions

function module.newDynamicU8Array(initialCapacity:number):DynamicU8Array
	initialCapacity = math.max(initialCapacity, DynamicBuffers.minBufferSize)
	return {
		buffer = buffer.create(initialCapacity * U8_SIZE),
		capacity = initialCapacity,
		nextIndex = 0
	}
end

function module.newDynamicU16Array(initialCapacity:number):DynamicU16Array
	initialCapacity = math.max(initialCapacity, DynamicBuffers.minBufferSize)
	return {
		buffer = buffer.create(initialCapacity * U16_SIZE),
		capacity = initialCapacity,
		nextIndex = 0
	}
end

function module.newDynamicU32Array(initialCapacity:number):DynamicU32Array
	initialCapacity = math.max(initialCapacity, DynamicBuffers.minBufferSize)
	return {
		buffer = buffer.create(initialCapacity * U32_SIZE),
		capacity = initialCapacity,
		nextIndex = 0
	}
end

function module.setU8ItemCapacity(dynamicArray:DynamicArray, newCapacity:number)
	if (newCapacity <= module.getU8Size(dynamicArray)) then
		return
	end
	
	resize(dynamicArray, newCapacity)
end

function module.getU8Size(dynamicArray:DynamicArray)
	return dynamicArray.nextIndex
end

function module.readU8(dynamicArray:DynamicU8Array, index:number):number
	return readu8(dynamicArray.buffer, index)
end

function module.pushU8(dynamicArray:DynamicU8Array, number:number):number
	checkForUpscale(dynamicArray, U8_SIZE)
	
	local nextIndex:number = dynamicArray.nextIndex
	writeu8(dynamicArray.buffer, nextIndex, number)
	dynamicArray.nextIndex += U8_SIZE
	
	return nextIndex - 1
end

function module.removeU8(dynamicArray:DynamicU8Array, index:number):number
	-- no need to reset or clear the value at the end of the list because by decrementing count it no longer is considered part of the list, eg. junk data
	local endValue:number = readu8(dynamicArray.buffer, dynamicArray.nextIndex - U8_SIZE)
	writeu8(dynamicArray.buffer, index, endValue)
	dynamicArray.nextIndex -= U8_SIZE
	
	checkForDownscale(dynamicArray)
	
	return endValue
end


function module.setU16ItemCapacity(dynamicArray:DynamicArray, newCapacity:number)
	if (newCapacity <= module.getU16Size(dynamicArray)) then
		return
	end
	
	resize(dynamicArray, newCapacity * U16_SIZE)
end

function module.getU16Size(dynamicArray:DynamicArray)
	return dynamicArray.nextIndex / U16_SIZE
end

function module.readU16(dynamicArray:DynamicU16Array, index:number):number
	return readu16(dynamicArray.buffer, index * U16_SIZE)
end

function module.pushU16(dynamicArray:DynamicU16Array, number:number):number
	checkForUpscale(dynamicArray, U16_SIZE)

	local nextIndex:number = dynamicArray.nextIndex
	writeu16(dynamicArray.buffer, nextIndex, number)
	dynamicArray.nextIndex += U16_SIZE

	return nextIndex / U16_SIZE - 1
end

function module.removeU16(dynamicArray:DynamicU16Array, index:number):number
	-- no need to reset or clear the value at the end of the list because by decrementing count it no longer is considered part of the list, eg. junk data
	local endValue:number = readu16(dynamicArray.buffer, dynamicArray.nextIndex - U16_SIZE)
	writeu16(dynamicArray.buffer, index * U16_SIZE, endValue)
	dynamicArray.nextIndex -= U16_SIZE

	checkForDownscale(dynamicArray)
	
	return endValue
end


function module.setU32ItemCapacity(dynamicArray:DynamicArray, newCapacity:number)
	if (newCapacity <= module.getU32Size(dynamicArray)) then
		return
	end

	resize(dynamicArray, newCapacity * U32_SIZE)
end

function module.getU32Size(dynamicArray:DynamicArray)
	return dynamicArray.nextIndex / U32_SIZE
end

function module.readU32(dynamicArray:DynamicU32Array, index:number):number
	return readu32(dynamicArray.buffer, index * U32_SIZE)
end

function module.pushU32(dynamicArray:DynamicU32Array, number:number):number
	checkForUpscale(dynamicArray, U32_SIZE)

	local nextIndex:number = dynamicArray.nextIndex
	writeu32(dynamicArray.buffer, nextIndex, number)
	dynamicArray.nextIndex += U32_SIZE

	return nextIndex / U32_SIZE - 1
end

function module.removeU32(dynamicArray:DynamicU32Array, index:number):number
	-- no need to reset or clear the value at the end of the list because by decrementing count it no longer is considered part of the list, eg. junk data
	local endValue = readu32(dynamicArray.buffer, dynamicArray.nextIndex - U32_SIZE)
	writeu32(dynamicArray.buffer, index * U32_SIZE, endValue)
	dynamicArray.nextIndex -= U32_SIZE

	checkForDownscale(dynamicArray)
	
	return endValue
end

return module
