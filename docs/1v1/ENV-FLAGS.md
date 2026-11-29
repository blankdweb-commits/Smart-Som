# 1v1 Arena Env Flags

## VITE_ARENA_COURSE_RPC
- Default: off (unset or not `"1"`).
- When `"1"`: client sends `p_course` on `arena_create_match`, `arena_enqueue`, `arena_invite`.
- When off: no `p_course` sent; compatible with current live DB.
- Turn on **only after** v120 is applied on the target database (TEST or LIVE) and schema cache reloaded.
- Never sent on respond/accept.
