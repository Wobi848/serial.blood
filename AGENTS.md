# serial.blood

Serial ports for Blood 0.0.26 (pre-alpha), Linux, Windows and macOS (experimental), written entirely in Blood. Package and namespace `serial`, MIT.
What it does, what was decided and what comes later: `docs/concept.md`.

## Files
- `settings.blood` (public: `Settings` and times on the line), `error.blood` (public: `Error`), `termios.blood` (private: the
  settings as the kernel takes them, pure), `port.blood` (public: the system calls and `Port`), `ports.blood` (public: the list of ports)
- More of `Port`: `lines.blood` (control lines), `waiting.blood` (waiting octets), `break.blood`, `rs485.blood` (RS-485 mode);
  `marked.blood` (public: `MarkDecoder`, pure)
- `*_linux.blood`, `*_windows.blood` and `*_macos.blood` (private): the calls of each system behind `linux_x`,
  `windows_x` and `macos_x`, which the public function picks by `std.os.target()`; `termios_macos.blood` (pure), `overlapped_windows.blood` (private: ending the requests of Windows),
  `errors_windows.blood` (private: COM names and error codes, pure); `dcb.blood` (private: settings and time limits as Windows takes them, pure)
- `*_tests.blood` beside the files (`pty_tests.blood` and `pty_macos_tests.blood` make the pseudo-terminals); `examples/` are workspace members of
  their own; `docs/`; `.github/workflows/ci.yml` pins the compiler and its checksum (change with `workspace.blood`);
  `blood-lint.json` names the types that are move-only on purpose

## Rules
- Everything in Blood: no C code, no outside program (`stty`, `socat`), also not in tests. A test makes its own
  pseudo-terminal through `/dev/ptmx`; the calls of Windows are tested against stand-ins. Never open a real port in a
  test, never `/dev/ttyUSB*`, `/dev/ttyACM*`, `/dev/ttyS*` or `/dev/cu.*` that can exist, and no COM port that can exist. `blood test` runs on Windows
  too: a test that needs a Linux path has `@target(os: "linux")`.
- `ffi` lives only in this package. No call may hang; every wait has a limit (only `drain`, `close` and
  `set_break(true)`, which wait for the line, have none of the caller's; with flow control `drain` can wait forever and
  `close` until the kernel gives up; `output_waiting` lets a program look first).
- Errors are values (`serial.Error`), never ready-made texts. Every top-level item and field says `pub` or `priv`.
- Every `rust` block of `README.md` stands word for word in `readme_tests.blood`; the README has at most 120 lines.
- A new test has been seen failing before it passes. No file over 400 lines.
- Public names are not renamed or removed later: think about them now.
- Code, docs and commits in English. No AI attribution in commits.

## Blood
Do not guess the syntax: `~/.blood/toolchains/v0.0.26/share/skill/SKILL.md` and its `references/`, `blood guide <topic>` (`ffi`, `effects`,
`ownership`, `testing`), `blood map --sig 'std.x.*'`, `blood show --docs NAME`. Never build into `/tmp` (a small RAM disk); scratch files
go into `.scratch/`, which Git ignores.

## Check
`blood check && blood lint && blood test`

Then the translations for Windows and macOS (Linux cannot link them), and take the folders away afterwards:
`cd examples/port_tool && blood build --emit-ir --target x86_64-pc-windows-msvc -o ../../.blood/ir-win`
and `blood build --emit-ir --target aarch64-apple-darwin -o ../../.blood/ir-mac`
