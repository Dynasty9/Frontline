// Static typing doesn't slip. Godot's own checker (the editor's language
// server) reads every script and reports each declaration with no type: a
// variable, a parameter, a function's return, a `for` loop's variable. The
// counts may only fall: tests/typing-baseline.json holds each script's, and a
// script with more than its count fails here, naming the lines.
//
// When a change types some of them, lower the baseline to match:
//   TYPING_WRITE=1 GODOT=... node --test typing.test.mjs
// A new script starts at zero, so it has to be typed throughout.
//
// The warning is switched on in project.godot (debug/gdscript/warnings/
// untyped_declaration), so the editor shows the same lines as you write.

import { test } from "node:test";
import assert from "node:assert/strict";
import { spawn } from "node:child_process";
import fs from "node:fs";
import net from "node:net";
import path from "node:path";
import { pathToFileURL } from "node:url";
import { ROOT } from "./lib/game.mjs";

const BASELINE = path.join(import.meta.dirname, "typing-baseline.json");
const CODE = "UNTYPED_DECLARATION";

function scripts(dir) {
  const out = [];
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) out.push(...scripts(full));
    else if (entry.name.endsWith(".gd")) out.push(full);
  }
  return out;
}

const freePort = () =>
  new Promise((resolve, reject) => {
    const srv = net.createServer();
    srv.on("error", reject);
    srv.listen(0, "127.0.0.1", () => {
      const { port } = srv.address();
      srv.close(() => resolve(port));
    });
  });

async function connect(port, editor) {
  for (let i = 0; i < 240; i++) {
    if (editor.exitCode !== null) throw new Error(`the editor quit (${editor.exitCode}) before its language server opened`);
    try {
      return await new Promise((resolve, reject) => {
        const socket = net.connect(port, "127.0.0.1", () => resolve(socket));
        socket.on("error", reject);
      });
    } catch {
      await new Promise((resolve) => setTimeout(resolve, 500));
    }
  }
  throw new Error("the editor's language server never opened");
}

/** A minimal LSP client: requests, notifications and a wait for a message. */
function client(socket) {
  let buffer = Buffer.alloc(0);
  const waiting = [];
  const queue = [];
  socket.on("data", (data) => {
    buffer = Buffer.concat([buffer, data]);
    for (;;) {
      const head = buffer.indexOf("\r\n\r\n");
      if (head < 0) return;
      const length = Number(/Content-Length: *(\d+)/i.exec(buffer.subarray(0, head).toString())[1]);
      if (buffer.length < head + 4 + length) return;
      const message = JSON.parse(buffer.subarray(head + 4, head + 4 + length).toString());
      buffer = buffer.subarray(head + 4 + length);
      const i = waiting.findIndex((w) => w.match(message));
      if (i >= 0) waiting.splice(i, 1)[0].resolve(message);
      else queue.push(message);
    }
  });
  const send = (message) => {
    const body = Buffer.from(JSON.stringify({ jsonrpc: "2.0", ...message }));
    socket.write(`Content-Length: ${body.length}\r\n\r\n`);
    socket.write(body);
  };
  const wait = (match, ms = 120000) => {
    const i = queue.findIndex(match);
    if (i >= 0) return Promise.resolve(queue.splice(i, 1)[0]);
    return new Promise((resolve, reject) => {
      const timer = setTimeout(() => reject(new Error("the language server didn't answer")), ms);
      waiting.push({ match, resolve: (m) => (clearTimeout(timer), resolve(m)) });
    });
  };
  return { send, wait };
}

test("no script has more untyped declarations than its baseline", { timeout: 15 * 60 * 1000 }, async () => {
  const port = await freePort();
  const editor = spawn(process.env.GODOT ?? "godot", ["--headless", "--editor", "--path", ROOT, "--lsp-port", String(port)], {
    stdio: "ignore",
  });
  try {
    const lsp = client(await connect(port, editor));
    lsp.send({ id: 1, method: "initialize", params: { processId: null, rootUri: pathToFileURL(ROOT).href, capabilities: {} } });
    await lsp.wait((m) => m.id === 1);
    lsp.send({ method: "initialized", params: {} });

    const found = {};
    const lines = {};
    for (const file of scripts(path.join(ROOT, "scripts")).sort()) {
      const rel = path.relative(ROOT, file).split(path.sep).join("/");
      const uri = pathToFileURL(file).href;
      const text = fs.readFileSync(file, "utf8");
      lsp.send({ method: "textDocument/didOpen", params: { textDocument: { uri, languageId: "gdscript", version: 1, text } } });
      const { params } = await lsp.wait((m) => m.method === "textDocument/publishDiagnostics" && m.params.uri === uri);
      lsp.send({ method: "textDocument/didClose", params: { textDocument: { uri } } });
      const untyped = params.diagnostics.filter((d) => d.message.includes(`(${CODE})`));
      if (untyped.length) found[rel] = untyped.length;
      lines[rel] = untyped.map((d) => `${rel}:${d.range.start.line + 1}: ${d.message}`);
    }

    if (process.env.TYPING_WRITE) {
      fs.writeFileSync(BASELINE, JSON.stringify(found, null, 2) + "\n");
      return;
    }
    const baseline = JSON.parse(fs.readFileSync(BASELINE, "utf8"));
    const worse = Object.keys(found).filter((rel) => found[rel] > (baseline[rel] ?? 0));
    const better = Object.keys(baseline).filter((rel) => (found[rel] ?? 0) < baseline[rel]);
    assert.ok(Object.keys(found).length > 0 || Object.keys(baseline).length === 0 || better.length > 0, "the checker found nothing to compare");
    assert.deepEqual(
      worse.map((rel) => `${rel}: ${found[rel]} untyped (baseline ${baseline[rel] ?? 0})\n  ${lines[rel].join("\n  ")}`),
      [],
      "scripts gained untyped declarations: give them types",
    );
    if (better.length)
      console.log(
        `${better.length} scripts have fewer untyped declarations than the baseline; lower it with TYPING_WRITE=1: ${better.join(", ")}`,
      );
  } finally {
    editor.kill();
  }
});
