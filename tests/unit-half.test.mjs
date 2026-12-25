// The other half of the unit test files (lib/unit.mjs: HALVES), in a Godot of
// their own beside unit.test.mjs's. With FL_UNIT set, unit.test.mjs runs the
// files named, whichever they are, and this stands aside.

import { test } from "node:test";
import { HALVES, unitTests } from "./lib/unit.mjs";

test("unit tests (the other half)", { timeout: 600_000, skip: !!process.env.FL_UNIT }, (t) =>
  unitTests(t, [`--only=${HALVES[1]}`]),
);
