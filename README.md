# BloodBot

A native macOS and experimental Linux AI assistant built in [Blood](https://blood-lang.org/). BloodBot uses Metal on macOS and Vulkan on Linux and connects to [Rakazo](https://github.com/elie222/rakazo), an open source, self-hosted [Grok Bot alternative](https://rakazo.com/grok-bot-alternative/).

[Explore BloodBot](https://rakazo.com/bloodbot?utm_source=github&utm_medium=referral&utm_campaign=bloodbot) · [Run on your Mac](#run-on-your-mac) · [Run on Linux](#run-on-linux) · [Benchmarks](#benchmarks) · [Compare with ExactBot](https://github.com/rakazobot/exactbot) · [Source](apps/blood-bot/)

![BloodBot on macOS showing a table of workshop signups, room assignments and remaining capacity in a chat](media/blood-table-light.png)

How much memory does a desktop assistant need when you leave it open all day? BloodBot lets us measure a native client against Rakazo’s Electron app while keeping the server and conversation data the same.

## What to try

- **Save a reply as a page.** Select a bot reply and choose **Create private page**. [Review what gets copied](docs/screenshots/native/blood-private-confirm.png), then [choose who can see it](docs/screenshots/native/blood-private-page.png).
- **Manage Vault, Security and Mail labels.** Add or remove [Vault items](docs/screenshots/native/blood-vault.png), manage API keys, MCP clients and [trusted link sites](docs/screenshots/native/blood-security.png), and filter or tag [Mail threads with labels](docs/screenshots/native/blood-mail-labels.png).
- **Claim a bot email address and control computers.** Claim an inbound address in [Chat details](docs/screenshots/native/blood-bot-email.png), or [restart, erase, recover, or keep a running computer awake](docs/screenshots/native/blood-computer-controls.png).
- **Ask about your screen.** In a private bot chat, choose **Select screen region**, drag over an area and review the image before sending it with a question.
- **Follow a task in progress.** Open a helper in chat to see what it’s doing. Choose **Stop helper** to stop that task while the main chat continues.
- **Find your way back.** Press **⌘K** to jump to a chat, action, Space or setting.

## Run on your Mac

**Pre-alpha.** Use a disposable account. The local demo uses scripted replies and a temporary database. Connecting a real account can change data and incur charges.

On an Apple silicon Mac, install Xcode Command Line Tools, [Blood 0.0.25](https://github.com/anomalyco/blood), the signed arm64 build of Node.js 24, pnpm and PostgreSQL 18. Make sure `initdb` and `pg_ctl` are on your PATH.

```sh
git clone https://github.com/rakazobot/bloodbot.git
cd bloodbot
pnpm run setup
pnpm dev
```

Choose **Sign in with demo account**. Quitting discards the demo session.

## Run on Linux

**Experimental core chat.** Use a disposable account. The local demo connects the native Blood UI to an isolated Rakazo server with scripted replies. No API key is required. Quit the app to discard the demo database.

Start on x86-64 Linux (x86-64-v3 CPU) with a Vulkan driver and X11 or Wayland. Install [Blood 0.0.25](https://github.com/anomalyco/blood/releases/tag/v0.0.25), Node 24.24.0 or a later 24.x, pnpm 12.18.0 and PostgreSQL 18. Make sure `blood`, `node`, `pnpm`, `initdb` and `pg_ctl` are on PATH. The launcher also checks /usr/lib/postgresql/18/bin. Run as a regular user.

On Debian 13 or Ubuntu 24.04, install the remaining build and verification dependencies. Mesa provides a software Vulkan driver for CI. Use your system's GPU driver for normal desktop use.

```sh
sudo apt-get install git curl unzip openssl build-essential clang-19 \
  libwayland-dev libxcb1-dev libxcb-randr0-dev libxkbcommon-dev \
  libfreetype-dev libharfbuzz-dev libfontconfig-dev libvulkan1 \
  mesa-vulkan-drivers fonts-dejavu-core xvfb xauth x11-utils imagemagick
```

If you unpacked a source archive, run `git init` in its root first. The workspace overlay uses Git to enumerate files.

From this checkout, install the checksum-pinned wgpu-native SDK in your user data directory, generate the pinned server workspace, and launch the app.

```sh
bash scripts/linux-wgpu.sh
pnpm run setup
pnpm dev
```

Choose **Sign in with demo account**, open **Scout**, and send a message. Use **Ctrl+K** to search. To exercise sign-in, Unicode drafts, chat switching during a streaming reply, saved history and sign-out on a virtual display, run:

```sh
xvfb-run -a -s '-screen 0 1440x960x24' pnpm run verify
```

The verification gallery is in the printed workspace under `test-report/blood-bot/<timestamp>/index.html`. The Linux suite captures its own X11 window. Use an isolated display for reliable screenshots. Verification needs the Vulkan loader even under Xvfb.

`pnpm run build` creates `.rakazo/<commit>/apps/blood-bot/build/linux/`. Keep bin, share and libexec together and keep the SDK installed. Launch `bin/BloodBot` directly to choose an existing server. Remote accounts can change data and incur charges. For a custom renderer installation set BLOOD_CC to an absolute compiler wrapper path, with the wrapper in the SDK's bin directory and headers under its include directory.

Linux does not yet provide native file dialogs, link opening, region capture, audio and calls, protected input, the native page viewer, menu chat or local hosting. Some actions are hidden. Others may still show an unavailable message. See the [port review and remaining milestones](docs/linux-port.md).

## Benchmarks

We built two experimental native clients against the same [Rakazo](https://github.com/elie222/rakazo) server to compare against Electron:

- **BloodBot** (this repo) — native Blood UI on macOS and Linux. The measurements below cover macOS.
- **[ExactBot](https://github.com/rakazobot/exactbot)** — cross-platform (macOS, iOS and web), written in Expo Exact (Contract UI, TypeScript logic, Rust engine).

In an [early comparison](https://github.com/elie222/rakazo/blob/25172c656447ef1caea8a082f23d6feafd0d88fe/apps/blood-bot/README.md#benchmarks):

| Median | BloodBot | [ExactBot](https://github.com/rakazobot/exactbot) | Rakazo Electron 0.34.0 |
| --- | ---: | ---: | ---: |
| Platforms | macOS | macOS, iOS, web | macOS, Windows, Linux |
| App size on disk | **17 MiB** | 105 MiB | 635 MiB |
| Idle memory | **70 MiB** | 227 MiB | 306 MiB |
| Memory while switching chats | **178 MiB** | 249 MiB | 675 MiB |
| CPU time for 100 switches | **0.82 s** | 41.93 s | 6.65 s |

These are historical medians from three runs on an Apple M4 Pro with macOS 27.2.1. We measured the physical memory footprint of each client’s process tree while alternating between an empty chat and a 100-message chat. ExactBot used a development build with extra view inspection and failed billing requests; CPU time includes automation overhead, and features and drivers differed across builds.

Install Rakazo in `/Applications`, leave port 5173 free and run `pnpm benchmark` for a fresh comparison. When sharing results, include the client revisions, build modes, hardware and OS version.

## Keeping up with Rakazo

The [client](apps/blood-bot/) lives here. [Rakazo](https://github.com/elie222/rakazo) owns the API and shared product definitions. Run `pnpm sync` to refresh the upstream inputs and `pnpm parity` to check coverage. The [ExactBot experiment](https://github.com/rakazobot/exactbot) explores the same product on macOS, iOS and the web.

## Developing against Rakazo

Edit the files in this repository. The commands above copy your changes into an ignored workspace under `.rakazo/<commit>/`. That directory also holds generated files, builds and test reports. Run commands from the client’s internal documentation there. Workspace edits can be overwritten.

- `pnpm run sync` regenerates `apps/blood-bot/rpc_routes.blood` (all contract RPC route constants from `@rakazo/contracts`) and shared assets using the commit in `rakazo.lock`. Set `RAKAZO_SOURCE` to the absolute path of an existing Rakazo clone to fetch locally.
- `pnpm run update` selects the latest Rakazo main. Run `pnpm run setup`, `pnpm parity` and `pnpm run verify` before committing the new pin. The weekly workflow proposes the same change for review when Actions can create pull requests.
- `pnpm run metrics` uses the authenticated GitHub CLI for a snapshot of stars and repository traffic. Links to Rakazo carry the client campaign name for referral analysis.

Run `pnpm parity` to generate `test-report/electron-gaps.md` in the printed workspace. Each entry points to a direct call in Electron’s web renderer without a matching literal in BloodBot. The companion `routes.json` includes the full contract inventory and renderer call sites. Dynamic calls may be missing and a matching route does not establish full feature coverage.
