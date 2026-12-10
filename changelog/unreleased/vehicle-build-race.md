+++
title = "No script error while vehicles are built in the background"
summary = "A vehicle model built a slice at a time could, now and then, log a script error when another model's build finished at the same moment."
kind = "fixed"
+++

- Building vehicle models in slices no longer trips over another build ending at the same moment, which logged a
  script error in the middle of a battle.
