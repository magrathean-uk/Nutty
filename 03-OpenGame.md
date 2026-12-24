# 03 · What OpenGame adds

**Borrow the production method. Keep the game native.** [OpenGame Create](https://opengame.io/create) is a guide for people building and publishing browser games with coding agents. For Nutty, the valuable parts are how to specify a small playable scene, compare it against a visual reference and improve it through repeated play.

Public pages checked 22 December 2026. The guide’s sample prompts ask an agent to install tools, set up an account workflow and deploy. Those are examples on the site. No setup, installation, sign-in, asset order, hosting or publication was performed.

## What the page offers

| Area | What is on the site | Decision for Nutty |
| --- | --- | --- |
| Start | Different prompts for a new browser game and an existing project. A coding agent does the work locally. | Start from a written description of a single ascent. The project already has its platform and art direction. |
| Models | The team favours Claude for games and recommends Astra or Sol among OpenAI models. It offers informal guidance about effort settings. | Treat this as editorial judgement. Neither the site nor this film is a controlled comparison of native iOS games. Judge a candidate by the same playable route on the same phones. |
| Engines | Three.js is its suggested entry point. Other examples include editor-based engines and Kaigen. The [engine documentation](https://docs.opengame.io/engines/overview) explains the supported web exports. | Swift, MetalKit and Metal are the shortest path to evidence about touch, tilt, GPU cost and sustained speed on an iPhone. A web prototype would leave those questions open. |
| Visual production | Examples start from a video or coherent concept art, then create assets and clean up pivots, size, topology and animation in Blender. | The film already supplies a visual target. Build a small set of original assets with measured scale. Compare them from the actual player camera. |
| Sound | The guide stresses sound early. Some sample projects use an external service for finished effects. | Compare a clean pass, a scrape and a blocked turn on phone speakers. Repeat in daylight and at night. Keep the original or cleared recordings local. |
| Iteration | The examples include a short game brief, one job at a time, camera-matched comparisons and play after each change. | Keep the world seed, camera, input recording and device constant. Change a single variable. Test the result from a fresh start and a retry. |

## What deployment actually means

[OpenGame’s overview](https://docs.opengame.io/overview) describes a private preview for each uploaded release, a game page, discovery and an SDK for player identity, events, achievements and scoring. Private preview still means uploading the build. The native plan requires none of these services.

- The [packaging guide](https://docs.opengame.io/guides/packaging) covers static browser exports. The [limits page](https://docs.opengame.io/reference/limits) requires a root `index.html` and lists `.ipa` among rejected file types. A native iPhone archive cannot be submitted through that route.
- Mobile support there means browser controls and layout. Desktop play is also part of the documented workflow. It would need a distinct renderer, input design and performance checks.
- Its standard bundle limits include 4 GiB zipped and 5 GiB unpacked. These are upload limits. They say nothing about working memory or frame time on an iPhone.
- OpenGame’s restrictions on ads, payments and account prompts belong to that platform. No business model is assumed for Nutty.

A playable web teaser could be a separate project later. It would share a brief and original source art where suitable. It would not validate Metal performance. There is no reason to maintain two games during the first experiment.

## What the Astra example proves

OpenGame links to [fal’s Astra walkthrough](https://fal.ai/learn/tools/how-to-build-a-game-with-gpt-6-astra). Its author describes an indoor browser stealth game with rules, sight checks and a camera written by the agent. Other models supplied art and objects. The author reports an offline HTML checkpoint with some assets complete. The article is from an asset provider and illustrates its own workflow.

That example gives a useful division of work. A coding agent can be asked to own simulation, asset checks, replay and rendering changes. The quality evidence is the build, the recording and the measurements. Nothing in the article demonstrates the supplied forest, native Metal performance or a particular budget for Nutty.

## A workable review cycle for this project

| Future pass | Question | Evidence to keep |
| --- | --- | --- |
| Play | Can someone read a solid branch, tilt round it and reverse for the next one? | First-person attempts, last safe lean and the player’s explanation of a miss. Compare chase later. |
| Look | Could the coat, light and bark pass for a photograph at phone size and in motion? | Identical camera positions in both variants. Compare the moss run, silhouette against sky and acorn handling. Hide which version is newer. |
| Motion | Do the animal, tree and sound agree? | Side and rear playback of take-off, measured grip drift, impulse, branch flex and the next planted paw. Repeat at full speed with sound off. |
| Listen | Can someone hear a twig split and tell night from day? | Match the route and playback level. Hide the picture, test on the phone speaker and headphones, then check the precise sound against the visible impact. |
| Weather | Does the same patch behave, look and sound different after a shower, leaf fall or thaw? | Replay the same approach. Compare a wet paw, displaced leaf and loaded branch at different graphics settings. Record what changed the result. |
| Cost | What did the change cost under the thickest leaves? | Same device and route, frame-time distribution, thermal state and a GPU capture. Change back if clarity or responsiveness got worse. |
| Repeat | Does it still work after the first run? | Cold launch, immediate retry, interruption, fresh neutral on resume, both hands, motion unavailable, Reduce Motion and muted audio. |

## Brief for a future Astra session

Use only after a separate decision to start implementation.

> Work on the authorised phase of the single-oak trial only. A squirrel climbs automatically in portrait first person. Tilt steers around four solid branch collars. Use the native Swift and Metal plan, with a fixed course, supported height and instant retry. Prove the feel first. Show the forepaws holding photographic bark in sunlight, the weight of a scrape and a clean dodge. Measure sustained 60 on the same physical phone and build. Then try 80, and assess 120 separately if supported. Report what failed. Keep it offline.

Follow the [development plan](12-Development-plan.md). Consult the [Metal tests](05-iOS-Metal.md), [visual references](06-Photorealism.md), [physics](07-Physics.md) and [woodland sound](08-Woodland-sound.md) for the current phase. Defer the [seasonal checks](09-Weather-and-seasons.md) and [wildlife checks](10-Wildlife.md) to step E.

**Scope stays small.** No second engine, external asset service, launcher, account system, social platform, trailer pipeline or publishing work is needed to answer the first question.
