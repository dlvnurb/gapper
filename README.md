<p align="center">
  <img src="docs/logo.png" alt="gapper" width="640">
</p>

<p align="center">
  <b>Stop your cursor getting stuck between Mac monitors.</b>
</p>

I run five monitors of different sizes, a few of them rotated. macOS only lets
the cursor cross between two screens where their edges line up, so any time one
screen is taller than the one next to it, part of the shared edge turns into a
wall. I kept running into those walls, so I wrote gapper.

It's a small background app. When you push the cursor into one of those walls,
it moves the cursor onto the screen next door. Everywhere else it stays out of
the way.

![Without gapper the cursor stops at the overhanging part of a shared edge; with gapper it is moved onto the neighbouring display.](docs/how-it-works.svg)

## What it does

If you push into a dead zone and there's a screen on the other side of that
edge, the cursor lands on the nearest point of that screen and keeps going.

Diagonals work too. Head up and to the left from the top of a short screen
toward a taller one beside it, and the cursor carries on along that line
instead of sliding along the top edge first. Pushing straight up into the menu
bar doesn't trigger this, and neither does a move that mostly runs along the
edge.

It uses the arrangement you already have and picks up changes as you make
them, whether that's in System Settings or
[BetterDisplay](https://github.com/waydabber/BetterDisplay). It never changes
your display setup itself.

Normal movement, clicks, scrolling and acceleration aren't touched, and you can
drag windows and files across a gap.

Here's my setup. The orange lines are the edges macOS treats as walls:

![Five displays side by side, with the dead zones on every shared edge highlighted.](docs/real-layout.svg)

## How it works

gapper is one Swift file, a bit over 100 lines, with no dependencies. It uses
about 10 MB of memory and next to no CPU.

It watches mouse movement and drags through a `CGEventTap` that can only
listen. For each event it adds the movement to the current position. If that lands on a
screen, macOS handles it as normal. If it lands on nothing, gapper checks
whether a screen shares the edge you're pushing against, and if so it moves the
cursor to the nearest point on that screen with `CGWarpMouseCursorPosition`.
If no screen shares that edge, it follows your direction of travel to see
whether you'd hit a screen on one of the other edges. That's the diagonal case.
At the outside edge of your desktop nothing happens.

macOS normally freezes the mouse for about 250 ms after a warp. gapper turns
that off, so crossing a gap feels like crossing any other edge.

The display layout is cached and refreshed whenever macOS reports a change.

## Privacy

gapper needs the Input Monitoring permission, which sounds scarier than it is
here. It only asks for mouse movement and drags, so it never sees keystrokes,
clicks or scrolling. It can only listen, so it can't change, block or delay
anything. It doesn't keep track of where your cursor has been, has no network
code, and the only thing it logs is your display layout. It only uses Apple's
own frameworks, and you build it from source yourself.

## Install

You need macOS and the Xcode Command Line Tools (`xcode-select --install`).
I've only tested it on macOS 27 on Apple silicon.

```sh
git clone https://github.com/dlvnurb/gapper.git
cd gapper
make install
```

That builds `gapper.app`, signs it, and adds a LaunchAgent so it starts at
login.

Then open System Settings > Privacy & Security > Input Monitoring, click +, add
`gapper.app` from the folder you cloned, and turn it on. Restart gapper once so
the permission kicks in:

```sh
launchctl kickstart -k gui/$(id -u)/com.gapper
```

### No developer certificate?

`make install` signs with your Apple Development certificate, which keeps the
permission across rebuilds. If you don't have one, it can sign without a certificate:

```sh
make install SIGN=-
```

The catch is that macOS may forget the permission every time you rebuild. If
gapper stops working after a rebuild, remove it from the Input Monitoring list
and add it again.

## Uninstall

```sh
make uninstall
```

## If it's not working

Check `~/Library/Logs/gapper.log`. When gapper starts it prints the display
layout it found:

```
displays: (0.0, 0.0, 1920.0, 1080.0) (-1080.0, -881.0, 1080.0, 1920.0) ...
```

If it says `needs Input Monitoring permission`, the permission hasn't kicked in
yet. Make sure the toggle is on, then run the `kickstart` command above.

## License

[MIT](LICENSE)
