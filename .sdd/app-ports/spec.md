# Spec · app-ports

## Why

Some programs in a bottle open network ports the user needs. A program with a web interface may serve its page on a TCP port it picks at random, which the user has to open in a browser. Games played over the LAN or a Bodega room (a game, or its own dedicated server) listen on TCP and UDP ports that friends connect to. The system's own tools don't help: Wine's processes are children of launchd, `ps -E` shows no `WINEPREFIX` for them, and lsof truncates their names (`Player.ex`), so the user can't tell which sockets belong to the bottle.

## What

### Engine

- **AP1** A bottle's sockets are those held by its processes, as `bottleProcesses` finds them (ER2). They are TCP and UDP over IPv4 and IPv6, never unix sockets. A socket without a local port (`*:*`) is not a port and is left out.
- **AP2** Each socket has a protocol, a local address and port, and a remote address and port when it is connected. A TCP socket also has its state, one of the standard names: LISTEN, ESTABLISHED, SYN_SENT, SYN_RECEIVED, FIN_WAIT_1, FIN_WAIT_2, CLOSE_WAIT, CLOSING, LAST_ACK, TIME_WAIT or CLOSED. Anything else is `other`. A UDP socket has no state. The wildcard address is `*` on both hosts. An IPv6 socket keeps its family, so `*:7000` over IPv4 and `*:7000` over IPv6 are two sockets.
- **AP3** On the Mac, one `lsof -nP -w -a -p <pids> -i -F pdPnTt` lists the sockets. Its `d` field, the socket's kernel address, tells one socket from another. Exit 1 with no output means there are none. On Linux the engine needs no `lsof`. It reads each process's `/proc/<pid>/fd` links (`socket:[<inode>]`) and matches them by inode against `/proc/net/{tcp,tcp6,udp,udp6}`. Those files give addresses in hex, IPv4 as one little-endian word and IPv6 as four, with the port big-endian. The engine does not follow those links.
- **AP4** The wineserver holds the same socket as the Windows process that opened it (`Player.exe` and `wineserver` both list `TCP *:51557 (LISTEN)`). Each socket is listed once:
  - under the Windows process that holds it;
  - if several hold it, under the one with the lowest pid;
  - under the wineserver only if no Windows process holds it, so that no socket is hidden.

  On the Native engine most sockets end up under the wineserver: Mach9's Windows processes mostly don't keep the socket themselves. Seen on 2026-12-09 with a game launcher in a Mach9 bottle: the wineserver alone held its four loopback LISTEN ports and its connections, and `Launcher.exe` kept only three UDP 5353 sockets. lsof gives no way to tell which program a socket held only by the wineserver belongs to, so the dialog says so under the wineserver's heading.
- **AP5** A process's sockets come in this order: TCP sockets in LISTEN, then UDP, then the other TCP sockets (connections). Within each group they are sorted by local port, then by remote address. Processes come in pid order. A process is named by its program's file name as it runs (`Player.exe`), or `wineserver`.
- **AP6** The computer's LAN addresses are its IPv4 addresses that are neither loopback nor link-local (169.254.x.x), each with its interface: `en0`, or a Bodega room's `feth…`. They come from `NetworkInterface.list()`. The room's comes first (lan-play LN10).
- **AP7** `bodega ports <bottle>` prints one line per socket, its fields separated by two spaces: `<process>  <pid>  <TCP|UDP>  <local>[ -> <remote>][  <state>]`, IPv6 addresses in brackets. With no sockets it prints `no ports open`.

### App

- **AP8** "Ports…" is in the app's menu, both in the library and on a bottle's page. It is enabled only while the app runs, by the library's own `running` set.
- **AP9** The dialog lists the bottle's sockets by process. Each process shows its name and pid. Its listening sockets (TCP in LISTEN, and UDP) come first, then its connections.
  - The app's own processes come first. A process belongs to the app when it runs the program named by the app's exe file name, compared without case (`programName`, as ER4 does). An app opened through a launcher, as a Steam game is, may match no process; the processes then keep pid order.
  - A process without sockets is left out, except the app's own, which says it has none. When the wineserver holds sockets, it says instead that Wine's server, listed below, may keep its ports.
  - The wineserver's heading says that Wine's server keeps those sockets for the bottle's programs without saying which one (AP4).
  - When no process has a socket, the dialog says so.
- **AP10** A listening TCP row has two actions:
  - **Open in browser** opens `http://<host>:<port>/`. The host is 127.0.0.1 for a socket on any address (`[::1]` over IPv6), and the socket's own address otherwise, because a socket bound to one address does not answer on 127.0.0.1.
  - **Copy** copies `<address>:<port>`, IPv6 in brackets. For a socket on any address it copies the first LAN address (AP6), which is the one friends can reach, or 127.0.0.1 when there is none. Otherwise it copies the socket's own address.
- **AP11** A header line gives the computer's LAN addresses with their interfaces, for the user to pass to friends. The room's address shows "Bodega room" instead of its interface (lan-play LN10). When there are none, it says so. It says "this computer", not "the Mac": the app also runs on Linux.
- **AP12** The list refreshes every 2 s while the dialog is open, and stops when the dialog closes. A refresh is skipped while the previous one is still running: on the Mac, listing a bottle's processes reads every open file of every Wine process. Once the library no longer has the app running, the dialog says so and stops refreshing.
- **AP13** Protocols (TCP, UDP), addresses and TCP states (LISTEN…) are shown as the host names them, as lsof and netstat do: they are protocol terms, not copy, and are not translated. Everything else comes from the ARBs, under keys starting with `ports`.

## Compatibility

Nothing is stored and no file changes. The CLI gains a verb, and the app gains a menu item and a dialog.
