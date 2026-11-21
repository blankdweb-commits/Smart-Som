RULES FOR EVERY 1V1 TASK
1. Read docs/1v1/MAP.md and the phase I name before editing anything.
2. Do the numbered tasks in order. Finish and verify one task before starting the next.
3. Only touch files the task needs. Do not refactor, rename, reformat or delete anything not listed.
4. Do not add libraries unless the task says so.
5. Match the existing code style, component patterns and folder structure.
6. Use the exact numbers, strings and colours written in the task. Never substitute "similar" values.
7. reference/polynurse-1v1-sample.html is a behaviour and spacing reference only. Never copy it in as-is. Port its logic into our real components, state and API.
8. No placeholders, no TODO comments, no mock data, no fake delays in real code.
9. If a task conflicts with the existing code, or something it needs does not exist (an endpoint, a database field, a component), STOP and tell me. Do not invent a workaround.
10. After the last task, run the project's build, lint and type check (whatever scripts exist). Fix every error you caused.
11. Finish with a report, one line per task, in this format: "Task N: DONE or NOT DONE | files changed | how I verified it". Then list anything skipped and why. Never write DONE unless you checked it in the code.
12. Stop at the end of the phase. Do not start the next phase until I write "go".
