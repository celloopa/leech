# Leech

Finds what fills and slows this Mac, and removes what you pick. It is written in Blood. People use the window; agents use the commands.

    leech window        the app (also ~/Applications/Leech.app)
    leech               every command
    leech junk --json   the same facts, for an agent

Nothing changes without `--apply`, or without the review page in the window. What each removal does:

| Picked | What happens |
|---|---|
| Caches, logs, package downloads | Deleted for good, so keep nothing of your own in them. Items a running program has open stay |
| Old builds | Moved to the Trash whole, with any file you put inside. The newest finished build stays, and so does a build with a file open |
| Apps and your own files | Moved to the Trash. For apps that belong to the system, Finder asks for your password. If an app stays, so do its settings |
| Homebrew packages | Uninstalled; `brew install NAME` brings one back |

"Old" means a newer finished build of the same project exists. Leech does not check that the older one can be rebuilt exactly: without a `Cargo.lock`, for example, a rebuild may pick newer packages. It does not look for your own files in a build either, so look through the Trash before you empty it. `leech clean PATH`, for a cache or installed packages you name, uses the Trash too.

Every removal adds a line to `~/.local/state/leech/receipts.jsonl`.

## What it leaves alone

**Folders it never opens.** Any folder named `clients`, and any name you list in `~/.config/leech/never-open`, one a line. Upper and lower case count as the same, and the whole name has to match.

    mkdir -p ~/.config/leech
    echo "Tax returns" >> ~/.config/leech/never-open

Leech does not list, total or read these folders in scans, the map, or the searches for large files, duplicates and alike pictures. It won't move one, or anything inside one, to the Trash. A cache, build or installed package that holds one stays whole. If the list is there but can't be read, Leech stops instead of looking without it.

Two limits:

- `clients` is not checked inside `node_modules` or `site-packages`, where published packages use that name themselves. Names in your own list are.
- If you move a folder to the Trash, everything in it goes too, including a listed folder further down.

**Things it won't move to the Trash.** Anything in `~/.config`, `~/.ssh`, `~/.gnupg` or `~/Library/Keychains`; a folder that is itself a git project; your home folder's main folders and those of `~/Library`; anything reached through a link; and anything outside your home folder other than an app in `/Applications`. It also won't remove old builds in `~/.config`. Keys kept anywhere else are not recognised, so check what you pick.

## Build on macOS

Use a Mac with Apple silicon and macOS 15 or later, Apple command line developer tools and [Blood](https://github.com/anomalyco/blood) on your PATH. The app uses AppKit and Metal. Use a standard user account, without sudo.

    git clone https://github.com/celloopa/leech.git
    cd leech
    blood pkg fetch
    blood check
    blood test
    blood build --release -o leech
    ./leech --help
    ./make-app.sh
    open "$HOME/Applications/Leech.app"

The last two steps install and open an ad hoc signed local build. The installer writes to `~/Applications/Leech.app` and can replace an existing copy. Run the CLI as `./leech` in this folder. It is not added to your PATH.

`LEECH_SIGN="Developer ID Application" ./make-app.sh FOLDER` signs a copy for other Macs. The window's typeface is Archivo, included under the SIL Open Font License in `fonts/OFL.txt`.

Review every selection before confirming. Back up important data first. Permanent deletions cannot be undone by Leech.

## The liquid

The shaders are in `liquid.blood` and run on the graphics chip. `liquid.m` gives them a small layer of their own behind the
window's text, so a frame redraws only the tank. It draws 60 frames a second, in step with the screen, while Leech is looking or removing, then stops. Colours follow the Mac's light or dark setting.
It also stops when the window is hidden, in Low Power Mode, and with Reduce Motion on. During a removal the ticks follow
what has really gone.

## The menu bar item

`Leech Menu.app` sits inside `Leech.app` and shows what is using the processor and memory, by app. It does nothing until it
is opened. While it is open it takes a new reading about every five seconds. "Start at login" is off until picked.

## What it costs

Measured on an M1 Pro: about 7% of one core and 6% of the graphics chip while busy, 0.3% of a core at rest, about 95 MB of memory. macOS spends a little more putting the moving picture on screen. Scans use 2 workers at low
priority, at most two scans at a time, and an answer stands for an hour. The menu bar item uses nothing measurable while closed, and about 20 MB.
