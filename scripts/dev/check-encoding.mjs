#!/usr/bin/env node
import fs from 'node:fs';
import path from 'node:path';
const root = process.cwd();
const defaults = [
  'src/pages/Rumble.jsx','src/context/AppContext.jsx','src/context/ChallengeContext.jsx','src/components/ChallengePopup.jsx','src/pages/Leaderboard.jsx','src/data/courses.js','src/data/demoQuestions.js','src/utils/arenaResultMetrics.js',
  'src/components/arena/ArenaLanding.jsx','src/components/arena/ArenaResultScreen.jsx','src/components/arena/ArenaResultHost.jsx','src/components/arena/arenaResultFixtures.js','src/hooks/useArenaSettle.js'
];
const files = (process.argv.slice(2).length ? process.argv.slice(2) : defaults).map(f=>path.resolve(root,f));
const badPatterns = ['\uFFFD', 'ΓÇ', 'â€', 'Ã', 'Â·', '┬╖'];
let bad = false;
for (const f of files) {
  if (!fs.existsSync(f)) { console.log('SKIP', path.relative(root,f)); continue; }
  const b = fs.readFileSync(f);
  const hasUTF16BOM = (b[0]===0xFF&&b[1]===0xFE)||(b[0]===0xFE&&b[1]===0xFF);
  const hasNUL = b.includes(0);
  const text = b.toString('utf8');
  const garbled = badPatterns.filter(p=>text.includes(p));
  if (hasUTF16BOM || hasNUL || garbled.length) {
    bad = true;
    console.error('BAD', path.relative(root,f), {hasUTF16BOM,hasNUL,garbled});
  } else {
    console.log('OK', path.relative(root,f));
  }
}
if (bad) process.exit(1);
