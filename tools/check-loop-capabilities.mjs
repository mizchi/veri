import { existsSync, mkdtempSync, writeFileSync, readFileSync, readdirSync, rmSync, mkdirSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { spawnSync } from "node:child_process";
import { configureWhy3 } from "./why3-config.mjs";

// Loop termination measures and per-type gaps under the default prelude.
// Each probe records the current compiler behaviour. A change in either
// direction fails this check, so a fixed limitation (or a new regression)
// is noticed and the expectation and docs can be updated together.
//
// accepted     moon prove proves every goal
// unproved     moon check passes; the solvers run without failure and leave
//              the named goal unproved with the expected explanation
//              ("VC for probe" for the whole loop, "postcondition" for ensures)
// unsupported  moon check or moon prove rejects the source with the diagnostic
const config = configureWhy3();
const probes = [
  // Termination measures for functional loops (issue #7, A3).
  {name: "loop-measure-linear", status: "accepted",
    claim: "a loop guarded by i < n gets an inferred measure"},
  {name: "loop-measure-conjunction", status: "unproved", goal: "probe'vc", explanation: "VC for probe",
    claim: "a guard with && (i < 1000 && x > 1) gets no measure"},
  {name: "loop-measure-nonlinear", status: "unproved", goal: "probe'vc", explanation: "VC for probe",
    claim: "a nonlinear guard (i * i < m) gets no measure"},
  {name: "loop-measure-le", status: "unproved", goal: "probe'vc", explanation: "VC for probe",
    claim: "a guard written j <= n gets no measure"},
  {name: "loop-measure-break", status: "accepted",
    claim: "break does not block the measure of a linear guard"},
  {name: "loop-measure-continue-exit", status: "accepted",
    claim: "workaround: keep i < n and leave early with continue n"},
  {name: "loop-measure-clause", status: "unsupported", phase: "check",
    diagnostic: "Invalid field 'proof_decrease' in where clause",
    claim: "loops have no syntax for an explicit measure"},
  {name: "decrease-sub", status: "unsupported", phase: "prove",
    diagnostic: "`sub` is not a logic function",
    claim: "proof_decrease rejects hi - lo written directly"},
  {name: "decrease-span", status: "accepted",
    claim: "workaround: proof_decrease through a .mbtp logic function"},
  // Gaps that depend on the integer type or the loop shape (issue #7, A4).
  {name: "type-int-counter", status: "accepted",
    claim: "an Int counter loop gets a measure"},
  {name: "type-int64-counter", status: "unproved", goal: "probe'vc", explanation: "VC for probe",
    claim: "the same counter loop over Int64 does not"},
  {name: "type-int64-div", status: "accepted",
    claim: "Int64 x / 2 <= x for x >= 0"},
  {name: "type-uint64-div", status: "unproved", goal: "probe'vc", explanation: "postcondition",
    claim: "UInt64 x / 2 <= x"},
  {name: "type-array-write-lt", status: "accepted",
    claim: "workaround: an array-writing loop guarded by j < n + 1"},
  {name: "type-array-write-le", status: "unproved", goal: "probe'vc", explanation: "VC for probe",
    claim: "the same loop guarded by j <= n (see loop-measure-le)"},
  {name: "type-nested-array-write", status: "accepted",
    claim: "an inner array-writing loop inside an outer loop keeps the length"},
  {name: "type-break-value", status: "unproved", goal: "probe'vc", explanation: "postcondition",
    claim: "the value of break i is not known after the loop"},
];

const fixtures = new URL("../checks/capabilities/", import.meta.url);
const expected = new Set(probes.map(probe => probe.name));
for (const file of readdirSync(fixtures)) {
  const match = /^((?:loop|decrease|type)-[a-z0-9-]+)\.mbtp?\.txt$/.exec(file);
  if (match && !expected.has(match[1])) throw new Error(`Fixture without a probe: ${file}`);
}

const run = (command, args, cwd) => {
  const result = spawnSync(command, args, {cwd, encoding: "utf8", timeout: 300_000});
  if (result.error) throw result.error;
  return {status: result.status, diagnostics: result.stdout + result.stderr};
};

const findReport = directory => {
  const pending = [join(directory, "_build")];
  while (pending.length) {
    const current = pending.pop();
    if (!existsSync(current)) continue;
    for (const entry of readdirSync(current, {withFileTypes: true})) {
      const path = join(current, entry.name);
      if (entry.isDirectory()) pending.push(path);
      else if (entry.name.endsWith(".proof.json")) return JSON.parse(readFileSync(path, "utf8"));
    }
  }
  return undefined;
};

const report = [];
let unexpected = 0;
for (const probe of probes) {
  const directory = mkdtempSync(join(tmpdir(), "veri-loop-capability-"));
  try {
    const source = readFileSync(new URL(`${probe.name}.mbt.txt`, fixtures), "utf8");
    const logicUrl = new URL(`${probe.name}.mbtp.txt`, fixtures);
    writeFileSync(join(directory, "moon.mod"), 'name = "mizchi/loop-capability"\n');
    writeFileSync(join(directory, "moon.pkg"), "proof_enabled = true\n");
    writeFileSync(join(directory, "probe.mbt"), source);
    if (existsSync(logicUrl)) writeFileSync(join(directory, "probe.mbtp"), readFileSync(logicUrl, "utf8"));

    let observed;
    let detail = "";
    const checked = run("moon", ["check", "--deny-warn"], directory);
    if (checked.status !== 0) {
      observed = probe.phase === "check" && checked.diagnostics.includes(probe.diagnostic) ? "unsupported" : "check-error";
      detail = checked.diagnostics;
    } else {
      const proved = run("moon", ["prove", "--why3-config", config], directory);
      const result = findReport(directory);
      detail = proved.diagnostics;
      if (proved.status === 0 && result?.result === "success" && result.summary.valid >= 1) {
        observed = "accepted";
      } else if (result && result.result !== "success") {
        // A solver crash or internal failure is not evidence of a gap.
        const failed = result.summary.failure > 0 ? "solver-failure" : undefined;
        const matched = result.failures.some(failure =>
          failure.goal === probe.goal && failure.explanation === probe.explanation);
        observed = failed ?? (matched ? "unproved" : "unproved-other");
        detail = result.failures.map(failure => `${failure.goal} (${failure.explanation}: ${failure.result})`).join(", ") +
          "\n" + proved.diagnostics;
      } else if (probe.phase === "prove" && proved.diagnostics.includes(probe.diagnostic)) {
        observed = "unsupported";
      } else {
        observed = "prove-error";
      }
    }
    const ok = observed === probe.status;
    if (!ok) unexpected += 1;
    report.push({name: probe.name, claim: probe.claim, source, expected: probe.status, observed, diagnostics: detail});
    console.log(`${probe.name}: ${observed}${ok ? "" : ` (expected ${probe.status})`} - ${probe.claim}`);
    if (!ok) console.log(detail.trim().split("\n").slice(0, 20).join("\n"));
  } finally {
    rmSync(directory, {recursive: true, force: true});
  }
}

const version = spawnSync("moon", ["version", "--all"], {encoding: "utf8"});
if (version.error) throw version.error;
if (version.status !== 0) throw new Error("Cannot record MoonBit version");
const output = new URL("../_build/", import.meta.url);
mkdirSync(output, {recursive: true});
writeFileSync(new URL("loop-capabilities.json", output), JSON.stringify({toolchain: version.stdout.trim(), probes: report}, null, 2) + "\n");
if (unexpected > 0) {
  throw new Error(`${unexpected} loop/type probe(s) changed behaviour; update the expectation and docs/verification.md`);
}
