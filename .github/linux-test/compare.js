// Runs a feature's check against the base version (_t/base, "before") and
// the PR (_t/pr, "after") on this machine as it is now, judges the PR's
// answer against the expected one, and saves both plus the PR's raw
// collector output (for fixtures) to out/<image>/<scenario>.json.
//
// Usage: node compare.js <feature> <image> <scenario> <expected> <summary.md>
// Exit code 1 when the PR's answer is wrong.
const path = require("path");
const fs = require("fs");
const assert = require("assert");

const WORK = process.env.DRS_WORK || "/work";
const tree = (name) => path.join(WORK, "_t", name);
require("@babel/register")({
  babelrc: false,
  configFile: false,
  presets: [["@babel/preset-env", { targets: { node: "current" } }]],
  only: [(file) => ["base", "pr"].some((name) => file.startsWith(tree(name) + path.sep))],
  cache: false,
});
process.env.STETHOSCOPE_ENV = "development";

const [feature, image, scenario, expectedArg, summary] = process.argv.slice(2);
const check = require(`./features/${feature}/check.js`);

// keep what the code logs, so a silent fallback shows up in the report
const logged = [];
const keep = (...args) => logged.push(args.map(String).join(" ").slice(0, 200));
global.log = { error: keep, warn: keep, info() {}, debug() {} };
console.error = keep;

const loader = (name) => (file) => require(path.join(tree(name), file));
const attempt = async (fn) => {
  try {
    return await fn();
  } catch (e) {
    return `CRASH: ${String(e.message).split("\n")[0].slice(0, 80)}`;
  }
};
const same = (a, b) => {
  try {
    assert.deepStrictEqual(a, b);
    return true;
  } catch (e) {
    return false;
  }
};
const cell = (value) => (value && typeof value === "object" ? Object.values(value).join(" / ") : String(value));

(async () => {
  const want = check.want(expectedArg);
  const before = await attempt(() => check.run(loader("base")));
  const after = await attempt(() => check.run(loader("pr")));
  const raw = check.raw ? await attempt(() => check.raw(loader("pr"))) : undefined;
  const ok = same(after, want);

  const outDir = path.join(WORK, "out", image);
  fs.mkdirSync(outDir, { recursive: true });
  const env = ["XDG_CURRENT_DESKTOP", "XDG_SESSION_DESKTOP", "DESKTOP_SESSION"].reduce(
    (o, k) => ({ ...o, [k]: process.env[k] }),
    {}
  );
  fs.writeFileSync(
    path.join(outDir, `${scenario}.json`),
    JSON.stringify({ image, scenario, env, expected: want, before, after, raw, logged }, null, 2)
  );

  const row = [image, scenario, cell(want), cell(before), cell(after), ok ? "ok" : "**WRONG**"];
  console.log(`  ${check.columns}`);
  console.log(`  expected : ${row[2]}`);
  console.log(`  before   : ${row[3]}`);
  console.log(`  after    : ${row[4]}`);
  if (logged.length) console.log(`  logged   : ${logged.join(" | ")}`);
  console.log(`  result   : ${row[5]}`);
  if (summary) fs.appendFileSync(summary, `| ${row.join(" | ")} |\n`);
  process.exit(ok ? 0 : 1);
})().catch((e) => {
  process.stdout.write(`harness error: ${e.stack}\n`);
  process.exit(2);
});
