# serial.blood: concept

A small library for serial ports in [Blood](https://github.com/anomalyco/blood) 0.0.26 (pre-alpha). Repository
`serial.blood`, package and namespace `serial`, MIT.

Blood's standard library can open a device file and wait on it, but it cannot set the speed of a serial port. Programs
had to call `stty` first, which also refuses speeds such as 76800 baud. This library closes that gap. Its first users are
MS/TP in `bacnet.blood` and later `modbus.blood`; it knows nothing of either.

## Rules

- Everything is written in Blood: no C code, no other program called for help. The calls of the operating system are
  declared in Blood (`ffi` in `package.blood`); this is the only place that needs them, so that the libraries on top stay free.
- No call hangs. Every wait has a limit of the caller's choice (on Linux the port is opened and used non-blocking). The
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

## Version 0.3.0 (Windows)

- Open, set, change, read, write, drain, discard and close a COM port; control lines, waiting octets and break.
- `list_ports` for Linux and Windows.
- `port_tool` on Windows.

## Version 0.3.1

- Windows: `write` and `close` keep their limits on a line that flow control has stopped. Run on Windows, see below.

## Version 0.4.0 (macOS, experimental)

- macOS 15 and newer on Apple silicon: the port as on Linux and Windows, and `list_ports`. NOT TRIED ON ADAPTERS.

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

For Windows:

- **Reads and writes are overlapped requests,** with the time limits of `SetCommTimeouts` as before, and a limit of
  this end a little behind them: WCH's driver did not end a synchronous `WriteFile` on a line stopped by XOFF. A
  request that runs past it is called off (`CancelIoEx`, then `PurgeComm`). Its memory is its own, and is kept for
  good when the driver does not give it up: the kernel may still use it. That port is then of no more use
  (`Disconnected`), so there is at most one such request per port; the box for it is taken at `open`. A second thread calling off a synchronous
  call would return only if the driver obeyed.
- **`write` goes out in pieces,** so that its length follows the speed and the limit. Nothing of a piece that was
  called off is written again.
- **What the driver counts right after `discard_output` is not there.** WCH's driver went on counting the 200 octets
  of a `write` that was called off. `output_waiting` and `close` take that count off until it falls; while it is there,
  `close` does not flush. A plain `close` after such a `write` still waits its 30 s: the library does not guess that
  octets are gone which nobody threw away.
- **`close` watches the driver's queue for up to 30 s** and throws away what is left then. `FlushFileBuffers` has no
  limit, so it is called only when the port is set without flow control; else the adapter gets a little time.
- **The calls sit behind private services**, so that order, errors and pieces are tested on every system against a
  stand-in. Blood allows `@target` only on foreign operations and tests, so the private functions are `linux_x` and
  `windows_x`, chosen by `std.os.target()`. Linux can translate for Windows but not link.
- **What Windows cannot do is refused:** `Marked` and `hang_up_on_close` are `Refused`, the RS-485 mode is
  `Unsupported`.
- **"Access denied" at open is `InUse`:** Windows says it for a port in use and for a missing right alike.
- **The list is `list_ports`,** from SetupAPI, the DOS device names and `SERIALCOMM`. `list` keeps needing only
  `std.sys.Fs` and is `Unsupported` on Windows.

For macOS (from Apple's sources, not tried on adapters):

- **The port is taken with TIOCEXCL alone:** devices cannot be locked with `flock`.
- **`close` waits itself,** since the kernel does not for a port opened without blocking: for the terminal's queue and
  the time on the line, at most 30 s.
- **A failed `change` sets the settings before again:** a refused speed would leave the port at the stand-in 9600.
- **The list is IOKit's serial services,** callout devices only, with the numbers and names of the USB device above;
  opening no port. `list`, which has no `System`, is `Unsupported`.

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

On Windows, before the library, a trial (branch `windows-trial`) opened, set, read and wrote with a CH340 and a CH343:
9600 to 115200 baud with 76800, 8N1, 8E1 and 8O1, 256 of 256 octets the same in both directions.

With the library, built by CI and run on Windows 11, the same two adapters, both with WCH's drivers, joined to each
other:

- `list_ports` named both, with their numbers and the serial number of the CH343, and left out two entries of adapters
  that were not plugged in.
- `port_tool pair` passed all steps: 1200, 9600, 19200, 38400, 76800 and 115200 baud 8N1, and 8E1, 8O1, 8N2 and 7E1 at
  38400, 384 or 1536 octets each way, no error.
- From 9600 baud up the time on the line was within 6 ms of the computed one: the pieces of `write` leave no gaps that
  add up to more.
- A wrong parity arrived unchanged (255 of 255) and was not reported.
- 10000 octets at 38400 baud without error; `write` came back after 2584.5 ms of 2604.2 computed.
- `drain` at 9600 baud came back 36 ms before the computed 1000 ms.
- `close` after 4000 octets at 9600 baud took 57 ms, since `write` had waited. Both ports opened again.
- `set_rts` and `set_dtr` were accepted by both drivers; the pins are not wired, so their effect was not seen. The
  RS-485 mode is `Unsupported`.

With the overlapped reads and writes, run again on Windows 11 with the same two adapters and WCH's drivers, in both
directions:

- `port_tool pair` passed all steps, with times within a few ms of those above; `write` of 10000 octets at 38400 baud
  came back after 2584.6 ms.
- `read` with a limit of 0, 1, 20 and 500 ms and nothing there came back after 0.04, 2, 21 and 500 ms.
- 5N1, 6N1, 7N1, 8N1, 8M1 and 8S1 were right.
- With a limit of 0 or 5 ms `write` of 4000 octets gave `WriteTimeout` with `written` 32, and 32 octets arrived.
- `XonXoff`, the line stopped by XOFF: `write` of 200 octets with a limit of 1 s gave `WriteTimeout` with `written` 0
  after 1100 ms, and `output_waiting` stayed at 200. After the other end had sent 0x11, none of the 200 arrived; 64
  octets written after that 0x11 and `discard_output` all arrived, and `output_waiting` was 0 after them.
- On such a line, without `discard_output`, `close` took 30.0 s. After `discard_output` (under 0.1 ms,
  `output_waiting` 0 right afterwards and 100 ms later) `close` took 135 ms (CH340) and 155 ms (CH343), and nothing
  arrived. In both cases the port opened again worked. An ordinary `close` with `XonXoff` took 135 to 155 ms: the time
  of 128 octets at 9600 baud, by design.
- `RtsCts` with CTS off: `write` of 64 octets succeeded after 0.2 ms, nothing arrived, `output_waiting` was 0, and
  `discard_output` and `close` were quick.
- A break arrived as one octet 0, and the message after it was right.
- With RTS and DTR released, a change of speed and data both ways worked. The pins are not wired, so nothing is known
  about the lines themselves.

## Not shown yet

On macOS: everything on an adapter. The tests with pseudo-terminals run only on macOS; the list is tested against a
stand-in, and what IOKit really says for a USB adapter was not seen.

On Windows: a request that the driver does not give up, unplugging, `drain` and `set_break(true)` on a stopped line, the
input lines with something wired to them, `input_waiting` and `output_waiting` on FTDI, and `usbser` with the overlapped
calls.

- Control lines and `hang_up_on_close` on the wires: both adapters took every call, but nothing was joined to the pins.
- On Linux, flow control that stops a line: neither adapter did (on Windows both did, see above). A mark for an error
  or break: neither adapter gave one.
- The RS-485 mode: there was no hardware with it, both adapters answer `Unsupported`; tried with a simulated driver only.
- arm64, other adapters and drivers such as FTDI and CP210x, speeds above 115200, a long line.
- Real root against `TIOCEXCL`: it does not keep root out, which was not tried on an adapter.
