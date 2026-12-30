# Roadmap

| Version | Contents | State |
|---|---|---|
| 0.1.0 | Linux: open, set, read, write, close, list the ports; any speed; `port_tool`; tested on two adapters | done |
| 0.2.0 | Control lines: set RTS and DTR, read CTS, DSR, DCD and RI; what opening and closing do to them | done |
| 0.2.0 | How many octets still wait to be read and to be sent | done |
| 0.2.0 | Flow control: RTS/CTS and XON/XOFF | done |
| 0.2.0 | RS-485 mode of the Linux kernel | done |
| 0.2.0 | Mark and space parity, 5 and 6 data bits | done |
| 0.2.0 | Marking characters that arrived with an error (`PARMRK`); lowering DTR and RTS at close (`HUPCL`) | done |
| 0.2.0 | Sending a break | done |
| 0.2.0 | USB vendor and product number in the list of ports | done |
| 0.2.0 | `port_tool` and the docs for all of it, tried on adapters | done |
| 0.3.0 | Trial: a serial port on Windows in Blood, tried on two adapters | done |
| 0.3.0 | The calls of Linux in files of their own, the package translates for Windows | done |
| 0.3.0 | Windows: open, set, read, write, drain, discard, close | done |
| 0.3.0 | Windows: control lines, waiting octets, break, flow control | done |
| 0.3.0 | Windows: list the ports with their USB numbers | done |
| 0.3.0 | Check, test and build on Windows by CI | done |
| 0.3.0 | `port_tool` and the docs for Windows, tried on two adapters | done |
| 0.3.1 | Windows: `write` and `close` keep their limits on a stopped line | done |
| 0.4.0 | macOS on Apple silicon: the functions of 0.3.1, checked by CI, not tried on adapters | done |
| later | Windows: try unplugging on adapters | planned |
| later | Offer the library to Blood, as a package or for `std` | planned |
| later | macOS: try it on adapters | planned |
