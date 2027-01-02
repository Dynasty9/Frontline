// The browser build has no RenderingDevice: Godot leaves it and its RD*
// classes out of the web template. A script that names one doesn't compile
// there, and neither does any script that names that script's class, so one
// slip in a corner of the renderer stops the whole game from starting in a
// browser. The few that need them are reached by path (GpuPasses) instead.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readdirSync, readFileSync } from "node:fs";
import { join, relative } from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = join(fileURLToPath(new URL(".", import.meta.url)), "..");
const MISSING = /\b(RenderingDevice|RD(?:AcquisitionInfo|AttachmentFormat|FramebufferPass|Pipeline\w+|SamplerState|Shader\w+|Texture\w+|Uniform|Vertex\w+)|Texture\w*RD|RenderSceneBuffersRD|RenderSceneDataRD|RenderDataRD|UniformSetCacheRD|FramebufferCacheRD)\b|\bRenderingServer\.(?:get|create_local)_rendering_device\b/;

// The code alone: no comments, and no strings (a path or a class's name in one is fine).
const code = (text) =>
  text
    .replace(/"""[\s\S]*?"""|&?"(?:\\.|[^"\\\n])*"|&?'(?:\\.|[^'\\\n])*'|#[^\n]*/g, (m) => (m[0] === "#" ? "" : '""'));

test("no script the browser game loads names a class its engine doesn't have", () => {
  const scripts = readdirSync(join(ROOT, "scripts"), { recursive: true })
    .filter((f) => f.endsWith(".gd") && !f.startsWith("test"))
    .map((f) => {
      const text = readFileSync(join(ROOT, "scripts", f), "utf8");
      return { file: relative(ROOT, join(ROOT, "scripts", f)), text, code: code(text), name: /^class_name (\w+)/m.exec(text)?.[1] };
    });
  // the scripts kept off the browser build, and why each one is
  const desktop = new Map();
  for (const s of scripts) {
    const found = MISSING.exec(s.code);
    if (found) desktop.set(s, found[0]);
  }
  const reached = [];
  for (let grew = true; grew; ) {
    grew = false;
    for (const s of scripts) {
      if (desktop.has(s)) continue;
      const on = [...desktop.keys()].find((d) => (d.name && new RegExp(`\\b${d.name}\\b`).test(s.code)) || s.text.includes(`preload("res://${d.file.replaceAll("\\", "/")}")`));
      if (on) {
        desktop.set(s, on.name ?? on.file);
        grew = true;
      }
    }
  }
  for (const [s, why] of desktop) if (!/^scripts\/game\/rendering\/(cinematic_fx|ssgi_fx|contact_shadow_fx|compute_fx|grass_field|ground_cache)\.gd$/.test(s.file.replaceAll("\\", "/"))) reached.push(`${s.file} names ${why}`);
  assert.deepEqual(reached, [], "These scripts can't compile in a browser. Reach the class by path, through GpuPasses");
});
