// Runs the real Windows screen-lock resolvers from the base branch ("before",
// _t/dev) and from the PR ("after", _t/pr) against this PC's current
// settings, checks the PR's answer against the expected one, and saves the
// PR's raw collector output for fixtures.
//
// Usage: node compare.js <scenario> <expected> [policy limit in seconds]
//   expected: seconds, -1 for "never locks", or
//             sleep:<s>  <s> if the PC can sleep at all, else -1
//             s0:<s>     <s> if the PC has Modern Standby, else -1
// Exit code 1 when the PR's answer is wrong.
const path = require("path");
const fs = require("fs");

const root = process.cwd();
const tree = (name) => path.join(root, "_t", name);
require("@babel/register")({
  babelrc: false,
  configFile: false,
  presets: [["@babel/preset-env", { targets: { node: "current" } }]],
  only: [(file) => ["dev", "pr"].some((name) => file.startsWith(tree(name) + path.sep))],
  cache: false,
});
process.env.STETHOSCOPE_ENV = "development";

const [scenario, expectedArg, limitArg = "900"] = process.argv.slice(2);
const limit = Number(limitArg);
const outDir = path.join(root, "out");
fs.mkdirSync(outDir, { recursive: true });

// the old code logs through a global logger; keep what both versions log so a
// silent fallback (e.g. the PowerShell batch failing) shows up in the report
const logged = [];
const keep = (...args) => logged.push(args.map(String).join(" ").slice(0, 200));
global.log = { error: keep, warn: keep, info() {}, debug() {} };
console.error = keep;

const call = async (fn) => {
  try {
    return await fn();
  } catch (e) {
    return `CRASH: ${String(e.message).split("\n")[0].slice(0, 60)}`;
  }
};

const resolvers = async (name) => {
  const dir = path.join(tree(name), "src/resolvers/platform");
  const WindowsDevice = require(path.join(dir, "WindowsDevice.js")).default;
  const WindowsSecurity = require(path.join(dir, "WindowsSecurity.js")).default;
  const context = {}; // one scan shares one context, as in the agent
  return {
    delay: await call(() => WindowsDevice.screenLockDelay(null, {}, context)),
    lock: await call(() => WindowsSecurity.screenLock(null, {}, context)),
    idle: await call(() => WindowsSecurity.screenIdle(null, { screenIdle: `<=${limit}` }, context)),
  };
};

// `powercfg /a` (English on the runner): the first block lists the states
// the PC has, unless it has none
const sleepSupport = (output) => {
  const first = String(output || "").split(/\r?\n(?=\S)/)[0] || "";
  const has = !/not available/i.test(first.split(/\r?\n/)[0]);
  return { any: has && /\bS[0-3]\b/.test(first), s0: has && /\bS0\b/.test(first) };
};

const expectedSeconds = (arg, support) => {
  const [kind, value] = String(arg).split(":");
  if (kind === "sleep") return support.any ? Number(value) : -1;
  if (kind === "s0") return support.s0 ? Number(value) : -1;
  return Number(kind);
};

const cell = ({ delay, lock, idle }) => `${delay} / ${lock} / ${idle}`;

(async () => {
  const pr = path.join(tree("pr"), "src/lib");
  const kmd = require(path.join(pr, "kmd.js")).default;
  const { windowsScreenLock } = require(path.join(pr, "screenLock/windows.js"));
  const rawContext = {};
  const screensaver = await kmd("screensaver", rawContext);
  const collected = await kmd("screen-lock", rawContext);
  const parts = windowsScreenLock(screensaver, collected);
  const support = sleepSupport(collected && collected.lock && collected.lock.sleepStates);

  const before = await resolvers("dev");
  const after = await resolvers("pr");
  const expected = expectedSeconds(expectedArg, support);
  const want = { delay: expected, lock: expected > 0, idle: expected > 0 && expected <= limit };
  const ok = after.delay === want.delay && after.lock === want.lock && after.idle === want.idle;

  fs.writeFileSync(
    path.join(outDir, `${scenario}.json`),
    JSON.stringify({ scenario, expected: want, before, after, parts, support, screensaver, collected, logged }, null, 2)
  );

  const fellBack = logged.some((line) => /win32Batch/.test(line));
  const row = [
    scenario,
    cell(want),
    cell(before),
    cell(after),
    `${parts.inactivitySeconds} / ${parts.screenSaverSeconds} / ${parts.powerSeconds}`,
    (ok ? "ok" : "**WRONG**") + (fellBack ? " (PowerShell batch failed, .sh fallback)" : ""),
  ];
  console.log(`delay / lock / idle<=${limit}s`);
  console.log(`  expected : ${row[1]}`);
  console.log(`  before   : ${row[2]}`);
  console.log(`  after    : ${row[3]}`);
  console.log(`  parts    : inactivity / screen saver / power = ${row[4]}`);
  console.log(`  sleep    : any=${support.any} s0=${support.s0}`);
  if (logged.length) console.log(`  logged   : ${logged.join(" | ")}`);
  console.log(`  result   : ${row[5]}`);
  if (process.env.GITHUB_STEP_SUMMARY) {
    fs.appendFileSync(process.env.GITHUB_STEP_SUMMARY, `| ${row.join(" | ")} |\n`);
  }
  process.exit(ok ? 0 : 1);
})().catch((e) => {
  process.stdout.write(`harness error: ${e.stack}\n`);
  process.exit(2);
});
