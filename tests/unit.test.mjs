// The unit tests (tests/unit/*.gd): logic checked straight on the classes that
// hold it, all in one Godot (scripts/test/unit_runner.gd), so a test costs its
// own code, not an engine start and a battle load. The slow few run in a
// Godot of their own beside this one (unit-slow.test.mjs, lib/unit.mjs).
//
//   FL_UNIT=hnav,flight node --test unit.test.mjs   only those files (slow or not)
//   FL_UNIT_GREP=corridor node --test unit.test.mjs  only tests named so

import { test } from "node:test";
import { SLOW, unitTests } from "./lib/unit.mjs";

test("unit tests", { timeout: 600_000 }, (t) =>
  unitTests(t, process.env.FL_UNIT ? [`--only=${process.env.FL_UNIT}`] : [`--skip=${SLOW}`]),
);
