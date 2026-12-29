# serial.blood: concept

A small library for serial ports in [Blood](https://github.com/anomalyco/blood) 0.0.26 (pre-alpha). Repository
`serial.blood`, package and namespace `serial`, MIT.

Blood's standard library can open a device file and wait on it, but it cannot set the speed of a serial port. Programs
had to call `stty` first, which also refuses speeds such as 76800 baud. This library closes that gap. Its first users are
MS/TP in `bacnet.blood` and later `modbus.blood`; it knows nothing of either.

## Rules

- Everything is written in Blood: no C code, no other program called for help. The calls of the operating system are
  declared in Blood (`ffi` in `package.blood`); this is the only place that needs them, so that the libraries on top stay free.
- No call hangs. The port is opened and used non-blocking; every wait has a limit of the caller's choice. The two
  exceptions wait for the line: `drain` takes as long as the octets take, and so does `close` with output waiting
  (the kernel gives up after its own time, usually 30 s).
- What was set is read back. A driver that does not take a setting is an error, not a surprise on the line.
- Errors are values (`serial.Error`), never ready-made texts.
- Tests use pseudo-terminals that the tests make themselves, never a real port.

## Version 0.1.0 (Linux, x86-64 and arm64): built, not yet published

- Open a port with speed (any number), data bits, parity and stop bits; change them later; close it, losing nothing.
- Read what arrived within a time; write with a time limit for standing still; wait until everything has left; throw away what arrived, or what is not yet sent.
- One owner: a port that another program holds is `InUse`.
- The port never becomes the controlling terminal of the program (`O_NOCTTY`): a service survives a line that hangs up.
- How long octets take on the line, for protocols that live by silences (Modbus RTU, MS/TP).
- The list of the ports of the computer, with the name of the USB adapter.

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

## Later

- The RS-485 mode of the kernel (switching between sending and receiving), for adapters that do not do it themselves.
- Control lines (RTS, DTR), hardware flow control.
- macOS and Windows: other calls, so a file of their own for each.
- Offer it to Blood, as a package or for `std`.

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

## Not shown yet

- arm64, other adapters and drivers such as FTDI and CP210x, speeds above 115200, a long line.
- Real root against `TIOCEXCL`: it does not keep root out, which was not tried on an adapter.
