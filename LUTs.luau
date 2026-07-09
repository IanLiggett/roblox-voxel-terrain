--!strict
--!native

--[[ Lookup Tables (LUTs)
Description:
	Lookups are O(1), memory is O(sqrt(n) + m) where n is the resolution and m is the number of runs (m is usually insignificant)
	Runs describe the thresholds of the lookup table and the value for the threshold range
	
Public API:
	newRun<T>(e:number, v:T)
		returns a new run
		
	newLUT<T>(runs:{Run<T>}, resolution:number):LUT<T>
		accepts runs in descending order scaled to [0, 1] and converts them to the right size, mapped to any value
		
	getScaled<T>(lut:LUT<T>, index:number):T
		returns the value of the threshold that index is inside
		
	get<T>(lut:LUT<T>, uInterval:number):T
		returns the value of the threshold that uInterval is inside, after scaling uInterval to the appropriate index
		
	scale<T>(lut:LUT<T>, uInterval:number):number
		scales the uInterval to the appropriate index
]]


local module = {}

export type Run<T> = {
	e:number,
	v:T
}

export type LUT<T> = {
	runs:{Run<T>},
	jumps:{number},
	res:number,
	bSize:number
}

------------------------------------ PRIVATE functions

------------------------------------ PUBLIC functions

function module.newRun<T>(e:number, v:T):Run<T>
	return {
		e = e,
		v = v
	}
end

-- accepts runs in descending order scaled to [0, 1] and converts them to the right size, mapped to any value
function module.newLUT<T>(runs:{Run<T>}, resolution:number):LUT<T>
	local blockSize:number = math.round(math.sqrt(resolution))
	local lut:LUT<T> = {
		runs = {},
		jumps = {},
		res = resolution,
		bSize = blockSize
	}
	local scaler:number = resolution / runs[1].e
	
	for _, run:Run<T> in runs do
		table.insert(lut.runs, module.newRun(run.e * scaler, run.v))
	end
	
	local blockCount:number = math.ceil(resolution / blockSize)
	local runIndex:number = 1
	local blockStart:number
	for block = 1, blockCount do
		blockStart = block * blockSize
		while lut.runs[runIndex].e < blockStart do
			runIndex += 1
		end
		lut.jumps[block] = runIndex
	end
	
	lut.runs[#lut.runs].e = resolution
	
	return lut
end

function module.getScaled<T>(lut:LUT<T>, index:number):T
	local block:number = math.floor(index / lut.bSize) + 1
	local runIndex:number = lut.jumps[block]
	
	while runIndex < #lut.runs and index > lut.runs[runIndex].e do
		runIndex += 1
	end
	
	return lut.runs[runIndex].v
end

function module.get<T>(lut:LUT<T>, uInterval:number):T
	return module.getScaled(lut, module.scale(lut, uInterval))
end

function module.scale<T>(lut:LUT<T>, uInterval:number):number
	return math.clamp(math.floor(uInterval * lut.res), 0, lut.res - 1)
end

return module
