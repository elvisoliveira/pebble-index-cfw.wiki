# The development kit

Before any firmware goes on a ring, it runs on the **DA14535 USB Development Kit**
(DA14535-00FXDEVKT-U). The kit carries the **same SoC as the ring** — a Renesas
DA14535 — so Bluetooth, sleep, and the click counter all behave the same. The kit adds
what the sealed ring lacks: a USB port, an on-board debugger, and buttons you can reach.

![DA14535 USB development kit](kit-overview.webp)

The parts that matter here:

- **USER BUTTON (SW2)** — the on-board push button the CFW reads by default.
- **RESET (K2/SW1)** — resets the SoC; handy to force a fresh boot.
- **J3 / J4** — the two MikroBUS™ headers along the long edges. They break out the GPIOs,
  including the free pin the external-button build uses.
- **S1** — the 12-way DIP switch. Its default position powers the flash and enables the
  debug port, which is all that flashing needs.

Everything below is bench-validated on the kit (2026-08-27).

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
bare kit — see [How the ring boots](How-the-ring-boots)), so the CFW boots directly and
starts advertising as **`Pebble Index CFW`**. The name is on air immediately; the click
counter only appears after the first press.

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

The two recovery gestures work here too, exactly as they do on a ring:

- **Five quick clicks** (each within ~1.5 s of the last).
- **Hold ~2.5 s** — the CFW moves the reset onto the button and this triggers it.

On a ring both drop it into failsafe; on a bare kit they simply reset the SoC, which
zeroes the counter — a convenient way to confirm the gesture fired.

---

## Alternative: an external push button

SW2 is a tiny surface-mount button. For repeated clicking — or a feel closer to the
ring — you can wire a normal momentary button to a spare GPIO instead.

![A momentary push button with two leads](push-button.webp)

Any **momentary, normally-open** button with two leads works; polarity does not matter,
since it only shorts the pin to ground. Build with the `KIT_BTN_EXT` flag and the CFW
reads **P0_7** in place of SW2:

```sh
cmake -DKIT_DEFS="TARGET_KIT;KIT_BTN_EXT" ...
```

**P0_7 is brought out on the J3 MikroBUS header, pin 3 (the `CS` position).** Wire your
button between **J3 pin 3** and any ground pin — **J3 pin 8 (`GND`)** is right there:

![MikroBUS pin assignment (Figure 17, UM-B-182)](mikrobus-pinout.webp)

No external resistor is needed; the firmware enables the internal pull-up, same as for
SW2, so the button just shorts the pin to ground when pressed.

> **Watch the silkscreen.** The manual (UM-B-182 §5.21) notes that two of the labels
> printed on the underside of the headers are wrong — J3 pin 1 and J4 pin 3 have their
> `P0_1`/`P0_6` labels swapped. Count pins from the connector, or trust the schematic
> above, rather than the bottom-side print. P0_7 (pin 3) is not one of the mislabelled
> pins.

Everything else is identical to the SW2 build — same counter, same gestures, same
advertisement.

---

## Bonus: a 3D-printed case

The kit is a bare board. This is a small printable enclosure for it — a cradle that holds
the board by its **exact outline** (taken from the kit's own gerber/ODB++ data) and a lid
that snaps on top.

![Printed case with an external button wired through the lid, next to the bare kit](case-built.webp)

The lid keeps the useful bits reachable: **windows over the J3/J4 headers and the S1 DIP
switch**, **holes over the two LEDs**, and **notches** so SW2 (and the RESET button)
stay pressable through the case. The USB end is left open. The J3 window doubles as a
pass-through for the [external P0_7 button](#alternative-an-external-push-button) — the
photo above has one wired straight to the header through the lid.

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
