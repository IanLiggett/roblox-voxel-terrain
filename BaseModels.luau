--!strict

local module = {}

local SharedTableRegistry = game:GetService("SharedTableRegistry")
local ServerScriptService = game:GetService("ServerScriptService")

local actor = script:GetActor()
local actorId = actor:GetAttribute("Id")

local modules = {}
local taskCallbacks = {}
local taskCounts = SharedTableRegistry:GetSharedTable("TaskCounts")

local taskFinished = ServerScriptService.ThreadsManager.TaskFinished

function module.newTaskCallback(taskName:string, callback:(...any)->nil)
	taskCallbacks[taskName] = callback
end

actor:BindToMessage("NewModule", function(baseModule:ModuleScript)
	--local newModule:ModuleScript = baseModule:Clone()
	--newModule.Parent = script

	for key, value in (require)(baseModule) do
		modules[key] = value
	end
end)

actor:BindToMessageParallel("RunTask", function(taskName:string, taskId:number, ...:any)
	taskCounts[actorId] += 1
	
	--local results = modules[taskName](...)
	--taskFinished:Fire(taskId, results)
	
	local status, results = pcall(modules[taskName], taskId, ...)
	if (status) then
		taskFinished:Fire(taskId, results)
		--actor:SendMessage("Return", taskName, results)
	else
		taskFinished:Fire(taskId, nil)
		warn("Function: " .. taskName .. " errored under these arguments:", ..., "\nReason: " .. results)
	end
	
	taskCounts[actorId] -= 1
end)

actor:BindToMessage("Return", function(taskName:string, ...:any)
	local callback:((...any)->nil)? = taskCallbacks[taskName]
	if (callback) then
		callback(...)
	end
end)

return module
