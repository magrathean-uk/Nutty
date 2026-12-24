# 04 · Nutty

**Look up. Run. Dodge the next branch.** You are a red squirrel sprinting up a trunk. The bark races down past your forepaws. A thick limb juts out on the left. Steer right, skim its edge, then cut back through the next opening. Most of the run should feel exactly this simple.

**Phone feedback · 23 December 2026 · plan only.** Make the main climb endless. Keep the [18 m oak](Game/Gameplay.md) as a repeatable practice course and performance test. The current app stops there. All changes below are proposals. The [historical comparison](01-Nuts-history.md) separates the early iOS game from the ideas here.

## The run

- **Stay on the tree.** Automatic climb, first person, portrait. Tilt around the full trunk. Return to neutral to hold your new line. Show the solid collar at a branch base and the open bark beside it. Leaves can brush past without costing a hit.
- **Choose a line.** A short trail of acorns bends around the outside of a fork. The inside gap is easier. From both lines the next choice is visible in time. Sometimes the best move is to leave the last acorn behind.
- **Keep climbing at the crown.** Follow a rising bough to a short automatic leap or run across touching limbs. See the landing before committing. Carry the score, hearts, unspent Fireball, pace and tilt calibration across. No results screen, loading break or jump button.
- **Beat your previous run.** Keep one main number, metres climbed. Give the previous best a small tick beside the height readout as it approaches. Let it slip below as you pass. Keep the view of the bark open. On the final loss show cause, metres, prior best, trees reached, acorns and one-tap retry.
- **Keep it smooth.** [Aim near 90 fps](05-iOS-Metal.md) where supported. Try 80 on iPhone ProMotion and keep 60 as the fallback. Keep physics at 120 Hz. [Test the tree in motion](06-Photorealism.md), especially where a moving paw crosses a deep furrow and leaves cast broken light.

## What to collect

These numbers are starting points for a playtest. Everything activates by contact. Keep tilt as the only action during the climb.

| Find | Proposed effect | What the player sees or hears |
| --- | --- | --- |
| Acorns | Three to five in a short curve. Each counts once. A complete group earns one extra acorn. Save a separate acorn best so a short, skilful run can still set a record. | Real cups, polished shells and a contact shadow. A light shell tap rises through the group. Leave the safe way visible without a trail. |
| Heart | Restore one of three hearts. At full health it counts as one acorn. | A heart-shaped red seed pair and a soft double beat. Show the filled heart at the screen edge. |
| Speed | Build towards 1.25× for up to three seconds including the ease in and out. Another pickup refreshes the time, with no multiplication. Keep steering responsive and collisions live. | A swept pair of winged seeds. Faster footfalls and air, a short shrinking mark at the edge. Keep the lens stable. |
| Fireball | Carry one charge until the next square hit on a blocking branch. Punch through once with no heart loss and keep the line. A graze leaves the charge intact. A spare converts to one acorn. | A glowing ember in a split husk. At impact, expose pale torn fibres, send a few chips outwards and play one sharp crack. Keep the gap visible. |

Fireball is a deliberate moment of fantasy. The woodland still responds physically. It clears the obstruction in the running line. The trunk, supporting limb and landing stay intact. No spreading fire, firing button or combat. Make each pickup recognisable by shape when muted or viewed in greyscale.

**Three hearts to start.** A scrape costs speed. An unprotected direct hit takes one heart and cancels Speed. If a heart remains, catch a real hold below the branch, show the open side, then climb again. Give the player a clear steering interval. Charge the same blow once. A Fireball resolves before heart loss. Reaching zero hearts ends the run. On the first route every transfer has reliable support, so missing an optional reward never causes an instant fall. Test gaps with a lower catch before adding harder transfers.

**Keep the screen quiet.** Show metres and a compact row of hearts. Speed and a held Fireball each get a small mark while active. Show the acorn tally briefly on collection. On pause freeze pickups, wind and clocks. On resume settle tilt, count in and restore the same view. Keep the current quick retry. Store the existing oak best separately from endless records by difficulty.

## One hand

| Candidate | Behaviour | Watch for |
| --- | --- | --- |
| **Tilt, default** | Tap Start climb. The usual hold of the last second is neutral, with no holding still. Use a 2° dead zone and full turn near 15°. Steer by rate. Offer recentering while paused. | Check drift, direction reversal, reclined play and both hands. Pause on motion loss. |
| Thumb drag, available now | Drag left or right across the bark. Release to brake. Test small thumb movements near the edge. | Keep system gestures clear. Check that a player can complete every crossing without motion sensors. |

Both feed the same turn demand. Holding right always moves towards screen right while attached. Do not reverse the input when the camera crosses a seam. During a committed jump keep the receiving limb in view. Preserve the steering sign and tilt calibration on landing. Let the feet take the load before steering builds back up on clear bark.

## Two views after the endless climb works

| View | What the player sees |
| --- | --- |
| **Eyes · default** | Look up along the trunk, pitched just enough towards the bark to judge the line. Front claws enter the bottom corners on contact. The next solid branch and its open side dominate the view. Let bark motion convey speed. Keep head bob slight and avoid rolling the screen. |
| **Chase** | Pull behind and slightly above the shoulders. Keep the chest near 65% of screen height. Show the whole animal and the upcoming turn. Frame the tail clear of the gap. |

Tap the camera icon to switch during a run. At a branch, in flight or on a difficult landing, keep the request pending until both views have clear space. Show the pending state on the icon. Another tap cancels it. Leave a clear stretch between branch groups for the switch. The pause menu offers the same choice. Remember the last applied view. No camera change should release a held turn, move a paw, replay an impact or reset the score.

Keep the selected view through a tree crossing. No forced cuts, wildlife close-ups or sudden turns to look at a bird. With Reduce Motion keep the perspective steady, remove bob, avoid speed zoom and switch views on clear wood without a sweeping camera move.

## Different trees change the line

Prove the transfer between two differently shaped oaks first. Then compare [an old spreading oak, a leaning oak at the edge of the wood and a storm-damaged tree](16-Fur-and-forest.md). Follow with a pine and then birch. Keep a natural chestnut coat, cream chin and dark feet against all three kinds of bark.

| Tree | How it plays | What gives it away |
| --- | --- | --- |
| [English oak](https://www.woodlandtrust.org.uk/trees-woods-and-wildlife/british-trees/a-z-of-british-trees/english-oak) | A broad, uneven trunk and heavy side limbs. Early gaps are wide. Later collars invite a long sweeping turn. | Deep furrows, lobed leaves, a dark branch base and a short woody claw bite. |
| [Scots pine](https://www.woodlandtrust.org.uk/trees-woods-and-wildlife/british-trees/a-z-of-british-trees/scots-pine) | A straighter stretch for short changes of direction between staggered tiers of branches. Leave a clear passage in every tier. | Orange-brown plates higher up, needles in the wind and persistent winter cover. |
| [Silver birch](https://www.woodlandtrust.org.uk/trees-woods-and-wildlife/british-trees/a-z-of-british-trees/silver-birch) | A narrower trunk with offset forks. Limit the turn rate so the reduced radius cannot spin the view. | Pale peeling bark, dark markings and finer twigs. Check dark branch edges against snow. |

Use actual local bark and [weather](09-Weather-and-seasons.md) for grip. A rough crack may hold when a wet leaf slides away. One tree species can appear at any difficulty.

## Crossing to the next tree

Show the destination trunk above and to one side for at least **1.5 seconds before the last safe choice**. Steer onto a rising limb. A broad, overlapping bough provides the easy route. Show its unbroken surface and the bark of the next trunk together. On selected forks a short gap offers a faster line. Leave the easier connection visible. Both lead back to upward running.

On a continuous connection, run paw by paw from one support to the next. For a gap, the hind feet push, the supporting limb unloads and the receiving branch bends on contact. A short jump can become a pull-up or a lower catch. The [physical flight](07-Physics.md) decides the outcome. Wind can affect it. No extra timing gesture.

Keep the destination in frame. Carry direction and speed across the join, then leave at least one second of clear climbing before the next warning starts. Every legal approach has a way across. At the first crossing make the leap automatic from a wide take-off, with a lower overlapping bough in reach. A cautious player can stay on connected wood throughout.

**Make the forest last.** Prepare the next landing and a spare connection before the choice appears. Use a tested overlapping bough if a generated leap fails its reach or visibility checks. Vary time on the tree, slope, species, direction of transfer and branch clusters. Let the woodland rise, dip and turn along a hillside. Each tree has its own believable height. Never end the run because a generator ran out of wood.

**Score fresh metres climbed.** On each new trunk start at the first secure landing. Add only the highest supported vertical gain above that entry on resting wood. Keep the sum from finished trunks. Horizontal travel, falling, free flight and wind earn zero. A lower catch on the current tree leaves its previous high point in place. A return to an earlier section cannot claim it again. For example, climb 24 m, land 2 m lower on another oak and climb 6 m. The display reads 30 m. Slip 1 m and regain it. It still reads 30 m.

## Easier or harder

Choose before starting. These are first tuning values, relative to a comfortable Standard run. Measure warning time from a continuously visible cue to the **last input that still works**, including the animal’s turn and grip limits.

| Setting | Climb pace | Branch pattern | Minimum dodge warning |
| --- | --- | --- | --- |
| Easy | 0.8 × | Wide gaps, single branches and long recovery stretches. Broad tree connections. | 1.3 s |
| Standard | 1.0 × | Staggered branches, occasional reversals and an optional short leap. | 1.1 s |
| Hard | 1.15 × | Closer pairs and tighter lines. More frequent changes of direction. | 0.9 s |

Keep the same gravity, claw reach, steering direction, contact shapes and wildlife behaviour. Reject a pattern if the second branch cannot be avoided from a valid first dodge. On wet bark, in deep snow or when the crown is bare, preserve an attainable line in both views. Test muted.

## How a long run gets harder

Keep the first two dodges familiar. Vary the next groups and the approach to the crown. Start with single turns, then a return turn, a pair that rewards holding the line and a choice between a wide gap and an acorn detour. Follow a tight group with a clear stretch. Once the minimum warning is reached, change the pattern and tree shape. Keep the time to react.

Avoid offering a heart after every mistake. Test one on the second tree, then space later chances so a player who ignores the branches eventually runs out. Keep hearts off blind corners and leave room to dodge after collecting. A new run gets a fresh sequence. Retain the same opening for teaching and a fixed seed for verification.

## First minute to try

A sample route for tuning at Standard pace. The timestamps describe a clean run. Trigger cues from position and remaining decision time.

| Time | What happens |
| --- | --- |
| 0–8 s | Read a broad opening and follow the first acorns. Turn back for the next fork. No tutorial panel. |
| 8–13 s | Choose the easy gap or a curved trail around a cracked stub. A player who took a hit can recover. Pass 18 m and keep going. |
| 13–20 s | Spot the next trunk. Take an easy crossing near 24 m. Feel the launch, the quiet in the air and the first weight on new bark. |
| 20–32 s | Pick up a heart on clear wood. Try Speed on an open run with a broad bend. A second crossing can be a short run along touching branches. |
| 32–45 s | Find Fireball before a split limb. Stay straight to break through or dodge and save it. Both exits lead to open bark. |
| 45–60 s | Read a new combination, with a trail tempting a longer turn, another crown and a chance to pass a previous best. Keep going after the minute. |

Later, try one optional goal between runs, such as reaching three trees without losing a heart. Test whether players willingly restart before adding longer progression. Keep story, delivery, a mist race, shops, online competition and paid retries outside the first [development phases](12-Development-plan.md).

## Practise the fork you missed

**Optional experiment.** Keep **Retry** as the main action. After a run ends on a branch, offer **Practise this fork** beneath it. Start on the last clear stretch before the turn. Restore the approach speed, heading, wind and branch positions, settle tilt and hand control back early enough for the full warning. If the lead-in is too short, start one fork earlier. Keep practice separate from records, hearts and earned acorns. A fresh attempt always starts at the base.

Try this first on the 7.6 m reversal. After a miss, let the player see a small strip of unwrapped bark showing their path and the side of the limb they clipped. Centre the strip on the impact so a turn through the wrap stays continuous. Keep this off the live view. Test the practice button on its own before adding the strip.

The useful result is a player correcting the turn on their next full climb. Compare that with a normal restart. Drop the extra screen if it slows down retries or if people only learn to pass from the practice start.

## Ideas to keep after the first phone trial

**23 December 2026.** First try two or three trees in a minute, an inviting detour, a clean jump and a branch bursting into splinters. Keeping the player looking up takes priority. Save the following for separate trials once that minute earns a retry.

| Later idea | What to try |
| --- | --- |
| Personal records and friends | Keep local lifetime metres, trees crossed, acorns, clean dodges, hits and longest clean stretch. Try optional Game Center friends’ marks next to the height readout. Keep offline runs available. |
| Challenges | Offer one at a time, such as completing two trails on different trees in one run. Put progress between runs so the bark stays clear. |
| Earned rewards | Let acorns unlock natural coat variations first. Consider another squirrel species after its movement and scale have references. Keep ranked runs comparable. Leave a shop for a separate decision. |
| Shield | Try a single protected hit with a slowdown only if testers need another recovery option. Distinguish it from a heart refill and a Fireball that breaks the branch. |
| New stretches | Try wet oak in shadow, frost on a high exposed limb and a quiet patch of old fire-scarred wood. Give each a distinct grip, sound and warning before the footing changes. |
