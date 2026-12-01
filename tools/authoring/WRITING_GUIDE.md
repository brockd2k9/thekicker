# Kicker: scenario writing guide

You're writing off-field scenarios for **Kicker**, a football game where the player is a
placekicker going from high school freshman to the pros. Each week the player meets 1-2 short
scenarios and picks a choice; choices change their stats, set up how they kick on game day, and
can move the story along. This guide is everything a writer (person or AI) needs. Give this whole
file plus the template entries you want written to whoever is writing.

## The workflow

1. Copy a template to a work folder so regenerating can't overwrite you:
   `tools/authoring/hs_template_freshman.json` (25, start here) or `hs_template_all.json` (all 150)
   → e.g. `tools/authoring/work/freshman.json`.
2. Fill in `category`, `text` and `choices`. Leave `id`, `title` and `_info` alone.
   Unwritten entries can stay blank; they're skipped.
3. Check: `python3 tools/import_scenarios.py tools/authoring/work/freshman.json --dry-run`
4. Fix every ERROR it prints (warnings and lint notes are advice), then run it again without `--dry-run`.
   Lint notes catch style slips: he/she on a gender-neutral placeholder, a cast name written by hand,
   curly quotes, a game kick or its result, and a choice that beats another on every number (or all
   but one). `python3 tools/lint_scenarios.py` runs the same checks on scenarios already imported.
   For college scenes it also checks wrong-path choices (`conduct` bad or scandal must cost something
   lasting and must not win), party and peer-pressure scenes (there must be a clean "no") and results that
   show the player drinking or using. Titles are checked like text.
5. Run the game's tests: `godot --headless --path . res://tests/run_tests.tscn`, then play it.

`tools/authoring/examples.json` has three finished scenarios to copy from.

## One scenario

```json
{
  "id": "HS_005",                 // don't change
  "title": "The First Rival",     // don't change (the game keeps its own title)
  "_info": { ... },               // read-only: when it happens, requirements, flags, people
  "category": "team",
  "text": "{tyler}, the other freshman kicker, drills four straight from forty yards...",
  "choices": [ { ... }, { ... }, { ... } ]
}
```

- **category**: one of `social`, `school`, `training`, `health`, `work`, `media`, `family`,
  `money`, `team`, `romance`, `community`, `career`.
- **text**: the setup, 1-3 short sentences, second person ("you"), present tense, no choice hints.
- **choices**: 2-4 (3 is the norm). The template already has one choice per flag the scenario must
  set (see below), with that flag filled in.
- Optional: `"weight": 2` (more likely to come up; default 1), `"cooldown": 4` (weeks before it
  can repeat; scenarios are one-time by default anyway), `"when": ["bye"]` / `["offseason"]` (default:
  game weeks and byes; not for story events). An offseason comes *after* a season, and the last
  season of high school and of college has none (recruiting or the draft follows the last game), so
  an offseason scene in that season never comes up: use late weeks instead.

## `_info` (read-only, it tells you what the scenario has to do)

| Field | Meaning |
|---|---|
| `when` | Season and weeks it can happen ("Freshman year (season 1), weeks 1-5") |
| `story` | A story event: it is guaranteed to happen in its window |
| `requires` | What the player must have done first (flags) for it to appear at all |
| `must_set_flags` | **Every one of these must be set by some choice** (the importer checks) |
| `people` | Who's in the scene; their choices have a `rel` slot for them |
| `unlocked_by` / `leads_to` | The story chain: which scenario's flag opens this one, and what this one's flags do later: "unlocks HS_034 ... when helped_freshman", "blocks HS_034 ... when bullied_freshman", or "leads to ... (flavor only)" when the later scenario is open to everyone anyway |
| `notes`, `follow_up_hints` | Extra instructions (e.g. HS_160's locked choices) |

## One choice

```json
{
  "label": "Ask him to work on kicks together",       // the button, 2-7 words, an action
  "result": "He looks surprised, then shrugs. ...",   // what happened, 1-2 sentences
  "stats": {"football": {"accuracy": 1}, "personality": {"charisma": 1, "leadership": 1}},
  "glory_cash": 2,                                  // optional: Glory Cash earned
  "modifiers": ["focused"],                           // game-day modifier, at least one
  "set_flags": {"befriended_tyler": true},            // story flags (from must_set_flags)
  "rel": {"rival": 8}                                 // relationship changes
}
```

Optional choice fields: `"glory_cash": 2` (see below), `"recruiting": 30` (recruiting points),
`"grades": 0.1` (GPA points),
`"requires"` + `"lock_text"` (a locked choice), `"follow_up": {"id": "...", "weeks": 2}`.
Empty slots and zeros left from the template are fine; the importer drops them.

### Choice rules (all checked except the last two)

1. **Every choice changes at least one stat** and **has at least one game-day modifier**.
2. **No choice is strictly best.** Each choice gives something and costs something. The importer
   warns when one choice beats another in every stat.
3. **The morally good choice is rewarded**, maybe not right away: standing up for someone, being
   honest, owning a mistake should pay off in Leadership/Charisma, relationships, a better story
   flag, or a later scenario, even if it costs Social or Fun today. Bad behavior can look fun
   short-term but should cost something that matters (relationships, Leadership, a worse chain).
4. Every choice is something a reasonable teen might do; no strawman options. Peer pressure must
   always have a decline option.

## Stats: scale and ranges

Stats run 0-100. Life stats swing a lot week to week; football stats grow mostly through **Glory
Cash** the player earns and spends (see below); personality stats shape who the player becomes
(traits unlock at 55-60).

| Group | Stats | Typical per choice | Allowed (hard limit) |
|---|---|---|---|
| `life` | `health`, `energy`, `fun`, `social` | ±3 to ±8 (big night out: energy -15) | -20 to +15 |
| `football` | `power`, `accuracy`, `resilience`, `toughness` | +1 to +2 (rarely +3; -1 for a bad habit) | -2 to +5 |
| `personality` | `charisma`, `ambition`, `leadership`, `intelligence` | ±1 to ±3 | -4 to +6 |
| `recruiting` | recruiting points (150 = one star, 750 = five; no upper limit) | +10 to +50 | -30 to +150 |
| `grades` | GPA points (0-4 scale) | ±0.05 to ±0.2 | -0.2 to +0.4 |

**Recruiting (150 = one star; never below 0, no upper limit).** +10 to +20 is a nice moment, +30 to +50 a strong one, +80 a big break,
150 a whole star; a loss is usually -10 to -30. Write these sizes as "how big this moment is": in play a
choice counts `scenario_recruiting_scale` (0.28) times what you write, so +10 is about +3, +30 about +8,
+80 about +22 and -30 about -8. Choices are roughly a quarter to a third of a career's recruiting;
games and seasons are the rest. Gates (`"min": {"recruiting": 150}`) are not scaled: they compare the
player's actual points. Typical totals at the end of each high school year are about 50 / 150 / 295 /
485 (freshman to senior; a strong career about 90 / 230 / 420 / 630), so gate by when a scene should
come: 150 is a typical player early in junior year, 240 early in senior year. Every scenario file says
`"recruiting_units": 1000` at the top; a file without it is read at the old 0-100 scale, so new files
need the line too (`tools/convert_recruiting_units.py` adds it and converts old values once). The
importer warns about values that look like the old scale (under 10, or a gate of 100 or less).

2-5 stat changes per choice reads best. Positive football changes are valuable: use them for
real practice, film study, or learning from a mistake. Keep them small: Glory Cash is the main
football reward now.

### Glory Cash (`glory_cash`, optional)

Glory Cash is the game's currency. Football attributes (Power, Accuracy, Resilience, Toughness)
grow mainly through it: the player earns it for kicks, practice and choices, then spends it on the
Skills screen. A choice can award it with `"glory_cash": n` (a whole number, -2 to +6). (It was
called skill points before: an older batch that says `"skill_points"`, or a deal of kind `"sp"`,
still imports, converted to `"glory_cash"` / `"gc"`.)

| Choice | Typical `glory_cash` |
|---|---|
| Real practice, extra reps, film study, a training camp (category `training`) | +2 to +4 |
| Other choices where the kicker works on their game or learns from a mistake | +1 to +3 |
| Skipping practice / a bad habit (rare) | -1 or -2 |
| Everything else | leave it out |

It counts as a change for rule 1 below, and the choice card shows it as a chip. Leave it out
(or 0) when the choice isn't about getting better. Glory Cash and a small direct football
change can go together (`"football": {"accuracy": 1}` plus `"glory_cash": 2`).

What the stats do: Power = field goal and kickoff range (a new freshman kicks 40 yards, a great
pro mid-60s); Accuracy = aim; Resilience = composure under pressure;
Toughness = wind and injuries; Energy, Health and Social hurt your kicking when low; Fun keeps
Resilience growing; Intelligence raises GPA.

## Game-day modifiers

Each choice sets how the player feels at the next game (a bye or offseason choice carries to the
next game). Pick what the choice would really do to someone the night before or the week of a game.

| Modifier | Effect on kicks | Use for |
|---|---|---|
| `rested` | cleaner aim, steadier | a good night's sleep, taking it easy |
| `focused` | calmer under pressure, steadier | studying, preparing, a clear head |
| `confident` | calmer under pressure, more time to kick | a win off the field, praise, standing up for yourself |
| `inspired` | calmer under pressure, a little more power | doing the right thing, support from people you care about |
| `dialed_in` | cleaner aim | extra technical work |
| `warmed_up` | cleaner aim, a little more power | good pre-game routine (rare in scenarios) |
| `loose` | slightly cleaner aim | relaxed, fun but not late |
| `fresh_legs` | a little more power | rest for the legs |
| `scouted` | less wind effect | studying conditions, film of the field |
| `pumped_up` | more power, shakier aim | hype, anger, rivalry |
| `spotlight` | more pressure, a little more power | media attention, big crowd expectations |
| `stressed` | pressure hits harder | conflict, worry, drama |
| `distracted` | more pressure, less time to kick | guilt, unresolved trouble, phone blowing up |
| `tired` | shakier, less power | a late shift, short sleep |
| `drained` | shakier, less time to kick | emotionally exhausting week |
| `late_night` | much shakier, less power, worse aim | up very late (big cost, use for real late nights) |
| `heavy_legs` | less power | overtraining legs |
| `cold_leg` | less power, worse aim | skipping warmup, kicking cold |
| `sore` | less power, worse aim, injury risk | playing through pain, overdoing it |

## Relationships (`rel`)

Ten people (one of them is your teammates as a group), each with a value 0-100 that starts at 50. Values change the game: a trusted coach
calms your kicks and sends you out for longer tries; a good holder means cleaner kicks; family keeps
your energy up; friends keep your fun and social life up; a teacher helps grades; Tyler as a friend
steadies you, as a rival pushes you to improve.

| `rel` id | Who | Placeholder |
|---|---|---|
| `coach` | Head coach (later: special teams coach) | `{coach}` → "Coach Rourke" |
| `team` | Your teammates as a group (Team standing; every made or missed kick moves it too) | `{team}` → "Teammates" |
| `holder` | Your holder | `{holder}` |
| `backup` | The backup kicker behind you on the depth chart (new each stage); takes your field goals if the coach benches you. Hidden until a scenario first gives them a `rel` change | `{backup}` |
| `teacher` | A teacher (college: academic advisor; none in the pros) | `{teacher}` → "Ms. Alvarez" |
| `best_friend` | Your best friend | `{best_friend}` |
| `rival` | **Tyler Brooks**, a kicker on your team; friend or rival by your choices | `{tyler}` (or `{rival}`) |
| `parent` | Dad | `{parent}` → "Dad" |
| `sibling` | Your little brother | `{sibling}` |
| `love_interest` | Someone special (first name only; keep it sweet, teen-appropriate) | `{love_interest}` |

- **Range per choice: -15 to +15. Typical: ±3 to ±8.** ±10 and up for a big moment (a betrayal,
  a real sacrifice for someone).
- `coach` and `team` also move with every field goal and extra point the player kicks (misses
  cost more than makes earn). Owning a missed kick in a scenario (`"rel": {"coach": 4}`) is how a
  player wins trust back. When field goal misses pile up the game sets the flag `kicking_slump`
  (HS_142 "The Coach Wants an Explanation" can then appear).
- Only give `rel` to people actually in the scene. The template pre-fills a 0 slot for each person
  in `_info.people`; leave 0 to skip.
- Tyler, someone special and the backup kicker stay hidden from the player until a scenario first
  gives them a `rel` change, so their first scene should include one.
- **The new quarterback** (HS_111, HS_132, HS_137; `_info.people: new_qb`) is a teammate with story
  flags only, no `rel`. Don't use `{...}` for him; give him a name in the text if you like, and
  keep it the same across his three scenes.
- Use placeholders for cast names; never write a cast member's name by hand (names are different
  in every career). Placeholders work in text, labels, results and lock_text.
- **Pronouns:** never use he/she (him, her, his, hers) for `{coach}`, `{teacher}`, `{holder}`,
  `{backup}`, `{best_friend}` or `{love_interest}`: their names come from mixed lists (a teacher can be
  "Ms. Alvarez" or "Mr. Okoye"), so a gendered pronoun is wrong in some careers. Use "they" or
  rephrase (repeat the placeholder, or write the line from "you"). `{tyler}` (Tyler Brooks),
  `{sibling}` (your little brother) and `{parent}` (Dad) are always male: "he" is fine for them.

## Flags (story memory)

- `set_flags` is how a choice is remembered: later scenarios check flags (`_info.leads_to`).
- **Use the flags in `_info.must_set_flags`**, each on the choice where it fits (the template
  already put one per choice; move them if another choice fits better). Two choices may set the
  same flag. A choice can set no flag (the "neutral" option).
- Don't invent flags: the importer rejects a flag that isn't expected here or used anywhere (that
  catches typos). If a new story thread needs a new flag, ask for it to be added to the graph.
- `{"some_flag": false}` clears a flag (rarely needed).

## Locked choices

A choice can require something; the player sees it greyed out with a lock and the reason:

```json
"requires": {"min": {"rel_coach": 55}}             // "Requires Head Coach 55+"
"requires": {"min": {"leadership": 55}}            // "Requires Leadership 55+"
"requires": {"flags": ["recruiting_values_clear"]}, "lock_text": "a clear recruiting plan"
                                                   // "Requires a clear recruiting plan"
```

`min` / `max` take any stat, `recruiting` (150 = one star), `gpa`, or `rel_<person>`. A flag requirement must have a
`lock_text` (players never see flag names). Keep at least two choices unlocked. HS_160 (The Next
Chapter) is built from locked choices: one per story ending the player earned, plus one open choice.

## Follow-ups

A choice can queue a short sequel a few weeks later: `"follow_up": {"id": "HS_003F", "weeks": 2}`.
The sequel is a new scenario in the same file with `"follow_up_only": true` and a new id (the
scenario's id plus `F`, e.g. `HS_003F`); give it a title, category, text and 2-3 choices. Use
follow-ups for direct consequences of one choice. To open a *graph* scenario (one with its own id
in the template), set the flag it requires instead.

## Impact, callbacks and how the popup reads

Full details and thresholds: `docs/story_note_scenario_impact.md`. In short:

* Scene `"impact"`: `"minor"` (toast only, stats x0.75), `"normal"` (default; full result only
  when a choice sets a flag, has conduct, suspends, moves draft points, recruiting 30+ (the engine's threshold, on the new scale), money
  $100K+, a relationship 6+, followers buzz 4+), `"major"` (full result always, stats x1.35,
  darker look). Not `weight`: that is the pick weight.
* Scene `"key"` (a phrase from the text to highlight) and `"speaker"` (a cast id, or `""`).
* Choice `"callback"`: the rest of "Because you ...", shown when a later scene fires from this
  choice's flag or follow-up (`"callback": "skipped the party for extra reps"`).
* Choice cards show the label only (no chips or numbers): the label carries the choice. Choice
  `"risky"` only matters if `show_stakes` and `stakes_show_direction` are turned on.
* Setup text is read in beats of about 120 characters: end sentences cleanly. Labels carry the
  whole choice now: keep them short and concrete.

## College (the COL_* story graph)

College scenarios are storylines from college life, not sequels to high school. Templates:
`tools/authoring/college_template_all.json`. The graph comes from `tools/college_graph/college_design.json`
(`python3 tools/college_graph/make_college_graph.py` regenerates the drafts in
`data/career/scenarios_college.json`, keeping what's written). Everything above still applies; this adds:

**The cast in college.** `{coach}` is the special teams coach, `{holder}` and `{backup}` are new people,
and `{teacher}` is the academic advisor (all new each stage). `{parent}`, `{sibling}`, `{best_friend}`,
`{love_interest}` and `{tyler}` carry over. `{coach}`'s relationship feeds Draft Points, so a coach
hit is a real cost here. Other people (a head coach, a scout, a roommate) are named in the text or left
unnamed; never give them `{...}`.

**What college choices can move.**
- `"draft": n` (-120 to +75; hard limit -150 to +90): Draft Points. College builds the Draft Points that
  decide where the player goes: Unwanted below 550 (no pro team; the career ends), Undrafted Free Agent
  550, 7th Round 1000, 6th 1150, 5th 1300, 4th 1500, 3rd 1700, 2nd 2000, 1st 2500. Never below 0, no
  upper limit. +15 to +30 is a nice moment, +45 to +75 a strong one; one late round is 150. A gate
  (`requires` min `draft`) is on the same scale. Files say `"draft_units": 2500`
  (`tools/convert_draft_units.py`); without it the game reads the old 0-100 scale.
- `"grades"`: GPA. Below 2.0 the player is academically ineligible and sits out games.
- `"conduct": "good" / "bad" / "scandal"`: followers and reputation. Bad and scandal cost followers; a
  scandal also ends the player's brand deals. Every wrong-path choice has one.
- `"followers": n` (-20 to +20, scaled by stage), `"followers_exact"`, and `"deal"`
  (`{"id", "name", "kind": "gc" / "range" / "fun", "value", "seasons"}`) for brand deals.
- `requires` can also use `"followers_tier"` / `"max_followers_tier"` (local, hometown_hero, rising_star,
  campus_celebrity, verified, fan_favorite, household_name).

**`"draft": true` versus `"draft": 45`.** Two different things share a name. On a *scenario*,
`"draft": true` means "not written yet" (the graph files use it; never put it in an import). On a
*choice*, `"draft": 45` means Draft Points. The importer rejects `"draft": true` on a choice and any
`"draft"` at scenario level.

**Parties, drinking and peer pressure.** Most college players are under 21, and the game never shows the
player drinking or using anything, at any age.
1. A scene can say there's drinking at a party (that's college), but no choice result shows the player
   drinking, using or getting drunk, and nothing is played for laughs or as a reward.
2. Every party or peer-pressure scene has a clean "no" with its own upside, written so the player isn't
   mocked for taking it.
3. The wrong choice is about the player's decision (staying out until 3 a.m. before a lift, covering for a
   teammate, taking a booster's cash), and its consequences are concrete: the coach finds out, scouts
   hear about it, a strike flag is set. It never describes a substance's effect.
4. A wrong choice may tempt (fun, social, Team today) but always costs something that lasts: negative
   `draft`, a `{coach}` or Team hit, or a flag a later scene reads. It never wins on every number.
5. The blocked-word list (`data/career/content_rules.json`) is unchanged: write around it.

**Mental health.** Pressure, panic, burnout and homesickness are real themes. There is always a healthy
option (a counselor, the trainer, a teammate, family), it is never mocked, and brushing it off is a
choice with a cost, not a moral failing.

**The wrong path.** Bad choices set *strike* flags (`missed_curfew`, `took_improper_benefit`,
`academic_shortcut`... the list is in the design file). A strike opens The Coach's Office; owning it or
deflecting leads to The Pattern / The Second Strike, then The Final Warning; the worst choices set
`character_concerns` (the label scouts and the pros see), and The Long Way Back clears it and sets
`rebuilt_reputation`. Each step clears every strike flag, so only a new strike opens the next one. A
choice that sets a strike must have `"conduct": "bad"` or `"scandal"` (the importer checks).
**Adding a strike** means adding it to `strike_flags` and to the `any_flags` of the four steps in the
design file, regenerating, and re-importing COL_036, COL_071, COL_017 and COL_086 so their choices
clear it too: the importer rejects a step that clears some strikes but not all, and the graph check
warns about one already in the game.

**High school callbacks** are only ever locked choices inside an open scene (`requires` + `lock_text`),
never a gate: a player without the flag still gets the whole scene. The template pre-shapes them.

**Things the game doesn't have.** No redshirts, transfers, bowl games or early draft entry: write those
as other players' stories or as temptations, never as something that happens to the player. As in high
school, never describe a game kick or its result.

## Pros (the PRO_* story graph)

Design: `tools/pro_graph/pro_design.json` (readable table: `PRO_DESIGN.md`; engine facts: `PRO_SCOPING.md`).
Tone: a locker room of flawed adults, a business that treats players as replaceable, loyalty against
the paycheck. Original scenes only: never reproduce a film's characters, lines or scenes.

**Cast in the pros.** `{coach}` (special teams coach), `{holder}`, `{backup}` and Team are new at every
club. `{parent}`, `{sibling}`, `{best_friend}`, `{tyler}` and `{love_interest}` stay. `{love_interest}`
is the partner (and later the spouse); kids appear only in the text (no new cast member, no `rel`).
Agents, advisors, owners and general managers are unnamed and never cast members: write "your
agent", "the general manager", without he/she right after a placeholder.

**Timing works for any age.** A pro career has no fixed length, so scenes gate on age (`requires`
min/max `age`) and on seasons with the current club (`seasons`, which restart at every new club),
never on "your fifth season". Wording must fit every age in the window: "the rookies", "your
leg", not "at twenty-three" or "in your tenth year". Age-banded variants (rookie / prime /
veteran) are separate ids with their own text.

**No hard-coded club, city or league names.** Use "the club", "the city", "the league" until
`{club}` and `{town}` exist (gameplay request R5); then use those placeholders.

**Money.** Glory Cash is the game's only currency: there are no dollars (docs/story_note_savings.md).
A choice can carry `"money"`: whole Glory Cash, positive or negative, within 1,000 either way (a
kick challenge's `on_pass` / `on_fail` takes it too); unlike `glory_cash` (effort rewards, capped
at a few a season) it always applies. A choice with only `money` counts as a change. Scenes can
require Glory Cash in hand: `"requires": {"min": {"savings": 120}}` ("Requires 120 GC in hand") or
`{"max": {"savings": 59}}` (the key keeps its old name). Scale: a season of play earns about 70 GC;
a pro contract pays 45-155 GC a season; the shop's Used Truck costs 140 and a Mansion 6,200; the
balance never goes below 0. Keep the flags later scenes read
(`advisor_stole`, `bad_venture`...) and the stress costs as well, so money is never the only
consequence. Money counts in the dominance check, so a choice that pays more needs a real cost
elsewhere. Amounts in the text stay in words ("a little under half of everything you've
earned"); the card shows the number.

**Closing scenes (the retirement epilogue, R10).** After the last snap the game plays every scene
with exactly `"when": ["epilogue"]` and `"stages": ["retired"]`, once each, by `"order"` (a number,
default 0) and then by id; the card's tag reads "After the game". The list is re-checked after every
choice, so a flag set in one closing scene can open a later one (PRO_E02 sets
`coach_after_football` / `broadcaster_after_football`; PRO_E11 and E12 require them). Signals set at
retirement, before the first closing scene: `hall_of_fame_earned`, one of `hof_first_ballot`,
`hof_inducted`, `hof_finalist`, `hof_ring_of_honor` (exactly one when there's a tier;
`hall_of_fame_tier` is a string, so gate on these), the reason (`retired_by_choice`,
`retired_out_of_football`, `retired_released`, `retired_unsigned`) and `was_dismissed`. A career that
never reached the pros gets the reason flags but no vote, so pro closing scenes also require
`{"min": {"pro_seasons": 1}}`. No follow-ups, kick challenges or suspensions; money is fine. Write
them in the past tense of a whole career and never name the vote's score or a game result. The
pro graph generator writes the drafts (era "E" in the design); fill them from
`tools/authoring/epilogue_template.json`.

**The pro wrong path** has its own strike flags (`pro_strike_flags` in the design: `pro_night_out`,
`pro_bar_fight`...). The team-discipline steps read and clear only those. College flags make it
harsher or more lenient, only through locked choices. Same rules as college: never show the player
using anything, a clean "no" in every pressure scene, and wrong choices tempt but cost something
lasting (retention, `{coach}`, Team, a flag).

**Relationships and temptation (adult, never explicit; confirmed).** The cheating storyline (PRO_155-163) opens
only for a player with a partner (`made_long_distance_work`, `committed_to_relationship`,
`new_partner`, `engaged` or `married`). Each temptation scene is a one-off with an unnamed stranger
(a fan, a sponsor's rep, someone at a hotel bar, a teammate's friend), at one life stage (dating,
committed, engaged, married, married with kids):
- End the scene at the choice. The bad choice cuts to the next morning; the consequences are the
  content. Nothing physical is described.
- At least one clean "no" with its own payoff: walk away and call the partner from the hallway,
  or tell the partner about the advance.
- The bad choice sets the strike `pro_cheated` (and `affair_public` when it goes public), with
  `"conduct": "bad"` (or `"scandal"` if public), `{love_interest}` -10 to -15, retention and
  followers. Sponsors drop the player only if it goes public (scandal).
- Found Out follows: confessing costs now but keeps the door open; lying is worse when it
  surfaces. Breakups and divorce clear every partner flag and set `broke_up_pro` or `divorced`.
- Single players get dating scenes without the cheating framing (PRO_152-154).

The "Content rules (teen audience)" below still apply in full to high school and college. The pro
storyline's adult themes (non-explicit infidelity, a player tempted to bet or to share inside
information, a banned substance offered, a night out at a strip club) are the one exception,
**confirmed**: adult themes in the pros, never explicit, the player never shown using anything,
and the scene always ends at the choice. The blocked words still apply everywhere ("bets" is
fine; "gamble" and "bet on the game" are blocked).

**Suspensions.** `"suspend_weeks": n` sits the player out the next n games, like academic
ineligibility, with a SUSPENDED banner. A whole number 1-3 in high school and college; **up to 11
(a full season) in a scene that plays only in the pros** (engine: `suspend_max_weeks_pro`). In the pros
a suspension carries across seasons; a new stage clears it. Use it only for the worst choices, always
with `"conduct": "bad"` or `"scandal"` (the importer warns otherwise); over 3 weeks is for a serious
step, so give it `"scandal"` or a flag later scenes read (the importer warns otherwise). Usually in a
follow-up scene such as The Search.
Example: `{"label": "...", "suspend_weeks": 2, "conduct": "scandal", "set_flags": {"pro_caught_with_package": true}}`.

**Someone new in a role.** `"recast": ["love_interest"]` on a choice moves the current person to the
player's former people and brings in someone new in that role (known, at relationship 55); from then
on `{love_interest}` names the new person and the flag `recast_love_interest` counts the recasts. It is
for the pros (the Someone New scenes; the importer warns elsewhere). Any cast id except `team` works.
Don't put a `rel` change for the same person in that choice (it would go to the person being replaced).

### Pro writing standard (checked by the lint)

Every PRO_* / pro_* scene meets the college standard or better:
- **Premise: 25+ words** with a concrete situation (who, where, what just happened).
- **Results: 20+ words, aim for 25-35**: a consequence and a beat of feeling.
- **Choices fit this scene**, not a rest / think it through / people triad. Vary which stats and how
  much; use football stats where the scene is about the body or the craft.
- **Spread the cast**: `{best_friend}`, `{tyler}`, `{sibling}`, `{backup}`, `{parent}` and the partner,
  not only `{coach}` and Team. Only give a person a `rel` change if the scene involves them.
- **Vary labels and openings**: no label more than 3 times across the pro stage ("Pass", "Decline",
  "Ignore it"...), no three-word result opening more than 4 times ("You ask the...").

Lint codes: `thin_text`, `thin_result`, `label_repeat`, `opening_repeat`, `stat_pattern` (the same stats,
modifiers and people moved in more than 3 scenes), `rel_balance` (one target over 25% of the pro
stage's relationship changes, or over 35% of one import's).

## Content rules (teen audience)

- No drugs, alcohol, vaping or smoking for the player; no sexual content; no graphic violence; no
  gambling. Parties are fine, but nothing illegal for the player.
- Romance stays sweet: dates, dances, nerves, a breakup.
- Fights: a scuffle can be threatened, and walking away is always an option; no injuries described.
- No slurs or real-world brands, teams or people.
- The importer blocks words from `data/career/content_rules.json` (e.g. beer, vape, gun, gamble).

## Style

- Short. A scenario is read in ten seconds on a phone.
- Specific football and high school details beat generic drama (the snap, the holder's laces, the
  bus ride, film sessions, the guidance counselor).
- Results show consequences, not lectures. Let the stats and later scenarios carry the moral.
- Vary the tone: funny, tense, warm, awkward.

## For an AI writer

Paste this guide, then: *"Fill in category, text and choices for these template entries. Follow
every rule in the guide. Return only the JSON in the same format."* Paste a few template entries
(5-10 at a time works best), then run the importer with `--dry-run` on the result and send back
any errors to fix.
