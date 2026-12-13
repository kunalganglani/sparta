# 🐝 Sparta <a href="https://www.patreon.com/kunalganglani"><img src="https://c5.patreon.com/external/logo/become_a_patron_button@2x.png" width="100"></a>

![Let's get in formation](assets/formation.gif)
> Formation is a shell script to set up a macOS laptop for design and development. On Windows, see [Windows](#windows).

It can be run multiple times on the same machine safely. It installs, upgrades, or skips packages based on what is already installed on the machine, and it only adds its shell and git lines once.

## Prerequisites
A Mac, an admin account and an internet connection. Nothing else: slay creates `~/.zshrc` and `~/.bashrc` if they don't exist yet.

## Install

1. Download the script:

   ```sh
   git clone https://github.com/kunalganglani/sparta.git && cd sparta
   ```

2. Review the script (please don't run scripts you don't understand):

   ```sh
   less slay
   ```

3. See what it would install. This changes nothing and doesn't ask for your password:

   ```sh
   ./slay --check
   ```

4. Slay:

   ```sh
   ./slay 2>&1 | tee ~/slay.log
   ```
   Just follow the prompts and you’ll be fine. 👌 If a package fails, slay carries on and lists the failures at the end.

5. Quit and relaunch Terminal, then run `./slay --check` again. Everything should be ✓.

:warning: Warning: I advise against running [this script](slay) unless you understand what it’s doing to your computer.

I created this based on my own preferences; your mileage may vary.

It is highly recommended to run the script regularly to keep your computer up to date.

Your last Formation run will be saved to `~/slay.log`. To review it, run `less ~/slay.log`.

That's it! :sparkles:

## Check without installing
`./slay --check` is read-only. It runs `brew bundle check` on [`swag/brews`](swag/brews), looks for every app, npm and pipx package in [`swag`](swag), and checks the shell, git and tool config links. It prints what is missing and exits with 1 if anything is. slay runs the same check at the end of every run.

## What it sets up
The setup process will install:

<details>
<summary>Basic tools:</summary>

* [XCode Command Line Tools](https://developer.apple.com/xcode/downloads/) for developer essentials.
* [Bash-it](https://github.com/Bash-it/bash-it/), for a more powerful bash.
* [Git](https://git-scm.com/) for version control
* [Homebrew](http://brew.sh/) for managing operating system libraries.
</details>

<details>
<summary>Package Managers:</summary>

* [NVM](https://github.com/nvm-sh/nvm/) (from Homebrew) for managing and installing multiple versions of [Node.js](http://nodejs.org/) and [npm](https://www.npmjs.org/). slay installs Node 20 as the default unless you already have one; pick another with `NODE_VERSION=22 ./slay`.
* [Yarn](https://yarnpkg.com/en/) for managing JavaScript packages
* [uv](https://docs.astral.sh/uv/) for Python projects and versions, and [pipx](https://pipx.pypa.io/) for Python CLI tools (see [`swag/pipx`](swag/pipx))
* [mise](https://mise.jdx.dev/) is installed but **not** activated in the shell: it fights nvm over Node. Use it per command, e.g. `mise exec python@3.12 -- python`.
</details>

<details>
<summary>Modern CLI tools:</summary>

* Shell: [atuin](https://atuin.sh/) (Ctrl-R history search), [bat](https://github.com/sharkdp/bat), [eza](https://eza.rocks/) (`ll`, `lt`), [fd](https://github.com/sharkdp/fd), [fzf](https://github.com/junegunn/fzf), [ripgrep](https://github.com/BurntSushi/ripgrep), [starship](https://starship.rs/) prompt, [tlrc](https://github.com/tldr-pages/tlrc) (`tldr`), [tmux](https://github.com/tmux/tmux), [zoxide](https://github.com/ajeetdsouza/zoxide) (`z <folder>`)
* Git: [delta](https://github.com/dandavison/delta) as git's pager, [difftastic](https://difftastic.wilfred.me.uk/), [gh](https://cli.github.com/), [gitleaks](https://github.com/gitleaks/gitleaks), [lazygit](https://github.com/jesseduffield/lazygit) (`lg`), [act](https://github.com/nektos/act) and [actionlint](https://github.com/rhysd/actionlint) for GitHub Actions, [git-filter-repo](https://github.com/newren/git-filter-repo) (remove a leaked secret from history) and [git-lfs](https://git-lfs.com/) (run `git lfs install` once)
* Data and HTTP: [duckdb](https://duckdb.org/), [jq](https://jqlang.github.io/jq/), [yq](https://github.com/mikefarah/yq), [visidata](https://www.visidata.org/), [pgcli](https://www.pgcli.com/), [hurl](https://hurl.dev/), [xh](https://github.com/ducaale/xh), [datasette](https://datasette.io/) and [sqlite-utils](https://sqlite-utils.datasette.io/)
* Workflow: [hyperfine](https://github.com/sharkdp/hyperfine), [just](https://just.systems/), [watchexec](https://watchexec.github.io/), [shellcheck](https://www.shellcheck.net/), [caddy](https://caddyserver.com/) (local reverse proxy), [gum](https://github.com/charmbracelet/gum) (prompts for shell scripts)
* Containers and cloud: [lazydocker](https://github.com/jesseduffield/lazydocker), [k9s](https://k9scli.io/) with kubectl, AWS, Azure and Google Cloud CLIs, [tfenv](https://github.com/tfutils/tfenv)
* System: [btop](https://github.com/aristocratos/btop), [dust](https://github.com/bootandy/dust), ffmpeg, exiftool, poppler, [qpdf](https://qpdf.sourceforge.io/) (PDFs), [tesseract](https://github.com/tesseract-ocr/tesseract) (OCR), [rclone](https://rclone.org/) (cloud storage sync), [trash](https://github.com/ali-rantakari/trash) (undoable delete), `watch`
* AI and local services: [llm](https://llm.datasette.io/), [ollama](https://ollama.com/), [dagu](https://github.com/dagu-org/dagu)

See [`swag/brews`](swag/brews) for the full, commented list.
</details>

<details>
<summary>Shell (zsh and bash):</summary>

slay adds one small block to `~/.zshrc` and `~/.bashrc`, between `# >>> sparta >>>` markers. Each block loads [`swag/dotfiles/shellrc.zsh`](swag/dotfiles/shellrc.zsh) or [`shellrc.bash`](swag/dotfiles/shellrc.bash). Delete a block to undo it. Everything else in your rc files stays yours. The shell files set up:

* Homebrew and nvm on PATH, plus `~/.local/bin` (pipx, uv) and `psql`
* fzf (Ctrl-T files, Alt-C folders), zoxide (`z`), starship, and atuin on Ctrl-R in zsh (bash keeps fzf's Ctrl-R)
* `ll` and `lt` (eza), `lg` (lazygit), `BAT_THEME=ansi`
* `awake [3h | 45m | 600]`: keep the Mac awake with `caffeinate` (no argument: until Ctrl-C). Locking the screen is fine; closing the lid on battery still sleeps.
* Google Cloud SDK path and completion
* `~/.secrets`, for your API keys (see below)
</details>

<details>
<summary>Git:</summary>

slay adds [`swag/dotfiles/gitconfig`](swag/dotfiles/gitconfig) to `~/.gitconfig` with `include.path`, and asks for your name and email if they aren't set. It sets delta as the pager, zdiff3 conflicts, `pull.rebase`, `push.autoSetupRemote` and `fetch.prune`, plus these aliases:

| Alias | Does |
| --- | --- |
| `git st` | short status |
| `git graph` | last 20 commits as a graph |
| `git last` | last commit with its files |
| `git unstage <file>` | undo `git add` |
| `git amend` | add staged changes to the last commit, same message |
| `git dft` / `git dlog` | diffs by syntax with difftastic |
| `git enable-hooks` | use a repo's committed hooks in `.githooks/` (e.g. commitlint). Once per clone. |
| `git gone` | list local branches whose remote branch was deleted |

It also links [`swag/dotfiles/gitignore`](swag/dotfiles/gitignore) as your global ignore (`.DS_Store`, `.env`, …).
</details>

<details>
<summary>Tool configs:</summary>

* [starship](swag/config/starship.toml): defaults, a longer timeout, and the gcloud module off (it prints your Google account email in every prompt)
* [atuin](swag/config/atuin/config.toml): history stays on this computer, and lines that export tokens, keys or passwords are never saved
* [espanso](swag/config/espanso): settings plus a few date and time snippets. Keep personal snippets in `match/personal.yml` on your Mac, outside this repo.

slay links these into place. If you already have a file there, it asks whether to skip, overwrite or back it up.
</details>

<details>
<summary>More CLI tools:</summary>

* [mas](https://github.com/mas-cli/mas), the Mac App Store from the command line (slay uses it for [`swag/apps`](swag/apps))
* [wget](https://www.gnu.org/software/wget/) for downloads
* npm globals ([`swag/npm`](swag/npm)): [eslint](https://eslint.org/), [Playwright](https://playwright.dev/), [Chromatic](https://www.chromatic.com/), [live-server](https://github.com/tapio/live-server), [webpack-bundle-size-analyzer](https://github.com/robertknight/webpack-bundle-size-analyzer), [fast-cli](https://github.com/sindresorhus/fast-cli) (speed test), [spoof](https://github.com/feross/spoof) (MAC address), [parrotsay](https://github.com/matheuss/parrotsay), Claude Code and the Firebase CLI
* pipx ([`swag/pipx`](swag/pipx)): datasette, sqlite-utils and [sherlock](https://github.com/sherlock-project/sherlock) (find a username across social sites)
</details>

### Apps
Find App Store ids with `mas search <name>`.
<details>
<summary>Productivity and office</summary>

* [Notion](https://www.notion.so/) for notes and docs.
* [Microsoft Word, Excel and Teams](https://www.microsoft.com/microsoft-365) and [LibreOffice](https://www.libreoffice.org/).
* [Numbers](https://www.apple.com/numbers/) (App Store) for spreadsheets.
* [OneNote](https://www.onenote.com/) (App Store).
* [Rectangle](https://rectangleapp.com/) for window management.
* [Maccy](https://maccy.app/) clipboard history.
* [Granola](https://www.granola.ai/) for AI meeting notes.
* [BreakTimer](https://breaktimer.app/) for screen-break reminders.
</details>

<details>
<summary>Development</summary>

* [Visual Studio Code](https://code.visualstudio.com/), [GitHub Desktop](https://desktop.github.com/), [Docker Desktop](https://www.docker.com/products/docker-desktop/) and [OrbStack](https://orbstack.dev/) (a lighter alternative), [DBeaver](https://dbeaver.io/) and [Postman](https://www.postman.com/)
* [Claude](https://claude.ai/download) (app, plus Claude Code from npm), [Google Antigravity](https://antigravity.google/) and its IDE, [Cursor](https://cursor.com/) and [LM Studio](https://lmstudio.ai/)
* CLIs for [Supabase](https://supabase.com/docs/guides/local-development/cli/getting-started), [Stripe](https://docs.stripe.com/stripe-cli), [Temporal](https://docs.temporal.io/cli), the [Cloud SQL Auth Proxy](https://cloud.google.com/sql/docs/mysql/sql-proxy) and [gogcli](https://gogcli.sh/) (Gmail, Calendar, Drive)
* [opencli](https://www.npmjs.com/package/@jackwener/opencli) and the [Higgsfield CLI](https://www.npmjs.com/package/@higgsfield/cli) (npm), plus [agent-reach](https://pypi.org/project/agent-reach/) and [code-review-graph](https://pypi.org/project/code-review-graph/) (pipx)
* [HTTP Toolkit](https://httptoolkit.com/) to intercept and debug HTTP traffic
* [espanso](https://espanso.org/) text expander
* [1Password CLI](https://developer.1password.com/docs/cli/) (`op`) to load API keys from 1Password
* [Shottr](https://shottr.cc/) for screenshots with annotation and OCR
* [UTM](https://mac.getutm.app/) for virtual machines
* Android platform tools (adb, fastboot) and [OpenMTP](https://openmtp.ganeshrvel.com/) for Android file transfer
* AWS (brew), [Azure](https://learn.microsoft.com/cli/azure/) and [Google Cloud](https://cloud.google.com/sdk) CLIs
</details>

<details>
<summary>Design and media</summary>

* [Figma](https://www.figma.com/) for design.
* [Loom](https://www.loom.com/) and [OBS](https://obsproject.com/) for screen recording.
* [VLC](http://www.videolan.org/) for a better media player.
* [Spotify](https://www.spotify.com/) for music.
* [iMovie](https://www.apple.com/imovie/) (App Store) for video editing, and [yt-dlp](https://github.com/yt-dlp/yt-dlp) (pipx) to download video.
* [TradingView](https://www.tradingview.com/desktop/) for charts.
</details>

<details>
<summary>Communication</summary>

* [Slack](https://slack.com/) (App Store), [Discord](https://discord.com/), [WhatsApp](https://www.whatsapp.com/download), [Telegram](https://telegram.org/)
* [Zoom](https://zoom.us/), [Microsoft Teams](https://www.microsoft.com/microsoft-teams) and [Webex](https://www.webex.com/)
* [AnyDesk](https://anydesk.com/), [TeamViewer](https://www.teamviewer.com/) and [RustDesk](https://rustdesk.com/) (open source) for remote support, and [Windows App](https://apps.apple.com/app/windows-app/id1295203466) (App Store) for Windows PCs and Cloud PCs
</details>

<details>
<summary>Utilities</summary>

* [1Password](https://1password.com/) for password management.
* [AppCleaner](https://freemacsoft.net/appcleaner/) and [The Unarchiver](https://theunarchiver.com/) (App Store).
* [Rocket](http://matthewpalmer.net/rocket/) for Slack-like emojis.
* [Tailscale](https://tailscale.com/) and [WireGuard](https://www.wireguard.com/) (App Store) for VPNs.
* [Amphetamine](https://apps.apple.com/app/amphetamine/id937984704) (App Store) to keep the Mac awake from the menu bar.
* [Sikarugir](https://github.com/Sikarugir-App/Sikarugir) to wrap Windows apps and games as Mac apps.
* [organize](https://github.com/tfeldmann/organize) (pipx) to sort and rename files by rules.
* `awake` (a shell function, not an app) keeps the Mac awake with the built-in `caffeinate`: `awake 3h`.
</details>

<details>
<summary>Browsers</summary>

* [Chrome](https://www.google.com/chrome/browser/desktop/) for fast and free web browsing.
* [Firefox](https://www.mozilla.org/en-US/firefox/new/) for web browsing and testing.
* [TorBrowser](https://www.torproject.org/projects/torbrowser.html.en) for super secret web browsing.
</details>

<sub>See [`swag`](swag) for the full list of apps that will be installed. Adjust it to your personal taste.</sub>

### Editor extensions, agent skills and Claude Code plugins

* **Editor extensions** ([`swag/editors`](swag/editors)): one list each for VS Code, Cursor and Antigravity IDE. slay calls each editor's own CLI from inside its app, because the `code` on your PATH may belong to another editor (Cursor's installer takes it over). Make your own list with that CLI, e.g. `"/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code" --list-extensions`.
* **Agent skills** ([`swag/skills`](swag/skills)): GitHub repos of skills, installed for Claude Code and Antigravity with `npx skills add <repo> --global`. Update them later with `npx skills update -g`.
* **Claude Code plugins** ([`swag/claude-plugins`](swag/claude-plugins)): `marketplace repo::plugin@marketplace`. slay adds the marketplace if needed, then installs the plugin.

These steps are Mac only for now; bootstrap.ps1 doesn't run them yet.

### 🔒 Private extras

Some of your setup shouldn't be public: skills with personal details, private snippets, work configs. Keep them in a **private** repo named `sparta-private` on your GitHub account, with an executable `install` script at its root. When `gh` is signed in, slay clones it to `~/.config/sparta-private` (or pulls it if it's already there) and runs `./install`. Without one, the step skips. Set `SPARTA_PRIVATE_REPO=owner/name` to use a different repo.

A minimal `install` that links skills into Claude Code:

```bash
#!/usr/bin/env bash
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
mkdir -p ~/.claude/skills
for dir in "$here"/skills/*/; do
  [ -e ~/.claude/skills/"$(basename "$dir")" ] || ln -s "${dir%/}" ~/.claude/skills/
done
```

On a new Mac: `gh auth login`, then `./slay`.

It should take less than 20 minutes to install (depends on your machine).

## 🌶 Just add `~/.hot-sauce`

![I got hot sauce in my bag](assets/hot-sauce.gif)

Your `~/.hot-sauce` is added at the end of the Formation script. Put your customizations there.
For example:

```sh
#!/usr/bin/env bash

SETUP_ROOT=$HOME/.setup

NERDFONTS_RELEASE=$(curl -L -s -H 'Accept: application/json' https://github.com/ryanoasis/nerd-fonts/releases/latest)
NERDFONTS_VERSION=$(get_github_version $NERDFONTS_RELEASE)

DIRECTORIES=(
    $HOME/Desktop/code
    $HOME/Desktop/design
    $HOME/Desktop/*dump
    $HOME/Desktop/GIFs
    $HOME/Desktop/projects
    $HOME/Desktop/screenshots
)

NERDFONTS=(
    SpaceMono
    Hack
    AnonymousPro
    Inconsolata
)

step "Making directories…"
for dir in ${DIRECTORIES[@]}; do
    mkd $dir
done

step "Installing fonts…"
for font in ${NERDFONTS[@]}; do
    if [ ! -d ~/Library/Fonts/$font ]; then
        printf "${indent}  [↓] $font "
        wget -P ~/Library/Fonts https://github.com/ryanoasis/nerd-fonts/releases/download/$NERDFONTS_VERSION/$font.zip --quiet;unzip -q ~/Library/Fonts/$font -d ~/Library/Fonts/$font
        print_in_green "${bold}✓ done!${normal}\n"
    else
        print_muted "${indent}✓ $font already installed. Skipped."
    fi
done
```

Write your customizations such that they can be run safely more than once.
See the `slay` script for examples.

Formation functions such as `step` and `link` can be used in your `~/.hot-sauce`.

## 🔐 Secrets
API keys and tokens go in `~/.secrets`, never in this repo or in `~/.zshrc`. slay creates it once from [`swag/dotfiles/secrets.example`](swag/dotfiles/secrets.example), readable only by you, and never overwrites it. Both shells load it.

## Already set up by hand?
If your `~/.zshrc` or `~/.bashrc` already starts fzf, zoxide, atuin, starship or nvm, or sets `GIT_PAGER=delta`, delete those lines once slay has added its block. Loading things twice works, but it makes new shells slower. Move any `export SOME_TOKEN=…` lines into `~/.secrets` while you're there.

## Windows
[`bootstrap.ps1`](bootstrap.ps1) is slay for a Windows 11 PC. It installs the Windows versions of the same tools and apps, sets up PowerShell 7 the way the shell files set up zsh, and links the same git and tool configs. Like slay, it can run again and again: it skips what is done, asks before it replaces a file that isn't sparta's, carries on when something fails and lists the failures at the end. The Mac side doesn't change.

### Before you start
A Windows 11 PC (x64; Arm works with the notes below), an internet connection and a normal, non-admin PowerShell window. bootstrap.ps1 refuses to run as admin, because scoop and per-user installs belong to your account; a few apps ask for admin rights themselves.

### Install
1. Install Git, then download the script:

   ```powershell
   winget install --id Git.Git -e --scope user
   git clone https://github.com/kunalganglani/sparta.git; cd sparta
   ```
   Open a new window after installing Git so `git` is on PATH.

2. Review the script (please don't run scripts you don't understand):

   ```powershell
   notepad bootstrap.ps1
   ```

3. Let PowerShell run local scripts, once:

   ```powershell
   Set-ExecutionPolicy -Scope CurrentUser RemoteSigned
   ```

4. See what it would install. This changes nothing:

   ```powershell
   .\bootstrap.ps1 -Check
   ```

5. Slay:

   ```powershell
   .\bootstrap.ps1
   ```
   Windows ships PowerShell 5.1. bootstrap.ps1 installs PowerShell 7 first and carries on in it. The run is saved to `~\slay.log`.

6. Close the window, open "PowerShell 7 (sparta)" in Windows Terminal, and run `.\bootstrap.ps1 -Check` again. Everything should be ✓.

Options: `-Only scoop,configs` runs some stages (scoop, winget, msstore, node, npm, python, modules, settings, configs, hotsauce), `-OnConflict Skip|Backup|Overwrite` answers the file prompt once for all, `-NodeVersion 22` picks Node's version, and `-AllowElevated` runs it from an admin window anyway. `Get-Help .\bootstrap.ps1 -Detailed` lists them all.

### What it installs
The lists live in [`swag/windows`](swag/windows). Each line names the Mac item it replaces (`# mac: brew/fd`), and a test fails if anything in `swag/brews`, `swag/casks` or `swag/apps` has no Windows line.

| List | Installs with | Holds |
| --- | --- | --- |
| [`scoop`](swag/windows/scoop) | [scoop](https://scoop.sh/), no admin | the CLI tools from `swag/brews` (63), plus RustDesk |
| [`winget`](swag/windows/winget) | winget, per-user where the app allows it | the apps from `swag/casks` and `swag/apps`, plus PowerShell 7 and PowerToys (44) |
| [`msstore`](swag/windows/msstore) | winget's Microsoft Store source | WhatsApp and OneNote |
| [`uv`](swag/windows/uv) | `uv tool install` | Python tools that are brews on the Mac, next to the shared [`swag/pipx`](swag/pipx) |
| [`psmodules`](swag/windows/psmodules) | PowerShell Gallery, for you only | PSFzf |
| [`../npm`](swag/npm) | fnm's Node | the same npm globals as the Mac |
| [`not-ported`](swag/windows/not-ported) | nothing | what Windows has built in, or has no version of, each with the reason |

A few swaps worth knowing:

| On the Mac | On Windows |
| --- | --- |
| Rectangle | PowerToys FancyZones, plus Snap (built in) |
| Maccy | Ditto (Ctrl+\`; turn on "Start Ditto on system startup" in its Options once), plus Win+V (built in) |
| Shottr | ShareX |
| Amphetamine | PowerToys Awake |
| iMovie | Clipchamp (built in) |
| RustDesk (cask) | RustDesk from scoop extras (winget dropped it) |
| The Unarchiver | NanaZip |
| AppCleaner | Bulk Crap Uninstaller |
| nvm | fnm (reads `.nvmrc` and switches on `cd`) |
| tfenv | tenv |
| `trash` | `trash`, through recycle-bin |
| `watch` | `watch`, through viddy |
| `caffeinate` | `awake` (below) |
| OrbStack | Docker Desktop |

Not ported: tmux (use Windows Terminal panes, or tmux in WSL), UTM (Hyper-V or WSL), Numbers (Excel or LibreOffice Calc), mas, fping, Rocket (Win+. opens the emoji panel) and OpenMTP (File Explorer reads Android phones).

### PowerShell 7
bootstrap.ps1 adds one block to your PowerShell 7 profile, between `# >>> sparta >>>` markers, that loads [`swag/dotfiles/profile.ps1`](swag/dotfiles/profile.ps1). Delete the block to undo it. It sets up:

* fnm's Node, plus `~/.local/bin` (uv's tools) on PATH
* PSFzf (Ctrl-T files, Alt-C folders), atuin on Ctrl-R, starship, and zoxide (`z`)
* `ll` and `lt` (eza), `lg` (lazygit), `trash`, `watch`, `BAT_THEME=ansi`, and Emacs keys as in zsh (Ctrl-A, Ctrl-E, Ctrl-K, Ctrl-W)
* `open`, `which`, `pbcopy` and `pbpaste`, as on the Mac
* `awake [3h | 45m | 600]`: keep the PC awake while it runs (no argument: until Ctrl-C). Nothing changes for good: Windows forgets it when `awake` stops.
* `~\.secrets`, for your API keys (see below)

Windows Terminal gets a "PowerShell 7 (sparta)" profile in CaskaydiaCove Nerd Font (from scoop). To open it by default, pick it in Terminal's Settings > Startup > Default profile.

### Git and tool configs
Git gets the same [`gitconfig`](swag/dotfiles/gitconfig) and global ignore as the Mac, plus [`gitconfig.windows`](swag/dotfiles/gitconfig.windows): files check out as committed (no CRLF conversion) and long paths work. starship, atuin and espanso get the same configs as the Mac. Files are linked; without Developer Mode Windows doesn't allow that, so bootstrap.ps1 copies them instead, and `-Check` tells you when a copy is out of date.

### Windows settings
bootstrap.ps1 offers three, and asks once for each:

* clipboard history (Win+V), for you only
* Developer Mode, so configs can be links instead of copies
* long paths, so deep `node_modules` folders stop failing

The last two are machine-wide: Windows asks for admin rights for that one change. Say no and bootstrap.ps1 carries on.

### Secrets
Same as the Mac: bootstrap.ps1 makes `~\.secrets` from [`secrets.example`](swag/dotfiles/secrets.example), readable only by you, and never overwrites it. profile.ps1 reads only its `export NAME="value"` lines, into the current window; it never runs the file and never saves keys with `setx`. If `-Check` says the file is readable by other accounts (say you made it by hand), make it private with:

```powershell
icacls "$HOME\.secrets" /inheritance:r /grant:r "${env:USERNAME}:(F)"
```

### Windows on Arm
Most things run natively. Tools marked "x64 only" in [`swag/windows/scoop`](swag/windows/scoop) (atuin, eza, delta, ffmpeg, hurl, xh, viddy) run under Windows' x64 emulation, which works but starts slower. btop has no Arm build: swap `main/btop` for `main/bottom::btm`. VirtualBox doesn't run on Arm; Docker Desktop does.

### Hot sauce
Put your own steps in `~\.hot-sauce.ps1`. bootstrap.ps1 asks before running it at the end, the way slay runs `~/.hot-sauce`. Make it safe to run more than once.

### Testing on a Mac
The PowerShell tests run in Docker, so nothing gets installed on the Mac:

```sh
docker run --rm -v "$PWD":/w -w /w mcr.microsoft.com/powershell:azurelinux-3.0-arm64 pwsh -NoProfile -Command '
  Install-Module Pester, PSScriptAnalyzer -Force -Scope CurrentUser
  Invoke-ScriptAnalyzer -Path . -Recurse -Settings tests/PSScriptAnalyzerSettings.psd1
  Invoke-Pester ./tests'
```

On an Intel Mac, use the `mcr.microsoft.com/powershell` image. The tests check the lists, the install and check logic (with winget, scoop and the rest stood in for), the profile and the config links. Real installs need a real Windows PC.

## Known Issues
Cask does not recognize applications installed outside of Homebrew Cask. slay skips an app that is already in `/Applications`. Give its exact name after `::` in [`swag/casks`](swag/casks) (e.g. `docker-desktop::Docker`) so slay can find it. If an install still fails, slay keeps going and lists it at the end; remove it from the list or install it by hand.

## Acknowledgements

Inspiration and code was taken from many sources, including:

* [Mathias Bynens'](https://github.com/mathiasbynens) [dotfiles](https://github.com/mathiasbynens/dotfiles)
* thoughtbot's [laptop](https://github.com/thoughtbot/laptop/)

## 📜  License

Formation is customized for my own needs. It is free software, and may be redistributed under the terms specified in the [LICENSE] file.

[LICENSE]: LICENSE
