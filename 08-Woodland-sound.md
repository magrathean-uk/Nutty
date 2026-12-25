# 08 · Woodland sound, day and night

**In the current build.** Each landing reads the moss under the planted grip. The high air sound moves towards a close branch, the scrape follows the struck side and the impact responds to lost speed. The stereo forest recording stays centred. [Listen to a clean climb](Captures/Previews/Full-climb.mp4), [a glancing pass](Captures/Previews/Close-pass.mp4) and [a hit](Captures/Previews/First-impact.mp4). The wood sounds are proxies. Wind bends the outer wood. Its local speed changes the forest bed and both air sounds. The [breeze study](Captures/Previews/Breeze-and-climb.mp4) includes four seconds of the forest before the run. The solid branches stay attached and their bases stay still. The crack marks lost grip.

The [engine comparison](Captures/Measurements/Audio/README.md) caught a loud first attack on reused players. Scaling the contact before scheduling fixed it. The [paced graph test](Captures/Measurements/Wind/test.txt) matched all 398 expected attack windows in software. An [earlier accelerated render](Captures/Measurements/Glide/accelerated.txt) could not match one fallback grip. Night recordings, weather changes, anatomical hind paw contact, creaks from individual bending limbs and real speaker latency remain open.

[Compare the original and closer sound mix](Materials/Wind-Foley/README.md). The listening test reuses the identical footage, lowers the birds and air, and adds soft scratches at actual paw contacts. The extra sources are synthetic candidates kept outside the game bundle.

## What plays now

- **Each step is made afresh.** 12 gestures for each hand and 8 for the pair of hind feet, at three depths of moss, are rendered at the start from the recorded wood hits and from single claws in [the listening study](Materials/Wind-Foley/README.md). Every landing then gets its own pitch, tone, level and place. The bark decides the rest: moss swallows the claws, and a paw on the raised edge of a plate can make it rattle or send a crumb down. The edge is read from the drawn relief.
- **Spacing.** Contacts carry the tick of the run, so two hands reported by one frame keep their distance.
- **Air.** It grows with the pace up to 5 m/s, leans to the ear that a turn puts into the wind, thickens under a limb and opens near a broken top.
- **Wind.** The far crowns follow the gust about two seconds ahead. The leaves near by follow the gust that is here.
- **Rain** is on the crown first. Drops come through a moment later, and drips stay after it.
- **Birds.** The forest bed is 42 seconds of the same recording. Its birds are held level, so that no single call stands out and gives the loop away. A pigeon or dove and two phrases of song, cut from that recording, call far away every 14 to 38 seconds by day. Those species are read from spectrograms and nobody has confirmed them. A jay, a woodpecker's drum and an owl still have to be recorded or licensed.
- **A robin** sings from a perch. Seven recorded phrases are cut where the bird draws breath, and halves are joined anew, a little higher or lower, with pauses of 1.6 to 6.2 seconds. It breaks off within 60 ms when the squirrel comes near. Where the game shows no robin, one sings far off, also in autumn and alone in winter.
- **Sound that has a place.** The robin, a bumblebee, a limb that strains, a gust on its way, single drops and falling snow sound from where they are: distance, side, 3 ms for each metre, and less of them behind the trunk. Headphones get height and depth as well, from `AVAudioEnvironmentNode`. The listening point is the squirrel's head in both views. The bed of the wood stays wide and does not move.
- **Other trees.** A pine hisses, long and high. A birch patters. Claws lift scales off a pine and are lighter and brighter on a birch. The game gives the kind of tree as an amount from 0 to 1, so it can glide over a leap.
- **Snow and ice.** A paw presses powder, breaks a crust, creaks on packed snow or ticks on ice. Snow swallows the claws and the far wood. A thaw drips and brings snow down from other limbs.
- **Seasons and hours.** A full chorus on a spring morning, dead leaves that crackle in autumn unless they are wet, and in winter wind, a robin and little else.
- **Touch.** The phone feels a blow, a break, a landing, a slip and the catch after it. Each pattern is read from the sound that plays, so both have one shape. Single paws are felt only when the phone is not steered by tilt.
- **Start screen.** The wood is heard there too, with the wind and the leaves in front of the birds.
- **Loudness.** The whole aims at −18 LUFS at full speed, for a phone in a room or a train. Steps, scrapes and blows are rounded off at their peaks and not limited together, so nothing pumps. After a graze, a hit or a break the steps give way for a quarter of a second, so that they cannot cover it.

`Game/Tools/sound-film.sh <folder>` renders ten situations with their spectrograms and loudness. `Game/Tools/listening-film.sh <folder>` renders three minutes through the seasons with the game's own graph. Nobody has yet listened to this version on a phone.

## How the endless climb should sound

- Let a short group of acorns make distinct, quiet shell taps. Give a heart two soft beats. Keep them audible over foliage on the phone speaker. A long series must leave space to hear the next limb.
- Speed changes footfall spacing with actual travel and increases passing air. A scrape interrupts that rhythm. A hard catch has a blunt knock, claws sliding down and a fresh bite. Reserve a sharp splitting sound for wood that breaks.
- The Fireball charge gets one short ember sound. Use the break event for the crack, followed by chips hitting lower wood and leaves. No looping roar. A spent charge cannot trigger a second hit sound.
- Follow a gust across a few twig groups. Use their motion and leaf condition to shape rustle and direction. Keep the bed quiet enough to hear a sheltered lull. Preserve wind and distant birds through a tree change. Stop footfalls in flight, then let the new wood announce the landing.
- Test a pickup, break, heavy gust and landing close together. Preserve the event order through a refresh change, pause and resume. Repeat muted to confirm the next safe line remains obvious.

## Listening target

**Close your eyes at the fork.** A breeze reaches the far crown, then rattles the leaves overhead. Four feet patter over moss. A claw catches bare oak. The branch gives a low, dry creak under the hind feet. The patter stops. On the other tree the first claws bite, the wood takes the weight and a dead side twig snaps. A few fragments tick through lower leaves. The animal is already climbing again.

That is one possible landing. A lighter step, an intact branch or a missed grip must produce a different sequence. Ordinary climbs should have plenty of quiet wood.

**Requirement.** The world must sound as convincing as it looks, in daylight and at night, on the phone itself. Use real woodland recordings and recorded materials for the fine detail. Let the [physics](07-Physics.md) decide which sounds happen, where they come from and how they change. The [film study](02-Squirrel-View.md) explains the reference mix. Everything below is a proposal. The game already uses [published recordings](13-Asset-register.md) of wood, a brush and a forest. Nothing has been recorded for it at the scale of a squirrel yet.

## Give the oak a voice

Each nearby branch has a persistent identity, attachment point, size, condition and set of recordings. A dry, dead offshoot and the live bough holding it need different voices. Drive flex from the bend and change in load at the branch joint. A tip travelling a long way in the wind does not, by itself, imply damage.

| Physical event | What to hear | What must stay silent |
| --- | --- | --- |
| Light plant | A short pad contact, then the tiny uneven clicks of the digits that find purchase. Moss softens the attack. A slipping claw scrapes along the grain. | No heavy limb groan from a light step. No extra footsteps between actual contacts. |
| Elastic bend | A brief grainy creak near the loaded fork, responsive to bend rate, direction and load. A slow squeeze can make several small sounds. | A held load should settle. No continuous motor hum. No split on an intact support. |
| Surface gives | A brittle tick under a claw as a loose bark plate gives way. A little grit strikes the next surface down. | The main branch stays structurally intact. No deep break sound or change in route. |
| Fibres begin to fail | A short, uneven run of strained fibres from a weakened section. Space the ticks with actual increases in damage. Let the bend change visibly. | Resting at the same load, hovering around a threshold or turning the camera cannot replay the damage. |
| Twig or limb separates | One distinct snap at the fracture point, a short resonance in the attached wood, then a separate leaf shake and any real collisions of the falling piece. A thicker split can tear for longer. | No second snap when the piece lands. A collision with another twig needs its own contact. |
| Unload and rebound | A separate release creak, leaves brushing, then decay. Let a stiff branch finish cleanly. | Avoid reversing the loading recording or repeating an identical ring on every bounce. |

The branch’s **3.1 Hz** example in the physics plan describes visible motion. Use it to modulate rustle and strain. The frequencies we hear come from the material recordings and short resonances. [Zheng and James’s contact sound research](https://www.cs.cornell.edu/projects/Sound/mc/) is useful for the distinction between a collision exciting a body and continued friction. Start with recorded responses triggered by those forces. Reserve extra synthesis for cases where the recordings fail to follow the movement.

**One cause for each sound.** Select the contact family from the surface. Use normal impulse to choose the recorded weight of the attack. Drive the scrape from loaded sliding speed and end it when the paw sticks. Use a small dead zone and different start and stop thresholds on continuous creaks so tiny solver movements stay quiet. If a single recorded strike already includes the pad and claws, omit the extra layers. A distant break should be quieter and less bright than the same event overhead.

**Branch sound test.** Load the same fork slowly, then quickly, then hold it still. Jump from the firm part and from farther out. Repeat with a pre-weakened dead twig at the edge. Only the last variant is set up to break. The playable support remains safe. Record which fibre event caused each audible crack. A miss should leave the receiving branch quiet apart from wind.

## The same wood after dark

Use **a British mixed wood in early autumn** as the first listening reference. Return to the same positions at different hours in spring, summer and winter. Keep the tree line and distant geography recognisable. Treat this location as an art choice.

| Light | What changes in the distance | What remains close |
| --- | --- | --- |
| Before sunrise into dawn | Begin with air and occasional movement, then a single robin at a fixed perch. Let other calls arrive from different depths with gaps between phrases. Keep the full spring chorus for a spring setting. | A claw finding a ridge, the first brush of fur through the hollow and the soft compression of damp litter if the wood is wet. |
| Daytime | Broken phrases from the canopy, leaf movement at different heights, a distant wingbeat and long stretches with no bird nearby. A sheltered side sounds different to the windward crown. | Paw rhythm, claw slip, the changing support, breathing after effort and the brush of fur on a near miss. |
| Dusk | Let the last day calls finish. Thin them gradually. Move attention towards the crown moving in gusts and occasional falling litter. Allow a distant owl only where the recording and season fit. | Keep the same grip and landing level. A quieter background exposes the finer scrapes without boosting them. |
| Night | A distinct field recording with sparse canopy motion, a leaf catching lower down, a distant nocturnal call with a plausible reply, then space. Some minutes should have no call at all. | Fine breath, coat against bark, stem flex and a very clear local snap. Entering the hollow draws the exterior towards its opening. |

The [RSPB’s robin account](https://www.rspb.org.uk/birds-and-wildlife/robin) and [Woodland Trust’s guide to owl calls](https://www.woodlandtrust.org.uk/blog/owl-call-identification) support the seasonal choices. The [Natural History Museum](https://www.nhm.ac.uk/discover/uk-squirrel-behaviour-what-when-and-why.html) describes red squirrels as active by day. Use daylight for the first climb. A moonlit ascent is a deliberate variation with the same branch-dodging rules.

Use one simulated time of day for the [light](06-Photorealism.md), wildlife activity and background sound. Test the same route at each setting, plus a continuous dusk transition. Keep each minute believable. Avoid racing through a whole day on a single ascent. A player can experience either setting regardless of device time.

- **Continuity.** Fade the shared air and foliage gradually. Let an individual bird finish a phrase before it leaves. Keep perches in world space across turns. Keep distant ambience continuous across camera boundaries and ordinary retries. In a repeatable listening test, reset its phase with the replay.
- **Weather.** A single travelling gust drives leaves, bend, tail and sound. Account for shelter, leaf density and relative air speed. Choose damp recordings from actual surface wetness. Night alone cannot make dry bark wet.
- **Restraint.** Keep music off for listening tests. Avoid a permanent cricket track, a loud owl on every jump or a bass hit on every landing. If a recognisable call is already in the ambient recording, keep it out of the separate wildlife layer.

## Hear the branch you just missed

Use the wood and foot recordings once captured to separate a clean pass, a fur brush and a hard collision. A clean pass needs no artificial whoosh. Moving from oak to pine, let each paw switch material on its own contact. Keep the last sound on the old tree in place as the new tree comes underfoot.

A [nearby animal](10-Wildlife.md) owns its call, movement and landing sounds. Finish or interrupt the call as the animal reacts. Leave the twig release at the perch and move the wingbeats with the bird. A bee only buzzes nearby when active. A silent predator is plausible. Keep these sounds within the four wildlife voices. Treat four as a ceiling for the combined bird, insect and animal layers. Never use a warning sting or a second copy of the same recognisable call in the background.

## Hear the weather change

The [weather and seasons plan](09-Weather-and-seasons.md) supplies the wind, shelter, wetness, retained snow and moving leaves. Treat distant weather as a continuous recording, nearby material changes as local layers and single contacts as events. A listener should be able to follow a shower from open crown to sheltered collar to hollow without hearing the recording restart.

| Source | Continuous sound | Local events |
| --- | --- | --- |
| Rain | Mix broad rainfall with distinct recordings of drops on a full crown, bare wood and litter. Use the rate actually reaching each surface. In the hollow soften distant rain and keep the entrance directional. | A large drop on the lip, a trickle over rough grain and the intermittent fall from a saturated leaf. Direct impacts end first. Stored drips can last longer. |
| Wet bark, moss and fur | Let movement against damp fibres soften the brush. Use the pad’s actual sliding speed for the wet scrape. | A short squeeze under load, a wet leaf peeling, fresh contact with exposed bark and droplets shaken from the coat. No splash where there is no standing water. |
| Wind | Blend exposed air, sheltered air, leaf rustle and bare twig movement by position, relative air speed and remaining leaf cover. Let the gust move past the listener. | A twig rubs at a real contact. The joint creaks with changing load. The squirrel hears a rush only with relative air movement. |
| Falling leaves | A gust through a full crown has a broad rustle. Let it thin out as the crown empties. | Give only nearby audible blade contacts separate events. A flutter can brush a twig, hit litter, become pinned, then peel away. A silent fall through open air is valid. |
| Snow, ice and thaw | Let light snowfall be nearly silent. Where the ground and nearby surfaces have substantial soft cover, test less reflected sound. Restore harder reflections on a refrozen surface. | Powder presses, a crust gives once, claws scrape exposed ice, a clump brushes a lower branch and meltwater taps the lip. Repeated steps use the compressed track. |

[NSIDC’s snow acoustics overview](https://nsidc.org/learn/parts-cryosphere/snow/science-snow) distinguishes substantial fresh cover from hard surfaces after refreezing. Keep this local to the reflecting surfaces. A dusting on one bough cannot muffle the entire woodland. Keep direct claw and fracture sounds intelligible.

**Listen through the year.** Record spring calls between showers, a full summer canopy in gusts, autumn leaf fall over dry and soaked ground, and a bare winter crown both with and without snow. Match wildlife to the season, hour and site. Reduce competing background detail if it masks a slide. Keep the quiet intervals that reveal individual contacts.

## Record the sounds at squirrel scale

| Future recording session | Material to keep |
| --- | --- |
| Woodland | Several uninterrupted minutes per light condition, in matching shelter and exposure. Use a stable stereo pair, wind protection and quiet handles at both ends. Capture the hollow mouth and open crown perspective separately where feasible. Log time, season, wind, species and distant human noise. |
| Weather | Record rain at the crown, under shelter, in the hollow and after it clears. Capture matched dry and wet scrapes, leaf peel, soft snow, compacted prints, breaking crust, clump impacts and drips. Keep wind on foliage separate from microphone buffeting. |
| Wood | Use permitted fallen material and a small controlled rig. Record green and dry specimens of several diameters, slow and abrupt loading, held tension, unloading, fibres tearing, clean snaps and falling debris. Record a close air microphone and a more distant one together. A contact microphone can isolate vibration for a quiet supporting layer. Check alignment and polarity before combining them. |
| Paws and body | Small weighted pads and fine hard tips on the same bark, moss, loose plates, dry litter and damp litter. Capture a catch, a slide and a release separately. Check scale against genuine squirrel reference. Reject heavy human steps, oversized animal panting and fingernail taps that sound like typing. |
| Cargo and shelter | A real acorn rolled, caught, rubbed against fur, tapped on bark and dropped onto bedding or other nuts. Record the hollow response with a short known sound inside, at the lip and outside. Keep the first contact separate from the roll. |

Preserve unprocessed 24-bit, 48 kHz WAV masters as a starting choice, consistent with the [Macaulay Library’s recording guidance](https://www.macaulaylibrary.org/qualifying-recordings-for-macaulay-library-contests/). Keep source permission, location category, distance, material, intensity and gain with every take. Use original or cleared material. The linked examples are listening and research references.

Start with at least six genuinely different takes for frequent contacts at each useful force level. Avoid the most recent two on that surface. Keep the same wood tone on each branch across strikes. Seed variation from the run and source identity so the same recorded inputs can reproduce an exact listening test. Keep audio randomness independent of gameplay. Choose by material and impulse before adding slight variation. Compare quiet, normal and hard strikes at matched listening volume. If a tiny twig resembles a rifle shot, change the source recording.

## Make it sound close on an iPhone

**Perspective.** Place the listening point near the squirrel’s head. Use a stabilised heading in both views. Blend orientation through turns. Pulling the camera behind the squirrel must not shift the listening point through the tree or restart a sound. Keep small paw offsets near the centre and the initial impact strong in mono. Put a breaking twig at its joint. Move the detached piece with its trajectory. Let a bird remain audible behind a trunk with reduced upper detail. Keep the stereo background broad and free of obvious moving sources.

**Distance and shelter.** Use the film’s approximate 343 m/s for a first comparison. A visible break 17 m away reaches the listener roughly 50 ms later. A branch 30 cm away adds under 1 ms. Apply this delay once to distant transients. As the animal enters the hollow, narrow the exterior towards the entrance and soften the high frequencies. Blend to short wooden reflections for the nearby paws and acorn. Leave their direct attacks clear. Check a slow move in and out for sudden changes in tone.

**Mix.** Give separate controls to close effects and woodland ambience, plus a reduced dynamic range option. Preserve the gritty middle of a crack on a phone speaker. Audition the low thump and upper splinters independently. Keep headroom for a hard impact over a gust. Briefly ease competing leaves only when necessary. Avoid pumping the whole wood with every stride. Give steering, the gust and a failing twig visible cues with sound and haptics disabled.

### Keep sound independent of frame rate

1. **Event time.** Every strike or split carries a run identifier, simulation tick, fraction of the tick, source and contact identity, surface, position, impulse or slip speed and a sequence number. Process the event once. Continuous bend and wind use smoothly changing values. A held contact produces no new impact.
2. **Audio clock.** At exactly 48 kHz, 120 physics ticks per second give 400 audio sample frames per tick. An 80 Hz picture spans 600 sample frames and a 60 Hz picture spans 800. At 90 Hz the nominal interval is 533⅓ sample frames. Use event timestamps to avoid cumulative rounding error. Two contacts 5 ms apart are 240 sample frames apart. Preserve that gap even when both reach audio in one graphics update. Convert from event time using the actual output rate and a common host-time origin. Map the event to the expected presentation of the contact, including the measured route delay. If the target has already passed, play a fresh impact at the earliest writable point and count it as late. For a batch of recent contacts preserve the relative spacing within the batch. Schedule using [AVAudioPlayerNode](https://developer.apple.com/documentation/avfaudio/avaudioplayernode) or an equivalent mixer. Never delay input or predict a crack before it happens.
3. **Playback.** Start with [AVAudioEngine](https://developer.apple.com/documentation/avfaudio/avaudioengine), pooled players, mono sources into [AVAudioEnvironmentNode](https://developer.apple.com/documentation/avfaudio/avaudioenvironmentnode) for positioned events, and a separate stereo ambience path. Check [source modes](https://developer.apple.com/documentation/avfaudio/avaudio3dmixingsourcemode) on speakers and headphones. Predecode frequent short contacts. Stream long recordings ahead of use. Keep allocation, locks, logging and file access off the real-time render thread.
4. **Route changes.** Start with the [ambient audio category](https://developer.apple.com/documentation/avfaudio/avaudiosession/category-swift.struct/ambient) to respect Silent mode and allow other audio. Request a preferred format, then [check the active settings](https://developer.apple.com/library/archive/qa/qa1631/_index.html). Log sample rate, [buffer duration](https://developer.apple.com/documentation/avfaudio/avaudiosession/iobufferduration) and [output latency](https://developer.apple.com/documentation/avfaudio/avaudiosession/outputlatency). On [route changes](https://developer.apple.com/documentation/avfaudio/responding-to-audio-route-changes) or [interruptions](https://developer.apple.com/documentation/avfaudio/handling-audio-interruptions), recheck them, refresh the clock mapping and discard stale events. Pause on device removal or interrupted play. Rebuild only the continuing wind, strain and ambient state at the resumed pose. Resume deliberately. Do not replay a queued snap through the speaker after headphones disconnect.

### Bound the cost

Start with **24 simultaneous playback voices**, counting each active layer. Reserve eight for contact and breakage, four for the animal and cargo, four shared by nearby foliage and weather, four for wildlife and four for ambience including transitions. Trial at most eight fully spatialised sources at once. Prioritise the active support, the break and nearby movement. Fade a distant call or combine a patch of rustle first. Vary the cap only after profiling.

A gust in heavy rain must fit the same allowance. Reserve a contact voice for the active paw slip and another for fracture within the eight contact voices. During a dusk shower try two ambient voices for the time-of-day blend and two for open and sheltered rain. Use grouped rustling and patter for the rest. Group distant drops, flakes and leaves by material and area. If overloaded, fade a distant call or decorative rustle before losing the sound of the grip.

For scale, 100 mono clips averaging 0.35 s each at 48 kHz in 32-bit float occupy about **6.4 MiB** decoded. Four minutes of stereo at that format would take about **87.9 MiB**. Stream the long beds. Measure decoder, buffer, reverb and engine overhead separately.

The [Metal budget](05-iOS-Metal.md) covers sending events from the game. Audio rendering has its own recurring deadline. At 48 kHz a 256-frame buffer lasts **5.33 ms**. Use the device’s actual buffer size for the test. Measure the busiest mix with [Audio System Trace](https://developer.apple.com/documentation/audiotoolbox/analyzing-audio-performance-with-instruments) while the forest runs. Require zero audible glitches, zero render overloads and sustained 60 fps together.

## What earns approval

| Test on the proposed phones | Pass condition |
| --- | --- |
| Blind wood test | Hide the picture. Compare a light grip, loaded healthy branch and twig separation, using previously unheard takes. In ten randomised trials per listener, aim for eight correct. Record which pair is confused. Repeat on the speaker and headphones. |
| A single crack | Load, hold, unload and cross the same damage threshold repeatedly. An intact hold stays quiet after settling. One severed twig gives exactly one snap. Impact, leaves and settling remain separately traceable. |
| Day and night | Compare matched 20-second excerpts with the same input, wind and output level. Remove the most obvious owl or bird call. Listeners should still distinguish day and night and recognise the same place. Run a slow dusk transition and a ten-minute repeat check. Reject an audible loop seam or conspicuously identical call sequence. |
| Timing | Compare logged events to isolated mixer output. The 5 ms test pair retains its spacing within one sample frame offline. For the phone speaker, record the display and sound on a common clock with a synchronised test marker. Aim for p95 absolute mismatch within 33 ms over 30 nearby strikes. Account for recorder delay. Report Bluetooth results separately. |
| Speaker, mono and mute | Compare phone speaker at low and ordinary volume, mono fold-down, wired or USB audio and Bluetooth. The bite of a crack, the release and the following paw must remain distinguishable. With sound and haptics off, both routes still meet their warning windows. |
| Weather | With the picture hidden, compare rain in the open, under the collar and in the hollow. Compare dry leaf, wet peel and uncovered bark, then fresh snow, a reused print and hard crust. Verify the slip and fracture remain clear on the phone during the loudest gust. |
| Stress and recovery | Run the 20-minute warm test with a gust, foliage, landing and twilight overlap. Include interference from other audio, a call, unplugging during impact, a retry and injected render stalls. No clicks, duplicate events or stale sounds. Record actual latency, lost voices, overruns and frame times by route. |

**First listening session on the phone.** Compare a near miss, a scrape and a solid hit on the [single oak](12-Development-plan.md). Use dry claw taps, a short drag, a dull impact and quiet air. A fixed limb should never snap merely because the player passed it. The [source recordings](13-Asset-register.md) give audition material. Record close claw and live bark contacts separately. Listen with the screen covered, watch muted, then combine picture and sound. Repeat in chase, on pine and with wildlife only as those phases arrive.
