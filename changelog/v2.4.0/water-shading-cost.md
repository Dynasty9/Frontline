+++
title = "Less rendering work on rivers and coastlines"
summary = "Rivers and ponds skip the ocean swell calculation. Sunlight on the shallows takes less work to draw on High and Ultra water quality."
kind = "improved"
+++

Water reflections reuse depth samples. Changing terrain reflections or switching between Medium and High water quality also keeps the existing water tiles in place.

In a 640×360 software-rendered test of the sunlight pattern alone, with half the pattern too fine to see, median render time fell from 5.30 ms to 2.48 ms. The resulting image matched pixel for pixel.
