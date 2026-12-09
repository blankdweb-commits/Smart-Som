// Shared count parser for the e2e runner (scripts/dev/e2e-test-run.mjs).
// Handles "4/21 passed", "19/22 checks passed", "N passed, M failed" and a
// crash fallback that counts PASS/FAIL lines. Pure, no network.
export function parseCounts(out) {
  const text = String(out || '');
  const frac = [...text.matchAll(/(\d+)\s*\/\s*(\d+)(?:\s+checks)?\s+passed/g)];
  if (frac.length) {
    const m = frac[frac.length - 1];
    const passed = Number(m[1]);
    const total = Number(m[2]);
    return { passed, failed: Math.max(0, total - passed) };
  }
  const passedMatch = [...text.matchAll(/(\d+)\s+passed/g)];
  const failedMatch = [...text.matchAll(/(\d+)\s+failed/g)];
  if (passedMatch.length || failedMatch.length) {
    return {
      passed: passedMatch.length ? Number(passedMatch[passedMatch.length - 1][1]) : 0,
      failed: failedMatch.length ? Number(failedMatch[failedMatch.length - 1][1]) : 0,
    };
  }
  const lines = text.split('\n');
  return {
    passed: lines.filter((l) => /^PASS\b/.test(l.trim())).length,
    failed: lines.filter((l) => /^FAIL\b/.test(l.trim())).length,
  };
}
