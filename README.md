<p align="center">
  <img src="docs/logo.png" alt="gapper" width="640">
</p>

<p align="center">
  <b>Move your cursor between mismatched Mac displays without hitting invisible walls.</b>
</p>

gapper is a tiny macOS background utility that removes the dead zones between
adjacent monitors of different sizes, resolutions, scaling or orientation.
It's one Swift file of just over 100 lines with no dependencies. It uses about 10 MB
of memory and close to 0% CPU.

![Without gapper the cursor stops at the overhanging part of a shared edge; with gapper it is moved onto the neighbouring display.](docs/how-it-works.svg)

## Why

macOS only lets the cursor cross between two displays where their edges
physically overlap in the arrangement. Put a tall portrait monitor next to a
landscape one, or mix a 4K panel with a smaller portable screen, and part of
every shared edge becomes a wall. You have to aim for the overlap, back up, or
take the long way round.

The more varied your setup, the worse it gets:

![A five-display arrangement with the dead zones on every shared edge highlighted.](docs/real-layout.svg)

gapper fixes that, and nothing else:

- **No dead zones.** If you push into a gap and another display touches
  that edge, the cursor jumps to the nearest point on that display and keeps
  moving.
- **Diagonals go straight.** Push diagonally into the top or bottom of a
  shorter display towards a taller neighbour, and the cursor continues along
  its path into that neighbour instead of sliding along the edge first. A
  straight or steep push into the menu bar stays put.
- **Uses your existing arrangement.** It reads the layout from macOS and
  follows changes live, whether you rearrange in System Settings or
  in [BetterDisplay](https://github.com/waydabber/BetterDisplay). It never
  changes your display configuration.
- **Leaves normal movement alone.** Anywhere macOS already lets the cursor
  through, gapper does nothing. Clicks, scrolling and acceleration are
  untouched.
- **Dragging works.** Windows, files and selections can be dragged across the
  gap too.
- **Doesn't get in the way of input.** It watches mouse events without changing
  or holding them back, so it can't add latency to anything.

## How it works

1. A listen-only `CGEventTap` watches mouse-move and drag events.
2. For each event, gapper adds the movement to the current position. If the
   result lands on a display, macOS handles it as usual.
3. If the result lands on no display, gapper looks for a display that shares
   the edge being crossed. If there is one, it calls
   `CGWarpMouseCursorPosition` to move the cursor to the nearest point on that
   display.
4. If no display shares that edge, gapper follows the direction of travel and
   checks whether it meets a display on one of the current display's other
   edges, for example a diagonal into the top of a shorter display heading for
   a taller one beside it. If it does, the cursor is warped to that point.
   At the outer edge of your desktop neither applies, and nothing happens.
5. Display bounds are cached and refreshed by
   `CGDisplayRegisterReconfigurationCallback`, so plugging in, rotating or
   rearranging displays is picked up immediately.

The post-warp input freeze macOS applies by default (about 250 ms) is disabled,
so crossing a gap feels the same as crossing a normal edge.

## Security and privacy

Input Monitoring is a sensitive permission, so here is exactly what gapper does
with it:

- **Mouse movement only.** The event tap is registered for mouse-move and
  drag events. It never receives keystrokes, clicks or scrolling.
- **Read-only.** The tap is listen-only. gapper can't change, block or delay
  any event.
- **Nothing recorded or sent.** gapper keeps no history of where the cursor has
  been, has no networking code, and only ever logs your display bounds.
- **No dependencies.** It uses only Apple's own frameworks (CoreGraphics, AppKit, Foundation), and
  you build it from source yourself.

## Requirements

- macOS (built and tested on macOS 27, Apple silicon)
- Xcode Command Line Tools (`xcode-select --install`)

## Install

```sh
git clone https://github.com/dlvnurb/gapper.git
cd gapper
make install
```

This builds `gapper.app`, signs it, and installs a LaunchAgent so it starts at
login and stays running.

Then grant **Input Monitoring**: open *System Settings → Privacy & Security →
Input Monitoring*, click **+**, add `gapper.app` from the cloned folder, and
switch it on. Restart it once so the permission takes effect:

```sh
launchctl kickstart -k gui/$(id -u)/com.gapper
```

### Code signing

By default the app is signed with your `Apple Development` certificate, so the
Input Monitoring permission survives rebuilds. If you don't have one, sign
ad-hoc instead:

```sh
make install SIGN=-
```

With ad-hoc signing, macOS may drop the permission after each rebuild. If that
happens, remove `gapper` from the Input Monitoring list and add it again.

## Uninstall

```sh
make uninstall
```

## Troubleshooting

gapper logs to `~/Library/Logs/gapper.log`. On start it prints the display
bounds it found:

```
displays: (0.0, 0.0, 1920.0, 1080.0) (-1080.0, -881.0, 1080.0, 1920.0) ...
```

If the log says `needs Input Monitoring permission`, the grant hasn't taken
effect. Check the toggle, then run the `kickstart` command above.

## License

[MIT](LICENSE)
