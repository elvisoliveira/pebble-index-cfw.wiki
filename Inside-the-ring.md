# Inside the ring

Hardware reference for the Pebble Index 01: the chip, the memory, the pins, and the
debug pads.

None of this comes from vendor documentation. It was derived by reverse-engineering
the stock firmware and confirmed on the ring itself, except where marked as
speculation.

---

## Overview

A single chip runs the program, speaks Bluetooth, and reads the button. A separate
flash chip holds the firmware.

| Part | Detail |
|---|---|
| **SoC** | Renesas **DA14535** — Cortex-M0+ and Bluetooth LE radio, FCGQFN24 package |
| **RAM** | 64 KB (two 32 KB blocks), on-chip |
| **Flash** | 256 KB, external, over SPI |
| **Input** | One button |
| **Power** | Non-rechargeable 1.6 V cell |

There is no screen, no reset button, and no way to power the ring off. It is sealed;
opening it destroys the assembly.

The cell was picked for its flat discharge curve: it holds its voltage until it is
nearly spent. So there is no low-battery warning and voltage is not a usable fuel
gauge — the ring behaves normally right up to the point where it browns out at boot,
which looks like firmware instability rather than a dying battery.

> **Speculation:** a flat curve at 1.6 V points to silver oxide. The exact chemistry
> and capacity are unconfirmed.

> **On the SoC identity:** the part carries no readable marking. It is a DA14535 and
> not the more common DA14531: 62 of the 65 ROM functions the stock firmware calls
> match the DA14535 symbol table (6 match the DA14531), and the firmware addresses RAM
> above 48 KB, which only exists on the 535.

## Flash layout

256 KB, divided as follows:

| Offset | Contents |
|---|---|
| `0x00000` | **Failsafe** — the recovery image. Never erased |
| `0x05000` | **Application** — the everyday firmware. This is the slot the CFW occupies |
| `0x0D000` | Crash log |
| `0x12000` | Data store |
| `0x1F000` | Event log, including the boot-attempt counter |
| `0x20000` | Collections — measurements awaiting sync |

The application and the failsafe occupy separate regions. Replacing the application
never touches the recovery image — see [How the ring boots](How-the-ring-boots).

## Pins

| Signal | Pin |
|---|---|
| Button | `P0_1` |
| Flash CS | `P0_9` |
| Flash CLK | `P0_0` |
| Flash DO | `P0_6` |
| Flash DI | `P0_11` |

The button is active low: the line rests high and is pulled to ground when pressed.
The internal pull-up must be re-applied on every wake from low-power mode, not only
at startup.

The stock firmware powers the flash down when idle (`0xB9`) and wakes it before
access (`0xAB`, then a 30 µs wait).

> **Speculation:** `P0_3` and `P0_4` are driven as outputs in the same block that sets
> up the flash, so they most likely gate its power. Untested. The flash part number is
> also unknown — the ring was never opened far enough to read it.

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

> **Not yet verified on a ring.** Both behaviours are documented for the silicon and the
> flash trick works on the development kit, but neither has been confirmed on the ring
> itself.

**SWCLK** — underside of the flex, near the end pad:

![SWCLK pad](swd-swclk.webp)

**SWDIO** — top side, beside the central module:

![SWDIO pad](swd-swdio.webp)

---

**Next:** [How the ring boots](How-the-ring-boots) · [Flash memory map](Flash-memory-map)
