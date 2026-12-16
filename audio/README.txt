Drop optional sound files here (.ogg/.wav/.mp3):
  kick, snap, catch, good, miss, block, net     (kick scene; net = ball into the warmup net)
  ui_tap, achievement, run_over                (menus, toasts, Challenge results)
  music                                        (old single track: now the menu fallback)

Situation music goes in audio/music/ (see audio/music/README.txt).
  ui_confirm, ui_locked, ui_transition          (UI: primary buttons, locked choices, screen change)
  stat_up, trait_unlock, week_result           (Career: stat changes, new trait, final score)
  result_good, result_miss, game_winner        (kick result banner stingers)

Sound effects now in this folder:
  kick.wav, achievement.wav, trait_unlock.wav   the owner's own files
  everything else (.wav)                       synthesized by tools/audio/make_sfx.py
                                               (original, made from code; rebuild with
                                               python3 tools/audio/make_sfx.py)
Replace any synthesized one with a recorded sound of the same name whenever you like
(an .ogg of the same name wins over the .wav). tests/test_sfx.gd fails if the game
plays an event that has no file here.
