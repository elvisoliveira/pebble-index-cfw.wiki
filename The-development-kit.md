# The development kit

Before any firmware goes on a ring, it runs on the **DA14535 USB Development Kit**
(DA14535-00FXDEVKT-U). The kit carries the **same SoC as the ring** — a Renesas
DA14535 — so Bluetooth, sleep, and the click counter all behave the same. The kit adds
what the sealed ring lacks: a USB port, an on-board debugger, and buttons you can reach.

![DA14535 USB development kit](kit-overview.webp)

The parts that matter here:

- **USER BUTTON (SW2)** — the on-board push button the CFW reads by default.
- **RESET (K2/SW1)** — resets the SoC; handy to force a fresh boot.
- **J3 / J4** — the two MikroBUS™ headers along the long edges. They break out the GPIOs
  that the external button, the microphone and the RGB LED connect to.
- **S1** — the 12-way DIP switch. Its default position powers the flash and enables the
  debug port, which is all that flashing needs.

Everything below is bench-validated on the kit: the button on 2026-08-27, the LED and the
microphone on 2026-08-31 and 2026-09-02.

---

## Flashing the CFW

The kit has a SEGGER **J-Link On-Board** (the `U4` section), so no external debugger is
needed — a USB cable is enough. Flashing uses [`ezFlashCLI`][ezflash], Renesas's
command-line flasher for SmartBond parts (`pip install ezFlashCLI`).

**1. Build for the kit.** The default build targets the ring; add `KIT_DEFS=TARGET_KIT`
to get the kit pinout (SW2 button and the kit's own SPI flash pins):

```sh
cmake -DKIT_DEFS=TARGET_KIT \
      -DDEVICE_NAME=DA14531_App -DCMAKE_BUILD_TYPE=DEBUG \
      -DCMAKE_TOOLCHAIN_FILE=gcc/arm-none-eabi.cmake \
      -DGCC_TOOLCHAIN_PATH=<gcc> -DDIALOG_SDK_PATH=<sdk> \
      -S . -B build
cmake --build build -j
```

The output is `build/DA14531_App.bin`.

**2. Flash and run.** With the kit plugged in and the DIP switches left at their default
position:

```sh
ezFlashCLI image_flash build/DA14531_App.bin
ezFlashCLI go
```

`image_flash` writes to offset `0x0` and adds the boot header the ROM expects — it prints
*"Not a bootable image / append booting data"*, which is normal for the raw `.bin`.
`go` resets the SoC so it boots the fresh image.

That is it. There is no failsafe on the kit (the ring's failsafe image cannot run on a
bare kit — see [How the ring boots](How-the-ring-boots)), so the CFW boots directly,
sends a short advertising burst as **`Pebble Index CFW`**, and then stays silent until
the first click.

---

## Clicking with SW2

Press **SW2** and the click counter goes up by one. Each press wakes the SoC, advertises
a short burst carrying the new count, then goes back to sleep — so the ring is silent
until you click.

The count rides in the BLE advertisement as **manufacturer data, company `0xFFFF`**, with
the first payload byte being the counter. You can watch it in the companion
[flasher app][flasher] or any BLE scanner (nRF Connect, `bluetoothctl`).

The button is **active-low**: the line rests high through an internal pull-up and is
pulled to ground when pressed. That pull-up is re-applied on every wake, not just at
startup — without it the counter would stick after the first click.

**Holding** the button records audio for as long as you hold it, up to about 6 seconds,
and the phone then fetches the clip over Bluetooth. On the kit this needs the
[microphone](#bench-peripherals-led-and-microphone) wired in.

The recovery gestures work here too, exactly as they do on a ring:

- **Five quick clicks** (each within ~1.5 s of the last).
- **A hold the firmware never answers** — if the CFW has hung and does not react to the
  hold, a hardware reset fires at about 5 seconds. A healthy CFW cancels it, so a normal
  recording never triggers it.

On a ring, five clicks drop it into failsafe; on a bare kit they simply reset the SoC,
which zeroes the counter — a convenient way to confirm the gesture fired.

---

## Alternative: an external push button

SW2 is a tiny surface-mount button. For repeated clicking — or a feel closer to the
ring — you can wire a normal momentary button to a spare GPIO instead.

![A momentary push button with two leads](push-button.webp)

Any **momentary, normally-open** button with two leads works; polarity does not matter,
since it only shorts the pin to ground. No extra build flag is needed: the kit build
already reads **P0_11**, which is SW2's own pin.

**P0_11 is brought out on the J4 MikroBUS header, pin 2 (the `INT` position).** Wire your
button between **J4 pin 2** and any ground pin — for example **J3 pin 8 (`GND`)**:

![MikroBUS pin assignment (Figure 17, UM-B-182)](mikrobus-pinout.webp)

The external button sits **in parallel with SW2**, so both keep working. No external
resistor is needed; the firmware enables the internal pull-up, so the button just shorts
the pin to ground when pressed.

> **Watch the silkscreen.** The manual (UM-B-182 §5.21) notes that two of the labels
> printed on the underside of the headers are wrong — J3 pin 1 and J4 pin 3 have their
> `P0_1`/`P0_6` labels swapped. Count pins from the connector, or trust the schematic
> above, rather than the bottom-side print. J4 pin 2 is not one of the mislabelled pins,
> but J4 pin 3 is where the LED's blue channel goes (below).

> Older builds used a `KIT_BTN_EXT` flag and a button on J3 pin 3 (P0_7). That pin is
> now the microphone input, and the flag stops the build with an error — drop it.

---

## Bench peripherals: LED and microphone

The ring has an RGB LED and a microphone. The kit has neither, so the bench adds two
cheap modules on a breadboard, wired to the MikroBUS headers with jumper wires:

![Wiring diagram: the kit's J3 and J4 headers to the microphone, the LED and the push button](bench-wiring.svg)

| Part | Used for |
|---|---|
| **KY-016 3-colour RGB LED module** (AZDelivery, FZ0455) | The ring's LED. Common cathode, lit by a HIGH on each channel — the same as the ring. The module already carries a 100 Ω resistor per channel. |
| **MAX9814 AGC microphone amplifier board** (GERUI) | The ring's microphone. Powered from the kit's 3.3 V, analogue output straight into an ADC pin. |
| **220 Ω resistor** | In series with the LED's red channel (see below). |
| **Half-size breadboard** (400 points) | Holds both modules and a shared ground rail. |
| **Dupont jumper wires** (female to male) | From the MikroBUS header pins to the breadboard. |
| **Momentary push button** (optional) | The [external button](#alternative-an-external-push-button) above. |

### Wiring

Build with `-DKIT_DEFS=TARGET_KIT`, the same as for [flashing](#flashing-the-cfw). Pin
numbers follow the MikroBUS figure above.

| Module pin | Kit header | GPIO |
|---|---|---|
| MAX9814 `Out` | J3 pin 3 (`CS`) | P0_7 |
| MAX9814 `Vdd` | J3 pin 7 (`+3.3V`) | — |
| MAX9814 `GND` | breadboard ground rail | — |
| MAX9814 `Gain`, `A/R` | not connected | — |
| KY-016 `R` (through 220 Ω) | J4 pin 1 (`PWM`) | P0_9 |
| KY-016 `G` | J4 pin 6 (`SDA`) | P0_8 |
| KY-016 `B` | J4 pin 3 (`RX`) | P0_6 |
| KY-016 `-` | breadboard ground rail | — |
| Breadboard ground rail | J4 pin 8 (`GND`) | — |
| Button (optional) | J4 pin 2 (`INT`) and J3 pin 8 (`GND`) | P0_11 |

The microphone input is **the same pin as on the ring** (P0_7). The LED pins are not —
the ring's own pins are taken on the kit — but the colours keep the same order.

### Things to know

- **The red channel needs the extra resistor.** The module's 100 Ω alone would let the
  red LED, which drops less voltage than green or blue, pull about 13 mA from a single
  GPIO — more than the DA14535's pins are meant to source. With 220 Ω in series it draws
  about 4 mA and is still clearly visible. Green and blue are fine on the module's own
  resistors.
- **P0_9 also drives the kit's own LED (D7)**, so it blinks together with the red channel.
- **J4 pin 4 (`TX`, P0_5) cannot be used.** The on-board J-Link's virtual serial port
  holds it high. That is why the blue channel is on `RX` instead.
- **The MAX9814's automatic gain control colours the recordings.** With `Gain` and `A/R`
  left unconnected the module runs at its highest gain (60 dB) with its slowest
  release: after a loud sound the level stays down for about 4 seconds. **The ring has
  no automatic gain control**, so this "pumping" belongs to the bench, not to the
  product — do not tune the firmware against it. Tying the module's `TH` pin to
  `MICBIAS` turns the AGC off if a flat reference is ever needed.

---

## Bonus: a 3D-printed case

The kit is a bare board. This is a small printable enclosure for it — a cradle that holds
the board by its **exact outline** (taken from the kit's own gerber/ODB++ data) and a lid
that snaps on top.

![Printed case with an external button wired through the lid, next to the bare kit](case-built.webp)

The lid keeps the useful bits reachable: **windows over the J3/J4 headers and the S1 DIP
switch**, **holes over the two LEDs**, and **notches** so SW2 (and the RESET button)
stay pressable through the case. The USB end is left open. The header windows double as
a pass-through for jumper wires — the photo above has a button wired straight to the
header through the lid. (It shows the older J3 wiring; the button now goes on
[J4 `INT`](#alternative-an-external-push-button).)

Underneath, the cradle wraps the board edge and the snap lid seats onto an internal ledge:

![Printed case — cradle and inset lid geometry](case-print.webp)

There are two lid styles — **inset** (a panel that drops onto an internal ledge and snaps
under a retaining bevel) and **overcap** (a shell that wraps the outside). Print the
cradle and the matching lid:

| Part | File |
|---|---|
| Cradle (inset style) | [`da14535_base_inset.stl`][s1] |
| Lid (inset style) | [`da14535_lid_inset.stl`][s2] |
| Cradle (overcap style) | [`da14535_base.stl`][s3] |
| Cover (overcap style) | [`da14535_cover.stl`][s4] |
| Parametric source | [`da14535_cradle.scad`][s5] |

The `.scad` is fully parametric — fit clearance, wall thickness, which access windows to
cut, snap tightness — so you can re-cut it for a different tolerance or a tighter fit
without a CAD tool, just [OpenSCAD](https://openscad.org).

---

**Back to:** [Home](Home) · [Inside the ring](Inside-the-ring) · [How the ring boots](How-the-ring-boots)

[ezflash]: https://pypi.org/project/ezFlashCLI/
[flasher]: https://github.com/elvisoliveira/pebble-index-flasher
[s1]: https://raw.githubusercontent.com/wiki/elvisoliveira/pebble-index-cfw/da14535_base_inset.stl
[s2]: https://raw.githubusercontent.com/wiki/elvisoliveira/pebble-index-cfw/da14535_lid_inset.stl
[s3]: https://raw.githubusercontent.com/wiki/elvisoliveira/pebble-index-cfw/da14535_base.stl
[s4]: https://raw.githubusercontent.com/wiki/elvisoliveira/pebble-index-cfw/da14535_cover.stl
[s5]: https://raw.githubusercontent.com/wiki/elvisoliveira/pebble-index-cfw/da14535_cradle.scad
