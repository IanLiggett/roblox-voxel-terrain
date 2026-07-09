--!strict
--!native

--[[ Noise
Description:
	A module for creating NoiseData objects which are used to calculate octave noise as well as unit noise for some other tasks
	
Public API:
	newNoiseData(frequency:number, amplitude:number, lacunarity:number, persistance:number, octaves:number, seed:number):NoiseData
		returns a new NoiseData that has the given properties
		
	getMaxNoise(noiseData:NoiseData):number
		returns the maximum possible value the given NoiseData could produce
		
	getMinNoise(noiseData:NoiseData):number
		returns the minimum possible value the given NoiseData could produce
		
	getNoise(noiseData:NoiseData, x:number, y:number, z:number, seed:number):number
		returns a noise value at the given coordinates and seed using octaves
		
	getUnitNoise(noiseData:NoiseData, x:number, y:number, z:number, seed:number):number
		returns the noise value for the given coordinates and seed while ignoring octaves and amplitude, and scaling and clamping the value to [0, 1]
]]

local module = {}

local ServerScriptService = game:GetService("ServerScriptService")

export type NoiseData = {
	frequency:number,
	amplitude:number,
	lacunarity:number,
	persistance:number,
	octaves:number,
	min:number?,
	max:number?
}

local MAX_NOISE:number = 1
local MIN_NOISE:number = -1

------------------------------------ PRIVATE functions

local function getExtreme(noiseData:NoiseData, extreme:number):number
	local noise:number = 0
	local baseFrequency:number, lacunarity:number, persistance:number, baseAmplitude:number, octaves:number = noiseData.frequency, noiseData.lacunarity, noiseData.persistance, noiseData.amplitude, noiseData.octaves
	local frequency:number
	for octave = 0, octaves-1 do
		frequency = baseFrequency * lacunarity ^ octave
		noise += extreme * (baseAmplitude * persistance ^ octave)
	end
	return noise
end

------------------------------------ PUBLIC functions

function module.newNoiseData(frequency:number, amplitude:number, lacunarity:number, persistance:number, octaves:number, seed:number):NoiseData
	local noiseData:NoiseData = {
		frequency = frequency,
		amplitude = amplitude,
		lacunarity = lacunarity,
		persistance = persistance,
		octaves = octaves,
		min = nil,
		max = nil
	}
	return noiseData
end

function module.getMaxNoise(noiseData:NoiseData):number
	if (not noiseData.max) then
		noiseData.max = getExtreme(noiseData, MAX_NOISE)
	end
	return noiseData.max::number
end

function module.getMinNoise(noiseData:NoiseData):number
	if (not noiseData.min) then
		noiseData.min = getExtreme(noiseData, MIN_NOISE)
	end
	return noiseData.min::number
end

function module.getNoise(noiseData:NoiseData, x:number, y:number, z:number, seed:number):number
	local noise:number = 0
	local baseFrequency:number, lacunarity:number, persistance:number, baseAmplitude:number, octaves:number = noiseData.frequency, noiseData.lacunarity, noiseData.persistance, noiseData.amplitude, noiseData.octaves
	local frequency:number
	for octave:number = 0, octaves-1 do
		frequency = (baseFrequency * lacunarity ^ octave)
		noise += math.clamp(math.noise(x * frequency + seed, y * frequency + seed, z * frequency + seed), -1, 1) * (baseAmplitude * persistance ^ octave)
	end
	return noise
end

-- Multiple octaves only make sense with unit noise if the absolute max value it could have given you is known so you can scale the result to [0, 1]
function module.getUnitNoise(noiseData:NoiseData, x:number, y:number, z:number, seed:number):number
	local baseFrequency:number = noiseData.frequency
	return math.clamp((math.noise(x * baseFrequency + seed, y * baseFrequency + seed, z * baseFrequency + seed) + 1) / 2, 0, 1)
end

return module
