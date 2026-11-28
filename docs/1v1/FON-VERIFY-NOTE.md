# FON-VERIFY-NOTE (B1a)

Read-only. Changed nothing. Source file `src/data/flashcards/1v1-questions/Foundation_Tournament_Pool_500.json`. Live check read-only (service-role SELECT on `public.blitz_duel_questions`, subject `Foundation of Nursing`). Short stems only (80 chars); nothing else printed.

## `verify_before_use` structure

- **Type**: `array`
- **Length**: `42`
- **Top-level file keys**: `title`, `total_questions`, `questions`, `verify_before_use`
- **Item keys**: `question_number` (int), `topic` (string), `note` (string) - nothing else
- **Flags specific questions by number**: YES. Every item has `question_number`. It is NOT a general note. It does not itself mark the question removed; it flags items for human verification before use.

## Cross-check (counts only)

- flagged items total: **42**
- flagged items matching a live `Foundation of Nursing` row in `public.blitz_duel_questions` (normalized question_text match; live FON rows sourced from this file): **42**
- not in file: **0**
- not in live: **0**
- live `Foundation of Nursing` count: **500**
- These are advisory verification notes; in this stage nothing is removed (v120 only reads live rows; v119 does not re-seed already-live FON).

## Items (each cut to 80 characters)

{"question_number":1,"topic":"Pressure after an arterial puncture","note":"Press
{"question_number":2,"topic":"Nitroglycerin teaching","note":"Current guidance o
{"question_number":12,"topic":"Dislodged brachytherapy source","note":"Facility 
{"question_number":24,"topic":"Modified Allen test","note":"Cutoff time for a no
{"question_number":32,"topic":"Fluid resuscitation after a burn","note":"Formula
{"question_number":38,"topic":"Compressions with an advanced airway","note":"Cur
{"question_number":50,"topic":"Sedation scale","note":"Scale definitions."}
{"question_number":58,"topic":"Acetaminophen total daily dose","note":"The daily
{"question_number":68,"topic":"Preventing refeeding syndrome","note":"Starting c
{"question_number":80,"topic":"Blood infusion rate","note":"First-15-minute rate
{"question_number":84,"topic":"Removing personal protective equipment","note":"S
{"question_number":90,"topic":"Metformin before contrast","note":"Facility contr
{"question_number":97,"topic":"Diabetes drug before surgery","note":"Timing of t
{"question_number":103,"topic":"Overly rapid sodium correction","note":"Sodium c
{"question_number":116,"topic":"Tracheostomy cuff pressure","note":"Target cuff 
{"question_number":123,"topic":"Burette use in children","note":"Burette limits 
{"question_number":136,"topic":"Removing a central venous catheter","note":"Faci
{"question_number":153,"topic":"Low potassium before an insulin infusion","note"
{"question_number":171,"topic":"Vesicant extravasation","note":"Drug-specific ma
{"question_number":175,"topic":"Blood left out too long","note":"The 30-minute w
{"question_number":185,"topic":"Duration of precautions for C. difficile","note"
{"question_number":190,"topic":"Sodium corrected for glucose","note":"Correction
{"question_number":222,"topic":"Recovery room discharge score","note":"Discharge
{"question_number":233,"topic":"Negative pressure therapy interruption","note":"
{"question_number":246,"topic":"Postural drainage for the right middle lobe","no
{"question_number":264,"topic":"Hypokalemia replacement order","note":"Maximum K
{"question_number":313,"topic":"Peak action of intermediate-acting insulin","not
{"question_number":314,"topic":"Oxygen cylinder duration","note":"Cylinder facto
{"question_number":323,"topic":"Gastric residual during continuous feedings","no
{"question_number":326,"topic":"Exposure to chickenpox","note":"Exclusion period
{"question_number":345,"topic":"Tetanus prophylaxis","note":"Vaccine guidance by
{"question_number":353,"topic":"Switching opioids","note":"Reduction amount foll
{"question_number":367,"topic":"Hyperkalemia with ECG changes","note":"Calcium g
{"question_number":371,"topic":"Lowering a severely high blood pressure","note":
{"question_number":432,"topic":"Supervising a practical nurse","note":"LPN scope
{"question_number":446,"topic":"Fluid challenge in sepsis","note":"Timing of the
{"question_number":459,"topic":"Protein needs with a pressure injury","note":"Pr
{"question_number":466,"topic":"Duty to warn","note":"Duty-to-warn requirements 
{"question_number":475,"topic":"Reading a tuberculin skin test","note":"Cutoffs 
{"question_number":477,"topic":"Corrected calcium","note":"Correction formula; m
{"question_number":490,"topic":"Braden score","note":"Risk cutoffs differ slight
{"question_number":498,"topic":"Morse Fall Scale interpretation","note":"Risk-le
