// The unit test files that check building in slices (lib/unit.mjs: SLICED),
// in a Godot of their own with its render thread on: SlicedBuild and the
// worker-made meshes only run so, and the other unit tests run without it.
//
//   FL_UNIT=client_loading node --test unit-sliced.test.mjs

import { test } from "node:test";
import { SLICED, named, unitTests } from "./lib/unit.mjs";

const only = named((f) => SLICED.includes(f));
test("unit tests (building in slices)", { timeout: 600_000, skip: only?.length === 0 }, (t) =>
  unitTests(t, [`--only=${only ?? SLICED}`], { renderThread: true }),
);
