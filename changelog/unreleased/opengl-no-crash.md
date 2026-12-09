+++
title = "No more crash at the start of a battle on OpenGL"
summary = "PCs that draw with OpenGL (graphics without Vulkan, or the Compatibility renderer chosen) no longer crash in a battle's first moments."
kind = "fixed"
+++

Since drawing moved to a thread of its own, the OpenGL renderer could crash as a battle came up. On OpenGL the game now starts itself again straight away with drawing on the main thread, as it was before. Vulkan and Direct3D players keep the faster separate drawing thread.
