# lan-play: exploration

## Second direction: Bodega's own virtual LAN (2026-12-16)

### Problem

Friends on different internet connections play a Windows LAN game together through Bodega.
User decisions of 2026-12-16, after the ZeroTier direction (below):

- **No ZeroTier, no Tailscale:** Bodega itself makes the tunnel.
- **Any connection, not only Starlink:** Starlink, mobile data, ETECSA; most are behind
  carrier-grade NAT, so nobody can count on receiving a connection.
- **Several players, not two.**
- **Every LAN game, not only those that take an address.** Many only list the matches they find
  by broadcast (StarCraft and Warcraft III classic, for example), and several connect every player
  to every other or put their own address in their packets. So forwarding ports to 127.0.0.1 is
  not enough: each player needs an address of their own, on a network that carries broadcasts.
- **Route A:** the user accepts that Bodega asks for the administrator password once, so a helper
  can create a virtual network interface. That is what ZeroTier, Tailscale, Radmin VPN and Hamachi
  do, and there is no way to give the game a network interface without it.

### What the work needs

1. **A virtual Ethernet interface** on the computer, with an address per player and broadcasts.
2. **An encrypted tunnel between the players' Bodegas** that crosses NAT, directly when it can
   and through a relay when it can't.
3. **The game's limited broadcasts (255.255.255.255) on that interface.** Measured on this Mac:
   macOS sends them only through the default route's interface (`route -n get 255.255.255.255`
   → `en0` today; ZeroTier's measurements below). A Bodega interface has the same problem as
   ZeroTier's.
4. **A way for players to find each other:** a room, joined with a code passed by chat. No
   Bodega server for this; the code carries what's needed.

### The interface (macOS)

| Option | Layer | Notes |
|---|---|---|
| `feth` pair | 2 (Ethernet) | `ifconfig fethN create`, then `peer` with another. One end gets the IP; frames are read from the other with BPF and written with an `AF_NDRV` socket. This is how ZeroTier left its kernel extension behind ([zerotier.com](https://www.zerotier.com/?p=3031)). Undocumented by Apple but present since 10.13; ZeroTier's `feth4992` works on this Mac (macOS 27.0.1, measured below). Needs root. Rust crates already drive it: `tun-rs` (Apache-2.0, `Layer::L2` uses a feth pair; it warns that feth interfaces outlive a killed process) and `tappers` (MIT OR Apache-2.0). |
| `vmnet.framework` host mode | 2 | Apple's public API (`vmnet.h` in the SDK; host IP and mask settable since macOS 11). Needs root or the restricted `com.apple.vm.networking` entitlement, which Bodega can't get (socket_vmnet runs as root for that reason). Unknown: whether it lets one process send frames from several MAC addresses (one per remote player). |
| `utun` | 3, point-to-point | No `IFF_BROADCAST`: no broadcast. Out. |
| Network Extension | 3 | Needs a paid Apple Developer account and Apple's entitlement. Bodega is signed ad hoc (`tool/package_macos.sh:156`, `codesign --force --deep --sign -`). Out. |

`feth` is the proven path. `vmnet` is the documented one but has an unknown that matters.

### The interface (Linux)

A TAP device from `/dev/net/tun` needs `CAP_NET_ADMIN`. `setcap cap_net_admin+ep` on the helper,
once with the password, lets it run without root. Not yet checked on the user's Linux packages
(the AppImage's files are read-only, so the helper would be copied out first).

### The tunnel and the relay

| Option | License | Layer | Fit |
|---|---|---|---|
| **iroh** (n0) | MIT OR Apache-2.0, Rust | carries our frames | QUIC; tries hole punching, falls back to a relay that only forwards encrypted packets. Endpoints are public keys: a room code can be the host's key. `iroh-relay` is open source and self-hostable for free. n0's public relays: current docs say development and testing only, not production, rate-limited, no SLA ([docs](https://docs.iroh.computer/iroh-services/relays/public)). |
| EasyTier | LGPL-3.0 (sources conflict: some say Apache-2.0), Rust | 3 (TUN), as far as found | Has free community relay nodes. Broadcast over it unconfirmed. |
| n2n | GPL-3.0 | 2 | Needs a "supernode"; TAP on macOS unclear. |
| VpnCloud | GPL-3.0 | 2 | No macOS. |
| tinc | GPL-2.0+ | 2 on Linux | macOS through utun (layer 3) or an old kernel extension. |
| ZeroTier's code | BSL | 2 | Not usable: license, and the user said no. |

So: **iroh for the tunnel, feth (Mac) and TAP (Linux) for the interface, and our own code for
the switch in between** (each Bodega forwards Ethernet frames to the room's members: broadcasts
to all, unicasts by learned MAC). Everything in one helper binary in Rust: new to the repo, which
builds Dart and C today; `rustc 1.96.0` and `cargo` are on this Mac.

**The relay is unavoidable** for players who can't connect directly, which behind two
carrier-grade NATs is often. Options:

- **Bodega's own `iroh-relay`** on a small server, which the user runs (a few USD a month). It
  must be reachable from Cuba: US-bound providers have blocked Cuban addresses (SoftLayer in 2016;
  Cloudflare says it complies with US sanctions on Cuba; a USENIX Security 2024 paper studies
  geoblocking of Cuba). To be measured from ETECSA before choosing a provider.
- **n0's public relays:** fine for building and testing, not for release, per n0.
- A relay address the user can change, so anyone can run their own.

Bodega would contact the relay's host: `docs/what-bodega-touches.md` lists it.

### The game's broadcasts

- **Rosetta engine:** patch 0031 (already written and measured below) copies a 255.255.255.255
  send to the interfaces named in `BODEGA_LAN_IFACES`. It works for any interface with
  `IFF_BROADCAST`: Bodega names its own feth instead of ZeroTier's.
- **Mach9:** can't be patched (hardened runtime; never touched). With root, the helper could
  instead watch `en0` with BPF for the local games' outgoing 255.255.255.255 UDP and copy them
  into the room. Unmeasured.
- **Linux:** Kron4ek's Wine, unpatched: the same capture as Mach9, with `AF_PACKET`. Unmeasured.
- **Route change** (`route change 255.255.255.255 -interface fethN`, root): sends every program's
  limited broadcast to the room while it is on, and none to the real LAN. Simple, but it breaks
  the computer's own LAN discovery while a room is open. Unmeasured.

Replies are unicast to the sender's room address, which the interface's subnet routes into the
room: no problem there.

### Running as root once

- **macOS:** a LaunchDaemon (`/Library/LaunchDaemons/…plist`) installed once with the password
  (`osascript … with administrator privileges`), which runs the helper as root and stays idle
  without a room; the app talks to it over a local socket. ZeroTier does the same. An "uninstall"
  removes it. Unknown: how macOS 13+'s background-items check treats an ad hoc signed daemon.
- **Linux:** `setcap` once (`pkexec`), no daemon.
- **Risk:** a root helper is attack surface. It must accept commands only from the local user's
  Bodega, and do nothing but the room.

### What the current lan-play work gives (uncommitted, worktree `lan-play`)

- **Kept:** patch 0031 and its measurements; `BottleSettings.lanPlay`, the switch in Advanced,
  `lanEnv` and the log line (pointed at Bodega's interface instead of ZeroTier's); Ports naming a
  virtual network (Bodega's room instead of ZeroTier and Tailscale).
- **Dropped:** ZeroTier and Tailscale detection, the ZeroTier guide and its download link.

### Code it touches

- `packages/engine/lib/ports.dart`: `virtualLanOf`, `lanEnv` (worktree).
- `packages/engine/lib/engine.dart` `runInBottle`: where the launch gets `BODEGA_LAN_IFACES`.
- A new helper (Rust) and its source folder; `tool/package_macos.sh:151` copies `bodega-cli` into
  `Contents/MacOS/`, and the helper would go beside it; `tool/package_linux.sh:50` likewise.
- `.github/workflows/release-macos.yml` and `release-linux.yml`: build the helper.
- The app: a "Play with friends" screen (create a room, copy its code, join with one, see who's
  in), the admin prompt, and uninstall.

### Size

Weeks, not days, in several pull requests. A possible order:

1. Spike: the helper creates a feth pair as root and two Macs on the same Wi-Fi see each other's
   broadcasts through a room (n0's public relay is fine for this).
2. NAT traversal and relay: two different connections (the user's Starlink and a friend's
   ETECSA); measure direct and relayed.
3. The app: rooms, the code, the admin prompt, uninstall; the switch and patch 0031 point at the
   room.
4. Mach9: the broadcast capture.
5. Linux: TAP and setcap.

### Measurements still to make

Each needs root or a second computer, so the user runs them, as with Mach9:

- A feth pair created by our helper, with frames read and written, on macOS 27.
- Patch 0031 with `BODEGA_LAN_IFACES` naming Bodega's feth: the copy appears there.
- BPF capture on `en0` of a Mach9 game's 255.255.255.255 send.
- Hole punching between Starlink and ETECSA, and a relay's reachability from ETECSA.

### Constraints

- No admin beyond the one-time install; no Network Extension; ad hoc signing stays.
- GPL-3.0-or-later: iroh (MIT/Apache) and tun-rs (Apache-2.0) are compatible; ZeroTier's code
  is not usable.
- Don't help bypass anti-cheat: a virtual LAN doesn't hide Wine or touch anti-cheat.
- Agents run Wine headless only and never start games; root steps are the user's.
- Privacy: the tunnel is end-to-end encrypted, and the relay sees only encrypted packets and
  addresses. The helper sends nothing besides the room's traffic.

### Open questions

1. **The relay:** Bodega's own server, paid and kept by the user (recommended, with a setting to
   use another), or something else?
2. **Admin once with a LaunchDaemon** (recommended), or the password each time a room opens?
3. **First delivery:** the Mac first (Rosetta, then Mach9), Linux after (recommended)?
4. **Room size:** a cap, for example 8 players, so the host's upload holds when relaying?
5. **The ZeroTier work:** drop its ZeroTier-only parts as listed above (recommended)?

### Decisions (2026-12-16)

The user approved the recommendations, with one change: **Linux is in the first delivery too**.

1. The relay is Bodega's own `iroh-relay`, paid and kept by the user, with a setting for another.
2. The administrator password once. (Changed in propose from a LaunchDaemon to a set-user-ID
   helper in a root-owned folder, which runs only while a room is open and drops to the user
   after creating the interface: no root process waiting on a socket, and the same on Linux.)
3. The Mac (both engines) and Linux, together.
4. At most 8 players in a room.
5. ZeroTier and Tailscale detection and the ZeroTier guide go; patch 0031, the switch and Ports
   naming stay, pointed at Bodega's room.

# First direction: ZeroTier (superseded 2026-12-16)

Kept for its measurements and Wine references, which still hold. The user dropped ZeroTier the
same day; see the second direction above.

### Problem

The user wants to play a LAN game with a friend on another network. User decisions of 2026-12-16:

- **Virtual LAN:** each player installs one themselves, a free ZeroTier-like network whose relays
  work behind Starlink's CGNAT.
- **What Bodega adds:**
  - detect the virtual LAN;
  - show the address to give the friend;
  - make the game's LAN discovery go through the virtual LAN.
- **Limits:** Bodega hosts no server and asks for no admin rights.

A LAN game finds its matches with UDP broadcasts. A friend on a virtual LAN is reachable by
address, but a broadcast only reaches them if it leaves through the virtual interface.

### Measured on this Mac (M2 Pro, macOS 27.0.1)

**Setup.** ZeroTier is installed and joined to a network:

- `feth4992`, type Ethernet, flags `UP,BROADCAST,RUNNING,MULTICAST`, address
  `10.232.108.129/24`, broadcast `10.232.108.255`. Its pair `feth9992` has no address.
- The home LAN is `en0`, `192.168.8.212/24`.
- `route -n get 255.255.255.255` gives `interface: en0`.

Tailscale is installed too, but none of its `utun` interfaces has an address right now.

**Method.** 200 UDP packets per case, from a Python socket with `SO_BROADCAST`, counted with each
interface's `Opkts` in `netstat -I <if> -n`. No admin rights were needed. `en0`'s counter moves
with the Mac's own traffic, so only `feth4992`'s counter is clean.

| Case | How the program sends | `feth4992` |
|---|---|---|
| A | to `255.255.255.255`, socket bound to any address (what games do) | **+0** |
| B | to `255.255.255.255`, socket bound to `10.232.108.129` | +200 |
| C | to `10.232.108.255`, the ZeroTier subnet's broadcast | +200 |
| D | to `255.255.255.255`, with `IP_BOUND_IF` = `feth4992` | +200 |
| E | to `192.168.8.255` (control: the home subnet) | +0 |

**Conclusion.** A game's usual broadcast (case A) never reaches ZeroTier: macOS sends it only
through the route's interface, `en0`. Cases B, C and D show three ways to make it leave through
`feth4992`.

The way back is not a problem:

- a friend's broadcast arriving on `feth4992` reaches a socket bound to any address;
- the unicast replies to `10.232.108.x` go out through `feth4992`, through the subnet route.

The measuring script stays in the session's scratchpad. It sends only to port 47999, with the
payload `bodega-lan-probe`.

### What Wine does (CrossOver 26.3.0 sources, the engine's source: `wine/inputs.json`)

- **Binding to an interface's address.** `server/sock.c:2328` `bind_to_interface`: a UDP socket
  bound to one interface's address is turned into one bound to any address, plus
  `IP_BOUND_IF` on that interface (`server/sock.c:2222-2236`, called at `:3081`). So a game that
  lets the player pick the network adapter already gets case D, and its broadcasts go through
  ZeroTier.
- **Binding to any address.** Nothing in Wine copies a broadcast to other interfaces. The send
  path is `dlls/ntdll/unix/socket.c:1041` `try_send`, which calls `sendmsg` at `:1092`.
- **Adapter list.** `dlls/nsiproxy.sys/ndis.c:214` maps `IFT_ETHER` to
  `MIB_IF_TYPE_ETHERNET`, and `ifconfig -v feth4992` says `type: Ethernet`. A game that lists the
  adapters and broadcasts on each subnet (case C) therefore sees ZeroTier already. Not checked with
  a game.
- **Patch convention.** The engine's patches are in `wine/patches/`, each with a header saying
  why and how it was checked. `0028-ws2_32-local-host-name-lookup.patch` is the closest example:
  it came from a LAN launcher.

### What each engine allows

| Engine | Can Bodega change its sockets? |
|---|---|
| Bodega's engine (x86_64 Wine under Rosetta), macOS | Yes: a new patch in `wine/patches/`, built by `.github/workflows/build.yml` |
| Mach9 (Native) | No. Its tree is never edited (CLAUDE.md, Lines not to cross). `codesign -dv` on `runtimes/mach9/engine/bin/wine` gives `flags=0x10000(runtime)` with only `disable-library-validation`, without `allow-dyld-environment-variables`, so dyld ignores `DYLD_INSERT_LIBRARIES` |
| Linux | No patch: the package's Wine is Kron4ek's prebuilt `wine-11.21-staging-amd64-wow64` (`packaging/linux/assets.json`), unpatched. An `LD_PRELOAD` shim would load, but it means a new native library to build and ship |

On every engine, a friend can already join by typing the address. Only the automatic list of
matches depends on the engine.

### Ways to copy the broadcast to ZeroTier

1. **A Wine patch in `try_send` (Bodega's engine only).** When the destination is
   `255.255.255.255` and the socket isn't bound to one interface, it also sends each packet to the
   broadcast address of every interface the launch names: case C, proven above.
   - Bodega names the interfaces in a variable such as `BODEGA_LAN_IFACES=feth4992`, so it is
     opt-in and touches nothing else.
   - It needs no admin rights and no server, and is about one function of C.
   - It can be checked headless with a console `.exe` that broadcasts, counting `feth4992`'s
     packets as above, with no game and no window.
2. **A relay process listening for the looped-back copy.** macOS gives the sending host a copy of
   its own broadcast, because `en0` is `SIMPLEX`. The relay would have to bind the game's
   discovery port beside the game (`SO_REUSEPORT` on both sockets) and know that port in advance.
   Fragile: it depends on each game's ports and socket options, and Wine sets `SO_REUSEADDR` only
   when the game asks. Not recommended.
3. **A `DYLD_INSERT_LIBRARIES` or `LD_PRELOAD` shim** around `sendmsg`. It is blocked for Mach9,
   as shown above, and needs one native library per architecture. It gains Linux only. Not
   recommended for a first version.
4. **A route the user adds:** `sudo route add -host 255.255.255.255 -interface feth…`. It needs
   admin rights and sends every limited broadcast to ZeroTier instead of the LAN. Bodega won't do
   it. At most it is a note in a guide.

### What Bodega already has

The Ports dialog (spec `.sdd/app-ports/spec.md`, AP6, AP10 and AP11) already covers part of
"show the address to share".

- **The addresses.** AP6: `lanAddresses()` / `lanAddressesOf()` (`packages/engine/lib/ports.dart:355-374`)
  lists the IPv4 addresses that are neither loopback nor link-local, each with its interface,
  ZeroTier's `feth…` included.
- **The header.** AP11: it shows them, with `portsLanHint`: "Tus amigos en tu red o en ZeroTier
  se conectan a una de estas direcciones, con el puerto." (`app_es.arb:778`,
  `ports_dialog.dart:191`).
- **Copy.** AP10: it copies `<first LAN address>:<port>` (`domain/entities/port_socket.dart:73`).
  Which address is first depends on `NetworkInterface.list()`'s order. On this Mac it lists
  `feth4992` (index 20) before `en0` (index 14), so it copies the ZeroTier address by luck.
- **Gaps:**
  - the interface shows as `feth4992`, not "ZeroTier";
  - nothing prefers the virtual LAN's address;
  - nothing tells the user how to set ZeroTier up.

Other places a change would touch:

- **Bottle settings.** The `BottleSettings` record, its defaults, `_with` and `_settings`, are in
  `packages/engine/lib/backends.dart:586-700`.
- **The launch environment.** `packages/engine/lib/engine.dart:525-545`; Mach9 gets no
  `backendEnv` (`!mach9`).
- **The bottle column's Advanced section,** where DLSS sits:
  `apps/bodega/lib/app/presentation/bottles/widgets/bottle_column.dart:670`.
- **`docs/what-bodega-touches.md`:** reading the interfaces is local, but its list of what
  Bodega does should say it if a switch adds traffic.

### Recognizing a virtual LAN

- **ZeroTier.** On macOS: `feth<N>` interfaces with an IPv4 address; their pair has none. On
  Linux: `zt…`. It is layer 2: broadcasts cross it, which is what discovery needs. Its free plan
  allows 10 devices and 1 network, per its official pricing page. Members must be authorized by
  the network's owner. Bodega can't read ZeroTier's own state without its API token, which is a
  root-only file, so it goes by the interfaces only.
- **Tailscale.** `utun…` on macOS, `tailscale0` on Linux, with an address in `100.64.0.0/10`. It
  is point-to-point and carries no broadcast or multicast, per Tailscale's own forum. So with it,
  friends join by address only, and Bodega can only show that address.
- **Others:** Hamachi (`25.x`) and Radmin (Windows only) are left out.

### Constraints

- No server and no admin rights, by the user's decision. ZeroTier is installed by the user. Bodega
  never bundles or downloads it; at most it opens its official page, as it does for D3DMetal.
- Mach9's tree is never touched, so Mach9 bottles get the address and direct joining, not
  discovery.
- Agents run Wine only headless. A real match with a friend is the user's test. The patch itself
  can be checked headless (way 1).
- Bodega's Wine patches carry a header with why and how they were checked. A new patch means an
  engine build: the `build.yml` workflow, then a new engine release.
- Text: the ARBs (`app_en.arb`, `app_es.arb`), worded only in `app/`. The spec is in English.
- A product change raises the version (AGENTS.md, `tool/version.sh`).
- Privacy: games send extra broadcasts only through the named interfaces, and only when the user
  turns it on. Bodega itself sends nothing.

### Open questions

1. **Coverage.** In a first version, automatic discovery would work on Bodega's engine on the
   Mac. Mach9 and Linux would get the address and direct joining only. Is that enough?
   - Recommended: yes. Linux could follow later with a shim.
2. **Switch or automatic?**
   - Recommended: a per-bottle switch in Advanced, "LAN games over ZeroTier", off by default. A
     discovery packet then goes to ZeroTier peers only when the user asks.
3. **A guide in the app:** "Play with a friend on another network", with the steps (install
   ZeroTier, create a network, both join, authorize) and a link to ZeroTier's own page.
   - Recommended: yes, short, inside the Ports dialog or beside the switch.
4. **Which address the Ports dialog prefers.**
   - Recommended: when a ZeroTier interface exists, show it first, named "ZeroTier", and copy its
     address.
5. **Tailscale.**
   - Recommended: show its address with the name "Tailscale" and say that friends join by
     address, without automatic discovery.
6. **The user's test game.** A game to try with a friend at the end. Old games sometimes put the
   host's own LAN address (`192.168.8.212`) inside their packets, which a remote friend can't
   reach. Only a real test shows it.

Sources for the ZeroTier and Tailscale facts: zerotier.com/pricing; forum.tailscale.com "Need help
with developing a network application to work with Tailscale on Windows" (no broadcast or
multicast).
