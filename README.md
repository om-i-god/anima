# anima

sacred geometry of life — a generative sequencer for monome norns

---

anima is a generative sequencer/instrument for [norns](https://monome.org/norns/) where a single seed unfolds into a flower of life. the screen is the sequencer: visible geometric growth becomes audible polyrhythm. each new petal placed on a golden-angle spiral is a born note; surviving petals pulse at fibonacci-indexed periods, and the resulting interference patterns are the music.

it is a literal rendering of phyllotaxis — sunflowers, pinecones, romanesco — as a compositional engine. detune the angle and the sunflower becomes a weed; freeze growth and the bloom holds.

---

## the eight stages

E1 cycles through eight stages of life, each rewriting the rules:

| # | stage | behavior |
|---|---|---|
| 1 | monad | a single drone seed at center, pulsing every 16 ticks |
| 2 | vesica piscis | two opposed petals at 0° and 180° |
| 3 | triad | three petals forming a triangle |
| 4 | seed of life | six petals around a center, the classic seed-of-life hexagon |
| 5 | phyllotaxis | petals are born one at a time on the golden-angle spiral |
| 6 | flower of life | phyllotactic growth, capped at 19 petals — the flower's full bloom |
| 7 | metatron's cube | full growth, plus interval lines between petals sound as paired notes |
| 8 | torus | voices distributed on a torus by a golden-angle helix; a playhead sweeps the loop |

stages 1–4 are static geometries. stages 5–7 grow over time at a rate controlled by E3. stage 8 replaces the dome with a torus and adds a flowing playhead sequencer.

### stage 8 — torus

in stage 8, petals grow by golden-angle helix onto a torus (major radius 22, minor radius 9 screen units). a petal's **poloidal angle** maps to pitch via the same JI scale used in the dome stages; its **toroidal sector** (one of three bands across a three-octave span) sets the octave. a playhead meridian sweeps the torus continuously, triggering each petal as it crosses — so the spiral geometry becomes a revolving step sequencer rather than a Fibonacci-period drum machine.

**flow speed** is tempo-synced: it is expressed in revolutions per bar, settable from 1 to 16 (default 4), adjusted with **K1+E3** (or on the gamepad L2 layer). the render shows a faint torus wireframe with a bright sweeping playhead ring; the camera continues to auto-orbit as in the other 3D stages. K3-hold freezes both growth and flow; K3-tap harvests the current bloom as an arpeggio.

---

## controls

| input | action |
|---|---|
| **E1** | stage of life (1–8) |
| **E2** | golden angle (90°–180°, in 0.1° steps) |
| **E3** | growth rate (births per minute, 1–60) |
| **K1 held + E2** | octave shift (−3 to +3) |
| **K1 held + E3** | torus flow speed (1–16 rev/bar; stage 8 only) |
| **K2** | manually birth a petal at a random position |
| **K3 tap** | harvest — radial arpeggio of all currently-living petals |
| **K3 hold** | freeze growth (toggles; held > 0.4s) — also freezes torus flow in stage 8 |

E2 defaults to **137.5°**, the true golden angle. detune to taste — small departures break the perfect packing into spirals-within-spirals; larger departures collapse into rosettes or rays.

---

## tuning

each petal's pitch is derived from its position:

- **angle → scale degree** through a fibonacci-derived just-intonation scale: 1/1, 9/8, 5/4, 4/3, 3/2, 5/3, 15/8 (ratios that converge on φ)
- **radius → octave**: petals farther from center sound higher
- **root** defaults to A2 (110 Hz), settable in params

new petals trigger immediately. existing petals pulse at periods drawn from the fibonacci sequence (1, 1, 2, 3, 5, 8, 13, 21) — so the polyrhythm assembles itself from the geometry without anything being programmed beat-by-beat.

---

## visual

128×64 OLED, rendered in 3D. the phyllotactic spiral is lifted onto a dome — a real sunflower seed-head — that the camera orbits and tilts on its own loop, no input required. petals near the camera read larger and brighter; far ones shrink and dim, and near dots pass over far ones as the dome turns. the seed pulses at center; each petal's brightness tracks its envelope, so just-sounded petals glow.

stage 6 (flower of life) draws a small 3D ring around each petal; stage 7 (metatron's cube) connects every petal pair into a rotating 3D wireframe with the dots riding on top.

footer shows the current stage name and live petal count. an asterisk appears when growth is frozen. orbit speed is tunable in PARAMS.

---

## params

### anima
| param | description |
|---|---|
| stage | stage of life (1–8) |
| growth | births per minute (1–60) |
| angle | golden angle in 0.1° steps (90.0°–180.0°) |
| root hz | tuning root (55–440 Hz) |
| octave | global octave shift (−3 to +3) |

### camera
| param | description |
|---|---|
| orbit | auto-orbit spin speed in deg/s (0–120; the camera also bobs its tilt on its own) |

### voice
standard PolyPerc controls — amp, release, cutoff, pulse width, gain.

---

## install

clone into `~/dust/code/` on your norns:

```sh
cd ~/dust/code
git clone https://github.com/om-i-god/anima.git
```

or via maiden's project manager if/when it is indexed there.

select `anima` from the SELECT menu. it uses the built-in PolyPerc engine — no SuperCollider compile required.

---

## design notes

the script started as a question: what is sacred geometry's deepest connection to life? the answer that pulled hardest was phyllotaxis — the golden angle isn't decoration, it is the optimization a plant performs to pack the most leaves around a stem without any one leaf shading another. it is a literal life-rule. anima makes that rule the sequencer.

stages 1–4 act as static "tunings" of the same instrument: minimal interval studies. stages 5–7 are the generative core. metatron's cube, the most complete sacred-geometry figure, is also the densest polyphonic state — interval lines between every petal sound as paired notes, so as the flower fills out, the cube audibly emerges.

freezing growth (K3 hold) lets you settle on a particular bloom and let it pulse indefinitely. the harvest (K3 tap) reads the current state out as an arpeggio — useful for transitions.

---

## credits

built for white norns. uses PolyPerc, the norns built-in pulse-width oscillator engine.
