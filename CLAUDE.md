This is a dotfiles repo. All config files are symlinked from here to their system locations.

## Structure

- `zshrc` → `~/.zshrc` — Shell config, aliases, PATH, prompt setup
- `gitconfig` → `~/.gitconfig` — Git user identity
- `wezterm.lua` → `~/.wezterm.lua` — Terminal emulator config
- `aerospace.toml` — Tiling window manager (AeroSpace); Preview opens on workspace S, floating, stretched to full width by `aerospace-fullwidth.js` (needs AeroSpace accessibility permission)
- `wm` → `~/.local/bin/wm` — `wm lesto` / `wm aerospace` switches window manager keeping every window on its workspace (Lesto is on trial; only AeroSpace starts at login). Lesto is James's own window manager, faster than AeroSpace (`~/Personal/Projects/lesto`, see its CLAUDE.md); its keys and app workspaces are in `lesto.conf` → `~/.config/lesto.conf`: keep them the same as `aerospace.toml`
- `p10k.zsh` — Powerlevel10k prompt theme
- `nvim/` — Neovim config
- `pdfview` — PDF viewer with zoom/pan used by `op`: wheel moves and turns pages, Cmd+wheel zooms, Cmd+Option+wheel moves left/right, dragging with the right button moves the page, with the left button selects text and copies it on release. The Cmd bindings are in `wezterm.lua` (`pdfview_wheel`); pages come from `pdftoppm` (brew poppler); falls back to tdf outside WezTerm
- `karabiner/` — Keyboard remapping rules (see below); in Preview, `j`/`;` or `e`/`r` (with or without ⌥) go to the previous/next image of a multi-image window (⌥PageUp/⌥PageDown); in Firefox and Chrome, Cmd+E/Cmd+R move the tab left/right (Ctrl+Shift+PageUp/PageDown), like WezTerm
- `zprofile` — Homebrew shell env
- `blor-errors/` — Password-protected page of the BLOR prod errors in AWS CloudWatch (`level = "error"` in `blor-website-log-group`, Logs Insights, up to 90 days, grouped by message). Docker container on the Mac mini at http://100.115.194.118:8094 (Tailscale only), deployed in `~/blor-errors`. The password is the `BLOR_ERRORS_PASSWORD` env var, set on the container in Portainer (Duplicate/Edit → Env), not in the repo; without it the page only says it is missing. AWS access: an `AWS_ACCESS_KEY_ID`/`AWS_SECRET_ACCESS_KEY` pair in Portainer if one exists, otherwise the page's "Connect AWS" button runs an SSO device login (BlorTeam role) and keeps the refreshable token in `~/blor-errors/data/` on the Mini. Redeploy after editing: `blor-errors/deploy.sh` (keeps the env vars set in Portainer)
- Launcher (Cmd+Space, Alt+Space): Scatto, James's own app in `~/Personal/Projects/scatto` (see its CLAUDE.md), starts at login. Its shortcuts are one per line in `~/.config/scatto.conf`, deliberately not in this repo: they hold private addresses and this repo is public. The alias apps that used to be in `/Applications` are gone.
- `hammerspoon/init.lua` → `~/.hammerspoon/init.lua` — Hammerspoon (auto-reloads on save). `hammerspoon/accents.lua` (loaded by init.lua via dofile, not symlinked): typing a vowel then `'` swaps it for the accented vowel (è, or é for perché/né/sé/-tré), skips po'/mo'/be' and words opened by `'`, reverts to vowel+`'` if a letter follows (you're) or `'` is typed again; off in Code/Navicat/Bruno; Ctrl+Alt+A toggles it

## Rules

- Files are symlinked, not copied. Edit them here, not at the system path.
- Never commit secrets (tokens, credentials, API keys). Check `.gitignore` before adding new config dirs.
- `zshrc` is organized into commented `# ===` sections (env, navigation, projects, dev, docker, k8s, git, tmux, editors, media, audio, URLs, misc, functions). Add new aliases inside the matching section; functions live at the bottom, after the aliases they use.
- Test alias changes with `source ~/.zshrc` before committing.
- After making changes, always: `git pull --rebase`, commit, and push. If there are merge conflicts, stop and ask before resolving.

## Karabiner

- `karabiner/karabiner-apple.json` → `~/.config/karabiner/karabiner.json` — for an Apple Magic Keyboard (vendor 1452, product 641). Its simple modifications change the modifier keys, so the printed key and the `key_code` in the rules differ:

  | Printed key | `key_code` in the rules | Used for |
  |---|---|---|
  | Caps Lock | `left_command` | Command |
  | left ⌘ | `left_option` | arrows, tabs, window manager (`alt`) |
  | left ⌥ and ⌃ | `left_control` | numpad layer |
  | right ⌘ | `right_command` | symbols layer |
  | right ⌥ | `right_control` | real Control |

  Rule descriptions name the printed keys: keep it that way when adding rules.

The left Option + J/K/L/; → arrow rules and the left Control digits layer have a `variable_unless whitewindow_movement = 1` condition: WhiteWindow (`~/Personal/Projects/withoutMouse`) sets that variable while its overlay is open, so those keys reach it for dragging and double-clicking.

To set up on a new machine: `ln -sf ~/personal/dottofiles/karabiner/karabiner-apple.json ~/.config/karabiner/karabiner.json`

Cmd+Shift+V pastes a screenshot as an image: Fermo, James's own app in `~/Personal/Projects/fermo` (see its CLAUDE.md), starts at login. After each screenshot it makes the PNG lighter, leaves its path on the clipboard as plain text, so Cmd+V pastes the path, and offers M to draw on it. While an image path is on the clipboard it keeps the Karabiner variable `clip_image_path` at 1; while it is 1, the Cmd+Shift+V rule runs `Fermo paste` (swaps the path for the image, restores the path 3 s later), waits 300 ms, then sends Ctrl+V in WezTerm (Claude Code's image paste) or Cmd+V elsewhere. When something else is copied Fermo sets the variable back to 0 and Cmd+Shift+V is the normal one again.

YUNZII M1 mouse (vendor 9639, product 64108; the rule is limited to it with `device_if`): the back side button is `button4` (held past 250 ms = held Right Shift, which is Handy's push-to-talk dictation shortcut; tapped = Enter), the front side button is `button5` (runs `lesto panel`: shows or hides WezTerm, the same as Alt+D). The wheel click is a normal middle click.

Karabiner does not notice edits to the symlinked file. After editing, reload it: `launchctl kickstart -k gui/$(id -u)/org.pqrs.service.agent.Karabiner-Console-User-Server-v3` (check `~/.local/share/karabiner/log/console_user_server.log` for a new "Load ..." line).
