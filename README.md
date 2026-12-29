# serial.blood

Serial ports for [Blood](https://github.com/anomalyco/blood): open, set, read, write, close and list them.

Blood's standard library cannot set the speed of a serial port. This library does, in Blood alone: no `stty`,
no other program, no C code. The speed is a number, so 76800 or 250000 baud work if the adapter can make them.

**State: pre-alpha, Linux only, built with Blood 0.0.26.** Tested on x86-64 with a WCH CH343 (`cdc_acm`) and a
WCH CH340 (`ch341`) RS-485 adapter joined to each other, up to 115200 baud. Not tested: arm64, other adapters
and drivers (FTDI, CP210x), faster speeds, a long line. Details: [docs/concept.md](docs/concept.md).

## Add it to a package

The package declares system calls (`ffi`), so whoever depends on it must allow that; `.Fs` is for the list of ports:
`blood pkg add github:Wobi848/serial.blood@v0.1.0 --name serial --caps Fs --allow-ffi`, or by hand:

```text
Package {
    name: "app"
    entry: "app.main"
    caps: [.Fs, .Stdio]
    deps: [Dep { name: "serial", source: .Git { url: "https://github.com/Wobi848/serial.blood.git", tag: "v0.1.0" }, caps: [.Fs], allow_ffi: true }]
}
```

## Open, write, read, close

A `Port` has one owner and must be closed; `defer` does that on every way out. `write` only hands the octets to
the driver, `drain` waits until it has sent them. `read` waits for the first octet at most the time given,
appends what has arrived (at most 4096 octets a call) and returns 0 if nothing came. A message may come in pieces.

```rust
/// Sends a question and returns what came back until the line was quiet for 100 ms.
fn ask(path: str, question: [u8]) -> std.bytes.Bytes needs { serial.System, std.sys.Poll } fails { serial.Error } {
    let port = serial.open(path, serial.Settings { baud: 38400 })?
    defer port.close()
    port.write(question, 1_000_000_000)?
    port.drain()?
    let answer = std.bytes.Bytes.new()
    let wait_ns: u64 = 1_000_000_000
    while answer.len() < 4096 && port.read(mut answer, wait_ns)? > 0 { wait_ns = 100_000_000 }
    answer
}
```

`Settings { baud: 38400 }` is 8N1; `data_bits` (`.Seven`, `.Eight`), `parity` (`.None`, `.Even`, `.Odd`) and
`stop_bits` (`.One`, `.Two`) set the rest, and `port.change` sets an open port anew. `serial.System` is provided
once, around the code that uses ports:

```rust
pub fn main() needs { std.sys.Stdio, std.sys.Poll } fails { std.sys.IoError } {
    provide { serial.System } {
        match try { ask("/dev/ttyUSB0", std.bytes.of_str("hello\n"))? } {
            .Ok(answer) => std.sys.Stdio.write_out("${answer.len()} octets\n")?
            .Err(error) => std.sys.Stdio.eprintln(advice(error))
        }
    }
}
```

## List the ports

`serial.list()` reads `/sys` and opens no port: USB adapters first, then by path. It needs no `serial.System`.
A `PortInfo` has `path`, `usb`, `manufacturer`, `product`, `serial_number` and `by_id`, the path under
`/dev/serial/by-id` that stays the same when the adapter is plugged in again.

```rust
fn print_ports() needs { std.sys.Fs, std.sys.Stdio } fails { serial.Error, std.sys.IoError } {
    for port in serial.list()? {
        let name = port.product ?? ""
        std.sys.Stdio.write_out("${port.path}  $name\n")?
    }
}
```

## port_tool

[examples/port_tool](examples/port_tool) has `list`, `listen` (prints what arrives), `loop` (one port, TX joined to
RX) and `pair PORT_A PORT_B` (two adapters joined A to A, B to B). `loop` and `pair` **send**: never on a plant.

## Errors

Errors are values of `serial.Error`, never ready-made texts. What to tell the user is up to the program:

```rust
fn advice(error: serial.Error) -> str {
    match error {
        .NotFound => "no such port: is the adapter plugged in?"
        .Denied => "not allowed: add your user to the group dialout (or uucp), then log in again"
        .InUse => "the port is in use: stop the other program (ModemManager and serial monitors take ports)"
        .NotSerial => "that path is no serial port", .Unsupported => "the driver or the port cannot do this"
        .Refused { setting } => "the driver does not take this setting: $setting"
        .Disconnected => "the port is gone: close it, then open it again once it is back"
        .WriteTimeout { written } => "the line took nothing more after $written octets"
        .System { code } => "the operating system reports errno $code"
    }
}
```

- **Denied:** `sudo usermod -aG dialout "$USER"` (`uucp` on some distributions), then log in again.
- **InUse:** the port is taken with a lock and `TIOCEXCL`. A program that takes neither is not noticed if it
  opened the port first. `TIOCEXCL` does not keep root out.
- **Refused:** the settings are read back; the speed may differ by 2 %. A `change` that fails may leave the port
  with some of the new settings: set it again.

## Limits

- Every wait has your limit, except `drain` and `close`, which wait as long as the octets take on the line
  (`close` at most the kernel's own time, usually 30 s). `discard_output` before `close` drops them on `cdc_acm`,
  not on `ch341` (39 ms and 4.1 s for 4000 octets at 9600 baud).
- `drain` can return before the adapter has sent the last octets (70 ms at 9600 baud): allow for that before
  you switch the direction of the line or measure a silence.
- The limit of `write` is for standing still: it starts again whenever the port takes something.
- Opening throws away what had arrived before, and never makes the port the controlling terminal.
- Raw mode, no software or hardware flow control, no control of RTS or DTR, no RS-485 mode.
- A character with a wrong parity may arrive as 0 or unchanged: only your protocol's checksum finds it.
- `Settings.duration_ns` and `Settings.bit_time_ns` give the time octets or bit times take, for protocols
  that live by silences (Modbus RTU, MS/TP). The library itself knows no protocol.

To work on it: `blood check && blood lint && blood test`; no test opens a real port. MIT, see [LICENSE](LICENSE).
