+++
title = "Reduce redraw work in the fire support panel"
summary = "The fire support list spends less CPU time updating during a battle. Rows update their colors when a mission becomes ready or goes back on cooldown."
kind = "improved"
+++

With 14 missions split evenly between ready and cooling down, CPU time per
panel update fell from 0.54 ms to 0.05 ms in a headless Godot 4.7.2 benchmark.
