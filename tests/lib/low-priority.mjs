// Loaded before the test runner starts (package.json: node --import): drops this
// process to below-normal priority, and with it every test file's process and
// every game they start, which inherit it. A full run keeps several headless
// games busy at once; this way whatever else the machine is doing (someone
// using it) comes first, and the games get the rest. FL_TEST_PRIORITY=normal
// leaves the priority alone (for timing runs).
import os from "node:os";

if (process.env.FL_TEST_PRIORITY !== "normal") {
  try {
    os.setPriority(os.constants.priority.PRIORITY_BELOW_NORMAL);
  } catch {
    // (not allowed here: run at the usual priority)
  }
}
