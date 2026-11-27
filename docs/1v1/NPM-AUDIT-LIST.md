# NPM Audit List (report only)

**Date:** 2026-11-22  
**Source:** `docs/1v1/_npm-audit.json` (`npm audit --json`)  
**Totals:** 1 critical, 14 high, 4 moderate, 2 low (21 total)  
**No package.json / lockfile changes made.**

## Critical + High

| Severity | Package | Version/range | Direct? | Fix | Used for (repo evidence) | Notes |
|---|---|---|---:|---|---|---|
| critical | jspdf | <=4.2.0 | yes | yes | Client-side PDF generation (`package.json` dep). | Audit: PDF object injection / HTML injection advisories. |
| high | @xmldom/xmldom | <=0.8.14 | no | yes | Transitive dependency (audit graph). | XML parsing/serialization DoS/injection advisories. |
| high | brace-expansion | <=1.1.20 | no | yes | Transitive (minimatch/glob ecosystem). | Expansion DoS/memory exhaustion advisories. |
| high | flatted | <=3.4.1 | no | yes | Transitive. | Parse recursion DoS / prototype pollution advisories. |
| high | js-yaml | 4.0.0-4.3.1 | no | yes | Transitive (tooling/config parsing). | Merge/omap quadratic CPU DoS advisories. |
| high | minimatch | <=3.1.3 | no | yes | Transitive glob matching. | Multiple ReDoS advisories. |
| high | pdfjs-dist | >=5.6.83 <6.2.108 | yes | semver-major 6.5.438 | PDF rendering/parsing in client (`package.json` dep). | Audit: arbitrary JS execution on malicious PDF. Major bump needs compatibility test. |
| high | picomatch | 4.0.0-4.0.3 | no | yes | Transitive glob matcher. | ReDoS/method injection advisories. |
| high | react-router | 6.0.0-7.18.1 | no | yes | Routing runtime used by react-router-dom. | Audit: XSS/DoS/deserialization-related advisories; verify exact affected paths before bump. |
| high | react-router-dom | 7.0.0-pre.0-7.14.1 | yes | yes | App routing (`package.json` dep; used throughout React app). | Vulnerable through react-router. |
| high | rollup | 4.0.0-4.58.0 | no | yes | Transitive build tooling (Vite). | Arbitrary file write via path traversal advisory. |
| high | source-map-js | 1.0.0-1.2.1 | no | yes | Transitive sourcemap tooling. | DoS advisory. |
| high | vite | 7.0.0-7.3.6 | yes | yes | Dev server/build tool (`package.json` dep). | Dev server file read/fs.deny bypass advisories; assess dev/prod exposure. |
| high | ws | 8.0.0-8.20.1 | no | yes | Transitive websocket library. | Memory disclosure/exhaustion advisories. |
| high | zod | <4.6.6 | no | yes | Transitive schema validation dependency. | Memory exhaustion on oversized constrained collections. |

## Recommendation (report only)
- Prioritize direct deps first: `jspdf`, `pdfjs-dist` (major), `react-router-dom`, `vite`.
- For transitive highs, update lockfile via safe parent upgrades and rerun `npm audit`, build, lint, and targeted smoke tests.
- Do not mass-bump blindly; `pdfjs-dist` major and router/vite upgrades may require code changes.
