// Proves the arena `p_course` rollout flag (docs/1v1/ENV-FLAGS.md).
// Run from the repo root:   node scripts/dev/test-arena-flag.mjs
/* global process, console */
// No network, no DB: the builders are pure and the pre-v120 argument names are
// read from docs/1v1/_live-inventory.json. ASCII-only on purpose.

import { readFileSync } from "node:fs";
import path from "node:path";
import { pathToFileURL } from "node:url";

const root = process.cwd();
const INVENTORY = "docs/1v1/_live-inventory.json";
const BUILDERS = "src/lib/arenaRpcArgs.js";

const mod = await import(pathToFileURL(path.join(root, BUILDERS)).href);
const {
  arenaCourseFlagOn,
  buildCreateMatchArgs,
  buildEnqueueArgs,
  buildInviteArgs,
  buildInviteRespondArgs,
} = mod;

let pass = 0;
const failures = [];
const check = (name, cond) => {
  if (cond) { pass += 1; } else { failures.push(name); }
};
const keys = (obj) => Object.keys(obj).sort();
const same = (a, b) => JSON.stringify(keys(a)) === JSON.stringify([...b].sort());
const has = (obj, key) => Object.prototype.hasOwnProperty.call(obj, key);

const inventory = JSON.parse(readFileSync(path.join(root, INVENTORY), "utf8"));
const fns = Array.isArray(inventory.functions) ? inventory.functions : [];
const argNames = (fn) => {
  const row = fns.find((f) => f && f.name === fn);
  if (!row || typeof row.args !== "string") return null;
  return row.args.split(",").map((part) => part.trim().split(/\s+/)[0]).filter(Boolean);
};

// --- pre-v120 signature sanity (the baseline we must stay compatible with) ---
const oldCreate = argNames("arena_create_match");
const oldEnqueue = argNames("arena_enqueue");
const oldInvite = argNames("arena_invite");
const oldRespond = argNames("arena_invite_respond");

check("inventory: arena_create_match has 5 old args", oldCreate && oldCreate.length === 5);
check("inventory: arena_enqueue has 3 old args", oldEnqueue && oldEnqueue.length === 3);
check("inventory: arena_invite has 2 old args", oldInvite && oldInvite.length === 2);
check("inventory: arena_invite_respond has 2 old args", oldRespond && oldRespond.length === 2);
check("inventory: no old args already carry p_course", [oldCreate, oldEnqueue, oldInvite, oldRespond].every((a) => !a || !a.includes("p_course")));

// --- flag parser ---
check("flag: unset is off", arenaCourseFlagOn({}) === false);
check("flag: undefined env is off", arenaCourseFlagOn(undefined) === false);
check('flag: "0" is off', arenaCourseFlagOn({ VITE_ARENA_COURSE_RPC: "0" }) === false);
check('flag: "true" is off', arenaCourseFlagOn({ VITE_ARENA_COURSE_RPC: "true" }) === false);
check('flag: "1" is on', arenaCourseFlagOn({ VITE_ARENA_COURSE_RPC: "1" }) === true);

const sample = { stake: 2, opponentId: "00000000-0000-0000-0000-000000000001", bot: "house", practice: false };
const course = "Pharmacology";

// --- create_match ---
const createOff = buildCreateMatchArgs(sample, course, false);
const createOn = buildCreateMatchArgs(sample, course, true);
check("create off: exactly the old arg set", same(createOff, oldCreate));
check("create off: no p_course key", !has(createOff, "p_course"));
check("create on: adds p_course", has(createOn, "p_course") && createOn.p_course === course);
check("create on: old args still present", oldCreate.every((k) => has(createOn, k)));
check("create on: only one extra key", keys(createOn).length === oldCreate.length + 1);

// --- enqueue ---
const enqueueOff = buildEnqueueArgs({ stake: 2 }, course, false);
const enqueueOn = buildEnqueueArgs({ stake: 2 }, course, true);
check("enqueue off: exactly the old arg set", same(enqueueOff, oldEnqueue));
check("enqueue off: no p_course key", !has(enqueueOff, "p_course"));
check("enqueue on: adds p_course", has(enqueueOn, "p_course") && enqueueOn.p_course === course);
check("enqueue on: old args still present", oldEnqueue.every((k) => has(enqueueOn, k)));
check("enqueue on: only one extra key", keys(enqueueOn).length === oldEnqueue.length + 1);

// --- invite ---
const inviteOff = buildInviteArgs({ userId: sample.opponentId, stake: 2 }, course, false);
const inviteOn = buildInviteArgs({ userId: sample.opponentId, stake: 2 }, course, true);
check("invite off: exactly the old arg set", same(inviteOff, oldInvite));
check("invite off: no p_course key", !has(inviteOff, "p_course"));
check("invite on: adds p_course", has(inviteOn, "p_course") && inviteOn.p_course === course);
check("invite on: old args still present", oldInvite.every((k) => has(inviteOn, k)));
check("invite on: only one extra key", keys(inviteOn).length === oldInvite.length + 1);

// --- respond/accept: never a course, for any flag value ---
const respond = buildInviteRespondArgs({ inviteId: 7, accept: true });
check("respond: exactly the old arg set", same(respond, oldRespond));
check("respond: never carries p_course", !has(respond, "p_course"));

const total = pass + failures.length;
if (failures.length) {
  console.error(`${pass} passed, ${failures.length} failed, ${total} total`);
  for (const f of failures) console.error(`  FAIL: ${f}`);
  process.exit(1);
}
console.log(`${pass} passed, 0 failed, ${total} total`);
