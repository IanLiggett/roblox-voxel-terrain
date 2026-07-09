--!strict

local module = {}
local actors:{Actor} = {}

local ServerScriptService = game:GetService("ServerScriptService")
local SharedTableRegistry = game:GetService("SharedTableRegistry")

local Utility = require(ServerScriptService.Utility)

local taskCounts:SharedTable = SharedTable.new()
SharedTableRegistry:SetSharedTable("TaskCounts", taskCounts)

local BASE_MODULE:ModuleScript = script.Base_Modules
BASE_MODULE.Parent = nil

local ACTOR_COUNT:number = 1

local taskFinished:BindableEvent = script.TaskFinished

local nextTaskId:number = 0
local nextActorId:number = 1

-- initialize actors
local actorsFolder = Instance.new("Folder")
actorsFolder.Name = "Actors"
actorsFolder.Parent = script
for id = 1, ACTOR_COUNT do
	local actor = Instance.new("Actor")
	actor:SetAttribute("Id", id)
	local modules = BASE_MODULE:Clone()
	modules.Name = "Modules"
	modules.Parent = actor
	actor.Parent = actorsFolder;
	local newModule = require(modules) :: any
	
	actors[id] = actor
	taskCounts[id] = 0
end

------------------------------------ PRIVATE functions

-- we don't have much control over actors or threads, so there's no point being fancy with which actor gets selected
local function getNextActor():number
	nextActorId = Utility.wrapIncrement(nextActorId, ACTOR_COUNT)
	return nextActorId
end

------------------------------------ PUBLIC functions

-- accepts a module script that MUST return a table
function module.multithreadModule(baseModule:ModuleScript)
	for _, actor in actors do
		actor:SendMessage("NewModule", baseModule)
	end
end

-- assign a task to be completed by a thread, returning the task id
function module.assignTask(taskName:string, actorId:number?, ...):(number, number)
	if (not actorId) then
		actorId = getNextActor()
		while taskCounts[actorId] > 0 do
			task.wait()
			actorId = getNextActor()
		end
	end
	
	nextTaskId += 1
	actors[actorId::number]:SendMessage("RunTask", taskName, nextTaskId, ...)
	return nextTaskId, actorId::number
end

function module.assignTaskAndCallback(taskName:string, actorId:number?, callback, ...):(number, number)
	local taskId:number, actorId:number
	local connection:RBXScriptConnection
	connection = taskFinished.Event:Connect(function(givenTaskId:number, results:any)
		if (givenTaskId ~= taskId) then
			return
		end
		
		connection:Disconnect()
		callback(results, taskId, actorId)
	end)
	taskId, actorId = module.assignTask(taskName, actorId, ...)
	
	return taskId, actorId
end

function module.assignTaskAsync(taskName:string, actorId:number?, ...):any
	local taskId:number?
	local taskCompleted:boolean = false
	local results:any
	local connection:RBXScriptConnection = taskFinished.Event:Connect(function(givenTaskId:number, givenResults:any)
		if (givenTaskId ~= taskId) then
			return
		end
		results = givenResults
		taskCompleted = true
	end)
	
	taskId = module.assignTask(taskName, actorId, ...)
	if (not taskId) then
		connection:Disconnect()
		return
	end
	
	local lastWait = os.clock()
	while (not taskCompleted) do
		if (os.clock() - lastWait > 0) then
			task.wait()
			lastWait = os.clock()
		end
	end
	connection:Disconnect()
	
	return results
end

-- tell all actors to do the same task
function module.assignAll(taskName:string, ...):number?
	nextTaskId += 1
	for _, actor:Actor in actors do
		actor:SendMessage("RunTask", taskName, nextTaskId, ...)
	end
	
	return nextTaskId
end

function module.assignAllAsync(taskName:string, ...)
	local taskId:number?
	local tasksCompleted:number = 0
	local connection:RBXScriptConnection = taskFinished.Event:Connect(function(givenTaskId:number, givenResults:any)
		if (givenTaskId ~= taskId) then
			return
		end
		tasksCompleted += 1
	end)
	
	taskId = module.assignAll(taskName, ...)
	if (not taskId) then
		connection:Disconnect()
		return
	end
	
	while (tasksCompleted < ACTOR_COUNT) do
		task.wait()
	end
	connection:Disconnect()
end

return module
