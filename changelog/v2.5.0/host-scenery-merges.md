+++
title = "Hosted battles merge their scenery as quickly as joined ones"
summary = "The player hosting a battle no longer draws towns and woods piece by piece for the first minute or more: houses, walls and trees join their merged blocks almost at once, as they already did for everyone who joins."
kind = "improved"
+++

A host builds the whole battlefield before its view exists, so every house wall, floor and tree used to be read back from the graphics card before it could be merged into its block. Seed 3's town took the best part of a minute and a half of merging, a little each frame. Until a block was merged, every piece in it was drawn on its own, several times over for the shadows. Now a host keeps each piece's triangles while it builds it, as a joining player's game does, and the same merging takes about two seconds.

- One minute into an AI-vs-AI battle seed 3, viewed low over the town: 68 to 72 blocks were still waiting to be merged before, and none are now.
- Shadow draw calls fell from about 3,300 to about 1,900, and visible draw calls from about 3,800 to about 3,200.
- Loading takes as long as before. A host holds about 200 MB more memory, for pieces it never merges.
- Merged scenery read back from the graphics card no longer goes through a script loop over every corner.
