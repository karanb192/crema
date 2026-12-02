# Crema

**Keep your Mac awake while your AI coding agents work, then release the hold after they go quiet.**

<p align="center"><img src="assets/hero.png" width="520" alt="Crema popover: sessions marked working or waiting per agent, manual keep-awake holds below"></p>

Crema is a menu bar app for macOS. It is a `caffeinate` you can actually see, and an [Amphetamine](https://apps.apple.com/us/app/amphetamine/id937984704) alternative built for a newer problem: you now run coding agents all day, in a dozen terminals, and "is anything still running" is a question you ask constantly.

The old keep-awake tools answer the wrong question. They know whether *you* clicked a toggle. They do not know whether Claude Code is mid-turn in one window while three others sit waiting for your next prompt. Crema does.

Crema never asks for your password. It installs no sudo rule, no background helper and no agent hooks. It watches processes, reads the session files and transcripts Claude Code already writes, and makes the same keep-awake call `caffeinate` makes. `brew install` is the whole setup.

> How do I keep my Mac awake while Claude Code (or Codex, or Gemini) runs, without leaving it awake all night? That is the question Crema exists to answer.

## What it does

- **Shows its receipts.** A rolling ledger in the popover: how long Crema actually held the Mac awake over the last day, and how many times it let go. A keep-awake app should be able to prove it lets your Mac sleep.
- **Holds the Mac awake while it detects agent activity.** After every agent reads as waiting, a 10-minute grace window runs out and Crema releases its automatic hold. A manual hold, the screen switch, or a running batch rule can keep it awake longer.
- **Shows working vs waiting.** The popover lists each detected session by name (the session name Claude Code records, which is the thread title in apps such as T3 Code, else its project folder), the app it runs in, and its estimated activity. The menu bar count is sessions currently marked working.
- **Hold it yourself too.** All agents finished but you are still reading the diff? Keep the Mac awake for 30 minutes, 1, 2, 3, 4, 6, or 8 hours, or until you turn it off. The screen switch keeps both the Mac and its display awake until you switch it off, even after a timer ends.
- **Pause.** One click releases Crema's holds immediately, even during a scan. The Mac sleeps on its normal schedule until you resume. Timers and the screen switch also take effect during a scan.
- **Watches batch jobs too.** The built-in ffmpeg rule holds while the process runs. Adding another process currently requires a source change to [`Rule.defaults()`](Sources/CremaCore/Rule.swift). There is no custom-rule editor in the app yet.

Claude Code ships as a preset that is on by default. Nothing to configure before it is useful.

## See it work

<p align="center"><img src="assets/demo.gif" width="640" alt="Crema demo: the popover lists sessions working and waiting, the count drains to zero, the Mac sleeps"></p>

## Why not just use caffeinate, Amphetamine, KeepingYouAwake, or Adrafinil?

| Tool | What it does | What it misses |
| --- | --- | --- |
| [`caffeinate`](https://ss64.com/mac/caffeinate.html) | The built-in CLI. Holds a power assertion until you kill it. | Invisible. You forget which terminal ran it, and you cannot see the rest. |
| [Amphetamine](https://apps.apple.com/us/app/amphetamine/id937984704) | Rich triggers, including "while an app runs." | Manages only its own assertion. No per-session agent view. |
| [KeepingYouAwake](https://github.com/newmarcel/KeepingYouAwake) | A clean menu bar toggle over caffeinate. | A toggle, not a monitor. It cannot tell working from waiting. |
| [Caffeine](https://www.caffeine-app.net/) | The 2006 original. On or off. | Same. |
| [Adrafinil](https://github.com/kageroumado/adrafinil) | The closest match. Knows when an agent turn starts and ends, and can keep a closed lid awake. | The turn signal comes from hooks it installs into each agent, and the closed-lid mode runs `pmset disablesleep` as root. |

The first four cannot tell an agent working from one waiting for you, which for an all-day agent user is the whole question. Adrafinil can, and it is the pick if you want the lid shut. Crema gets there by watching, with no root and nothing installed into your agents. The cost is that watching is an estimate (see [Limits](#limits)).

## Leave the lid open

On battery, macOS sleeps a MacBook when the lid closes, whatever app-level holds say. Getting past that takes root, which is why Crema does not try. A shut laptop that stays awake also tends to end up in a bag or on a bed with an agent still running and nothing cooling it. Apple asks for [a stable surface with good ventilation](https://support.apple.com/en-us/102336).

An agent run does not need the lid shut. Leave the laptop open on the desk and let the screen sleep. Crema holds only the system awake unless you turn on the screen switch. Clamshell mode (lid closed, external display and power) works as usual.

## Install

Via Homebrew:

```bash
brew install --cask karanb192/tap/crema
```

Builds are Developer ID signed and notarized, so the app opens first try with no
Gatekeeper hoops. Apple Silicon only.

Or build from source (Xcode 15+ / Swift 5.9+):

```bash
git clone https://github.com/karanb192/crema.git
cd crema
make run      # builds a release .app and launches it
```

The cup appears in your menu bar. There is no Dock icon and no window; it is a background menu bar app.

To start Crema when you sign in, open its menu and select **Open at login**. If macOS asks for approval, click **Open Login Items** and enable Crema in System Settings.

## How it works

- **Power** uses [`IOPMAssertionCreateWithName`](https://developer.apple.com/documentation/iokit/1557134-iopmassertioncreatewithname), the same call `caffeinate` makes. Crema holds one system-sleep assertion and, when the screen switch is on, one display-sleep assertion.
- **Turn detection** estimates activity from the CPU an agent and the processes it started use, and from recent transcript writes. The agent's own CPU counts from 4% of a core; the processes it started count once they average a fifth of a core over 30 seconds, so brief helpers such as a status line do not. Claude Code gets the most direct signals. A shell command the session started and that is still running (a long tool call, or a job it put in the background and will come back to) counts as working once it is 15 seconds old, while its processes keep using CPU (at least 5 CPU-seconds every 10 minutes), for at most 3 hours. Otherwise Crema uses Claude's own busy or idle status from `sessions/<pid>.json` in its config directory when that file exists, else the write time of that session's transcript, else the newest transcript in its project folder when no other Claude session reads that transcript folder. Other agents use CPU activity. Both signals can miss long, quiet steps. A short sticky window keeps brief pauses from changing the state repeatedly.
- **Attribution** names each session from Claude Code's own session record, else a cleaned-up folder name. The app it runs in is the nearest parent process that is a GUI app. Each Claude process is read from its own `CLAUDE_CONFIG_DIR`, so several accounts on one Mac work without setup; a non-default account is labeled (`personal` for `~/.claude-personal`). The row also names the command a running shell job is busiest with (`xcodebuild running`). Claude Code's daemon, its unclaimed background workers and its bundled tools, and the Codex app server's supervisor, are not counted as sessions. A background worker that a session has claimed counts like any other session.

The engine lives in `CremaCore` and is covered by unit tests, including an integration test that creates a real assertion and confirms macOS lists it via `pmset -g assertions`. App tests hold a scan open to check that Pause, timers, the screen switch, and rule changes survive its completion. The awake ledger records confirmed system holds, including when macOS refuses a requested hold.

```bash
make test
```

## Agents supported

Presets ship for the agents below and are enabled by default. Claude Code uses recent transcript writes when its working directory is unambiguous. The others use CPU activity. Custom agent rules added in source also use CPU activity.

| Agent | Process | Preset |
| --- | --- | --- |
| [Claude Code](https://github.com/anthropics/claude-code) | `claude` | yes |
| [Codex CLI](https://github.com/openai/codex) | `codex` | yes |
| [Gemini CLI](https://github.com/google-gemini/gemini-cli) | `gemini` | yes |
| [Copilot CLI](https://github.com/github/copilot-cli) | `copilot` | yes |
| [opencode](https://github.com/sst/opencode) | `opencode` | yes |
| Anything else | any | custom rule |

## Limits

Known gaps, stated here so you do not find them the hard way:

- Working and waiting are estimates. A long network wait, or a tool call whose processes average under a fifth of a core over 30 seconds, can read as waiting: for Claude Code after about 2.5 minutes without a transcript write, for agents watched by CPU within seconds. A busy background process an agent started, such as a dev server or a watcher, keeps that session working while it uses CPU. Claude sessions that share a transcript folder need a session-specific signal to attribute writes. Sessions using different account stores can use their own folders even in the same checkout. Use a manual hold when a long unattended job must stay awake.
- Crema watches processes owned by your macOS user. Another user's agent or batch job does not hold your Mac awake. With no agent, batch process or active hold, Crema schedules checks 30 seconds apart instead of 5. macOS can delay the timer, and a short job can start and finish between checks. Opening the popover requests a check immediately.
- Closing the lid on battery sleeps the Mac, by design. Lid open or clamshell mode are the supported shapes. See [Leave the lid open](#leave-the-lid-open).
- Crema only sees its own holds. A stray hand-started caffeinate or another app's assertion is invisible to it for now; the radar for that is the top roadmap item.
- Claude Code writes its session names and status to `sessions/<pid>.json`, an undocumented format. A busy status on its own lasts up to 30 minutes from Claude’s status timestamp. Older, missing or future timestamps fall back to transcript writes, shell progress and CPU. A long quiet turn can therefore need a manual hold.
- The extra signal for a background shell command stops after 3 hours, or after 10 minutes with less than 5 CPU-seconds of progress. The independent CPU detector can still keep a busy descendant, such as a dev server, awake past 3 hours. Other agents use the CPU detector without this extra shell signal.
- A Codex app server hosts many threads in one process, so it shows as one session named after its folder.
- Apple Silicon only, macOS 13+.

## Status

Early but solid. The power engine and detection are unit-tested and in daily use; releases are Developer ID signed and notarized. Next up: precise turn signals for Codex, Gemini, Copilot and opencode, and a radar for power assertions Crema does not own (that stray hand-started `caffeinate`).

## License

MIT. See [LICENSE](LICENSE).
