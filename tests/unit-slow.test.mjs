// The slow unit test files (lib/unit.mjs: SLOW), in a Godot of their own so
// they run beside the rest (unit.test.mjs). With FL_UNIT set, unit.test.mjs
// runs the files named, whichever they are, and this stands aside.

import { test } from "node:test";
import { SLOW, unitTests } from "./lib/unit.mjs";

test("unit tests (the slow ones)", { timeout: 600_000, skip: !!process.env.FL_UNIT }, (t) =>
  unitTests(t, [`--only=${SLOW}`]),
);
