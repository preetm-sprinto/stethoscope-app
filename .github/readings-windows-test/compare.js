const fs = require("fs");
const { isDeepStrictEqual: eq } = require("util");
const read = (f) => { const b = fs.readFileSync(f); return (b[0] === 0xff ? b.toString("utf16le") : b.toString("utf8")).replace(/^﻿/, ""); };
const json = (f) => { try { return JSON.parse(read(f)); } catch (e) { return { outcome: `no output: ${e.message}` }; } };
const truth = json("out/truth.json");
const lines = [], rows = [];
let failed = 0;
const check = (name, ok, detail) => { if (!ok) failed++; rows.push(`| ${ok ? "pass" : "**FAIL**"} | ${name} | ${ok ? "" : JSON.stringify(detail)} |`); };
const all = {};
for (const who of ["admin", "standard"]) for (const s of ["as-is", "inactivity-600", "constrained"]) {
  const p = `out/${who}/${s}`, r = {};
  for (const t of ["v408", "base", "pr", "pr-sh"]) r[t] = json(`${p}.${t}.json`);
  all[`${who}/${s}`] = r;
  const groups = read(`${p}.who.txt`), lang = read(`${p}.lang.txt`).trim(), n = `${who} / ${s}: `;
  const d = (t) => r[t].device || {};
  lines.push(`\n### ${who} / ${s} (${lang})`, groups.split(/\r?\n/).slice(0, 3).join(", "));
  for (const t of Object.keys(r)) lines.push(`- ${t}: ${r[t].outcome} | ${JSON.stringify(r[t].validate)} | lock ${d(t).screenLockDelay} | serial ${d(t).hardwareSerial} | model ${d(t).hardwareModel} | unreadable ${JSON.stringify(r[t].unreadable)} | errors ${JSON.stringify(r[t].errors)}`);
  lines.push("", "```json", JSON.stringify(d("pr").readings), "```");
  lines.push("", "```", read(`${p}.av.txt`).trim().slice(0, 600), "```");
  const isAdmin = /S-1-5-32-544/.test(groups);
  check(n + "account type", isAdmin === (who === "admin"), groups);
  check(n + "language mode", (lang === "ConstrainedLanguage") === (s === "constrained"), lang);
  check(n + "every version scans", Object.values(r).every((x) => x.outcome === "reported"), Object.values(r).map((x) => x.outcome));
  const ids = Object.keys(r).map((t) => d(t).deviceId);
  check(n + "same device ID in every version", Boolean(ids[0]) && ids.every((i) => i === ids[0]), ids);
  check(n + "#119 sends the PC's serial", d("pr").hardwareSerial === (truth.serial.trim() || null), [d("pr").hardwareSerial, truth.serial]);
  check(n + "4.0.8 serial is the product ID, last in the device ID", d("v408").hardwareSerial === truth.productId && String(d("v408").deviceId).split("|").pop() === truth.productId, [d("v408").hardwareSerial, truth.productId]);
  check(n + "#119 does not change verdicts", eq(r.pr.validate, r.base.validate) && eq(d("pr").security, d("base").security) && d("pr").screenLockDelay === d("base").screenLockDelay, [r.base.validate, r.pr.validate]);
  check(n + "same report from the fallback scripts", eq(r.pr.device, r["pr-sh"].device) && eq(r.pr.validate, r["pr-sh"].validate), [r.pr.device, r["pr-sh"].device]);
  const rd = d("pr").readings || {};
  check(n + "all four readings present", ["screenLock", "diskEncryption", "antivirus", "osVersion"].every((k) => rd[k] && typeof rd[k].ok === "boolean"), rd);
  if (s !== "as-is") check(n + "screen lock reads the inactivity limit", rd.screenLock && rd.screenLock.ok && rd.screenLock.value === 600 && rd.screenLock.source === "inactivity_limit", rd.screenLock);
}
for (const s of ["as-is", "inactivity-600", "constrained"]) {
  const a = all[`admin/${s}`].pr.device || {}, b = all[`standard/${s}`].pr.device || {};
  check(`${s}: standard user gets the same device ID and serial as admin`, Boolean(a.deviceId) && a.deviceId === b.deviceId && a.hardwareSerial === b.hardwareSerial, [a.deviceId, b.deviceId]);
  check(`${s}: standard user gets the same readings as admin`, eq(a.readings, b.readings), [a.readings, b.readings]);
}
const out = [`Windows says: ${JSON.stringify(truth)}`, "", `**${failed} failed of ${rows.length}**`, "", "| | check | detail |", "|---|---|---|", ...rows, ...lines].join("\n");
fs.appendFileSync(process.env.GITHUB_STEP_SUMMARY || "out/summary.md", out); fs.writeFileSync("out/summary.md", out); console.log(out);
process.exit(failed ? 1 : 0);
