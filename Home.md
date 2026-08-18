# Pebble Index 01 CFW

Reference notes for the **Pebble Index 01** smart ring and the alternative firmware
built for it. Everything here was derived by reverse-engineering the stock firmware and
verified on real hardware, except where explicitly marked as speculation.

## Pages

- **[Inside the ring](Inside-the-ring)** — the chip, memory, pins, battery and debug pads.
- **[How the ring boots](How-the-ring-boots)** — the failsafe, how an image is validated,
  and the boot-attempt counter that keeps a bad image from locking the ring.
- **[Flash memory map](Flash-memory-map)** — what lives where in the 256 KB flash, and the
  image header format.

## Related

Flashing, the phone-side protocol and recovery live in the flasher project:
[pebble-index-flasher wiki](https://github.com/elvisoliveira/pebble-index-flasher/wiki).

> Unofficial and experimental. Not affiliated with Pebble or Core Devices.
