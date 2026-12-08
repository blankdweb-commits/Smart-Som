import { runReadonlyQuery } from './dev/sql-live-readonly.mjs';
// TEMP probe: exact policy names on community tables (delete after use).
// Read-only (X2): single fixed SELECT via the readonly helper - no writer opt-in.
const rows = await runReadonlyQuery(`select tablename, policyname, cmd, roles from pg_policies
  where schemaname = 'public'
    and tablename in ('community_posts','community_comments','community_post_likes','community_reports')
  order by tablename, cmd, policyname;`);
for (const row of rows) {
  console.log(`${row.tablename}\t[${row.cmd}]\t${row.policyname}\troles=${row.roles}`);
}