BOT ANALYSIS (T3) - desk analysis + simulation, no behaviour changed
Sim: scripts/dev/sim-bots.mjs (seeded RNG mulberry32(20261207), 20000
matches per cell, draws count 0.5, 95% normal interval half-width ~0.007).

================================================================
1. WHERE BOT BEHAVIOUR LIVES
================================================================
Client: src/pages/Rumble.jsx:80-83 BOT_OPPONENTS - display copy only
(tier name + blurb "Wins about 4/6/9 duels in 10"). The client sends
only the bot key; it decides nothing about answers.
Server decides, in two steps:
  a. At match creation the arena_create_match shell pre-decides the
     outcome: bot_will_win = (random() < _arena_bot_win_rate(bot))
     set once on the match row (revised v120 shell, migration-v120
     ~:505; live body in rollback snapshot lines 312-321).
  b. Per question, _arena_bot_turn (v120:702+) rolls the bot's answer
     when the human answers that index (called from arena_answer,
     v120:691). Skill = 0.93 if bot_will_win else 0.42 (from
     _arena_bot_rules accuracy, with those defaults), 3% skip roll
     first, Double (x2) deterministically at index question_count/2.
Seeded/deterministic? No. random() at creation and per answer; the
pre-decided bot_will_win boolean IS stored on the match (auditable
after creation), but the per-question schedule is generated live and
not precomputed or client-visible.
Can the client see the schedule or correct answers ahead of time?
No. Serve sends only index/id/difficulty/questionType/question/
options. The arena_answer response includes botTurn {points,
correct, skipped} for the index just answered (after the human's own
answer), never future indexes and never the correct option text.

Per-tier parameters (defaults in _arena_bot_rules / _arena_bot_skill /
_arena_bot_win_rate, saved live bodies in docs/1v1/_test-bootstrap.sql
:1965-2106; server_config 'arena_bot_rules' may override win_rates
and accuracy at runtime - its LIVE value was not read in T3):
  tier        win_rate  flat skill (legacy null only)  win-acc  lose-acc
  The House   0.40      0.55                            0.93     0.42
  Nurse Zainab 0.60     0.62                            0.93     0.42
  Prof. Apollo 0.90     0.78                            0.93     0.42
Shared: skip prob 0.03/index (rolled before skill), Double x2 at
index 20 of 40, think-time: none (bot answers instantly inside the
human's arena_answer call for the same index).
Note the asymmetry: tiers differ ONLY in the pre-decided win_rate
(and the legacy flat skill). The win/lose accuracy pair is global.

================================================================
2. SCORING AND CLOCK
================================================================
40 questions, one shared 90s clock (rules question_count/duration,
v120 core ~:400-401), stored board order. Correct = multiplier
points (1, or 2 on the one Double), wrong = 0, skip = 0. No speed
bonus, no wrong-answer penalty. Win = more points; tie on points
breaks on more correct answers; still tied = draw. Bot scoring is
identical, including its deterministic mid-board Double.

================================================================
3. SIMULATION (current parameters)
================================================================
Model: human accuracy a (independent per question, never skips,
Double at index 20), think times lognormal(median m, sigma 0.6),
unreached questions after 90s score 0 for both (bot only answers
indexes the human reaches). Grid a=0.30..0.90, m in {2.15, 4.5, 9}s.
Typical human (a=0.60, m=2.15s - see section 5):
  The House    simulated 0.439 [0.432, 0.446]  target 0.40  gap +0.039
  Nurse Zainab simulated 0.628 [0.621, 0.634]  target 0.60  gap +0.028
  Prof. Apollo simulated 0.904 [0.900, 0.908]  target 0.90  gap +0.004
The pre-decided win_rate dominates: simulated rates track it closely
for a mid human, with the 0.93/0.42 asymmetry adding a small pull
upward. Think-time matters surprisingly little (rows move by ~1-4
points across m) because both sides lose the same unreached tail.

================================================================
4. WHO MATCHES THE TARGETS, AND THE KNOBS
================================================================
Closest grid cells to each stated target (40/60/90):
  House 0.40:    humanAcc 0.70, medianThink 4.5s -> 0.397
  Zainab 0.60:   humanAcc 0.65, medianThink 9s   -> 0.596
  Apollo 0.90:   humanAcc 0.50, medianThink 9s   -> 0.901
Against the typical human (0.60 / 2.15s) current parameters run
hot by +3.9 / +2.8 / +0.4 points - close, not exact. The mechanism
also leaks at the extremes: vs a 0.90-accuracy human every tier
collapses (House 0.201, Zainab 0.304, Apollo 0.458 at 2.15s) because
even will-win accuracy 0.93 barely beats perfect play over 40
questions with the human Double - the pre-decision cannot force an
outcome against a much stronger player.
Knobs a future v122 would change (words only, nothing drafted here):
  - win_rates per tier in server_config arena_bot_rules (the direct
    dial: House/Zainab a few points down matches the typical human);
  - per-tier win/lose accuracy (today one global 0.93/0.42 pair);
  - the 0.03 skip probability (hard-coded in _arena_bot_turn);
  - Double placement/size for bot vs human symmetry;
  - reclaiming the flat-skill path (legacy only, irrelevant for new
    matches since the shell always sets bot_will_win).
Recalibrate all of the above on TEST/early-live data (section 5).

================================================================
5. HUMAN REFERENCE (one aggregate LIVE read, counts only)
================================================================
Completed human-vs-human blitz matches on LIVE (format='blitz',
opponent_bot IS NULL, status='completed'): 16 matches, 9 player-
matches with >=10 answered. Per-match human accuracy (correct /
non-skipped): p25 0.385, p50 0.600, p75 0.727. Median answer
interval: 2.15s over 483 intervals. Small sample - treat as a
rough prior, not a measurement. Sim typical human therefore uses
a=0.60, median think 2.15s (grid also covers 4.5s and 9s).
CAVEAT: LIVE boards came from public.questions (mixed difficulty),
but the new boards come from the course banks, which are all tagged
Hard, so real accuracy on the new boards may be lower and must be
recalibrated on TEST and early live. The 2.15s median also mixes
first-answer latency from starts_at with rapid-fire answering;
think-time in the sim is a modelling choice, not a measurement.

DECISION (U2): bot parameter tuning is DEFERRED until TEST
recalibration data exists. No win_rate / accuracy / skip / Double
knobs are changed in U2; sim-bots.mjs stays as the measuring stick
to rerun against the recalibrated human reference.
