# Inside the ring

Hardware reference for the Pebble Index 01: the chip, the memory, the pins, and the
debug pads.

None of this comes from vendor documentation. Every figure here was confirmed on the
hardware itself.

---

## Overview

A single chip runs the program, speaks Bluetooth, and reads the button. A separate
flash chip holds the firmware.

| Part | Detail |
|---|---|
| **SoC** | Renesas **DA14535** — Cortex-M0+ and Bluetooth LE radio, FCGQFN24 package |
| **RAM** | 64 KB (two 32 KB blocks), on-chip |
| **Flash** | 256 KB, external, over SPI |
| **Input** | One button, one analogue microphone (no automatic gain control) |
| **Output** | One RGB LED, common cathode, lit by a HIGH on each channel |
| **Power** | Non-rechargeable 1.6 V cell |

There is no screen, no reset button, and no way to power the ring off. It is sealed;
opening it destroys the assembly.

The cell was picked for its flat discharge curve: it holds its voltage until it is
nearly spent. So there is no low-battery warning and voltage is not a usable fuel
gauge — the ring behaves normally right up to the point where it browns out at boot,
which looks like firmware instability rather than a dying battery.

> **On the SoC identity:** the part carries no readable marking. It is a DA14535 and
> not the more common DA14531: about 95% of the ROM functions the stock firmware calls
> resolve to DA14535 symbol addresses rather than DA14531 ones, and the firmware
> addresses RAM above 48 KB, which only exists on the 535.

## Flash

The flash holds two independent programs, the failsafe and the application, plus the
logs and the data the ring collects. The layout and the image format are in
[How the ring boots](How-the-ring-boots).

## Pins

| Signal | Pin |
|---|---|
| Button | `P0_1` |
| Flash CS | `P0_9` |
| Flash CLK | `P0_0` |
| Flash DO | `P0_6` |
| Flash DI | `P0_11` |
| Flash power | `P0_4` |
| Microphone in (ADC) | `P0_7` |
| Microphone power | `P0_3` |
| LED red / green / blue | `P0_10` / `P0_8` / `P0_2` |

The button is active low: the line rests high and is pulled to ground when pressed.
The internal pull-up must be re-applied on every wake from low-power mode, not only
at startup.

The stock firmware powers the flash down when idle (`0xB9`) and wakes it before
access (`0xAB`, then a 30 µs wait).

## Debug pads (SWD)

The two-wire debug port — **SWCLK** and **SWDIO** — gives full control of the
processor: halt, read memory, reprogram from scratch. It is the only recovery path if
firmware leaves the ring silent, and reaching it requires opening the ring and
soldering to sub-millimetre pads. This project therefore treats SWD as a last resort;
every other recovery path is software, over Bluetooth.

Firmware can also switch the debug port off as it starts, so reaching a *running* ring
is not guaranteed. Two ways around that, neither of which needs glitching:

**Starve the flash.** The chip has no internal flash: at power-up the ROM loads the
image from the SPI flash and runs it. Silence the flash and nothing is loaded, no
firmware runs, and the debug port is never switched off. Chip select is `P0_9` and is
active low, so holding it high through power-up is enough. This is how recovery already
works on the development kit, where the flash is disconnected with DIP switches before
connecting the debugger.

**Hold the chip in reset.** The power-on reset is fixed to `P0_0` before the boot
sequence begins, with active-high polarity, and on this ring `P0_0` happens to be the
flash clock. Holding it high through power-up keeps the core halted. Once firmware is
running it can move the reset elsewhere, and the CFW does exactly that, putting it on
the button (hold about 2.5 s).

Starving the flash is the better of the two: it does not depend on the reset polarity,
and it leaves the chip running, which also opens the ROM's serial bootloader as a way
in.

**Neither has been confirmed on a ring yet.** Both are documented for the silicon, and
the flash trick is what recovery already relies on with the development kit.

**SWCLK** — underside of the flex, near the end pad:

![SWCLK pad](swd-swclk.webp)

**SWDIO** — top side, beside the central module:

![SWDIO pad](swd-swdio.webp)

---

**Next:** [How the ring boots](How-the-ring-boots)
