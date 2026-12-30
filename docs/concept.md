# serial.blood: concept

A small library for serial ports in [Blood](https://github.com/anomalyco/blood) 0.0.26 (pre-alpha). Repository
`serial.blood`, package and namespace `serial`, MIT.

Blood's standard library can open a device file and wait on it, but it cannot set the speed of a serial port. Programs
had to call `stty` first, which also refuses speeds such as 76800 baud. This library closes that gap. Its first users are
MS/TP in `bacnet.blood` and later `modbus.blood`; it knows nothing of either.

## Rules

- Everything is written in Blood: no C code, no other program called for help. The calls of the operating system are
  declared in Blood (`ffi` in `package.blood`); this is the only place that needs them, so that the libraries on top stay free.
- No call hangs. The port is opened and used non-blocking; every wait has a limit of the caller's choice. The
  exceptions wait for the line: `drain` and `set_break(true)` take as long as the octets take, and so does `close`
  with output waiting (the kernel gives up after its own time, usually 30 s). With flow control the other end can stop
  the line: then `drain` and `set_break(true)` can wait forever, and `close` until the kernel gives up.
  `output_waiting` lets a program look first.
- What was set is read back. A driver that does not take a setting is an error, not a surprise on the line.
- Errors are values (`serial.Error`), never ready-made texts.
- Tests use pseudo-terminals that the tests make themselves, never a real port.

## Version 0.1.0 (Linux)

- Open a port with speed (any number), data bits, parity and stop bits; change them later; close it, losing nothing.
- Read what arrived within a time; write with a time limit for standing still; wait until everything has left; throw away what arrived, or what is not yet sent.
- One owner: a port that another program holds is `InUse`.
- The port never becomes the controlling terminal of the program (`O_NOCTTY`): a service survives a line that hangs up.
- How long octets take on the line, for protocols that live by silences (Modbus RTU, MS/TP).
- The list of the ports of the computer, with the name of the USB adapter.

## Version 0.2.0

- Control lines: set RTS and DTR, read CTS, DSR, DCD and RI.
- How many octets wait to be read and to be sent.
- Flow control by RTS/CTS or XON/XOFF, and sending a break.
- The RS-485 mode of the kernel, for ports that do not switch the direction of the line themselves.
- Mark and space parity, 5 and 6 data bits, marked errors and breaks, hang-up on close.
- The USB vendor and product number in the list of ports.

## Decided

- **`struct termios2` with `BOTHER`** instead of the older call: the speed is a number, so 76800 and 250000 work.
- **Own declarations of `open`, `read`, `write` and `close`** besides `ioctl` and `flock`: with those of `std.os.Libc` every user
  would need `ffi` too, with ours `allow_ffi` for this package is enough (and `caps: [.Fs]`, for the list).
- **One owner by `flock` and `TIOCEXCL`.** A port that is already locked or exclusive is left as it is.
- **A speed may be off by 2 %** when read back: a clock divider rarely meets it exactly.
- **The list comes from `/sys/class/tty`** and opens no port.
- **Characters with a wrong parity are not dropped** (that would move the rest). The kernel is asked to make them 0, but
  whether an error is seen depends on adapter and driver: only the checksum of a protocol finds it.
- **`close` waits for the output**, so that `write` then `close` loses nothing. `discard_output` is for closing at once.
- **What the driver or port cannot do is `Unsupported`.** A driver may also accept a call and do nothing; the doc
  comments say what depends on it.
- **DTR and RTS are not lowered on close** unless `hang_up_on_close` asks. That Linux raises both at open cannot be
  prevented.
- **No time limit for `drain` in the library:** `output_waiting` tells what is left, the program decides.
- **Flow control is off by default.** XON/XOFF is for text, since it takes two octets out of the data.
- **A break has no duration of its own:** the caller ends it, so the library needs no clock.
- **RS-485 mode is read back**, and turning it on keeps the bus termination. `Port.rs485` cannot always tell a driver
  without the mode from one with the mode off.
- **Marks are the kernel's (`PARMRK`)**, taken apart by a pure `MarkDecoder`. It cannot be copied: two copies would each
  know only a part of what arrived.

## Later

See [ROADMAP.md](../ROADMAP.md).

## Tested on adapters

On x86-64, two RS-485 adapters joined to each other, in both directions with `port_tool pair`: a WCH CH343
(USB 1a86:55d3, driver `cdc_acm`) and a WCH CH340 (USB2.0-Serial, driver `ch341`).

- 1200, 9600, 19200, 38400, 76800 and 115200 baud 8N1, and 8E1, 8O1, 8N2 and 7E1 at 38400: not one wrong octet, times
  on the line as computed. The parity bit on the line is right (7E1 and 7O1 read as 8N1).
- 10000 octets in one write with a limit of 500 ms.
- Unplugging during a read gives `Disconnected` on both; plugged in again, the ports can be used.
- Both passed all 255 of 255 octets with a wrong parity on unchanged and unmarked.
- `close` waits for the output on both: 4.1 s for 4000 octets at 9600 baud.
- `drain` came back about 70 ms before the computed time at 9600: the adapter still held the last octets.
- `discard_output`, then `close`, with 4000 octets at 9600 baud: 39 ms on the CH343, 4099 ms on the CH340, where
  nothing is thrown away. In the Linux 6.12 modules `cdc_acm` has the function for it and `usbserial` (under `ch341`,
  FTDI, CP210x) has none, so FTDI and CP210x are expected to behave like `ch341`; they were not tried.

For 0.2.0, on the same two adapters in both directions:

- 5, 6, 7 and 8 data bits, each with no, even, mark and space parity at 38400 baud: 256 of 256 octets the same. Heard with
  8N1, the parity bit of 7M1 was 1 and that of 7S1 was 0.
- `input_waiting` rose and `output_waiting` fell to 0 while 1500 octets went out at 9600 baud. The CH343 reported 1920 at
  first and went down in steps of 640, the CH340 counted exactly.
- A break of 50 ms reached the other end, where it arrived as a plain 0 without a mark. Wrong frames (half and twice the
  speed) and wrong parity were not marked either. All 256 values came through `MarkDecoder` unchanged.
- `XonXoff` stopped neither adapter: 11 octets written after 0x13 had arrived went out at once. The CH340 sent with `RtsCts`
  while CTS was off.

## Not shown yet

- Control lines and `hang_up_on_close` on the wires: both adapters took every call, but nothing was joined to the pins.
- Flow control that stops a line, and a mark for an error or break: neither adapter did either (see above).
- The RS-485 mode: there was no hardware with it, both adapters answer `Unsupported`; tried with a simulated driver only.
- arm64, other adapters and drivers such as FTDI and CP210x, speeds above 115200, a long line.
- Real root against `TIOCEXCL`: it does not keep root out, which was not tried on an adapter.
