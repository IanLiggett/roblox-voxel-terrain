--!strict
--!native

--[[ ObjectPooling
Description:
	An object pooling module used for creating pools that can store, create, and remove instances from themselves for the purposes of avoiding unnecessary instantiations.
	Keeping the pools clean will be the job of the person using it

Public API:
	newObjectPool(constructor:(...any)->Instance)
		creates a new object pool with a given constructor it will use for creating new instances for the pool
		
	construct(objectPool:ObjectPool, ...:any):Instance
		instantiates a new object that is added to the pool and returned (returning the object may break the very idea of the pool, consider not returning it).
		
	add(objectPool:ObjectPool, object:Instance)
		Adds object to the pool. Doesn't check if the object type is correct for the purposes of efficiency.
		
	withdraw(objectPool:ObjectPool):Instance?
		withdraws and returns an object from the pool, or nil if the pool is empty.
		
	clear(objectPool:ObjectPool)
		destroys all objects in the pool and clears it.
]]

local module = {}

local ServerScriptService = game:GetService("ServerScriptService")
local CollectionService = game:GetService("CollectionService")

export type ObjectPool = {
	pool:{[Instance]:boolean},
	constructor:(...any)->Instance
}

local nextId = 0

------------------------------------ PRIVATE functions

local function insert(objectPool:ObjectPool, object:Instance)
	objectPool.pool[object] = true
end

local function remove(objectPool:ObjectPool, object:Instance)
	objectPool.pool[object] = nil
end

------------------------------------ PUBLIC functions

function module.newObjectPool(constructor:(...any)->Instance):ObjectPool
	local objectPool:ObjectPool = {
		pool = {},
		constructor = constructor
	}
	
	return objectPool
end

function module.construct(objectPool:ObjectPool, ...:any):Instance
	local object = objectPool.constructor(...)
	module.add(objectPool, object)
	
	return object
end

function module.add(objectPool:ObjectPool, object:Instance)
	insert(objectPool, object)
	
	object.Parent = nil
end

function module.withdraw(objectPool:ObjectPool):Instance?
	local object = next(objectPool.pool)
	if (not object) then
		return nil
	end
	remove(objectPool, object)

	return object
end

function module.clear(objectPool:ObjectPool)
	for object:Instance, _ in objectPool.pool do
		object:Destroy()
	end
	table.clear(objectPool.pool)
end

return module
