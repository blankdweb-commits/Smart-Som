// Offline tests for scripts/dev/runner-parse.mjs. No network.
// Run: node scripts/dev/test-runner-parse.mjs
/* global process, console */
import { parseCounts } from './runner-parse.mjs';

let failures = 0;
function check(name, actual, expected) {
  const ok = JSON.stringify(actual) === JSON.stringify(expected);
  console.log((ok ? 'PASS ' : 'FAIL ') + name + (ok ? '' : ' :: got ' + JSON.stringify(actual) + ' want ' + JSON.stringify(expected)));
  if (!ok) failures++;
}

const arena = 'PASS  A1b the floor applies\nFAIL  C3 both ready flips the match to ready\nFAIL  SUITE ERROR\n\n4/21 passed\nFAILED:\n  - A1 create refused';
check('arena style "4/21 passed"', parseCounts(arena), { passed: 4, failed: 17 });

const duel = 'PASS  A4 sudden_death moves no coins\nFAIL  D1 1v1 goes through the arena\n\n19/22 checks passed\nFAILED:\n  - D1';
check('duel-lobby style "19/22 checks passed"', parseCounts(duel), { passed: 19, failed: 3 });

check('classic "12 passed, 4 failed"', parseCounts('12 passed, 4 failed'), { passed: 12, failed: 4 });
check('zero failures "70 passed, 0 failed"', parseCounts('70 passed, 0 failed'), { passed: 70, failed: 0 });
check('rules style "0 passed, 14 failed, 14 total"', parseCounts('0 passed, 14 failed, 14 total'), { passed: 0, failed: 14 });
check('crash with PASS/FAIL lines only', parseCounts('PASS  A\nFAIL  B\nError: boom\n    at x'), { passed: 1, failed: 1 });
check('empty output', parseCounts(''), { passed: 0, failed: 0 });

console.log(failures === 0 ? 'test-runner-parse: ALL PASS' : 'test-runner-parse: ' + failures + ' FAILURE(S)');
process.exit(failures === 0 ? 0 : 1);
