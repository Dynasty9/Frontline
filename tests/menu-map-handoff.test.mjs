// Compiles only extracted menu callbacks in an inert temporary Godot project.
import { test } from "node:test";
import { execFileSync } from "node:child_process";
import { fileURLToPath } from "node:url";

test("Web picker forwards and clears its map; desktop options stay unchanged", () => {
  execFileSync(process.env.PYTHON || (process.platform === "win32" ? "python" : "python3"),
    [fileURLToPath(new URL("./menu_map_handoff.py", import.meta.url))],
    { timeout: 30000, stdio: "pipe" });
});
