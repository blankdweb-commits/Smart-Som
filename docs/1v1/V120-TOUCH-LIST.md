# V120-TOUCH-LIST (B2 + B3)

Generated fresh `pg_get_functiondef`, `provolatile`, `prosecdef`, `proacl`, `proconfig`, owner from live `urhc...vd` (SELECT-only). Picker names from `src/data/courses.js`; subject mapping `COURSE_BANK_SUBJECT`. No `package.json`/lockfile change. No test project.

## Course mapping (B3, single place `_arena_course_subject`)

| picker | subject string | status |
|---|---|---|
| Pharmacology | `Pharmacology` | UNCONFIRMED until file restored + seeded; NO_QUESTIONS until >=40 |
| FON | `Foundation of Nursing` | live |
| Medsurg | `Medical-Surgical Nursing` | live |
| Anatomy | `Anatomy & Physiology` | live |
| Reproductive Health | `Reproductive Health and Maternity Nursing` | new (v119 seeds 441) |
| anything else / NULL | NULL | `_arena_course_subject` -> NULL; caller `INVALID_COURSE` |

## Per-function

| fn | signature | return | vol | secdef | reads public.questions | writes | callers | TOUCH |
|---|---|---|---|---|---|---|---|---|
| `_arena_board` | `(p_count integer DEFAULT 40[, p_course text DEFAULT NULL])` | jsonb (ids array; NULL) | v | yes | **yes** (legacy; `exam_framework='NMCN'`,`is_active`,`jsonb_typeof(options)='array'`) | no | `_arena_create_match_core`; DB | **TOUCH** -> `public.blitz_duel_questions`; `p_course`; 40 no-dup; drop old `(integer)`; no correct |
| `_arena_create_match_core` | `(p_mode text,p_stake int,p_opponent_id uuid,p_bot text,p_practice bool[,p_course text])` | jsonb | v | yes | no (calls `_arena_board`,`_cm_serve_questions`) | `_arena_hold`; insert `competitive_matches`; update `arena_queue`,`competitive_matches`; `_arena_log` | `arena_create_match`; DB | **TOUCH** `p_course`,`_arena_course_subject`,`_arena_board(course)`,`_cm_serve_questions`, store `course`, `INVALID_COURSE`/`NO_QUESTIONS`, drop old 5-arg |
| `arena_create_match` | `(p_mode,p_stake,p_opponent_id,p_bot,p_practice[,p_course text])` | jsonb | v | yes | no | update `competitive_matches` `bot_will_win` | `src/context/AppContext.jsx:961`, `arena_enqueue`, `arena_invite_respond`, DB | **TOUCH** `p_course` DEFAULT NULL; drop old 5-arg; challenge in challenger's course |
| `arena_enqueue` | `(p_mode,p_stake,p_format[,p_course text])` | jsonb | v | yes | no | `arena_queue` insert/update; calls `arena_create_match` | `src/context/AppContext.jsx:1054`, DB | **TOUCH** `p_course`, same-course, `course`, `NULL` never pairs, `INVALID_COURSE`/`NO_QUESTIONS`, drop old 3-arg |
| `arena_invite` | `(p_to_user uuid,p_stake int[,p_course text])` | jsonb | v | yes | no | insert `arena_invites`; `_arena_sweep` | `src/context/AppContext.jsx:1072`, DB | **TOUCH** `(uuid,int,text)`, store challenger course, `INVALID_COURSE`/`NO_QUESTIONS` (invite stays pending), no reject on differing course, drop old 2-arg |
| `arena_invite_respond` | `(p_invite_id bigint,p_accept bool)` | jsonb | v | yes | no | update `arena_invites`; calls `arena_create_match` | `src/context/AppContext.jsx:1131`, DB | **TOUCH** no client course; `p_course=>v_inv.course`; drop/recreate |
| `arena_invites_list` | `()` | jsonb | v | yes | no | update `arena_invites` expire | `src/context/AppContext.jsx:1076`, `src/components/ChallengeContext.jsx`, DB | **TOUCH** return `course`; DROP+CREATE same txn |
| `arena_answer` | `(p_match_id uuid,p_question_index int,p_selected text,p_double bool,p_skipped bool)` | jsonb | v | yes | **yes** legacy | insert `competitive_match_answers`; `_arena_bot_turn`; `_arena_log` | `src/context/AppContext.jsx:981`, DB | **TOUCH** route grading by `match.course`; `course IS NULL` legacy; `NOT NULL` blitz; scoring unchanged |
| `_arena_bot_turn` | `(p_match_id uuid,p_index int)` | jsonb/null | v | yes | **yes** legacy | insert `competitive_match_answers` | `arena_answer`, DB | **TOUCH** route by `match.course`; legacy `public.questions`; blitz `options` obj->array; correct=options->>correct_answer |

## `submit_competitive_answer` (only if Arena uses; evidence)

| fn | signature | reads public.questions | writes | callers | TOUCH |
|---|---|---|---|---|---|
| `submit_competitive_answer` | `(p_match_id uuid,p_question_index int,p_selected text,p_double bool)` | **yes** (`where q.id::text=v_qid and q.exam_framework='NMCN' and q.is_active`) | insert `competitive_match_answers` | **NOT called by Arena `src`**; AppContext comment references legacy `submit_competitive_answer`; live DB `prosrc` refs; not used by `arena_answer`. Arena uses `arena_answer`. | **NOT TOUCH** (B4 "if B2 says so"; Arena path does not use it). NOTE: legacy non-Arena `create_competitive_match` + `submit_competitive_answer` would not route new `course` matches, but those matches are not created by v120. |

## `_cm_serve_questions` (only if Arena uses; evidence)

| fn | signature | reads public.questions | writes | callers | TOUCH |
|---|---|---|---|---|---|
| `_cm_serve_questions` | `(p_ids jsonb)` | **yes** | no | `_arena_create_match_core`; live DB `_arena_create_match_core`,`arena_state`,`create_competitive_match`,`get_competitive_match`; not called directly in `src`. **Arena uses it.** | **TOUCH** serve `blitz_duel_questions` for blitz ids; keep `public.questions` legacy; output shape identical; no correct answer |

## Any other function found by searching live `prosrc` for these names

Live `prosrc` search returned DB callers: `_arena_create_match_core`, `_arena_expire_invites`, `_arena_sweep`, `arena_answer`, `arena_challenge_status`, `arena_challenge_targets`, `arena_create_match`, `arena_enqueue`, `arena_invite`, `arena_invite_cancel`, `arena_invite_ready`, `arena_invite_respond`, `arena_invites_list`, `arena_roster`, `arena_state`, `create_competitive_match`, `get_competitive_match`. Only **`_cm_serve_questions`** appears among those for serving. `_arena_board` is called by `_arena_create_match_core`. No other `_arena_board`/`_arena_create_match_core` variants. NOT TOUCH unrelated `arena_invite_cancel`, `arena_invite_ready`, `arena_state`, `arena_ready`, `arena_heartbeat`, `arena_forfeit`, `arena_cancel`, `arena_settle`, `arena_leave_queue`, `arena_sweep`, `_arena_score`, `_arena_bot_*`, etc.

## B2a `_arena_board` shape + client reads

**`_arena_board` returns jsonb ARRAY OF ID STRINGS** `[ "<id>", ... ]`, NOT per-question object. `array_length < 4 -> NULL` live; v120 `<40 -> NULL`. No correct answer. Length 40. Single string type.

**`_cm_serve_questions` returns jsonb ARRAY** `[{index,id,difficulty,questionType,question,options}]`. No correct. `_arena_create_match_core` `questions` = that. `_arena_board` ids feed `_cm_serve_questions`. Client `Rumble` reads `created.questions` (`src/pages/Rumble.jsx:390`,`466`,`1001`), `q.question` (`:1992`,`1325`,`2141`,`2166`), `q.options` array (`:1996`,`204`,`:1590`), `q.difficulty` not asserted, `q.id`, `questionType`, `questionCount`. 

**Mapping blitz columns -> shape:** `id`->id; `question_text`->`question`; `options` jsonb OBJECT `{A,B,C,D}` -> `options` ARRAY `[A,B,C,D]` order; `difficulty`->`difficulty`; no `question_type` -> `questionType` NULL; `explanation` NOT included; `correct_answer` NOT included. `index` assigned `row_number` order `array_position(v_ids,...)`. Live `public.questions.options` jsonb ARRAY kept. 

**Where live differs from blitz:** live `questions.options` jsonb array + `question_type` + `exam_framework` + `is_active`; blitz `options` object + `correct_answer` letter + no `question_type`/`exam_framework`/`is_active`. migration converts + filters.

## B2b `arena_answer` return shape

```json
{"ok":true,"matchId":uuid,"questionIndex":int,"isCorrect":bool,"skipped":bool,"multiplier":int,"points":int,"double":bool,"replay":bool,"myScore":int|number,"botTurn":jsonb|null,"remainingMs":bigint}
```
Errors `{"ok":false,"error":"...","status":...}`. Client `src/context/AppContext.jsx:981`, `Rumble.jsx`. No correct answer/explanation. 

## B2c foreign keys + counters (S4)

- `public.questions.id` **text**; `public.blitz_duel_questions.id` **text**; `competitive_matches.question_ids` **jsonb** (not FK); `competitive_match_answers` has **no question_id** (`match_id`,`player_id`,`question_index` int,...); `question_attempts.question_id` **text NULL**.
- **No foreign key to `public.questions`** on any Arena table (`competitive_matches`,`competitive_match_answers`,`arena_queue`,`arena_invites`). 
- **No counter/statistic updated on `public.questions` rows** by Arena funcs (no `update public.questions`; `_p2c`; live prosrc scan). 
- **S4 NOT triggered.** blitz ids work. 

## B2d course today + error convention

- **No function takes a course today.** v120 adds `p_course`; `_arena_course_subject`. (20261107 NOT applied; NOT a dependency.) 
- **Error convention:** operational refusals returned JSON `{ok:false,error:'CODE'[,...]}`, `ok:true` success; `_arena_board`/`_cm_serve_questions` NULL; `_arena_bot_turn` null; `arena_invites_list` returns `{ok,...}`; raised `exception` only inside `_arena_create_match_core` escrow block caught -> `ESCROW_FAILED`; hardening `DO` raises aborts. `INVALID_COURSE`,`NO_QUESTIONS`. 

## B3 `_arena_course_subject`

`CREATE FUNCTION _arena_course_subject(p_course text) RETURNS text LANGUAGE sql IMMUTABLE SECURITY DEFINER SET search_path=public`. NULL for anything else incl NULL. `REVOKE ALL FROM PUBLIC, anon, authenticated, service_role`; only owner executes; called inside SECURITY DEFINER. New. Rollback drops. `_arena_course_subject` added as NEW.
