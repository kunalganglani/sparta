# 🐝 Sparta <a href="https://www.patreon.com/kunalganglani"><img src="https://c5.patreon.com/external/logo/become_a_patron_button@2x.png" width="100"></a>

![Let's get in formation](assets/formation.gif)
> Formation is a shell script to set up a macOS laptop for design and development.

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
* [atuin](swag/config/atuin/config.toml): history stays on this Mac, and lines that export tokens, keys or passwords are never saved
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
</details>

<details>
<summary>Development</summary>

* [Visual Studio Code](https://code.visualstudio.com/), [GitHub Desktop](https://desktop.github.com/), [Docker Desktop](https://www.docker.com/products/docker-desktop/) and [OrbStack](https://orbstack.dev/) (a lighter alternative), [DBeaver](https://dbeaver.io/) and [Postman](https://www.postman.com/)
* [Claude](https://claude.ai/download) (app, plus Claude Code from npm), [Google Antigravity](https://antigravity.google/) and [LM Studio](https://lmstudio.ai/)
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
</details>

<details>
<summary>Communication</summary>

* [Slack](https://slack.com/) (App Store), [Discord](https://discord.com/), [WhatsApp](https://www.whatsapp.com/download)
* [Zoom](https://zoom.us/), [Microsoft Teams](https://www.microsoft.com/microsoft-teams) and [Webex](https://www.webex.com/)
* [AnyDesk](https://anydesk.com/) and [TeamViewer](https://www.teamviewer.com/) for remote support
</details>

<details>
<summary>Utilities</summary>

* [1Password](https://1password.com/) for password management.
* [AppCleaner](https://freemacsoft.net/appcleaner/) and [The Unarchiver](https://theunarchiver.com/) (App Store).
* [Rocket](http://matthewpalmer.net/rocket/) for Slack-like emojis.
* `awake` (a shell function, not an app) keeps the Mac awake with the built-in `caffeinate`: `awake 3h`.
</details>

<details>
<summary>Browsers</summary>

* [Chrome](https://www.google.com/chrome/browser/desktop/) for fast and free web browsing.
* [Firefox](https://www.mozilla.org/en-US/firefox/new/) for web browsing and testing.
* [TorBrowser](https://www.torproject.org/projects/torbrowser.html.en) for super secret web browsing.
</details>

<sub>See [`swag`](swag) for the full list of apps that will be installed. Adjust it to your personal taste.</sub>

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

## Known Issues
Cask does not recognize applications installed outside of Homebrew Cask. slay skips an app that is already in `/Applications`. Give its exact name after `::` in [`swag/casks`](swag/casks) (e.g. `docker-desktop::Docker`) so slay can find it. If an install still fails, slay keeps going and lists it at the end; remove it from the list or install it by hand.

## Acknowledgements

Inspiration and code was taken from many sources, including:

* [Mathias Bynens'](https://github.com/mathiasbynens) [dotfiles](https://github.com/mathiasbynens/dotfiles)
* thoughtbot's [laptop](https://github.com/thoughtbot/laptop/)

## 📜  License

Formation is customized for my own needs. It is free software, and may be redistributed under the terms specified in the [LICENSE] file.

[LICENSE]: LICENSE
