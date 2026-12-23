<div align="center">

<img src="docs/icon.png" width="128" alt="">

# Leech

**It drains your Mac.**

A Mac cleaner with a tank of blood in it, written in [Blood](https://blood-lang.org).<br>
The fuller your disk, the higher the tank. Pick what goes and watch it drop.

### [Download for Mac](https://github.com/celloopa/leech/releases/tag/v0.2.2)

Free and open source. Apple silicon, macOS 15 or later. Signed and notarized.

<a href="https://cdn.jsdelivr.net/gh/celloopa/leech@3437c14571c4112c3a358e0f9d0482fd3deae39f/docs/leech.mp4"><img src="docs/film.webp" width="800" alt="The Leech film. A laptop fills with blood until it spills over the keyboard, then a leech drinks it up and the Mac is clear. It ends on: Leech, written in Blood."></a>

[Watch with sound](https://cdn.jsdelivr.net/gh/celloopa/leech@3437c14571c4112c3a358e0f9d0482fd3deae39f/docs/leech.mp4)

</div>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/health-dark.webp">
  <img src="docs/health-light.webp" alt="The Health page. A tank of blood on the left shows how full the disk is, with a list of things to clear on the right.">
</picture>

## What it finds

- **Junk:** caches, logs, package downloads and AI models that get made or downloaded again
- **Old builds:** Cargo, Xcode, Swift and Next.js builds that have a newer finished one
- **Clutter:** big files, duplicates, pictures that look alike, and old downloads
- **Apps:** what you haven't opened in months, removed along with the files they keep
- **Performance:** what starts by itself, and what's using your processor and memory

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/clutter-dark.webp">
  <img src="docs/clutter-light.webp" alt="The Clutter page with four large files picked. The pale part of the tank shows what will go.">
</picture>

The pale part of the tank is what you're about to get back. Nothing goes until you've seen the review page.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/map-dark.webp">
  <img src="docs/map-light.webp" alt="The Space map page, with each folder in the home folder drawn by size.">
</picture>

Space map draws your home folder by size. Click a folder to look inside.

## What happens to what you pick

| Picked | What happens |
|---|---|
| Caches, logs, package downloads | Deleted for good, so keep nothing of your own in them. Items a running program has open stay |
| Old builds | Moved to the Trash whole, with any file you put inside. The newest finished build stays, and so does a build with a file open |
| Apps and your own files | Moved to the Trash. For apps that belong to the system, Finder asks for your password. If an app stays, so do its settings |
| Homebrew packages | Uninstalled; `brew install NAME` brings one back |

Permanent deletions can't be undone, so check your picks first and keep a backup of anything important.

## For agents and the Terminal

Everything in the window is also a command. Commands only look, unless you add `--apply`.

    leech               every command
    leech junk --json   the same facts, for an agent
    leech window        the app

This needs a copy you [build yourself](#build-it), run as `./leech`.

## The blood

- The liquid is a Metal shader, live on the graphics chip at 60 frames a second. It moves while Leech is working and stops when it's done.
- It follows light and dark mode, and rests in Low Power Mode or with Reduce Motion on.
- While busy it uses about 7% of one core and 6% of the graphics chip on an M1 Pro. At rest, 0.3% of a core.
- Most of Leech is Blood. Small Objective-C files connect it to the Mac's window and menu bar.

## Build it

You need Apple's command line developer tools and [Blood](https://github.com/anomalyco/blood) on your PATH.

    git clone https://github.com/celloopa/leech.git
    cd leech
    blood pkg fetch
    blood test
    blood build --release -o leech
    ./make-app.sh
    open "$HOME/Applications/Leech.app"

`make-app.sh` replaces any copy already at `~/Applications/Leech.app`. Use a standard user account, without sudo.

## The fine print

<details>
<summary><b>What counts as an old build</b></summary>

"Old" means a newer finished build of the same project exists. Leech does not check that the older one can be rebuilt exactly: without a `Cargo.lock`, for example, a rebuild may pick newer packages. It does not look for your own files in a build either, so look through the Trash before you empty it. `leech clean PATH`, for a cache or installed packages you name, uses the Trash too.

Every removal adds a line to `~/.local/state/leech/receipts.jsonl`.

</details>

<details>
<summary><b>What it leaves alone, and how to add your own folders</b></summary>

**Folders it never opens.** Any folder named `clients`, and any name you list in `~/.config/leech/never-open`, one a line. Upper and lower case count as the same, and the whole name has to match.

    mkdir -p ~/.config/leech
    echo "Tax returns" >> ~/.config/leech/never-open

Leech does not list, total or read these folders in scans, the map, or the searches for large files, duplicates and alike pictures. It won't move one, or anything inside one, to the Trash. A cache, build or installed package that holds one stays whole. If the list is there but can't be read, Leech stops instead of looking without it.

Two limits:

- `clients` is not checked inside `node_modules` or `site-packages`, where published packages use that name themselves. Names in your own list are.
- If you move a folder to the Trash, everything in it goes too, including a listed folder further down.

**Things it won't move to the Trash.** Anything in `~/.config`, `~/.ssh`, `~/.gnupg` or `~/Library/Keychains`; a folder that is itself a git project; your home folder's main folders and those of `~/Library`; anything reached through a link; and anything outside your home folder other than an app in `/Applications`. It also won't remove old builds in `~/.config`. Keys kept anywhere else are not recognised, so check what you pick.

</details>

<details>
<summary><b>The menu bar item</b></summary>

`Leech Menu.app` sits inside `Leech.app` and shows what is using the processor and memory, by app. It does nothing until it
is opened. While it is open it takes a new reading about every five seconds. "Start at login" is off until picked.

</details>

<details>
<summary><b>What it costs to run</b></summary>

Measured on an M1 Pro: about 7% of one core and 6% of the graphics chip while busy, 0.3% of a core at rest, about 95 MB of memory. macOS spends a little more putting the moving picture on screen. Scans use 2 workers at low
priority, at most two scans at a time, and an answer stands for an hour. The menu bar item uses nothing measurable while closed, and about 20 MB.

</details>

<details>
<summary><b>Signing a copy for other Macs</b></summary>

`LEECH_SIGN="Developer ID Application" ./make-app.sh FOLDER` signs a copy for other Macs. Without it, the app is signed for your Mac only.

</details>

## License

[MIT](LICENSE). The typeface is Archivo, under the [SIL Open Font License](fonts/OFL.txt).
