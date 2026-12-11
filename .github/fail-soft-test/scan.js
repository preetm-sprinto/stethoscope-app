// Runs one full Dr. Sprinto scan (the app's own query, schema, resolvers and
// .sh readers) from one source tree against this machine's real commands,
// and prints what the agent would do with it as one JSON line.
//
// Usage: node scan.js <tree dir>   (run from the tree dir; one tree per process,
// because kmd-script's command table is shared module state)
const path = require("path");
const fs = require("fs");

const tree = path.resolve(process.argv[2] || ".");
process.chdir(tree);
require("@babel/register")({
  babelrc: false,
  configFile: false,
  presets: [["@babel/preset-env", { targets: { node: "current" } }]],
  only: [(file) => file.startsWith(path.join(tree, "src") + path.sep)],
  cache: false,
});
process.env.STETHOSCOPE_ENV = "development";

const logged = [];
const keep = (...args) => logged.push(args.map((a) => String(a && a.message ? a.message : a)).join(" ").split("\n")[0].slice(0, 160));
global.log = { error: keep, warn: keep, info() {}, debug() {} };
console.error = keep;
console.log = keep;
console.warn = keep;

const POLICY = {
  osVersion: {
    platforms: [
      { name: "darwin", ok: ">=13.1" },
      { name: "win32", ok: ">=10.0.17763" },
      { name: "ubuntu", ok: ">=22.4.0" },
      { name: "debian", ok: ">=12" },
      { name: "fedora", ok: ">=39" },
      { name: "arch", ok: ">=0" },
      { name: "manjaro", ok: ">=22.0.0" },
      { name: "linuxmint", ok: ">=21" },
    ],
  },
  diskEncryption: "ALWAYS",
  screenLock: "IF_SUPPORTED",
  screenIdle: "<=900",
  stethoscopeVersion: ">=2.3.0",
  antivirus: {
    providers: [
      { name: "clamd", assertion: "SUGGESTED", platform: { linux: ">=16.04" } },
      { name: "Windows Defender", assertion: "SUGGESTED", platform: { win32: ">=10" } },
      { name: "XProtect", assertion: "SUGGESTED", platform: { darwin: ">=10" } },
    ],
  },
};

(async () => {
  const { makeExecutableSchema } = require("@graphql-tools/schema");
  const { graphql } = require("graphql");
  const src = (p) => path.join(tree, "src", p);
  const Resolvers = require(src("resolvers/index.js")).default;
  const kmd = require(src("lib/kmd.js")).default;
  // the app's query: from scanQueries.js in the PR, inline in Stethoscope.js before
  let query;
  if (fs.existsSync(src("lib/scanQueries.js"))) {
    query = require(src("lib/scanQueries.js")).VALIDATE_QUERY;
  } else {
    const text = fs.readFileSync(src("lib/Stethoscope.js"), "utf8");
    query = text.match(/const query = `(query ValidateDevice[\s\S]*?)`/)[1];
  }
  const readings = fs.existsSync(src("lib/readings.js")) ? require(src("lib/readings.js")) : null;

  const schema = makeExecutableSchema({ resolvers: Resolvers, typeDefs: fs.readFileSync(path.join(tree, "schema.graphql"), "utf8") });
  const context = {};
  // as server.js does before the scan
  kmd("os", context).then((device) => {
    if (readings && device && typeof device === "object" && !device.system) device.system = {};
  }).catch(() => {});

  const result = await graphql({ schema, source: query, rootValue: null, contextValue: context, variableValues: { policy: POLICY } });
  const { data = {}, errors } = result;
  const unreadable = readings ? readings.collectUnreadable(context, errors) : undefined;
  const validate = data && data.policy && data.policy.validate;
  const device = data && data.device;

  // what the app does with it
  let outcome;
  if (!readings) {
    // before: any error rejected the scan in Stethoscope.js and the app showed "Scan failed"
    outcome = errors ? "SCAN FAILED, nothing reported" : "reported";
  } else {
    const partial = Boolean(validate || device);
    if (errors && !partial) outcome = "SCAN FAILED, nothing reported";
    else if (!device || device.deviceId === null) outcome = "scanned, NOT reported (no device ID)";
    else outcome = "reported";
  }

  // raw reader output, for the scripts named in DEBUG_KMD (comma-separated)
  const raw = {};
  for (const name of (process.env.DEBUG_KMD || "").split(",").filter(Boolean)) {
    try { raw[name] = await kmd(name, context); } catch (e) { raw[name] = `THREW ${e.message}`; }
  }
  const pick = (o, keys) => keys.reduce((acc, k) => ({ ...acc, [k]: o ? o[k] : undefined }), {});
  process.stdout.write(JSON.stringify({
    outcome,
    errors: errors ? errors.map((e) => `${(e.path || []).join(".")}: ${String(e.message).slice(0, 80)}`) : [],
    validate: pick(validate, ["status", "osVersion", "diskEncryption", "screenLock", "screenIdle", "antivirus"]),
    device: pick(device, ["deviceId", "deviceName", "distroName", "osVersion", "screenLockDelay"]),
    unreadable,
    raw,
    log: logged.filter((l) => /reader:|unreadable|TypeError|Cannot/.test(l)).slice(0, 12),
  }) + "\n");
  process.exit(0);
})().catch((e) => {
  process.stdout.write(JSON.stringify({ outcome: `RUNNER CRASH: ${e.message}` }) + "\n");
  process.exit(0);
});
