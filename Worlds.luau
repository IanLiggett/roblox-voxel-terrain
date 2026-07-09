--!strict
--!native

local module = {}
local worlds:{[number]:World} = {}

local ServerScriptService = game:GetService("ServerScriptService")
local SharedTableRegistry = game:GetService("SharedTableRegistry")
local AssetService = game:GetService("AssetService")
local Debris = game:GetService("Debris")

local Terrain:Terrain = workspace:WaitForChild("Terrain")

local ThreadsManager = require(ServerScriptService.ThreadsManager)
local Noise = require(ServerScriptService.Noise)
local LUTs = require(ServerScriptService.LUTs)
local BLUTS = require(ServerScriptService.BruteLUT)
local DynamicArrays = require(ServerScriptService.DynamicBuffers.DynamicArrays)
local DynamicQueues = require(ServerScriptService.DynamicBuffers.DynamicQueues)
local SparseSets = require(ServerScriptService.DynamicBuffers.DynamicArrays.SparseSets)
local PagedSets = require(ServerScriptService.DynamicBuffers.DynamicArrays.PagedSets)
local Utility = require(ServerScriptService.Utility)

local readU8DynArray = DynamicArrays.readU8
local readU16DynArray = DynamicArrays.readU16
local pushU8DynArray = DynamicArrays.pushU8
local pushU16DynArray = DynamicArrays.pushU16

local popU8DynQueue = DynamicQueues.popU8
local popU16DynQueue = DynamicQueues.popU16
local pushU8DynQueue = DynamicQueues.pushU8
local pushU16DynQueue = DynamicQueues.pushU16

local addU8SparseSet = SparseSets.addU8
local addU16SparseSet = SparseSets.addU16
local addU32SparseSet = SparseSets.addU32

local removeU16SparseSet = SparseSets.removeU16

local isInSetSparse = SparseSets.isInSet

local addU16PagedSet = PagedSets.addU16
local containsU16PagedSet = PagedSets.containsU16
local removeU16PagedSet = PagedSets.removeU16

local getNoise = Noise.getNoise
local getUnitNoise = Noise.getUnitNoise

local getAtBLUT = BLUTS.getAt
local scaleBLUT = BLUTS.scale
local getUpAtBLUT = BLUTS.getUpAt
local getDownAtBLUT = BLUTS.getDownAt
local getRunIndexScaled = BLUTS.getRunIndexScaled
local getPercentLocaleAt = BLUTS.getPercentLocaleAt

-- luau apparently doesn't make this optimization during run time or compilation, so I must do it myself
local readu8 = buffer.readu8
local readu16 = buffer.readu16
local readu32 = buffer.readu32

local writeu8 = buffer.writeu8
local writeu16 = buffer.writeu16
local writeu32 = buffer.writeu32

local random = math.random
local floor = math.floor

local taskFinished:BindableEvent = ServerScriptService.ThreadsManager.TaskFinished

------------------------------------ TYPES

type NoiseData = Noise.NoiseData

type LUT<T> = LUTs.LUT<T>
type Run<T> = LUTs.Run<T>

type BLUT<T> = BLUTS.BLUT<T>
type BRun<T> = BLUTS.Run<T>

type DynamicArray = DynamicArrays.DynamicArray
type DynamicU8Array = DynamicArrays.DynamicU8Array
type DynamicU16Array = DynamicArrays.DynamicU16Array
type DynamicU32Array = DynamicArrays.DynamicU32Array

type DynamicQueue = DynamicQueues.DynamicQueue
type DynamicU8Queue = DynamicQueues.DynamicU8Queue
type DynamicU16Queue = DynamicQueues.DynamicU16Queue
type DynamicU32Queue = DynamicQueues.DynamicU32Queue

type Sparse = SparseSets.Sparse
type SparseSet = SparseSets.SparseSet
type SparseU8Set = SparseSets.SparseU8Set
type SparseU16Set = SparseSets.SparseU16Set
type SparseU32Set = SparseSets.SparseU32Set

type PagedSet = PagedSets.PagedSet
type PagedU8Set = PagedSets.PagedU8Set
type PagedU16Set = PagedSets.PagedU16Set
type PagedU32Set = PagedSets.PagedU32Set

type Chunk = {
	materials:buffer,
	solids:buffer,
	
	position:Vector3,
	worldPosition:Vector3,
	loaded:boolean,
	
	width:number,
	
	faceData:FaceData,
	boundarySolids:BoundaryFacesSolids,
	
	boundaryRawFaces:{[Axis]:SliceByMat},
	boundaryRenderedParts:{[Axis]:{MeshPart | Part}},
	boundaryPending:{[Axis]:boolean},
	boundaryResolved:{[Axis]:boolean},
	
	faceParts:{[number]:(MeshPart | Part)},
	facePartsFolder:Folder,
	
	actorId:number,
	taskId:number
}

type MaterialLUT = BLUT<BLUT<Enum.Material>>
type Biome = {
	heightNoise:NoiseData,
	materialNoise:NoiseData,
	materialSmoothingNoise:NoiseData,
	surfaceMaterialsLUT:MaterialLUT,
	undergroundMaterialsLUT:MaterialLUT,
	propLUT:BLUT<BLUT<number>>?,
	propNoise:NoiseData?,
	minHeight:number,
	range:number,
	boundarySmoothingThreshold:number,
	heightOffset:number,
	flags:number
}

export type WorldDescription = {
	biomeLUT:BLUT<Biome>,
	biomeNoise:NoiseData,
	
	depth:number,
	
	chunkWidth:number,
	chunkWidthSqr:number,
	chunkWidthCube:number,
	
	chunkXFace:number,
	chunkYFace:number,
	chunkZFace:number,
	
	nodeSize:number
}

type WorldData = {{{Chunk}}}

export type World = {
	worldDescription:WorldDescription,
	worldData:WorldData,
	seed:number,
	id:number,
	
	baseBlock:BasePart,
	worldFolder:Folder
}

type SliceByMat = {
	rectangles:{Rectangle},
	slices:{[number]:buffer}
}
type Slices = {[number]:SliceByMat}
type FaceData = {[Axis]:Slices}
type BoundaryFacesCache = {[Axis]:SliceByMat?}
type BoundaryFacesSolids = {[Axis]:buffer}

type Rectangle = buffer

type ChunkCalcResults = {
	materials:buffer,
	solids:buffer,
	boundarySolids:BoundaryFacesSolids,
	faceData:FaceData,
	chunkMaterials:{[number]:boolean}
}

type Axis = "px" | "nx" | "py" | "ny" | "pz" | "nz"

local AXES:{Axis} = {"px","nx","py","ny","pz","nz"}
local AXES_COUNTERPARTS:{[Axis]:Axis} = {
	px = "nx",
	nx = "px",
	py = "ny",
	ny = "py",
	pz = "nz",
	nz = "pz"
}
local AXES_ENDS:{[Axis]:number} = {
	px = 1,
	nx = 0,
	py = 1,
	ny = 0,
	pz = 1,
	nz = 0
}
local AXES_DIRECTIONS:{[Axis]:Vector3} = {
	px = Vector3.xAxis,
	nx = -Vector3.xAxis,
	py = Vector3.yAxis,
	ny = -Vector3.yAxis,
	pz = Vector3.zAxis,
	nz = -Vector3.zAxis
}

local AXES_FACE_OFFSETS:{[Axis]:(number, number)->Vector3} = {
	px = function(width:number, height:number)
		return Vector3.new(0, height, width)
	end,
	nx = function(width:number, height:number)
		return Vector3.new(0, height, width)
	end,
	py = function(width:number, height:number)
		return Vector3.new(width, 0, height)
	end,
	ny = function(width:number, height:number)
		return Vector3.new(width, 0, height)
	end,
	pz = function(width:number, height:number)
		return Vector3.new(width, height, 0)
	end,
	nz = function(width:number, height:number)
		return Vector3.new(width, height, 0)
	end
}

local tempFacesCache:{[number]:BoundaryFacesCache} = {}
local pendingChunks:{[number]:{[string]:boolean}} = {}

local function getChunkKey(position:Vector3):string
	return `{position.X},{position.Y},{position.Z}`
end

local U8_SIZE = 1
local U16_SIZE = 2
local U32_SIZE = 4

-- dynamically calculated, but writing a node index to a buffer is still hardcoded since a lookup table would add needless overhead
local NODE_INDEX_SIZE:number = U16_SIZE
local MAX_NODE_COUNT:number = 2 ^ (8 * NODE_INDEX_SIZE)
--local MAX_CHUNK_WIDTH:number = math.floor(MAX_NODE_COUNT ^ (1/3))
-- greedy mesher uses bitmasks for efficient operations, u32 is largest that can be handled without a bunch of complications.
local MAX_CHUNK_WIDTH:number = 32


local FRAME_LENGTH:number = 1/60
local FRAME_HOG_GOAL:number = 0.1
local FRAME_TIME:number = FRAME_LENGTH * FRAME_HOG_GOAL

local MATERIAL_INDEX_TO_ENUM:{[number]:Enum.Material} = {}
local MATERIAL_ENUM_TO_INDEX:{[Enum.Material]:number} = {}
for index, material in Enum.Material:GetEnumItems() do
	MATERIAL_INDEX_TO_ENUM[index] = material
	MATERIAL_ENUM_TO_INDEX[material] = index
end

local MATERIAL_COLORS:{[Enum.Material]:Color3} = {
	[Enum.Material.Rock] = Color3.new(0.298039, 0.298039, 0.298039),
	[Enum.Material.Slate] = Color3.new(0.415686, 0.415686, 0.415686),
	[Enum.Material.Ground] = Color3.new(0.380392, 0.329412, 0.247059),
	[Enum.Material.Grass] = Color3.new(0, 0.533333, 0.0196078),
	[Enum.Material.Marble] = Color3.new(0.760784, 0.760784, 0.760784),
	[Enum.Material.Snow] = Color3.new(1, 1, 1),
	[Enum.Material.Sand] = Color3.new(1, 0.929412, 0.752941),
	[Enum.Material.Water] = Color3.new(0, 0.431373, 1)
}

local MATERIAL_TRANSPARENCIES:{[Enum.Material]:number} = {
	[Enum.Material.Water] = 0.8
}

-- BIOME Flags
local FLAG_OCEAN:number = 2^0

module.biomeFlags = {
	ocean = FLAG_OCEAN
}

local nextWorldId:number = 0

local facePart:MeshPart = script.Face

------------------------------------ NODES

----------------- PRIVATE functions

local bor:(...number)->number = bit32.bor
local bxor:(...number)->number = bit32.bxor
local band:(...number)->number = bit32.band
local bnot:(number)->number = bit32.bnot
local lshift:(number, number)->number = bit32.lshift
local rshift:(number, number)->number = bit32.rshift
local countrz:(number)->number = bit32.countrz

-- disable the given flags
local function disableFlags(flags:number, mask:number):number
	return band(flags, bnot(mask))
end

-- return the value of the given flag
local function readFlag(flags:number, flag:number):boolean
	return band(flags, flag) ~= 0
end

-- toggle the given flags in a buffer
local function toggleFlagsAt(flagsBuffer:buffer, nodeIndex:number, mask:number)
	writeu8(flagsBuffer, nodeIndex, bxor(readu8(flagsBuffer, nodeIndex), mask))
end

-- return the value of a flag at a given index
local function readFlagAt(flagsBuffer:buffer, nodeIndex:number, flag:number):boolean
	return readFlag(readu8(flagsBuffer, nodeIndex), flag)
end

-- enable the given flags at a given index
local function enableFlagsAt(flagsBuffer:buffer, nodeIndex:number, mask:number)
	writeu8(flagsBuffer, nodeIndex, bor(readu8(flagsBuffer, nodeIndex), mask))
end

-- disable the given flags at a given index
local function disableFlagsAt(flagsBuffer:buffer, nodeIndex:number, mask:number)
	writeu8(flagsBuffer, nodeIndex, disableFlags(readu8(flagsBuffer, nodeIndex), mask))
end


-- Relative Position to Face X Index
local function PtFXI(z:number, y:number, chunkWidth:number):number
	return y * chunkWidth + z
end

-- Relative Position to Face Y Index
local function PtFYI(x:number, z:number, chunkWidth:number):number
	return x * chunkWidth + z
end

-- Relative Position to Face Z Index
local function PtFZI(x:number, y:number, chunkWidth:number):number
	return x * chunkWidth + y
end

-- Face X Index to Chunk Index
local function FXItCI(faceIndex:number, width:number, isPositiveFace:boolean):number
	return 
		(isPositiveFace and width-1 or 0) * width * width
		+ (faceIndex % width) * width
		+ math.floor(faceIndex / width)
end

-- Face Y Index to Chunk Index
local function FYItCI(faceIndex:number, width:number, isPositiveFace:boolean):number
	return
		math.floor(faceIndex / width) * width * width
		+ (faceIndex % width) * width
		+ (isPositiveFace and width-1 or 0)
end

-- Face Z Index to Chunk Index
local function FZItCI(faceIndex:number, width:number, isPositiveFace:boolean):number
	return
		math.floor(faceIndex / width) * width * width
		+ (isPositiveFace and width-1 or 0) * width
		+ faceIndex % width
end


-- Relative Position to Chunk Index
local function PtCI(x:number, y:number, z:number, width:number):number
	return (x*width + z) * width + y
end

-- Chunk Index to Relative Position
local function CItP(index:number, width:number):(number, number, number)
	return math.floor(index / (width * width)), index % width, math.floor(index / width) % width
end


----------------- PUBLIC functions


------------------------------------ RECTANGLES
----------------- PRIVATE functions
local function newRectangle():Rectangle
	return buffer.create(5)
end

local function getRectStart(rectangle:buffer):number
	return readu16(rectangle, 0)
end

local function getRectWidth(rectangle:buffer):number
	return readu8(rectangle, 2)
end

local function getRectHeight(rectangle:buffer):number
	return readu8(rectangle, 3)
end

local function getRectMaterialId(rectangle:buffer):number
	return readu8(rectangle, 4)
end

local function setRectStart(rectangle:buffer, start:number)
	writeu16(rectangle, 0, start)
end

local function setRectWidth(rectangle:buffer, width:number)
	writeu8(rectangle, 2, width)
end

local function setRectHeight(rectangle:buffer, height:number)
	writeu8(rectangle, 3, height)
end

local function setRectMaterialId(rectangle:buffer, materialId:number)
	writeu8(rectangle, 4, materialId)
end

----------------- PUBLIC functions


------------------------------------ CHUNKS
----------------- PRIVATE functions

local function cloneSliceByMat(source:SliceByMat, chunkWidth:number):SliceByMat
	local cloned:SliceByMat = {
		rectangles = {},
		slices = {},
	}

	for materialId:number, slice:buffer in source.slices do
		local newSlice = buffer.create(chunkWidth * U32_SIZE)

		for offset = 0, chunkWidth * U32_SIZE - U32_SIZE, U32_SIZE do
			writeu32(newSlice, offset, readu32(slice, offset))
		end

		cloned.slices[materialId] = newSlice
	end

	return cloned
end

local function calculateSurfaceMaterial(biome:Biome, materialLUT:MaterialLUT, materialNoise:NoiseData, x:number, y:number, z:number, seed:number):Enum.Material
	return BLUTS.get(BLUTS.get(materialLUT, (y - biome.minHeight) / biome.range), Noise.getUnitNoise(materialNoise, x, y, z, seed))
end

local function calculateUndergroundMaterial(biome:Biome, materialLUT:MaterialLUT, materialNoise:NoiseData, worldDepth:number, surfaceNodeY:number, x:number, y:number, z:number, seed:number):Enum.Material
	return BLUTS.get(BLUTS.get(materialLUT, (y - worldDepth) / (surfaceNodeY - worldDepth)), Noise.getUnitNoise(materialNoise, x, y, z, seed))
end

local function getMaterial(materials:buffer, nodeIndex:number):Enum.Material
	return MATERIAL_INDEX_TO_ENUM[readu8(materials, nodeIndex)]
end

-- inline this during initial chunkwide loading?
local function newBlock(blocksModel:Model, blocks:{[number]:BasePart}, material:Enum.Material, nodeIndex:number, chunkWidth:number, nodeSize:number, baseBlock:BasePart, worldX:number, worldY:number, worldZ:number)
	local x, y, z = CItP(nodeIndex, chunkWidth)
	
	--Terrain:FillBlock(CFrame.new(worldX + x * nodeSize, worldY + y * nodeSize, worldZ + z * nodeSize), Vector3.new(nodeSize, nodeSize, nodeSize), material)
	local block:BasePart = baseBlock:Clone()
	block.Position = Vector3.new(worldX + x * nodeSize, worldY + y * nodeSize, worldZ + z * nodeSize)
	block.Material = material
	block.Color = MATERIAL_COLORS[material]
	block.Transparency = MATERIAL_TRANSPARENCIES[material] or 0
	block.Parent = blocksModel

	blocks[nodeIndex] = block
	
	return block
end


-- hopefully I see this later
-- once you know how to make sure each thread is aware of what the other's states are (simple numbers) updated fast enough to be used at this resolution (either known before hand, operations done by the batch, or a shared table to maintain state):
-- either schedule threads to run at different points throughout a frame or designate a single thread to run during a given frame so I can more accurately control how much of a frame is spent doing terrain generation

local function newChunk(world:World, position:Vector3, results:ChunkCalcResults, actorId:number, taskId:number):Chunk
	local chunkWidth:number = world.worldDescription.chunkWidth
	local chunk:Chunk = {
		materials = results.materials,
		solids = results.solids,
		exposedNodes = SparseSets.newSparseU16Set(chunkWidth),
		
		position = position,
		worldPosition = position * module.getChunkSize(world.worldDescription),
		loaded = false,
		
		width = chunkWidth,
		
		faceData = results.faceData,
		boundarySolids = results.boundarySolids,
		boundaryRawFaces = {},
		boundaryRenderedParts = {},
		boundaryPending = {},
		boundaryResolved = {},
		
		faceParts = {},
		facePartsFolder = Instance.new("Folder"),
		
		actorId = actorId,
		taskId = taskId
	}
	chunk.facePartsFolder.Name = "Faces"
	chunk.facePartsFolder.Parent = world.worldFolder
	
	local worldData:WorldData = world.worldData
	if not worldData[position.X] then
		worldData[position.X] = {}
	end
	if not worldData[position.X][position.Y] then
		worldData[position.X][position.Y] = {}
	end
	worldData[position.X][position.Y][position.Z] = chunk
	
	return chunk
end

local FACE_CFRAMES:{[Axis]:(Vector3)->CFrame} = {
	-- local X = width axis, local Y = normal, local Z = height axis

	px = function(pos:Vector3)
		return CFrame.fromMatrix(pos, Vector3.zAxis, Vector3.xAxis, Vector3.yAxis)
	end,

	nx = function(pos:Vector3)
		return CFrame.fromMatrix(pos, Vector3.zAxis, -Vector3.xAxis, -Vector3.yAxis)
	end,

	py = function(pos:Vector3)
		return CFrame.fromMatrix(pos, Vector3.xAxis, Vector3.yAxis, Vector3.zAxis)
	end,

	ny = function(pos:Vector3)
		return CFrame.fromMatrix(pos, Vector3.xAxis, -Vector3.yAxis, -Vector3.zAxis)
	end,

	pz = function(pos:Vector3)
		return CFrame.fromMatrix(pos, Vector3.xAxis, Vector3.zAxis, -Vector3.yAxis)
	end,

	nz = function(pos:Vector3)
		return CFrame.fromMatrix(pos, Vector3.xAxis, -Vector3.zAxis, Vector3.yAxis)
	end,
}

local function sliceKey(sliceIndex: number): number
	return sliceIndex + 1
end

local function getFaceSlice(faceSlices: Slices, sliceIndex: number): SliceByMat
	return faceSlices[sliceKey(sliceIndex)]
end

local function setFaceSlice(faceSlices: Slices, sliceIndex: number, sliceByMat: SliceByMat)
	faceSlices[sliceKey(sliceIndex)] = sliceByMat
end

local DEBUG_WIREFRAME_THICKNESS = 0.2
local DEBUG_WIREFRAME_PUSH = 0.01

local function makeWireEdge(
	parent: Instance,
	cframe: CFrame,
	size: Vector3,
	color: Color3
): Part
	local edge = Instance.new("Part")
	edge.Name = "FaceWireEdge"
	edge.Anchored = true
	edge.CanCollide = false
	edge.CanTouch = false
	edge.CanQuery = false
	edge.Material = Enum.Material.Neon
	edge.Color = color
	edge.Size = size
	edge.CFrame = cframe
	edge.Parent = parent

	return edge
end

local function createFaceWireframe(
	parent: Instance,
	faceCFrame: CFrame,
	widthStuds: number,
	heightStuds: number,
	normalStuds: number,
	color: Color3
): {Part}
	local parts: {Part} = {}

	local t = DEBUG_WIREFRAME_THICKNESS

	-- Your face convention:
	-- local X = rectangle width axis
	-- local Y = face normal axis
	-- local Z = rectangle height axis

	local pushedCFrame = faceCFrame * CFrame.new(0, normalStuds, 0)

	local halfWidth = widthStuds / 2
	local halfHeight = heightStuds / 2

	-- Top and bottom horizontal edges, running along local X.
	table.insert(parts, makeWireEdge(
		parent,
		pushedCFrame * CFrame.new(0, 0, -halfHeight),
		Vector3.new(widthStuds, t, t),
		color
		))

	table.insert(parts, makeWireEdge(
		parent,
		pushedCFrame * CFrame.new(0, 0, halfHeight),
		Vector3.new(widthStuds, t, t),
		color
		))

	-- Left and right vertical edges, running along local Z.
	table.insert(parts, makeWireEdge(
		parent,
		pushedCFrame * CFrame.new(-halfWidth, 0, 0),
		Vector3.new(t, t, heightStuds),
		color
		))

	table.insert(parts, makeWireEdge(
		parent,
		pushedCFrame * CFrame.new(halfWidth, 0, 0),
		Vector3.new(t, t, heightStuds),
		color
		))

	return parts
end

local function loadSlice(world:World, chunk:Chunk, sliceByMat:SliceByMat, axis:Axis):{MeshPart | Part}
	local createdParts:{MeshPart | Part} = {}
	
	local chunkWorldPos:Vector3 = chunk.worldPosition
	local chunkWidth:number = chunk.width
	local nodeSize:number = world.worldDescription.nodeSize
	local facePartsFolder:Folder = chunk.facePartsFolder
	
	local nodeIndex:number, width:number, height:number, materialId:number
	local material:Enum.Material
	local startPos:Vector3
	local faceDirection:Vector3 = AXES_DIRECTIONS[axis]
	local faceOffsetFunc:(number, number)->Vector3 = AXES_FACE_OFFSETS[axis]
	local face:MeshPart | Part
	local centerPos:Vector3
	
	local lastPause = os.clock()
	for _, rectangle:Rectangle in sliceByMat.rectangles do
		if os.clock() - lastPause > (0.02/60) then
			task.wait()
			lastPause = os.clock()
		end
		
		nodeIndex, width, height, materialId = getRectStart(rectangle), getRectWidth(rectangle), getRectHeight(rectangle), getRectMaterialId(rectangle)
		material = MATERIAL_INDEX_TO_ENUM[materialId]
		
		startPos = Vector3.new(CItP(nodeIndex, chunkWidth))
		
		centerPos = chunkWorldPos + (
			startPos
				+ faceOffsetFunc((width - 1) / 2, (height - 1) / 2)
				+ faceDirection / 2
		) * nodeSize
		
		local useRegularPart = true

		if useRegularPart then
			face = Instance.new("Part")
			face.Anchored = true
			face.CanCollide = true
			face.Color = MATERIAL_COLORS[material]
			face.Material = material
			face.Size = Vector3.new(width * nodeSize, 0.05, height * nodeSize)
			face.CFrame = FACE_CFRAMES[axis](centerPos)
			face.Parent = facePartsFolder
			
			local faceCFrame = FACE_CFRAMES[axis](centerPos)

			local wireParts = createFaceWireframe(
				facePartsFolder,
				faceCFrame,
				width * nodeSize,
				height * nodeSize,
				DEBUG_WIREFRAME_PUSH,
				MATERIAL_COLORS[material]
			)

			for _, wirePart in wireParts do
				table.insert(createdParts, wirePart)
			end

			continue
		else
			face = facePart:Clone()
			face.Color = MATERIAL_COLORS[material]
			face.Material = material
			face.Size = Vector3.new(width * nodeSize, 0, height * nodeSize)
			face.CFrame = FACE_CFRAMES[axis](centerPos)
			face.Parent = facePartsFolder
			
			--face.SurfaceGui.TextBox.Text = `{chunk.position.X}, {chunk.position.Y}, {chunk.position.Z}`
		end
		
		table.insert(createdParts, face)
	end
	
	return createdParts
end

local function loadInteriorSlices(chunk:Chunk)
	
end

local function loadChunk(world:World, chunk:Chunk)
	if chunk.loaded then
		return
	end
	chunk.loaded = true
	
	local chunkWidth:number = chunk.width
	for axis:Axis, faceSlices:Slices in chunk.faceData do
		for sliceIndex:number = 0, chunkWidth - 1 do			
			local sliceByMat:SliceByMat? = getFaceSlice(faceSlices, sliceIndex)
			if sliceByMat then
				loadSlice(world, chunk, sliceByMat, axis, sliceIndex)
			else
				warn(sliceIndex, "no slices!")
			end
		end
	end
end

local function unloadChunk(chunk:Chunk)
	
end

local function findChunk(worldData:WorldData, chunkX:number, chunkY:number, chunkZ:number):Chunk?
	local xLayer:{{Chunk}}? = worldData[chunkX]
	if (not xLayer) then
		return nil
	end
	local yLayer:{Chunk}? = xLayer[chunkY]
	if (not yLayer) then
		return nil
	end
	return yLayer[chunkZ]
end

local function getChunkPosition(position:Vector3, chunkWidth:number):Vector3
	return Utility.roundVector3To(position / chunkWidth, 1)
end

local function isSolidInRow(row:number, rY:number):boolean
	return band(row, lshift(1, rY)) ~= 0
end

local function getSolidsRow(solids:buffer, rX:number, rZ:number, chunkWidth:number):number
	return readu32(solids, (rX * chunkWidth + rZ) * U32_SIZE)
end

local function isSolid(solids:buffer, rX:number, rY:number, rZ:number, chunkWidth:number):boolean
	return isSolidInRow(getSolidsRow(solids, rX, rZ, chunkWidth), rY)
end

local function writeSolidsRow(solids:buffer, rX:number, rZ:number, row:number, chunkWidth:number)
	writeu32(solids, (rX * chunkWidth + rZ) * U32_SIZE, row)
end

local function writeToSlice(slice:buffer, rowIndex:number, bitIndex:number)
	local byteOffset:number = rowIndex * U32_SIZE
	writeu32(slice, byteOffset, bit32.bor(readu32(slice, byteOffset), bit32.lshift(1, bitIndex)))
end

local function writeToFace(sliceByMat:SliceByMat, rowIndex:number, bitIndex:number, materialIndex:number, chunkWidth:number)
	local slice:buffer = sliceByMat.slices[materialIndex]
	if (not slice) then
		slice = buffer.create(chunkWidth * U32_SIZE)
		sliceByMat.slices[materialIndex] = slice
	end
	writeToSlice(slice, rowIndex, bitIndex)
end

local function getXSlicePos(sliceIndex:number, row:number, bit:number, chunkWidth:number):number
	return PtCI(sliceIndex, row, bit, chunkWidth)
end

local function getYSlicePos(sliceIndex:number, row:number, bit:number, chunkWidth:number):number
	return PtCI(bit, sliceIndex, row, chunkWidth)
end

local function getZSlicePos(sliceIndex:number, row:number, bit:number, chunkWidth:number):number
	return PtCI(bit, row, sliceIndex, chunkWidth)
end

local AXES_SLICE_POS_FUNCTIONS:{[Axis]:(number, number, number, number)->number} = {
	px = getXSlicePos,
	nx = getXSlicePos,
	py = getYSlicePos,
	ny = getYSlicePos,
	pz = getZSlicePos,
	nz = getZSlicePos
}

local FULL_U32 = 0xFFFFFFFF

local function mergeSlice(slice: buffer, rectangles: {Rectangle}, materialId: number, axis: Axis, sliceIndex: number, chunkWidth: number, startNodePosition)
	local posFunction: (number, number, number, number) -> number = AXES_SLICE_POS_FUNCTIONS[axis]

	for rI: number = 0, chunkWidth - 1 do
		local rowOffset = rI * U32_SIZE
		local row = readu32(slice, rowOffset)

		while row ~= 0 do
			local cI = countrz(row)
			
			-- count consecutive 1s starting at cI
			local shifted = rshift(row, cI)
			local width = countrz(bnot(shifted))  -- can be 32 if shifted == FULL_U32

			local runMask
			if width >= 32 then
				-- only happens when cI==0 and row==FULL_U32 (or equivalent after shift)
				runMask = FULL_U32
			else
				runMask = lshift(lshift(1, width) - 1, cI)
			end

			local clearMask = bnot(runMask)

			-- clear run from current row
			row = band(row, clearMask)
			writeu32(slice, rowOffset, row)

			-- grow height downward while rows contain the full runMask
			local height = 1
			while (rI + height) < chunkWidth do
				local nextOffset = (rI + height) * U32_SIZE
				local nextRow = readu32(slice, nextOffset)

				if band(nextRow, runMask) ~= runMask then
					break
				end

				writeu32(slice, nextOffset, band(nextRow, clearMask))
				height += 1
			end

			local rectangle = newRectangle()
			setRectStart(rectangle, posFunction(sliceIndex, rI, cI, chunkWidth))
			setRectWidth(rectangle, width)
			setRectHeight(rectangle, height)
			setRectMaterialId(rectangle, materialId)
			table.insert(rectangles, rectangle)
		end
	end
end

local function mergeSliceByMat(sliceByMat:SliceByMat, axis:Axis, sliceIndex:number, chunkWidth:number, startNodePosition)
	local rectangles:{Rectangle} = sliceByMat.rectangles
	for materialId:number, slice:buffer in sliceByMat.slices do
		mergeSlice(slice, rectangles, materialId, axis, sliceIndex, chunkWidth, startNodePosition)
	end
end

local function mergeInteriorSlices(faceData:FaceData, chunkWidth:number, startNodePosition)
	for axis:Axis, faceSlices:Slices in faceData do
		local axisEnd:number = AXES_ENDS[axis]
		for sliceIndex:number = 1 - axisEnd, chunkWidth - (1 + axisEnd) do
			mergeSliceByMat(getFaceSlice(faceSlices, sliceIndex), axis, sliceIndex, chunkWidth, startNodePosition)
		end
	end
end

local function clearBoundaryRender(chunk:Chunk, axis:Axis)
	local parts = chunk.boundaryRenderedParts[axis]
	if not parts then
		return
	end

	for _, part in parts do
		part:Destroy()
	end

	chunk.boundaryRenderedParts[axis] = nil
end

----------------- PUBLIC functions

local function popcount32(n:number):number
	local count = 0
	while n ~= 0 do
		n = band(n, n - 1)
		count += 1
	end
	return count
end

local function countMaskBits(mask:buffer, chunkWidth:number):number
	local count = 0

	for rI = 0, chunkWidth - 1 do
		count += popcount32(readu32(mask, rI * U32_SIZE))
	end

	return count
end

local function countXorBits(a:buffer, b:buffer, chunkWidth:number):number
	local count = 0

	for rI = 0, chunkWidth - 1 do
		count += popcount32(bxor(
			readu32(a, rI * U32_SIZE),
			readu32(b, rI * U32_SIZE)
			))
	end

	return count
end

local function countAOnlyBits(a:buffer, b:buffer, chunkWidth:number):number
	local count = 0

	for rI = 0, chunkWidth - 1 do
		count += popcount32(band(
			readu32(a, rI * U32_SIZE),
			bnot(readu32(b, rI * U32_SIZE))
			))
	end

	return count
end

function module.resolveBoundary(_, worldId:number, taskId:number, neighborSolidsFace:buffer, axis:Axis):SliceByMat?
	local cachedFaces:BoundaryFacesCache? = tempFacesCache[taskId]
	if not cachedFaces then
		error(`No temp face cache found during boundary resolution for task {taskId}`)
	end

	local rawSliceByMat:SliceByMat? = cachedFaces[axis]
	if not rawSliceByMat then
		error(`No valid face cached during boundary resolution for axis {axis} task {taskId}`)
	end
	cachedFaces[axis] = nil
	
	local hasRemainingFaces:boolean = false
	for _, pendingFace:SliceByMat? in cachedFaces do
		if pendingFace then
			hasRemainingFaces = true
			break
		end
	end
	if (not hasRemainingFaces) then
		tempFacesCache[taskId] = nil
	end

	local world:World = worlds[worldId]
	local chunkWidth:number = world.worldDescription.chunkWidth
	local chunkEnd:number = chunkWidth - 1
	
	local sliceByMat = cloneSliceByMat(rawSliceByMat, chunkWidth)
	
	for _:number, slice:buffer in sliceByMat.slices do
		for rI:number = 0, chunkWidth - 1 do
			local rowOffset:number = rI * U32_SIZE
			writeu32(slice, rowOffset, band(readu32(slice, rowOffset), bnot(readu32(neighborSolidsFace, rowOffset))))
		end
	end

	-- merge faces
	mergeSliceByMat(sliceByMat, axis, AXES_ENDS[axis] * chunkEnd, chunkWidth)

	return sliceByMat
end

local function makeBoundarySolidSlice(solids:buffer, axis:Axis, chunkWidth:number):buffer
	local slice:buffer = buffer.create(chunkWidth * U32_SIZE)
	local chunkEnd:number = chunkWidth - 1

	if axis == "px" or axis == "nx" then
		local x:number = if axis == "px" then chunkEnd else 0

		for z:number = 0, chunkEnd do
			local bits:number = getSolidsRow(solids, x, z, chunkWidth)

			while bits ~= 0 do
				local y:number = countrz(bits)
				bits = band(bits, bits - 1)

				-- X face convention: row = y, bit = z
				writeToSlice(slice, y, z)
			end
		end

	elseif axis == "py" or axis == "ny" then
		local y:number = if axis == "py" then chunkEnd else 0
		local yMask:number = lshift(1, y)

		for x:number = 0, chunkEnd do
			for z:number = 0, chunkEnd do
				if band(getSolidsRow(solids, x, z, chunkWidth), yMask) ~= 0 then
					-- Y face convention: row = z, bit = x
					writeToSlice(slice, z, x)
				end
			end
		end

	else -- pz / nz
		local z:number = if axis == "pz" then chunkEnd else 0

		for x:number = 0, chunkEnd do
			local bits:number = getSolidsRow(solids, x, z, chunkWidth)

			while bits ~= 0 do
				local y:number = countrz(bits)
				bits = band(bits, bits - 1)

				-- Z face convention: row = y, bit = x
				writeToSlice(slice, y, x)
			end
		end
	end

	return slice
end

function module.calculateChunkNodes(taskId:number?, worldId:number, position:Vector3):ChunkCalcResults
	local world:World = worlds[worldId]
	
	local seed:number = world.seed
	local worldDescription:WorldDescription = world.worldDescription
	local chunkWidth:number, chunkWidthSqr:number, chunkWidthCube:number = worldDescription.chunkWidth, worldDescription.chunkWidthSqr, worldDescription.chunkWidthCube
	local worldDepth:number = worldDescription.depth
	local biomeLUT:BLUT<Biome>, biomeNoise:NoiseData = worldDescription.biomeLUT, worldDescription.biomeNoise
	local air:Enum.Material = Enum.Material.Air
	
	local minBiomeNoise:number = Noise.getMinNoise(biomeNoise)
	local maxBiomeNoise:number = Noise.getMaxNoise(biomeNoise)
	local biomeNoiseRange:number = maxBiomeNoise - minBiomeNoise
	
	local startNodePosition:Vector3 = position * chunkWidth
	local xStart:number, zStart:number, yStart:number = startNodePosition.X, startNodePosition.Z, startNodePosition.Y
	local xEnd:number, zEnd:number, yEnd:number = xStart + chunkWidth - 1, zStart + chunkWidth - 1, yStart + chunkWidth - 1
	local chunkEnd:number = chunkWidth - 1
	
	local biome:Biome, boundarySmoothingThreshold:number, percentLocale:number, biomeLUTIndex:number, biomeRunIndex:number, upBiome:Biome?, downBiome:Biome?
	local surfaceMaterialsLUT:MaterialLUT, undergroundMaterialsLUT:MaterialLUT, materialNoiseData:NoiseData, materialSmoothingNoiseData:NoiseData
	local material:Enum.Material, materialIndex:number, randomMaterialSelection:number
	local exposed:boolean
	local surfaceNodeY:number, surfaceWeight:number, upNeighborSurfaceWeight:number, downNeighborSurfaceWeight:number
	local neighborIndex:number
	
	-- special biome feature states
	local oceanNodeIndex:number?
	
	local materials:buffer = buffer.create(chunkWidthCube)
	local solids:buffer = buffer.create(chunkWidthSqr * U32_SIZE)
	
	local faceData:FaceData = {}
	for _, axis: Axis in AXES do
		local faceSlices: Slices = {}

		for sliceIndex: number = 0, chunkWidth - 1 do
			setFaceSlice(faceSlices, sliceIndex, {
				rectangles = {},
				slices = {},
			})
		end

		faceData[axis] = faceSlices
	end
	local pXSlices:Slices = faceData.px
	local nXSlices:Slices = faceData.nx
	local pYSlices:Slices = faceData.py
	local nYSlices:Slices = faceData.ny
	local pZSlices:Slices = faceData.pz
	local nZSlices:Slices = faceData.nz
	
	task.wait()
	local lastPause:number = os.clock()
	local nodesSincePauseCheck:number = 0
	
	local chunkMaterials:{[number]:boolean} = {}
	
	
	-- strongly consider only writing solid state in 1st pass and calculating faces in a separate pass since that can be done via bitwise operations and so doesn't require checking every node individually as it does when done in a single pass.
	
	
	-- calculate height map and node materials
	local ySolids:number, bXSolids:number, bZSolids:number
	local x:number, y:number, z:number = xStart, yStart, zStart
	local nodeIndex:number = 0
	for rX:number = 0, chunkEnd do
		x = xStart + rX
		for rZ:number = 0, chunkEnd do
			z = zStart + rZ
			ySolids = 0
			
			if (rX > 0) then
				bXSolids = getSolidsRow(solids, rX - 1, rZ, chunkWidth)
			end
			if (rZ > 0) then
				bZSolids = getSolidsRow(solids, rX, rZ - 1, chunkWidth)
			end
			
			-- cache items needed later
			biomeLUTIndex = scaleBLUT(biomeLUT, (maxBiomeNoise - getNoise(biomeNoise, x, 0, z, seed)) / biomeNoiseRange)
			biomeRunIndex = getRunIndexScaled(biomeLUT, biomeLUTIndex)
			biome = getAtBLUT(biomeLUT, biomeRunIndex)
			upBiome = getUpAtBLUT(biomeLUT, biomeRunIndex)
			downBiome = getDownAtBLUT(biomeLUT, biomeRunIndex)
			boundarySmoothingThreshold = biome.boundarySmoothingThreshold
			materialSmoothingNoiseData = biome.materialSmoothingNoise
			
			-- calculate the biome weights to smooth the height map and materials as two biomes touch
			surfaceNodeY = 0
			surfaceWeight = 1
			upNeighborSurfaceWeight, downNeighborSurfaceWeight = 0, 0
			percentLocale = getPercentLocaleAt(biomeLUT, biomeLUTIndex, biomeRunIndex)
			if (upBiome and percentLocale > 1 - boundarySmoothingThreshold) then
				upNeighborSurfaceWeight = (((boundarySmoothingThreshold) - (1 - percentLocale)) / boundarySmoothingThreshold) / 2
				surfaceNodeY += (getNoise(upBiome.heightNoise, x, 0, z, seed) + upBiome.heightOffset) * upNeighborSurfaceWeight
				surfaceWeight -= upNeighborSurfaceWeight
			end
			if (downBiome and percentLocale < boundarySmoothingThreshold) then
				downNeighborSurfaceWeight = ((boundarySmoothingThreshold - percentLocale) / boundarySmoothingThreshold) / 2
				surfaceNodeY += (getNoise(downBiome.heightNoise, x, 0, z, seed) + downBiome.heightOffset) * downNeighborSurfaceWeight
				surfaceWeight -= downNeighborSurfaceWeight
			end
			surfaceNodeY = floor(surfaceNodeY + (getNoise(biome.heightNoise, x, 0, z, seed) + biome.heightOffset) * surfaceWeight)
			
			-- if no ocean node has been assigned, the ocean water would be in this chunk, and we're in an ocean, assign ocean node to the first known valid ocean node within the chunk
			if (not oceanNodeIndex and
				(surfaceNodeY < yEnd and surfaceNodeY + 2 > yStart) and
				readFlag(biome.flags, FLAG_OCEAN)) then
				oceanNodeIndex = PtCI(rX, (surfaceNodeY + 1) - yStart, rZ, chunkWidth)
			end
			
			-- use biome weight + material smoothing noise to determine which biome to select materials from for a smoother transition of materials between biomes
			-- Default first. This guarantees the material source is always valid.
			surfaceMaterialsLUT = biome.surfaceMaterialsLUT
			undergroundMaterialsLUT = biome.undergroundMaterialsLUT
			materialNoiseData = biome.materialNoise

			local materialSmoothingNoise: number =
				(Noise.getMaxNoise(materialSmoothingNoiseData) - getNoise(materialSmoothingNoiseData, x, 0, z, seed))
				/ (Noise.getMaxNoise(materialSmoothingNoiseData) - Noise.getMinNoise(materialSmoothingNoiseData))

			if upBiome and materialSmoothingNoise >= surfaceWeight and materialSmoothingNoise < surfaceWeight + upNeighborSurfaceWeight then
				surfaceMaterialsLUT = upBiome.surfaceMaterialsLUT
				undergroundMaterialsLUT = upBiome.undergroundMaterialsLUT
				materialNoiseData = upBiome.materialNoise

			elseif downBiome and materialSmoothingNoise >= surfaceWeight + upNeighborSurfaceWeight then
				surfaceMaterialsLUT = downBiome.surfaceMaterialsLUT
				undergroundMaterialsLUT = downBiome.undergroundMaterialsLUT
				materialNoiseData = downBiome.materialNoise
			end
			
			-- prevents it from running for longer than a predetermined length of time, should be less than a frame (1/60)
			if (nodesSincePauseCheck > 1000) then
				nodesSincePauseCheck = 0
				if (os.clock() - lastPause > FRAME_TIME) then
					task.wait()
					lastPause = os.clock()
				end
			end
			
			for rY:number = 0, chunkEnd do
				y = yStart + rY
				nodesSincePauseCheck += 1
				exposed = false
				
				-- its above the surface, default to air
				if (surfaceNodeY < y) then
					material = air
				-- its the surface
				elseif (surfaceNodeY == y) then
					material = calculateSurfaceMaterial(biome, surfaceMaterialsLUT, materialNoiseData, x, y, z, seed)
				-- its below the surface
				else
					material = calculateUndergroundMaterial(biome, undergroundMaterialsLUT, materialNoiseData, worldDepth, surfaceNodeY, x, y, z, seed)
				end
				materialIndex = MATERIAL_ENUM_TO_INDEX[material]
				chunkMaterials[materialIndex] = true
				
				 --if it is a boundary face, it will write to it if solid instead
				 --positive faces have to look ahead, so instead it waits for there to be air and then looks behind to set the bits of previous slices
				 --it still looks behind it however, so go all the way to chunkWidth 
				 --(boundary slices can still inform interior slices based on their state, they just can't know their own faces yet)
				if (material == air) then
					if (rX > 0 and isSolidInRow(bXSolids, rY)) then
						writeToFace(getFaceSlice(pXSlices, rX - 1), rY, rZ, readu8(materials, PtCI(rX - 1, rY, rZ, chunkWidth)), chunkWidth)
					end
					if (rY > 0 and isSolidInRow(ySolids, rY - 1)) then
						writeToFace(getFaceSlice(pYSlices, rY - 1), rZ, rX, readu8(materials, PtCI(rX, rY - 1, rZ, chunkWidth)), chunkWidth)
					end
					if (rZ > 0 and isSolidInRow(bZSolids, rY)) then
						writeToFace(getFaceSlice(pZSlices, rZ - 1), rY, rX, readu8(materials, PtCI(rX, rY, rZ - 1, chunkWidth)), chunkWidth)
					end
				-- negative faces look behind them, so they can do so right away and right to their slices.
				else
					if rX == 0 or not isSolidInRow(bXSolids, rY) then
						writeToFace(getFaceSlice(nXSlices, rX), rY, rZ, materialIndex, chunkWidth)
					end

					if rY == 0 or not isSolidInRow(ySolids, rY - 1) then
						writeToFace(getFaceSlice(nYSlices, rY), rZ, rX, materialIndex, chunkWidth)
					end

					if rZ == 0 or not isSolidInRow(bZSolids, rY) then
						writeToFace(getFaceSlice(nZSlices, rZ), rY, rX, materialIndex, chunkWidth)
					end

					-- Positive chunk-boundary faces must be created here, because there is no
					-- future air voxel outside the chunk that will trigger them.
					if rX == chunkEnd then
						writeToFace(getFaceSlice(pXSlices, rX), rY, rZ, materialIndex, chunkWidth)
					end

					if rY == chunkEnd then
						writeToFace(getFaceSlice(pYSlices, rY), rZ, rX, materialIndex, chunkWidth)
					end

					if rZ == chunkEnd then
						writeToFace(getFaceSlice(pZSlices, rZ), rY, rX, materialIndex, chunkWidth)
					end
					
					ySolids = bor(ySolids, lshift(1, rY))
				end
				
				writeu8(materials, nodeIndex, materialIndex)
				nodeIndex += 1
			end
			writeSolidsRow(solids, rX, rZ, ySolids, chunkWidth)
		end
	end
	
	-- merge faces
	mergeInteriorSlices(faceData, chunkWidth, startNodePosition)
	
	-- merge solids materials of boundaries for sending to workers to use for boundary resolution later
	local boundarySolids:BoundaryFacesSolids = {}
	for _, axis:Axis in AXES do
		boundarySolids[axis] = makeBoundarySolidSlice(solids, axis, chunkWidth)
	end
	
	--local boundarySolids:BoundaryFacesSolids = {}
	--local boundarySlice:buffer, matSlices:{buffer}, solidsRow:number, axisEnd:number
	--for _, axis:Axis in AXES do
	--	boundarySlice = buffer.create(chunkWidth * U32_SIZE)
	--	boundarySolids[axis] = boundarySlice
	--	--matSlices = faceData[axis][AXES_ENDS[axis] * chunkEnd].slices
	--	matSlices = getFaceSlice(faceData[axis], AXES_ENDS[axis] * chunkEnd).slices
	--	for rI:number = 0, chunkEnd do
	--		solidsRow = 0
	--		for _:number, slice:buffer in matSlices do
	--			solidsRow = bor(solidsRow, readu32(slice, rI * U32_SIZE))
	--		end
	--		writeu32(boundarySlice, rI * U32_SIZE, solidsRow)
	--	end 
	--end
	
	-- cache boundary faces for later boundary resolution
	if (taskId) then
		local tempCache:BoundaryFacesCache = {}
		for _, axis:Axis in AXES do
			local boundarySliceIndex = AXES_ENDS[axis] * chunkEnd
			tempCache[axis] = getFaceSlice(faceData[axis], boundarySliceIndex)
		end
		tempFacesCache[taskId] = tempCache
	end
	
	if (oceanNodeIndex) then
		
	end
		
	-- return main buffers and faces
	return {
		materials = materials,
		solids = solids,
		faceData = faceData,
		boundarySolids = boundarySolids,
		chunkMaterials = chunkMaterials
	}
end

type BoundaryPairState = {
	pending:boolean,
	resolved:boolean,
	remaining:number,
}

local boundaryPairs:{[number]:{[string]:BoundaryPairState}} = {}

local function getBoundaryPairKey(chunkPosition:Vector3, axis:Axis):string
	local x = chunkPosition.X
	local y = chunkPosition.Y
	local z = chunkPosition.Z

	if axis == "px" then
		return `{x},{y},{z}:px`
	elseif axis == "nx" then
		return `{x - 1},{y},{z}:px`

	elseif axis == "py" then
		return `{x},{y},{z}:py`
	elseif axis == "ny" then
		return `{x},{y - 1},{z}:py`

	elseif axis == "pz" then
		return `{x},{y},{z}:pz`
	else -- nz
		return `{x},{y},{z - 1}:pz`
	end
end

local function reserveBoundaryPair(worldId:number, chunkPosition:Vector3, axis:Axis):BoundaryPairState?
	local worldPairs = boundaryPairs[worldId]
	if not worldPairs then
		worldPairs = {}
		boundaryPairs[worldId] = worldPairs
	end

	local key = getBoundaryPairKey(chunkPosition, axis)
	local existing = worldPairs[key]

	if existing and (existing.pending or existing.resolved) then
		return nil
	end

	local state:BoundaryPairState = {
		pending = true,
		resolved = false,
		remaining = 2,
	}

	worldPairs[key] = state
	return state
end

local function assignBoundaryResolutionForPair(worldId:number, pairState:BoundaryPairState, chunk:Chunk, neighborChunkSolidsFace:buffer, axis:Axis)
	if chunk.boundaryPending[axis] or chunk.boundaryResolved[axis] then
		warn(`Boundary side unexpectedly already scheduled/resolved for axis {axis} task {chunk.taskId}`)
		pairState.remaining -= 1
		return
	end

	chunk.boundaryPending[axis] = true

	local chunkWidth:number = chunk.width
	local chunkEnd:number = chunkWidth - 1
	local sliceIndex:number = AXES_ENDS[axis] * chunkEnd

	ThreadsManager.assignTaskAndCallback(
		"resolveBoundary",
		chunk.actorId,
		function(resolvedFace:SliceByMat?)
			if not resolvedFace then
				chunk.boundaryPending[axis] = nil

				pairState.pending = false
				pairState.resolved = false

				warn(`Boundary resolution returned nil for axis {axis} task {chunk.taskId}`)
				return
			end

			--chunk.faceData[axis][sliceIndex] = resolvedFace
			setFaceSlice(chunk.faceData[axis], sliceIndex, resolvedFace)

			chunk.boundaryPending[axis] = nil
			chunk.boundaryResolved[axis] = true

			clearBoundaryRender(chunk, axis)
			chunk.boundaryRenderedParts[axis] = loadSlice(worlds[worldId], chunk, resolvedFace, axis)

			pairState.remaining -= 1

			if pairState.remaining <= 0 then
				pairState.pending = false
				pairState.resolved = true
			end
		end,
		worldId,
		chunk.taskId,
		neighborChunkSolidsFace,
		axis
	)
end

local function assignBoundariesResolution(worldId:number, chunk1:Chunk, chunk2:Chunk, axis:Axis)
	local pairState = reserveBoundaryPair(worldId, chunk1.position, axis)
	if not pairState then
		return
	end

	local axisCounterpart:Axis = AXES_COUNTERPARTS[axis]

	assignBoundaryResolutionForPair(
		worldId,
		pairState,
		chunk1,
		chunk2.boundarySolids[axisCounterpart],
		axis
	)

	assignBoundaryResolutionForPair(
		worldId,
		pairState,
		chunk2,
		chunk1.boundarySolids[axis],
		axisCounterpart
	)
end

local function attemptLoadChunk(world:World, chunkPosition:Vector3)
	local chunk:Chunk? = findChunk(world.worldData, chunkPosition.X, chunkPosition.Y, chunkPosition.Z)
	if (not chunk) then
		local key = getChunkKey(chunkPosition)
		pendingChunks[world.id] = pendingChunks[world.id] or {}
		if pendingChunks[world.id][key] then
			return
		end
		pendingChunks[world.id][key] = true
		
		ThreadsManager.assignTaskAndCallback(
			"calculateChunkNodes",
			nil,
			function(results:ChunkCalcResults?, taskId:number, actorId:number)
				pendingChunks[world.id][key] = nil
				
				if (not results) then
					warn("No results obtained from thread after chunk calculation")
					return
				end
				
				local chunk:Chunk = newChunk(world, chunkPosition, results, actorId, taskId)
				
				for _, axis:Axis in AXES do
					local neighborPos:Vector3 = chunkPosition + AXES_DIRECTIONS[axis]
					local neighbor:Chunk? = findChunk(world.worldData, neighborPos.X, neighborPos.Y, neighborPos.Z)
					if (not neighbor) then
						continue
					end
					
					local axis_Counterpart:Axis = AXES_COUNTERPARTS[axis]
					assignBoundariesResolution(world.id, chunk, neighbor, axis)
				end
				
				loadChunk(world, chunk)
			end,
			world.id,
			chunkPosition
		)

		return
	end

	loadChunk(world, chunk)
end

function module.loadChunkAt(world:World, chunkPosition:Vector3)
	attemptLoadChunk(world, chunkPosition)
end

function module.loadChunkAtWorldCoords(world:World, worldPosition:Vector3)
	attemptLoadChunk(world, getChunkPosition(worldPosition, world.worldDescription.chunkWidth))
end

function module.unloadChunkAt(world:World, worldPosition:Vector3)
	local chunkPosition = getChunkPosition(worldPosition, world.worldDescription.chunkWidth)
	local chunk:Chunk? = findChunk(world.worldData, chunkPosition.X, chunkPosition.Y, chunkPosition.Z)
	if not chunk then
		return
	end
	
	unloadChunk(chunk)
end

------------------------------------ BIOMES
local BIOME_LUT_RESOLUTION = 256

----------------- PRIVATE functions

local function processMaterialRuns(materials:{BRun<{BRun<Enum.Material>}>}):MaterialLUT
	local materialRuns:{BRun<BLUT<Enum.Material>>} = {}
	for _, heightRun:BRun<{BRun<Enum.Material>}> in materials do
		table.insert(materialRuns, BLUTS.newRun(heightRun.e, BLUTS.newBLUT(heightRun.v, BIOME_LUT_RESOLUTION)))
	end
	return BLUTS.newBLUT(materialRuns, BIOME_LUT_RESOLUTION)
end

----------------- PUBLIC functions

function module.newBiome(heightNoise:NoiseData, materialNoise:NoiseData,  materialSmoothingNoise:NoiseData, surfaceMaterials:{BRun<{BRun<Enum.Material>}>}, undergroundMaterials:{BRun<{BRun<Enum.Material>}>}, boundarySmoothingThreshold:number, heightOffset:number, ...:number):Biome
	local surfaceMaterialsLUT:MaterialLUT = processMaterialRuns(surfaceMaterials)
	local undergroundMaterialsLUT:MaterialLUT = processMaterialRuns(undergroundMaterials)
	local minHeight:number = Noise.getMinNoise(heightNoise)
	local range:number = Noise.getMaxNoise(heightNoise) - minHeight
	local heightOffset:number = heightOffset * (range / 2)
	
	local biomeFlags:number = 0
	for _, flag in {...} do
		biomeFlags = bor(biomeFlags, flag)
	end
	
	local biome:Biome = {
		heightNoise = heightNoise,
		materialNoise = materialNoise,
		materialSmoothingNoise = materialSmoothingNoise,
		surfaceMaterialsLUT = surfaceMaterialsLUT,
		undergroundMaterialsLUT = undergroundMaterialsLUT,
		--propLUT = props and BLUTS.newBLUT(propRuns, BIOME_LUT_RESOLUTION) or nil,
		--propNoise = propNoise,
		minHeight = minHeight,
		range = range + heightOffset,
		boundarySmoothingThreshold = boundarySmoothingThreshold,
		heightOffset = heightOffset,
		flags = biomeFlags
	}

	return biome
end


------------------------------------ WORLD DESCRIPTIONS
module.worldDescriptions = {}

----------------- PRIVATE functions

----------------- PUBLIC functions 

function module.newWorldDescription(biomeLUT:BLUT<Biome>, biomeNoise:NoiseData, depth:number, chunkWidth:number, nodeSize:number):WorldDescription
	assert(chunkWidth <= MAX_CHUNK_WIDTH, "Chunk Width must not be larger than 32")
	
	local chunkWidthSqr:number = chunkWidth ^ 2
	local chunkWidthCube:number = chunkWidth ^ 3
	
	local worldDescription:WorldDescription = {
		biomeLUT = biomeLUT,
		biomeNoise = biomeNoise,
		
		depth = depth,
		
		nodeSize = nodeSize,
		
		chunkWidth = chunkWidth,
		chunkWidthSqr = chunkWidthSqr,
		chunkWidthCube = chunkWidthCube,
		
		chunkXFace = chunkWidthCube - chunkWidthSqr,
		chunkYFace = 1 - chunkWidth,
		chunkZFace = chunkWidth - chunkWidthSqr
	}
	return worldDescription
end

function module.getChunkSize(worldDescription:WorldDescription):number
	return worldDescription.chunkWidth * worldDescription.nodeSize
end


------------------------------------ WORLDS

----------------- PRIVATE functions

----------------- PUBLIC functions

function module.newWorld(worldDescription:WorldDescription, seed:number):World
	local block = Instance.new("Part")
	block.Anchored = true
	block.Size = Vector3.new(worldDescription.nodeSize, worldDescription.nodeSize, worldDescription.nodeSize)
	
	local worldFolder = Instance.new("Folder")
	worldFolder.Name = "World"
	worldFolder.Parent = workspace
	
	local world:World = {
		worldDescription = worldDescription,
		worldData = {},
		seed = seed,
		id = nextWorldId,
		
		baseBlock = block,
		worldFolder = worldFolder
	}
	
	worlds[world.id] = world
	--ThreadsManager.assignAllAsync("cacheWorld", world)
	
	nextWorldId += 1
		
	return world
end

ThreadsManager.multithreadModule(script)

return module

