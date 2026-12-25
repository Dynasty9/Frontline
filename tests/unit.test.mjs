// The unit tests (tests/unit/*.gd): logic checked straight on the classes that
// hold it, many in one Godot (scripts/test/unit_runner.gd), so a test costs its
// own code, not an engine start and a battle load. This runs half the files;
// the other half (unit-half.test.mjs) and the slow few (unit-slow.test.mjs) run
// in Godots of their own beside it (lib/unit.mjs).
//
//   FL_UNIT=hnav,flight node --test unit.test.mjs   only those files (slow or not;
//                                                   SLICED ones: unit-sliced.test.mjs)
//   FL_UNIT_GREP=corridor node --test unit.test.mjs  only tests named so

import { test } from "node:test";
import { HALVES, SLICED, named, unitTests } from "./lib/unit.mjs";

const only = named((f) => !SLICED.includes(f));
test("unit tests", { timeout: 600_000, skip: only?.length === 0 }, (t) =>
  unitTests(t, [`--only=${only ?? HALVES[0]}`]),
);
