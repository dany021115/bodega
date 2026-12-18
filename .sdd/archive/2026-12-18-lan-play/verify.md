# lan-play: verify (2026-12-17)

Each requirement of `specs/lan-play.md`, checked on `feat/lan-play` at `fce9027` (PR #65) with the
commands' real output, and the user's real matches of 2026-12-16 and 2026-12-17.

- The agent scenarios all pass.
- Some user scenarios are still open, listed at the end. LN13's own path is one of them.
- After this check the user chose to ship 1.22.0 with n0's public relay (LN6, amended). It is out
  for Linux since 2026-12-17 and for the Mac since 2026-12-18. Where the text below says that the
  release waits for T14, that decision replaces it.
- Verify changed the spec twice:
  - LN2 said the parent only waits. It also configures the interface and adds the LN7 and LN13
    routes after its checks.
  - LN13 gains the shared-computer limit.

## Summary

| Req | Agent | User | Evidence |
|---|---|---|---|
| LN1 Installing | Met | Install met; uninstall open | Engine and bloc tests; helper 0.2.0 installed on the Mac |
| LN2 Privileges | Met | Cleanup on quit met; `ps`, forced kill open | Parser test; setuid refusal test; clean exits watched |
| LN3 Interface | Met | Met | Subnet and overlap tests; `feth7800` and `bodega0` seen live |
| LN4 Rooms | Met | Met (Mac and Linux, two connections) | Room tests over iroh; three real rooms |
| LN5 Frames | Met | Met | Switch and oversize tests; unicast and subnet broadcasts crossed |
| LN6 Contacts | Met | `lsof` open; **release waits for T14** | Endpoint code; relayed MTU test against n0's relay |
| LN7 Broadcasts | Met | Mach9 and Linux met; Rosetta and switch-off open | Capture, guard and ports tests; Blur's search crossed |
| LN8 Switch | Met | — | Engine and widget tests |
| LN9 Page | Met | Met | 21 page and bloc tests, in English and Spanish |
| LN10 Ports | Met | — | Engine order test; dialog name and copy tests |
| LN11 CLI | Met | — | Parsing and "install first" tests |
| LN12 Repo | Met | — | All suites, the license test, CI, `version.sh check` |
| LN13 Aliases | Met | **Open** | 6 unit and room tests; no alias route seen in a real match yet |

## The suites

```
$ cargo fmt --check
fmt: clean
$ cargo test --locked
test result: ok. 29 passed; 0 failed; 1 ignored; ... (unit tests)
test result: ok. 2 passed; 0 failed; 0 ignored; ... (tests/cli.rs)
test result: ok. 2 passed; 0 failed; 0 ignored; ... (tests/licenses.rs)
$ cargo test --locked the_mtu_fits_a_relayed_datagram -- --ignored
test room::tests::the_mtu_fits_a_relayed_datagram ... ok
$ cargo clippy --all-targets --locked -- -D warnings            (macOS)
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 1.36s
$ cargo clippy --all-targets --locked --target x86_64-unknown-linux-gnu -- -D warnings
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 1.77s

packages/engine$ dart analyze
No issues found!
packages/engine$ dart test
02:12 +754 ~5: All tests passed!

apps/bodega$ flutter analyze
No issues found! (ran in 2.7s)
apps/bodega$ tool/check_layers.sh
Layers OK
apps/bodega$ flutter test
00:55 +1445 ~8: All tests passed!

$ tool/version.sh check
OK: version 1.22.0 (tag v1.21.1).
```

GitHub's checks on `fce9027`: `lan (macos-15)` pass, `lan (ubuntu-24.04)` pass, `test` pass.

## LN1 Installing the helper

```
ok   LN1 installing the helper installed: set-user-ID, the owner, and the shipped version
ok   LN1 installing the helper the prompt names only the two paths, quoted
succ LN1 check: not installed, and the name last used
succ LN1 install: checked again once done
succ LN1 a cancelled prompt says it was not installed
succ LN1 an outdated helper asks to install again
```

User:

- The user installed 0.1.1, 0.1.2 and 0.2.0 on the Mac from the page, and the Linux friend
  installed too. Each time the password was asked once, and the next rooms opened without asking.
- `/Library/PrivilegedHelperTools/bodega-lan --version` printed `0.2.0` on 2026-12-17.
- Open: uninstalling from the page.

## LN2 The helper's privileges

```
test cmd::tests::unknown_and_oversized_commands_are_refused ... ok
test without_set_user_id_root_it_refuses_with_an_error_event ... ok
test helper::tests::the_parent_takes_only_a_room_address ... ok
test helper::tests::the_parent_routes_only_a_private_alias_through_another_player ... ok
```

- **Its environment.** `helper.rs:74` removes the caller's environment and sets a fixed `PATH`
  (`/usr/bin:/bin:/usr/sbin:/sbin`). So `ifconfig`, `route` and `ip`, run as root, are the
  system's.
- **The spec, changed.** It said the parent keeps root only to wait for the child. It also:
  - configures the interface from the child's first line (since T3);
  - routes 255.255.255.255 behind a VPN (T18);
  - adds the LN13 routes after its checks.
- **User, met.** Each time the debug app was closed, the watcher showed `helper processes: 0`,
  `room interfaces: none` and `255.255.255.255 goes to: en0`.
- **User, open:**
  - `ps -o user,command` while in a room;
  - the leftover cleanup after a forced kill of both processes.

## LN3 The room's interface

```
test subnet::tests::choose_skips_what_overlaps ... ok
test subnet::tests::overlap_on_the_shorter_mask ... ok
test room::tests::a_member_whose_network_overlaps_the_room_refuses_it ... ok
test room::tests::the_mtu_fits_the_first_datagram ... ok
test room::tests::the_mtu_fits_a_relayed_datagram ... ok          (with --ignored, over n0's relay)
```

User:

- The watcher showed `room interfaces: feth7800=10.78.88.2 feth7801=` on the Mac on 2026-12-17.
- The Linux friend's `ip -br -4 addr` showed `bodega0` with its `10.78.169.x` address on
  2026-12-16.

## LN4 Rooms

```
test room::tests::a_room_lists_its_players_and_switches_their_frames ... ok
test room::tests::a_wrong_code_and_a_full_room_are_refused ... ok
ok   LN4 the helper's lines make the room's state
ok   LN4 a room: its first line, the ports every 2 s, the room file, leave
ok   LN4 a member's room ends when the helper does
```

User:

- On 2026-12-16, the Mac on Starlink and the Linux friend on their own connection were in a room
  together.
- On 2026-12-17, the Mac joined a new colleague's room (`10.78.88.1`) and played Blur.
- Not recorded: whether the path was direct or relayed.

## LN5 Frames

```
test switch::tests::broadcast_goes_to_all_but_the_sender ... ok
test switch::tests::unicast_goes_where_its_address_was_learned ... ok
test switch::tests::a_member_that_left_is_forgotten_and_short_frames_go_nowhere ... ok
test room::tests::a_frame_too_big_for_a_datagram_is_dropped_and_counted ... ok
```

User, measured on 2026-12-16 with the probe and the helper's `nettop` byte counts:

- a unicast to the friend went out: +22.7 KB;
- a subnet broadcast to `10.78.61.255` went out: +23.8 KB;
- Blur's search reached the friend's `bodega0` 0.3 s after it left the Mac, and the friend's 160-byte
  reply came back to `10.78.169.1:50001`.

## LN6 What the helper contacts

- **The endpoint.** `room.rs:100`, `endpoint()`, builds on `presets::Minimal`, with no discovery
  services, and `RelayMode::custom([url])`, the one relay in the code (or none in tests).
- **The relay.** `ok LN6 the relay: Bodega's, unless the home names another`.
- **The relayed path.** `the_mtu_fits_a_relayed_datagram` passed today over n0's relay.
- **Open:**
  - `lsof -i -n -P` for the helper while in a room;
  - **T14**, Bodega's own relay. Until it exists, `lanRelay` is n0's public relay, which n0
    allows for development only, and the spec says the release waits for it.

## LN7 The game's broadcasts reach the room

```
test capture::tests::keeps_only_this_computers_broadcasts_from_the_named_ports ... ok
test capture::tests::only_255_255_255_255_is_a_limited_broadcast ... ok
test capture::tests::rewrites_the_source_and_both_checksums ... ok
test capture::tests::a_zero_udp_checksum_stays_zero ... ok
test capture::tests::the_room_gets_only_the_named_bottles_limited_broadcasts ... ok
test platform::tests::the_broadcast_route_message_is_whole ... ok
ok   LN7 the launch's variable on, in a room: its interface, and a log line
ok   LN7 the launch's variable on, no room: nothing, and the log says why
ok   LN7 the launch's variable off, or a Wine without the patch: nothing at all
ok   LN7 the ports set: Native bottles on the Mac, all on Linux, switch on
ok   LN7 the ports are listed on another isolate, beside a room
ok   settings LN7 a launch: the variable and its log line only when on
```

User, met:

- **A Mach9 bottle on the Mac, with a VPN as the default route.** The broadcast route went to
  `feth7800`, and Blur's search reached the Linux member (T18, T19).
- **Linux with Mullvad.** `wg0-mullvad` was found by `ip route get`, so the broadcast route went
  to `bodega0` (0.1.3), and the Mac saw the friend's match.

Open:

- a Rosetta bottle, which needs an engine built with patch 0031 (T17);
- the probe with the switch off.

## LN8 The switch

```
ok   settings LN8 lanPlay: off without the key, saved only when on
ok   settings LN8 rooms are a capability of the Mac and of Linux
LN8 the LAN switch, on both engines, with the room's note        (pages_test.dart)
LN8 no LAN switch on a host without rooms                        (pages_test.dart)
```

## LN9 The app: Play with friends

All 21 tests of `lan_page_test.dart` and `lan_bloc_test.dart` pass, among them:

```
succ LN9 open: opening, then open with its code and players, then left
succ LN9 join: a wrong code ends it, and says so
succ LN9 a member sees the room closed
succ LN9 in en|es not installed: why, and Install
succ LN9 in en|es Linux without pkexec: the command, no button
succ LN9 in en|es no room: open, or join with a code, with the name
succ LN9 in en|es the creator: the code, the players, and Leave asks
succ LN9 in en|es a member: no code, and Leave without asking
succ LN9 in en|es every error in plain words
```

Also `LN9 the rooms page has an item where rooms work` (`pages_test.dart`).

User: on the Mac and on Linux, from Install to a shared room and back, several times on
2026-12-16 and 2026-12-17.

## LN10 Ports

```
ok   LN10 the room's address first, the rest as found
```

`ports_dialog_test.dart` checks:

- the room's row reads `Bodega room` and never `feth7800`;
- Copy copies `10.78.42.2:51557`.

## LN11 The CLI

```
ok   LN11 bodega lan arguments
ok   LN11 bodega lan open and join ask for the helper first
```

## LN12 Repo

- **The crate.** `lan/Cargo.toml` says `license = "GPL-3.0-or-later"`, and
  `every_dependency_is_gpl_compatible` passes.
- **CI.** `test.yml` runs `cargo test --locked` (its `lan` job, on macOS and Ubuntu).
- **Packaging.**
  - `package_macos.sh:122` builds `aarch64-apple-darwin` and copies the helper into
    `Contents/MacOS/bodega-lan`, with its license notices.
  - `package_linux.sh:52` builds `x86_64-unknown-linux-gnu` and installs it in the stage, with
    its license notices.
  - The full scripts were not run here (T12).
- **Docs.**
  - `lan/relay/README.md` exists.
  - `docs/what-bodega-touches.md` names the relay's host, the helper, the broadcast route and
    the alias routes.
  - `.sdd/app-ports/spec.md` AP6 and AP11 name the room's address.
- **The version.** `tool/version.sh check`: `OK: version 1.22.0`.

## LN13 The addresses a game names

```
test alias::tests::only_private_addresses_outside_the_rooms_are_aliases ... ok
test alias::tests::routes_skip_this_player_its_own_and_the_ambiguous ... ok
test alias::tests::a_bottles_udp_to_an_alias_goes_to_the_player_and_back ... ok
test alias::tests::only_the_bottles_reach_an_alias_and_the_rest_passes ... ok
test platform::tests::only_default_routes_leave_an_alias_free ... ok
test helper::tests::the_parent_routes_only_a_private_alias_through_another_player ... ok
test room::tests::the_players_list_carries_their_private_addresses ... ok
```

The Mac's real answers for the parent's check, on 2026-12-17 with ProtonVPN on, for
`192.168.1.101`, `192.168.0.10`, `10.0.0.5`, `172.17.0.1` and `100.64.1.1`:

```
destination: default
       mask: default
  interface: utun4
```

So the parent would accept them. The VPN's own DNS, `10.2.0.1`, is a host route
(`UHWIig utun4`), so it would be refused.

**User, open.**

- On 2026-12-17 a new colleague created the room and Blur joined. `route -n monitor` recorded no
  host route through `10.78.88.1` on the Mac.
- So the room's address fit in Blur's list and LN13 wasn't needed.
- The scenario still needs a host with a VPN and another interface, as on 2026-12-16 (Mullvad and
  `kiri1`).

**Spec, added in verify.**

- The filter runs in the child, as the user.
- On a computer several people share, whoever runs the helper could read the others' traffic to
  an aliased address, as they already could the others' limited broadcasts behind a VPN.
- That is written under LN13's limits.

## Open, for the user

1. **T14.** Bodega's own relay. A member joining from ETECSA (T5).
2. **LN13.** Blur with VPNs and another interface on the host: alias routes appear on the joiner
   (`netstat -rn -f inet | grep feth78`), and the join works.
3. **LN7.** A Rosetta bottle: 1.22.0's engine has patch 0031, and no game has been tried on it
   yet. The switch off sends nothing.
4. **LN2 and LN6.**
   - `ps -o user,command` and `lsof -i -n -P` while in a room;
   - the leftover cleanup after a forced kill;
   - uninstalling.
