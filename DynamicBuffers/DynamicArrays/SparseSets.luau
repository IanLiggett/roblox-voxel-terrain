--!strict
--!native

--[[ SparseSets
Description: 
	A sparse set module that cheats by using a hash table for the sparse table, while still using a buffer for the dense table.
	The idea is slightly slower adds and removes from the set while keeping the fast iteration that the buffer provides.
	There are separate functions and types for each sized element that is supported: U8, U16, and U32, however all the types are equal to each other.
	
	This module being useful hinges on the untested idea that iterating over a hash table is slower than iterating over a buffer

	
Public API:
	reconstructSet(sparse:Sparse, dense:DynamicArray):SparseSet
		Doesn't create anything new, simply constructs a sparse set using the pieces passed to it. Useful for small optimizations done elsewhere
		
	newSparseSet(initialSize:number):SparseSet
		constructs a new dynamic buffer of the appropriate size and makes the sparse set from that
		
	isInSet(sparseSet:SparseSet, number:number):number
		returns the dense buffer index for the given value, or nil if none was found
		
	getSize(sparseSet:SparseSet):number
		returns the size (number of elements it contains) of the given sparse set
	
	add(sparseSet:SparseSet, number:number)
		adds the number to the set if it isn't already present
		
	remove(sparseSet:SparseSet, number:number)
		removes the number from the set
]]

local module = {}

local ServerScriptService = game:GetService("ServerScriptService")

local DynamicArrays = require(script.Parent)
type DynamicArray = DynamicArrays.DynamicArray
type DynamicU16Buffer = DynamicArrays.DynamicU16Array

local pushU8DynBuffer = DynamicArrays.pushU8
local pushU16DynBuffer = DynamicArrays.pushU16
local pushU32DynBuffer = DynamicArrays.pushU32

local removeU8DynBuffer = DynamicArrays.removeU8
local removeU16DynBuffer = DynamicArrays.removeU16
local removeU32DynBuffer = DynamicArrays.removeU32

local readU8DynBuffer = DynamicArrays.readU8
local readU16DynBuffer = DynamicArrays.readU16
local readU32DynBuffer = DynamicArrays.readU32

export type SparseSet = {
	dense:DynamicArray,
	sparse:Sparse
}

export type Sparse = {[number]:number}
export type SparseU8Set = SparseSet
export type SparseU16Set = SparseSet
export type SparseU32Set = SparseSet

------------------------------------ PRIVATE functions

------------------------------------ PUBLIC functions

function module.reconstructSet(sparse:Sparse, dense:DynamicArray):SparseSet
	return {
		dense = dense,
		sparse = sparse
	}
end

function module.newSparseU8Set(initialSize:number):SparseU8Set
	return {
		dense = DynamicArrays.newDynamicU8Array(initialSize),
		sparse = {}
	}
end

function module.newSparseU16Set(initialSize:number):SparseU16Set
	return {
		dense = DynamicArrays.newDynamicU16Array(initialSize),
		sparse = {}
	}
end

function module.newSparseU32Set(initialSize:number):SparseU32Set
	return {
		dense = DynamicArrays.newDynamicU32Array(initialSize),
		sparse = {}
	}
end

function module.isInSet(sparseSet:SparseSet, number:number):number
	return sparseSet.sparse[number]
end


function module.getU8Size(sparseSet:SparseSet)
	return DynamicArrays.getU8Size(sparseSet.dense)
end

function module.addU8(sparseSet:SparseU8Set, number:number)
	local sparse = sparseSet.sparse
	if (sparse[number]) then
		return
	end
	
	local index = pushU8DynBuffer(sparseSet.dense, number)
	sparse[number] = index
end

function module.removeU8(sparseSet:SparseU8Set, number:number)
	local sparse:Sparse = sparseSet.sparse
	local denseIndex:number = sparse[number]
	local newValue:number = removeU8DynBuffer(sparseSet.dense, denseIndex)
	sparse[number] = nil
	
	if (newValue ~= number) then
		sparse[newValue] = denseIndex
	end
end


function module.getU16Size(sparseSet:SparseSet)
	return DynamicArrays.getU16Size(sparseSet.dense)
end

function module.addU16(sparseSet:SparseU16Set, number:number)
	local sparse = sparseSet.sparse
	if (sparse[number]) then
		return
	end
	
	local index = pushU16DynBuffer(sparseSet.dense, number)
	sparse[number] = index
end

function module.removeU16(sparseSet:SparseU16Set, number:number)
	local sparse:Sparse = sparseSet.sparse
	local denseIndex:number = sparse[number]
	local newValue:number = removeU16DynBuffer(sparseSet.dense, denseIndex)
	sparse[number] = nil

	if (newValue ~= number) then
		sparse[newValue] = denseIndex
	end
end


function module.getU32Size(sparseSet:SparseSet)
	return DynamicArrays.getU32Size(sparseSet.dense)
end

function module.addU32(sparseSet:SparseU32Set, number:number)
	local sparse = sparseSet.sparse
	if (sparse[number]) then
		return
	end
	
	local index = pushU32DynBuffer(sparseSet.dense, number)
	sparse[number] = index
end

function module.removeU32(sparseSet:SparseU32Set, number:number)
	local sparse:Sparse = sparseSet.sparse
	local denseIndex:number = sparse[number]
	local newValue:number = removeU32DynBuffer(sparseSet.dense, denseIndex)
	sparse[number] = nil

	if (newValue ~= number) then
		sparse[newValue] = denseIndex
	end
end

return module
