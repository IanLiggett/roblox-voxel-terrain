--!native
--!strict

--[[ SparseSets

]]

local module = {}

local ServerScriptService = game:GetService("ServerScriptService")

local DynamicArrays = require(script.Parent)
type DynamicArray = DynamicArrays.DynamicArray
type DynamicU8Buffer = DynamicArrays.DynamicU8Array
type DynamicU16Buffer = DynamicArrays.DynamicU16Array
type DynamicU32Buffer = DynamicArrays.DynamicU32Array

export type Pages = {[number]:buffer}
export type PagedSet = {
	dense:DynamicArray,
	pages:Pages,
		
	pageShift:number,
	pageSize:number
}
export type PagedU8Set = PagedSet
export type PagedU16Set = PagedSet
export type PagedU32Set = PagedSet

local U8_SIZE = 1
local U16_SIZE = 2
local U32_SIZE = 4

local pushU8DynBuffer = DynamicArrays.pushU8
local pushU16DynBuffer = DynamicArrays.pushU16
local pushU32DynBuffer = DynamicArrays.pushU32

local removeU8DynBuffer = DynamicArrays.removeU8
local removeU16DynBuffer = DynamicArrays.removeU16
local removeU32DynBuffer = DynamicArrays.removeU32

local readU8DynBuffer = DynamicArrays.readU8
local readU16DynBuffer = DynamicArrays.readU16
local readU32DynBuffer = DynamicArrays.readU32

local getU8SizeDynBuffer = DynamicArrays.getU8Size
local getU16SizeDynBuffer = DynamicArrays.getU16Size
local getU32SizeDynBuffer = DynamicArrays.getU32Size

local readu8 = buffer.readu8
local readu16 = buffer.readu16
local readu32 = buffer.readu32

local writeu8 = buffer.writeu8
local writeu16 = buffer.writeu16
local writeu32 = buffer.writeu32

------------------------------------ PRIVATE functions

local function getPageId(pagedSet:PagedSet, number:number):number
	return bit32.rshift(number, pagedSet.pageShift)
end

local function getSlot(pagedSet:PagedSet, number:number):number
	return bit32.band(number, pagedSet.pageSize - 1)
end

------------------------------------ PUBLIC functions

function module.newPagedU16Set(pageShift:number, initialCapacity:number):PagedU16Set
	local pagedSet:PagedU16Set = {
		dense = DynamicArrays.newDynamicU16Array(initialCapacity),
		pages = {},

		pageShift = pageShift,
		pageSize = 2^pageShift
	}

	return pagedSet
end

function module.getPageId(pagedSet:PagedSet, index:number):number
	return getPageId(pagedSet, index)
end

function module.getSlot(pagedSet:PagedSet, index:number):number
	return getSlot(pagedSet, index)
end


function module.containsU16(pagedSet:PagedU16Set, number:number):boolean
	local page:buffer? = pagedSet.pages[getPageId(pagedSet, number)]
	if (not page) then
		return false
	end

	return readu16(page, getSlot(pagedSet, number) * U16_SIZE) ~= 0
end

function module.addU16(pagedSet:PagedU16Set, number:number):number
	local pages:Pages = pagedSet.pages
	
	local pageId:number = getPageId(pagedSet, number)
	local offset:number = getSlot(pagedSet, number) * U16_SIZE
	
	local page:buffer? = pages[pageId]
	if (not page) then
		page = buffer.create(pagedSet.pageSize * U16_SIZE)
		pages[pageId] = page
	elseif readu16(page, offset) ~= 0 then
		return getU16SizeDynBuffer(pagedSet.dense)
	end
	
	local size:number = getU16SizeDynBuffer(pagedSet.dense)
	pushU16DynBuffer(pagedSet.dense, number)
	writeu16(page::buffer, offset, size + 1)
	
	return size + 1
end

function module.removeU16(pagedSet:PagedU16Set, number:number)
	local pages:Pages = pagedSet.pages
		
	local page:buffer? = pages[getPageId(pagedSet, number)]
	if (not page) then
		return getU16SizeDynBuffer(pagedSet.dense)
	end
	
	local offset:number = getSlot(pagedSet, number) * U16_SIZE
	local denseIndex1:number = readu16(page, offset)
	if (denseIndex1 == 0) then
		return getU16SizeDynBuffer(pagedSet.dense)
	end
	
	local dense:DynamicU16Buffer = pagedSet.dense
	local denseIndex:number = denseIndex1 - 1
	local oldSize:number = getU16SizeDynBuffer(dense)
	
	local movedValue:number = removeU16DynBuffer(dense, denseIndex)
	writeu16(page, offset, 0)
	
	local newSize:number = oldSize - 1
	if (denseIndex < newSize) then
		writeu16(pages[getPageId(pagedSet, movedValue)], getSlot(pagedSet, movedValue) * U16_SIZE, denseIndex + 1)
	end
	
	return newSize
end

return module
