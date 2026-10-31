# Voxel Terrain

This is a project I worked on because I was interested in learning about some common optimizations around voxel terrain.<br>

The world is chunked and extends infinitely in all directions.<br>

Chunks are computed in parallel to be loaded during the serial phase. Multiple chunks computing at once will be sent to different Actors which helps spread the work out between threads.<br>

**Chunk Computation** involves finding the height map, generating material data for each voxel, determining which faces are exposed to the surface and need to be loaded,
and using binary greedy meshing to reduce face count. Face slices on chunk boundaries are retained to compute boundary face exposure for neighboring chunks generated at a later time.<br>

Chunk material data and face slices are stored in flat buffers to keep it compact.

You could probably adapt the project to entirely different terrain fairly easily. All you would have to do is change the algorithms used for determining the material at a given voxel.
