+++
title = "No freeze when supply trucks and new vehicles roll out"
summary = "The models of the vehicles a battle keeps sending are built ahead, a little each frame, so a supply convoy leaving its depot or a new tank arriving no longer freezes the picture."
kind = "improved"
+++

- **What was slow:** a side's vehicles each carry their own markings and kit, so every truck, tank or helicopter that
  arrived built its model in the frame it appeared: a tenth of a second for a truck, and half a second for the
  convoy that leaves the depots every minute. On a slower computer that was the long freeze you saw once a minute.
- **Now:** the game keeps spare models of the vehicles it is sending (three supply trucks a side, and one more of any
  kind that has just arrived), built a couple of milliseconds a frame, and the first convoy's are built while the
  battle loads. A new vehicle takes a finished one. Its kit is the same standard kit, packed a little differently.
- In an AI battle on the Low preset (seed 3), the frame the first convoy leaves went from 290 to 130 ms, and each
  convoy after it from 340 ms to about 55 ms, the one frame in which the replacement spares are assembled.
