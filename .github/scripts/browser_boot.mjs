// Opens the built website's game in a real browser (Chrome, drawing in
// software) and waits for the model stage to show a tank. A script that can't
// compile there stops it: the browser's engine lacks some of the desktop's
// classes, and no other check runs the game where they're missing.
//
//   WEB_ORIGIN=http://localhost:8080 CHROME=google-chrome node .github/scripts/browser_boot.mjs
import { spawn } from "node:child_process";
import { mkdtempSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

const origin = process.env.WEB_ORIGIN || "http://localhost:8080";
const KEY = "slammer";
const LIMIT_S = 240;
const chrome = spawn(
  process.env.CHROME || "google-chrome",
  [
    "--headless=new",
    "--no-sandbox",
    "--use-angle=swiftshader",
    "--enable-unsafe-swiftshader",
    "--ignore-gpu-blocklist",
    "--remote-debugging-port=0",
    `--user-data-dir=${mkdtempSync(join(tmpdir(), "frontline-boot-"))}`,
    "about:blank",
  ],
  { stdio: ["ignore", "ignore", "pipe"] },
);
function finish(problem) {
  chrome.kill();
  console.log(problem ? `The browser game doesn't start: ${problem}` : "The browser game starts, and its model stage shows a tank.");
  process.exit(problem ? 1 : 0);
}
chrome.on("error", (e) => finish(e.message));
setTimeout(() => finish(`nothing on the model stage after ${LIMIT_S} s`), LIMIT_S * 1000);

const port = await new Promise((found) => {
  let said = "";
  chrome.stderr.on("data", (d) => {
    said += d;
    const at = /DevTools listening on ws:\/\/[^:]+:(\d+)\//.exec(said);
    if (at) found(at[1]);
  });
});
const page = (await (await fetch(`http://127.0.0.1:${port}/json/list`)).json()).find((t) => t.type === "page");
const socket = new WebSocket(page.webSocketDebuggerUrl);
await new Promise((open) => socket.addEventListener("open", open));
// Each command waits for Chrome's answer. Sent together, the page could open
// before the script below was in place, and the check then waited for nothing.
let id = 0;
const answers = new Map();
const send = (method, params = {}) =>
  new Promise((done) => {
    answers.set(++id, done);
    socket.send(JSON.stringify({ id, method, params }));
  });

const errors = [];
socket.addEventListener("message", ({ data }) => {
  const { id: answered, error, method, params } = JSON.parse(data);
  if (error) finish(`Chrome refused a command: ${error.message}`);
  answers.get(answered)?.();
  if (method === "Runtime.exceptionThrown") errors.push(params.exceptionDetails.exception?.description ?? params.exceptionDetails.text);
  if (method !== "Runtime.consoleAPICalled") return;
  const text = params.args.map((a) => a.value ?? a.description ?? "").join(" ");
  if (!/GL Driver Message|AudioContext/.test(text)) console.log(text);
  if (/SCRIPT ERROR|SHADER ERROR|Parse Error|Can't open GDExtension/.test(text)) errors.push(text);
  // a script that doesn't compile brings down a string of others: give them a moment to be said
  if (errors.length === 1) setTimeout(() => finish(`${errors.length} errors, the first: ${errors[0]}`), 3000);
  if (text === `stage frontline-model-ready ${KEY}` && !errors.length) finish("");
});
await send("Runtime.enable");
await send("Page.enable");
// The website frames the stage and picks the model once it's loaded; on its
// own the page is its own parent, so this does the same from inside it.
await send("Page.addScriptToEvaluateOnNewDocument", {
  source: `addEventListener("message", ({ data }) => {
    if (!data?.type?.startsWith("frontline-model-")) return;
    console.log("stage " + data.type + " " + (data.key ?? ""));
    if (data.type === "frontline-model-loaded") postMessage({ type: "frontline-model", action: "select", key: "${KEY}" }, location.origin);
  });`,
});
await send("Page.navigate", { url: `${origin}/game/index.html?manual=${KEY}&packs=vfx` });
