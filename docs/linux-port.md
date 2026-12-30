# BloodBot on Linux

[BloodBot 4d50d80](https://github.com/rakazobot/bloodbot/tree/4d50d80cc386a01325f8872d13e41ca95a006065) · [Rakazo e8dfc32](https://github.com/elie222/rakazo/tree/e8dfc32a4d1b0913e6ea7e6ed2703919ffcc5656) · [Blood 0.0.25](https://github.com/anomalyco/blood/tree/427981f4d5a53da52eaa1f70b75170bd23c2de46)

## Implementation status

The Linux core chat milestone now runs in Blood. On Debian 13 x86-64 with Mesa software Vulkan, the X11 test exercised login, Unicode draft retention, switching chats while streaming, persistence and logout. The regular client also sent and received a scripted message through a nested Wayland compositor. See the [current setup guide](../README.md#run-on-linux).

The following review describes the original commit linked above. The Linux build, SDK installer, executable-relative paths, test launchers, core chat verification and initial capability checks have since been implemented. Desktop portals, remote account validation, hardware GPU coverage, accessibility and platform helper parity remain open.

## Decision

Keep one native Blood application. Target an x86-64 glibc desktop first, using X11 for the first repeatable test and native Wayland before advertising support for both. Start with a disposable local chat. Ship a remote client only after testing HTTPS, streaming, browser handoff and file dialogs. Keep macOS builds and tests running throughout. This scope assumes the existing Rakazo backend and Node helpers remain available. Replacing them all with Blood would be a separate project.

The app uses Blood's window, scene and image APIs. Metal is below that interface. The [pinned UI manifest](https://github.com/anomalyco/blood/blob/v0.0.25/pkg/ui/package.blood) selects Linux C sources for the shell, text and wgpu. The costly work is in packaging, desktop services and feature-specific helpers. A separate UI implementation would duplicate the chat, settings, mail and workspace logic without addressing those dependencies.

## Linux experiment

I tested the unchanged client sources on Debian 13 x86-64 using the [official compiler release](https://github.com/anomalyco/blood/releases/tag/v0.0.25), verified against its published SHA-256, and Clang 19.1.7. Commands run from `apps/blood-bot` with the compiler and Clang available on PATH are reproducible without first constructing the Rakazo workspace.

```sh
blood pkg fetch
blood check
blood lint
blood test
blood build -o /tmp/bloodbot-linux
/tmp/bloodbot-linux
```

| Step | Observed result |
|---|---|
| Package fetch | 18 verified dependencies. A fresh installation initially refused the lockfile because package provenance receipts were missing. Fetch resolved that without editing the lock. |
| Check and lint | Both exited 0. Lint reported four advisories in client.blood:495, create.blood:171, main.blood:190 and view.blood:4. The unused Stdio finding needs checking against the verification driver before removal. |
| Unit tests | 204 executed, 204 passed, zero skipped or refused with Clang 19 available. The first attempt without Clang refused all 204. Blood disabled its verdict cache because it could not prove the native link inputs. |
| Direct build | Produced an x86-64 ELF executable. This bypasses the macOS packaging script. |
| Launch | Exit 3. Blood reported `built without Wayland/XCB/xkbcommon headers; native window host unavailable`. The binary only linked libc and the loader in ldd. No chat or window was demonstrated. |

The next experiment needs a clean UI rebuild with the full graphics stack. Running the existing binary on a different desktop cannot supply a backend omitted at compile time. I did not run the pinned Rakazo installation, PostgreSQL fixture, remote account flows, or macOS suite.

## Findings in priority order

File references below are relative to `apps/blood-bot/` unless rooted at `scripts/` or `packages/`. The review followed startup, request handling, native dependencies and test coverage across a client with 131 Blood files including tests and generated routes. It did not audit every product flow.

### P0 · A working compiler can still produce a windowless build

- `package.blood:1–16` opts into UI FFI and a relayout callback. Keep these declarations and the lockfile. Blood's [Linux build notes](https://github.com/anomalyco/blood/blob/v0.0.25/pkg/ui/README.md#linux-install-wgpu-native-outside-the-system-search-paths) specify Clang 19+, Vulkan, wgpu-native v29, Wayland, XCB, xkbcommon, FreeType, HarfBuzz and Fontconfig. Missing headers can silently select headless implementations.
- `main.blood:190–245` returns 2 for inconsistent cloud/port settings, 3 if the window fails, 5 for required asset reads or JSON parsing, and 4 for reactor setup. The app opens the window before loading assets. Log the failed step and resource name without logging message content. At line 417 the return from present is discarded. Check first-frame success and verify visible content, since a live process alone proves little.
- `build.sh:5–82` always stages a Mac bundle, runs Swift and Apple signing tools, and imports sources from Rakazo desktop and mobile. Even verification invokes Swift tests. `bundle-node.sh:5–14` explicitly requires signed darwin:arm64:24. Move platform selection ahead of these steps. Keep signing and helper checks intact on macOS.
- `scripts/rakazo.mjs:53–121` overlays selected files into a pinned workspace. Keep new scripts under the copied paths or extend the list and test a clean checkout. The setup assets in `test-report/shared` are separate from build output. Stage the same generators for both targets, including meetings, marks, symbols, palettes and raw avatar buffers. The core generator resolves sharp through ui-tokens (`packages/core/scripts/blood-bot-assets.mts:270`). Verify Linux native dependencies during setup.

### P0 · The current launchers cannot start a normal Linux session

- `hosting.blood:8–13` requires an absolute path ending in `.app/Contents/MacOS/BloodBot`. An ordinary Linux executable yields an empty bundle, so the default asset path becomes `/Contents/Resources`. `BLOOD_BOT_ASSETS` overrides data only. It cannot repair helper lookup.
- `packages/testkit/src/blood-bot/local.ts:330–338` and `verify.ts:89–99` hardcode app paths and supply a fresh environment. Passing only PATH and app variables loses DISPLAY, XAUTHORITY, WAYLAND_DISPLAY and XDG_RUNTIME_DIR. Explicitly forward required session variables, including DBUS_SESSION_BUS_ADDRESS for portals, plus locale and appropriate home/config paths. Avoid forwarding the whole fixture environment, which contains database and service secrets. Keep child-specific policies for curl and Node.
- `cloud.sh:3–6` also hardcodes Mac paths. `local.sh:5–28` needs a writable scratch directory, PostgreSQL tools on PATH, a non-root user, OpenSSL and migrations. Default an unset TMPDIR to /tmp with mktemp -d and retain cleanup. PostgreSQL belongs to local development and CI. A remote installation should start without it.

### P1 · Desktop actions need a real Linux implementation

- Blood's [desktop stub](https://github.com/anomalyco/blood/blob/v0.0.25/pkg/ui/desktop/desktop_stub.c) returns Unsupported for open, save and URL launch. In `main.blood:163–185` both picker errors become cancellation. The save request is cleared before the dialog returns. Distinguish cancellation, unsupported service and I/O failure. Offer retry without losing the download. The fixture path bypasses the picker, so attachment automation alone cannot certify it.
- `main.blood:345–362` already checks link confirmation and app paths. Preserve both checks. Use the XDG desktop portal OpenURI and FileChooser interfaces through a small adapter, ideally upstream in Blood. Handle asynchronous responses, parent windows, cancellation, document URIs, Unicode names and denied access. If implemented as a separate process, follow the existing bounded pipe pattern and pass only the session data it needs.
- `cloud.blood:3–34` uses a fixed curl executable with a cleared environment, config over stdin and protocol restrictions. Check curl availability and system CA discovery on the target distro. Preserve the current transport boundary. The loopback demo uses Blood HTTP and cannot prove remote connectivity. Test successful and rejected TLS, session token handling, event streams, interruption and logout against disposable fixtures.
- `commands.blood:5–14` uses cmd, which [Blood maps to Ctrl on Linux](https://github.com/anomalyco/blood/blob/v0.0.25/pkg/ui/README.md). Test physical Ctrl+K before changing bindings. Validate text composition, clipboard, focus, scaling, horizontal scrolling and screen-reader behavior separately on each backend. The pinned documentation flags limitations in these areas, particularly Wayland input methods and accessibility. Record observed support before release.
- `main.blood:325` and `right.blood:58–65` recognize absolute /usr/share/zoneinfo links. Relative links or copied /etc/localtime files silently select UTC. Test these cases and surface the selected zone before scheduling. Prefer an explicit IANA zone when detection fails.

### P1–P2 · Split portable jobs from platform-specific helpers

| Area | Concrete dependency | Linux disposition |
|---|---|---|
| Draft approvals, peer operations, products, cart, routine timing | `local_job.blood:7–28`, `build.sh:58–62` use five bundled JS files and Node 24 | Stage the existing esbuild outputs with a verified Linux Node runtime. Preserve --permission, empty environment, size limits, generation checks and deadlines. Exercise all five. Failure in `outgoing.blood:122–143` blocks outgoing draft approval, distinct from typing ordinary chat. |
| Page reader | `page_reader.blood:65`, PageReader.swift, PageLists.swift | Keep page creation separate from local rendering. Gate the viewer until a Blood view or validated browser handoff exists. Reuse page.json and list fixtures. |
| Region capture | `region_picker.blood:6–16`, RegionPicker.swift | Start with a portal-mediated screenshot and local crop if needed. Keep explicit preview, cancellation and cleanup. Test multi-monitor scaling and permission denial. |
| Dictation, read-aloud, calls | `dictation.blood:92`, `read_aloud.blood:190`, `call_pipe.blood:5–25` | Separate speech recognition, synthesis and duplex audio. Reuse message protocols. Evaluate Speech Dispatcher and PipeWire separately. Keep microphone features disabled until permissions, stop, device loss and cleanup work. |
| Menu chat, protected input, local hosting | `menu_chat.blood:65,93`, `protected_input.blood:112`, `hosting.blood:15–42`, `packages/core/scripts/blood-protected-input.mts:122` | The current trust check requires arm64, a Darwin release threshold and codesign. Keep disabled pending separate Linux package provenance, caller verification and lifecycle design. Never make the verifier return success by default. Keep ordinary remote-computer controls distinct from hosting this machine. |

## Implementation sequence

Each item is sized as a reviewable change or a series of related changes. The first three establish the local milestone. Desktop integration and remote testing can proceed independently once paths and capability handling exist.

1. **Prove rendering in CI.** Add a Linux workflow beside the existing Rakazo update workflow. Pin the compiler and renderer downloads by checksum. Fetch locked packages, check, lint and run unit tests. Install both display development stacks and fonts. Build with the documented BLOOD_CC wrapper and UI_LINUX_HAS_WGPU=1. Run the upstream two-frame smoke example from the matching Blood checkout, then a real window under Xvfb with Mesa lavapipe. Fail if the output is blank, the process exits early or the renderer silently falls back. Record the renderer, driver and library versions. Run a separate Wayland compositor job without DISPLAY and a physical GPU check before release.
2. **Split builds and resolve paths.** Keep the existing root commands. Dispatch in build.sh to common asset generation and platform-specific staging. Use a relocatable Linux tree with bin/BloodBot, libexec/bloodbot for executables and scripts, and share/bloodbot for data. Resolve from the real executable in one Blood module. Use a matching TypeScript launcher helper for dev and verification. Test a moved installation, spaces in paths, an unrelated working directory, missing assets and a missing helper. Keep development asset overrides separate from executable discovery. Provide a capability record to views, command menus and action handlers. Unsupported operations must give a clear reason and make no request or helper launch.
3. **Run a disposable local conversation.** Use Node 24, the repository's pnpm pin and PostgreSQL 18. Exercise setup from a clean checkout, check generated route drift, then run dev and verify. Preserve the staged driver substitution in build.sh:25–27. In tests/verify.blood.in:4–18 the driver watches stdin event 777 and rearms it. Assert a handshake, two successive commands and pixel readback before the full scenario. Sign in with the demo account, open a seeded chat, send text, receive a streamed reply, switch chats, retain an unsent Unicode draft, interrupt and reconnect without duplicates, resize and quit. Confirm the temporary database and child processes exit. Keep test-only hooks out of release builds.
4. **Restore portable features and desktop actions.** Package the five Node jobs, test successful and failed responses and stale results after switching chats. Implement portal actions, explicitly testing both a real dialog and a cancelled dialog outside the scripted attachment fixture. Run remote auth and streaming checks separately. Require an actionable error if the portal or curl is absent. Keep the existing macOS verification suite as a regression gate.
5. **Publish a limited Linux preview.** Start with a versioned tarball, launcher, desktop entry, icon, dependency list, licenses and checksums. Test it in a clean user account without the source tree, developer tools or PostgreSQL. Check shared-library resolution, launch via the desktop entry, Ctrl shortcuts, clipboard, light/dark rendering, high DPI and shutdown. Compare idle CPU, proportional set size, GPU allocation and chat-switch latency on the same Linux machine. The macOS footprint numbers are not a Linux baseline. Track unsupported features in the README. Add arm64 and distribution packages after repeating the same checks on those targets.
6. **Expand feature coverage separately.** Prioritize page viewing and screenshot review, then speech and calls, then the features requiring a new trust model. Require one success case, cancellation or denial, helper failure and cleanup for each. Share fixtures with macOS where possible. Do not count matching RPC names as end-to-end coverage.

## Release criteria

| Claim | Required evidence |
|---|---|
| Linux source builds | Clean checkout, locked dependencies, passing Blood checks and tests, native executable |
| Linux local chat works | Real rendered frame and complete disposable conversation on each advertised display backend |
| Linux remote preview works | Fresh installation, verified remote sign-in, streaming and recovery, browser and attachments, documented limitations |
| Feature parity | Per-feature integration tests including denied permissions and helper failures, accessibility and input results, macOS regression pass |

The first engineering decision after the rendering test is whether the pinned Linux backend meets the project's text input and accessibility requirements. If a required behavior fails, reduce it to a small Blood UI example and evaluate a targeted upstream fix or version change before expanding the helper work.
