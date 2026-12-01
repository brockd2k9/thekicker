# The `money` field: Glory Cash, no dollars (for the story session)

Glory Cash is the game's only currency. There are no dollars and no savings any more (save
version 18 drops old saves' dollar savings; they were a score that could never be spent). Rules:
`scripts/career/choice_cash.gd`.

## What the game does
- Pro contracts pay Glory Cash at each season end (`data/career/progression.json` "contracts": the
  league minimum 45 GC a season, a round-1 rookie 155, re-signs 48 + 2.4 per standing point past 50).
- A choice's `money` is Glory Cash gained or spent. A gain is paid like any Glory Cash (source
  "Money") and, unlike the choice's own `glory_cash` (effort rewards, a few a season), always
  applies. A cost bigger than the balance takes what's there: the balance never goes below 0, and
  the choice card shows the capped amount.
- Shown: "+15 GC" / "-24 GC" chips on choice cards and results.

## Fields
| Where | Field | Value |
|---|---|---|
| A choice, or a kick challenge's `on_pass` / `on_fail` | `money` | Whole Glory Cash, positive or negative, -1,000 to 1,000. A choice with only `money` counts as a change. |
| `requires` (`min` / `max`) | `savings` | Glory Cash in hand (the key keeps its old name). `{"min": {"savings": 120}}` locks with "Requires 120 GC in hand"; `{"max": {"savings": 59}}` reads "under 60 GC in hand". |

Scale: a season of play earns about 70 GC; the shop's Used Truck costs 140 and a Mansion 6,200.

## The conversion
The written scenes' dollar amounts were divided by 16,667 (the old league minimum, $750K, = 45 GC,
the same rate as contracts) and rounded, never to 0: `python3 tools/convert_money_to_gc.py` (files
get `"money_units": "gc"`, so they're never converted twice). The median choice moved -$60K and now
costs 4 GC; the biggest are +150 and -96. Scene text that mentioned dollars ("twenty dollars a
sheet", "top dollar") was reworded: Glory Cash where the amount matters, no currency where it was
pocket change.
