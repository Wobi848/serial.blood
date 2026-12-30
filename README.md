<div align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="assets/banner-dark.svg"><img src="assets/banner-light.svg" alt="serial.blood" width="720"></picture></div>

# serial.blood

Serial ports for [Blood](https://github.com/anomalyco/blood), in Blood alone: no `stty` or other program, no C code.
The speed is a number, so 76800 or 250000 baud work if the adapter can make them. **State: pre-alpha, Linux and
Windows, built with Blood 0.0.26.** Tested on x86-64 with WCH CH343 and CH340 RS-485 adapters up to 115200 baud. Not
tested: arm64 Linux, other adapters (FTDI, CP210x), faster speeds, a long line, RS-485 mode, control lines on wires, unplugging on Windows.
> **macOS 15+ (Apple silicon, from 0.4.0) is EXPERIMENTAL: tested on pseudo-terminals at most, NEVER on an adapter. Reports welcome.**

## Add it to a package

It declares system calls (`ffi`), which you must allow; `.Fs` is for the list of ports: `blood pkg add github:Wobi848/serial.blood@v0.3.1 --name serial --caps Fs --allow-ffi`, or by hand:

```text
Package {
    name: "app"
    entry: "app.main"
    caps: [.Fs, .Stdio]
    deps: [Dep { name: "serial", source: .Git { url: "https://github.com/Wobi848/serial.blood.git", tag: "v0.3.1" }, caps: [.Fs], allow_ffi: true }]
}
```

## Open, write, read, close

A `Port` has one owner and must be closed: `defer`. `write` hands the octets to the driver, `drain` waits until it has
sent them. `read` waits for the first octet at most the time given, appends what arrived (at most 4096 a call) and
returns 0 if nothing came; a message may come in pieces. Provide `serial.System` once, around the code.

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

pub fn main() needs { std.sys.Stdio, std.sys.Poll } fails { std.sys.IoError } {
    provide { serial.System } {
        match try { ask("/dev/ttyUSB0", std.bytes.of_str("hello\n"))? } {
            .Ok(answer) => std.sys.Stdio.write_out("${answer.len()} octets\n")?
            .Err(error) => std.sys.Stdio.eprintln(advice(error))
        }
    }
}
```

`Settings { baud: 38400 }` is 8N1 without flow control; `port.change` sets it anew. The rest:
- `data_bits` `.Five` to `.Eight`, `parity` `.None`, `.Even`, `.Odd`, `.Mark`, `.Space`, `stop_bits` `.One`, `.Two`.
- `flow` `.RtsCts` or `.XonXoff` (not for binary data: takes out 0x11 and 0x13). On Linux both adapters ignored a 0x13.
- `line_errors: .Marked` marks wrong parity, frame errors and breaks where the driver reports them (neither test adapter
  did); `MarkDecoder` takes the marks apart. `hang_up_on_close: true` lowers DTR and RTS on close.
- `set_rts`, `set_dtr`, `input_lines` (CTS, DSR, DCD, RI); opening raises DTR and RTS.
- `input_waiting` (Linux counts at most 4095), `output_waiting` (what the driver says is still to send).
- `set_break(true)` holds the line until `set_break(false)`. `drain` first: a break may destroy octets on their way.
- `set_rs485(.Some(serial.Rs485 {}))`, `rs485`: Linux's RS-485 mode. Stays on after `close`; while on, `set_rts`, `set_dtr` do nothing.

## List the ports

`serial.list_ports()` opens no port; USB adapters first. `serial.list()` needs no `serial.System`, but is Linux only.
On macOS `list_ports` gives the callout devices `/dev/cu.*`, Bluetooth's too. A `PortInfo` has `path`, `usb`,
`manufacturer`, `product`, `serial_number`, `vendor_id`, `product_id` and `by_id` (`None` on macOS and Windows).

```rust
fn print_ports() needs { serial.System, std.sys.Fs, std.sys.Stdio } fails { serial.Error, std.sys.IoError } {
    for port in serial.list_ports()? {
        let name = port.product ?? ""
        std.sys.Stdio.write_out("${port.path}  $name\n")?
    }
}
```

## port_tool, Windows and macOS

[examples/port_tool](examples/port_tool): `list`, `lines PORT` (switches RTS and DTR), `listen`, `loop` (TX joined to RX)
and `pair PORT_A PORT_B` (two joined adapters). `loop` and `pair` **send**: not on a plant, nor `lines`. On macOS open
`/dev/cu.*`; mark and space parity are `Refused`, RS-485 mode `Unsupported`. On Windows a `path` is a COM port such as
`COM3`; `.Marked` and `hang_up_on_close` are `Refused`, the RS-485 mode and `set_rts` with `.RtsCts` `Unsupported`. Both
adapters stopped on XOFF and with CTS off. `write` returns when nearly all is sent (give it time and a margin), but with
CTS off it may succeed and send nothing. Port in use or no right: `InUse`.

## Errors

Errors are values of `serial.Error`, never ready-made texts. What to tell the user is up to the program:
```rust
fn advice(error: serial.Error) -> str {
    match error {
        .NotFound => "no such port: is the adapter plugged in?"
        .Denied => "not allowed: add your user to the group dialout (or uucp), then log in again"
        .InUse => "the port is in use: stop the other program (ModemManager and serial monitors take ports)"
        .NotSerial => "that path is no serial port"
        .Unsupported => "the driver or the port cannot do this"
        .Refused { setting } => "the driver does not take this setting: $setting"
        .Disconnected => "the port is gone: close it, then open it again once it is back"
        .WriteTimeout { written } => "the line took nothing more after $written octets"
        .System { code } => "the operating system reports error $code"
    }
}
```

- **Denied** (Linux): `sudo usermod -aG dialout "$USER"` (`uucp` on some distributions), then log in again.
- **InUse** (Linux): a program with neither a lock nor `TIOCEXCL` is not noticed if it came first; root is not kept out.
- **Unsupported** is not certain: some drivers accept a call and do nothing. **Refused:** settings are read back, speed ±2 %. After a failed `change` or `set_rs485` set them again.

## Limits

- `read` and `write` have your limit (that of `write` starts again whenever the port takes something). `drain`,
  `set_break(true)` and `close` wait for the line without one; `close` usually at most 30 s. With flow control the other
  end can stop the line: then `drain` and `set_break(true)` can wait forever. After a `WriteTimeout` then call
  `discard_output` before `close`, else `close` can take 30 s (no help on `ch341`).
- `drain` can return early (70 ms at 9600 baud): allow for that before you switch the direction of the line.
- Opening discards what had arrived. A wrong parity may arrive as 0 or unchanged: only your checksum finds it.
- `Settings.duration_ns` and `bit_time_ns` give the time octets or bit times take (Modbus RTU, MS/TP).

What is new: [CHANGELOG.md](CHANGELOG.md). More: [docs/concept.md](docs/concept.md). To work on it: `blood check && blood lint && blood test`. MIT, see [LICENSE](LICENSE).
