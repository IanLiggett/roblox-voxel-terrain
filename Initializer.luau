--!strict
--!native

local ServerScriptService = game:GetService("ServerScriptService")
local SharedTableRegistry = game:GetService("SharedTableRegistry")

local Noise = require(ServerScriptService.Noise)
type NoiseData = Noise.NoiseData

local LUTs = require(ServerScriptService.LUTs)
type LUT<T> = LUTs.LUT<T>
type Run<T> = LUTs.Run<T>

local BLUTS = require(ServerScriptService.BruteLUT)
type BLUT<T> = BLUTS.BLUT<T>
type BRun<T> = BLUTS.Run<T>

local Worlds = require(script.Parent)
type WorldDescription = Worlds.WorldDescription
type World = Worlds.World

local WORLD_DEPTH = -400

local seed = 100

local basicUnderground = {
	BLUTS.newRun(1, {
		BLUTS.newRun(1, Enum.Material.Ground),
		BLUTS.newRun(0.6, Enum.Material.Rock),
		BLUTS.newRun(0.1, Enum.Material.Slate)
	}),

	BLUTS.newRun(0.5, {
		BLUTS.newRun(1, Enum.Material.Rock),
		BLUTS.newRun(0.3, Enum.Material.Slate),
		BLUTS.newRun(0.15, Enum.Material.Marble)
	})
}

local mountainSurface = {
	BLUTS.newRun(1, {
		BLUTS.newRun(1, Enum.Material.Snow),
		BLUTS.newRun(0.2, Enum.Material.Rock),
		BLUTS.newRun(0.075, Enum.Material.Slate),
	}),
	BLUTS.newRun(0.5, {
		BLUTS.newRun(1, Enum.Material.Grass),
		BLUTS.newRun(0.7, Enum.Material.Rock)
	})
}

local plainsSurface = {
	BLUTS.newRun(1, {
		BLUTS.newRun(1, Enum.Material.Rock),
		BLUTS.newRun(0.4, Enum.Material.Grass)
	}),
	BLUTS.newRun(0.6, {
		BLUTS.newRun(1, Enum.Material.Rock),
		BLUTS.newRun(0.8, Enum.Material.Grass)
	})
}

local shallowOceanFloor = {
	BLUTS.newRun(1, {
		BLUTS.newRun(1, Enum.Material.Rock),
		BLUTS.newRun(0.6, Enum.Material.Sand)
	}),
	BLUTS.newRun(0.5, {
		BLUTS.newRun(1, Enum.Material.Rock),
		BLUTS.newRun(0.8, Enum.Material.Sand)
	})
}

local deepOceanFloor = {
	BLUTS.newRun(1, {
		BLUTS.newRun(1, Enum.Material.Rock),
		BLUTS.newRun(0.8, Enum.Material.Sand)
	}),
	BLUTS.newRun(0.5, {
		BLUTS.newRun(1, Enum.Material.Rock),
		BLUTS.newRun(0.9, Enum.Material.Sand)
	})
}

local basicMaterialSmoothing = Noise.newNoiseData(0.1, 10, 2, 1, 3, seed)

local worldDescription:WorldDescription = Worlds.newWorldDescription(
	BLUTS.newBLUT({
		BLUTS.newRun(1, 
			Worlds.newBiome(
				Noise.newNoiseData(0.01, 50, 3, 0.5, 3, seed),
				Noise.newNoiseData(0.2, 1, 2, 0.5, 1, seed),
				basicMaterialSmoothing,
				mountainSurface,
				basicUnderground,
				0.2,
				0.3
			)
		),
		BLUTS.newRun(0.6, 
			Worlds.newBiome(
				Noise.newNoiseData(0.005, 25, 3, 0.5, 3, seed),
				Noise.newNoiseData(0.2, 1, 2, 0.5, 1, seed),
				basicMaterialSmoothing,
				plainsSurface,
				basicUnderground,
				0.15,
				0
			)
		),
		BLUTS.newRun(0.4,
			Worlds.newBiome(
				Noise.newNoiseData(0.01, 15, 2, 0.5, 3, seed),
				Noise.newNoiseData(0.5, 1, 2, 0.5, 1, seed),
				basicMaterialSmoothing,
				shallowOceanFloor,
				basicUnderground,
				0.3,
				-1,
				Worlds.biomeFlags.ocean
			)
		),
		BLUTS.newRun(0.2,
			Worlds.newBiome(
				Noise.newNoiseData(0.01, 15, 2, 0.5, 3, seed),
				Noise.newNoiseData(0.5, 1, 2, 0.5, 1, seed),
				basicMaterialSmoothing,
				deepOceanFloor,
				basicUnderground,
				0.3,
				-2,
				Worlds.biomeFlags.ocean
			)
		)
	}, 256),
	Noise.newNoiseData(0.005, 10, 3, 0.7, 3, seed),
	WORLD_DEPTH,
	32,
	4
)

local world:World = Worlds.newWorld(worldDescription, seed)

local start = os.clock()
for x = -2, 2 do
	for y = -2, 2 do
		for z = -2, 2 do
			Worlds.loadChunkAt(world, Vector3.new(x, y, z))
			--task.wait()
		end
		task.wait()
	end
	--task.wait()
end

local taskCounts:SharedTable = SharedTableRegistry:GetSharedTable("TaskCounts")

local remainingTasks
while remainingTasks ~= 0 do
	remainingTasks = 0
	for _, count:number in taskCounts do
		remainingTasks += count
	end
	task.wait()
	--print(remainingTasks)
end

print("Took", os.clock() - start, "seconds")
