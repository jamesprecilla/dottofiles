This is a dotfiles repo. All config files are symlinked from here to their system locations.

## Structure

- `zshrc` → `~/.zshrc` — Shell config, aliases, PATH, prompt setup
- `gitconfig` → `~/.gitconfig` — Git user identity
- `wezterm.lua` → `~/.wezterm.lua` — Terminal emulator config
- `aerospace.toml` — Tiling window manager (AeroSpace); Preview opens on workspace S, floating, stretched to full width by `aerospace-fullwidth.js` (needs AeroSpace accessibility permission)
- `p10k.zsh` — Powerlevel10k prompt theme
- `nvim/` — Neovim config
- `yazi/` → `~/.config/yazi/` (yazi.toml, keymap.toml, imgview symlinked one by one) — Terminal file manager; Enter opens files with the same viewers as the `op` function (images full-window in the terminal via `yazi/imgview`, a zoom/pan viewer: kitty image protocol when available — needs `enable_kitty_graphics` in wezterm.lua — else iTerm2 inline images; never Preview.app); movement is jkl; instead of hjkl
- `pdfview` — PDF viewer with zoom/pan used by `op` (yazi still uses tdf): wheel moves and turns pages, Cmd+wheel zooms, Cmd+Option+wheel moves left/right, dragging with the right button moves the page, with the left button selects text and copies it on release. The Cmd bindings are in `wezterm.lua` (`pdfview_wheel`); pages come from `pdftoppm` (brew poppler); falls back to tdf outside WezTerm
- `karabiner/` — Keyboard remapping rules (machine-specific, see below); in Preview, `j`/`;` or `e`/`r` (with or without ⌥) go to the previous/next image of a multi-image window (⌥PageUp/⌥PageDown); in Firefox and Chrome, Cmd+E/Cmd+R move the tab left/right (Ctrl+Shift+PageUp/PageDown), like WezTerm
- `zprofile`, `zshenv` — Shell env setup (zshenv is empty)
- `shortcuts-web/` — Searchable web page of zshrc aliases/functions: a Docker container on the Mac mini at http://100.115.194.118:8092 (Tailscale only; `ali`), deployed in `~/shortcuts-web` there. Password-only login form (`login.html`, 30-day cookie); the password is `SHORTCUTS_PASSWORD` in `~/shortcuts-web/.env` on the Mini (not in the repo). It reads `data/zshrc`, which `githooks/post-commit` (also post-merge/post-rewrite) copies over after every commit. The post-commit hook also runs `shortcuts-web/push-usage.sh`: `usage.py` counts each alias/function in this laptop's `~/.zsh_history` and pushes only the counts to `data/usage.json` on the Mini, so the page flags ones never used ("never used" badge + filter button); run the script by hand to refresh without committing. Hooks need `git config core.hooksPath githooks` once per clone. Redeploy after editing: `scp shortcuts-web/{server.py,index.html,login.html,Dockerfile,docker-compose.yml} minish:shortcuts-web/ && ssh minish 'export PATH=/usr/local/bin:$PATH; cd ~/shortcuts-web && docker compose up -d --build'`
- `keyboard-web/` — Keyboard-view page of the AeroSpace + Karabiner configs (`build.py` generates static `site/index.html` from `aerospace.toml` + `karabiner/karabiner-apple.json`; app icons in `icons/`). Runs as an nginx container on the Mac mini at http://100.115.194.118:8093 (Tailscale only, deployed in `~/keyboard-web`). Redeploy after changing either config: `keyboard-web/deploy.sh`
- `blor-errors/` — Password-protected page of the BLOR prod errors in AWS CloudWatch (`level = "error"` in `blor-website-log-group`, Logs Insights, up to 90 days, grouped by message). Docker container on the Mac mini at http://100.115.194.118:8094 (Tailscale only), deployed in `~/blor-errors`. The password is the `BLOR_ERRORS_PASSWORD` env var, set on the container in Portainer (Duplicate/Edit → Env), not in the repo; without it the page only says it is missing. AWS access: an `AWS_ACCESS_KEY_ID`/`AWS_SECRET_ACCESS_KEY` pair in Portainer if one exists, otherwise the page's "Connect AWS" button runs an SSO device login (BlorTeam role) and keeps the refreshable token in `~/blor-errors/data/` on the Mini. Redeploy after editing: `blor-errors/deploy.sh` (keeps the env vars set in Portainer)
- `hammerspoon/init.lua` → `~/.hammerspoon/init.lua` — Launcher (Hammerspoon, auto-reloads on save): Cmd+Space (Spotlight's own Cmd+Space is disabled, symbolic hotkey 64) or Alt+Space opens a search bar listing every Spotlight alias app in `/Applications` (AppleScript applets, picked up automatically), the apps in `APPS` under short names, and web searches in `WEB` (`img <testo>` → Google Images), and commands that take a number in `ARGS` (`lig <minuti>` → `~/.local/bin/lig`, switches the light off after N minutes), fixed commands in `CMDS` (`lig min` / `lig max` → light at minimum / maximum brightness), System Settings panes in `SETTINGS` (`display` → Impostazioni Display), and actions in `ACTIONS` (`rotate` → toggles the external monitor between landscape and portrait via displayplacer; `coder` → opens http://100.115.194.118:7080/, Coder on the Mac mini). `hammerspoon/accents.lua` (loaded by init.lua via dofile, not symlinked): typing a vowel then `'` swaps it for the accented vowel (è, or é for perché/né/sé/-tré), skips po'/mo'/be' and words opened by `'`, reverts to vowel+`'` if a letter follows (you're) or `'` is typed again; off in Code/Navicat/Bruno; Ctrl+Alt+A toggles it
- `githooks/` — Versioned git hooks (see shortcuts-web)
- `llm.md` — LLM-related notes
- `SETUP_LOG.md` — Machine bootstrap steps

## Rules

- Files are symlinked, not copied. Edit them here, not at the system path.
- Never commit secrets (tokens, credentials, API keys). Check `.gitignore` before adding new config dirs.
- `zshrc` is organized into commented `# ===` sections (env, navigation, projects, dev, docker, k8s, git, tmux, editors, media, audio, URLs, misc, functions). Add new aliases inside the matching section; functions live at the bottom, after the aliases they use.
- Test alias changes with `source ~/.zshrc` before committing.
- After making changes, always: `git pull --rebase`, commit, and push. If there are merge conflicts, stop and ask before resolving.

## Karabiner (machine-specific)

There are two different Karabiner configs for two different machines. Symlink the correct one to `~/.config/karabiner/karabiner.json`:

- `karabiner/karabiner-apple.json` — for the machine with an Apple Magic Keyboard (vendor 1452, product 641). Has a device-specific rule swapping `left_command` → `left_option`.
- `karabiner/karabiner-other.json` — for the other machine, no device-specific overrides.

The left Option + J/K/L/; → arrow rules have a `variable_unless whitewindow_movement = 1` condition: WhiteWindow (`~/Personal/Projects/withoutMouse`) sets that variable while its Movement Mode is open, so Option + JKL reaches it for dragging.

To set up on a new machine: `ln -sf ~/personal/dottofiles/karabiner/karabiner-<machine>.json ~/.config/karabiner/karabiner.json`

Cmd+Shift+V pastes a screenshot as an image: `~/.local/bin/screenshot-path.sh` (LaunchAgent `com.james.screenshot-path`) leaves the path of each new screenshot on the clipboard as plain text, so Cmd+V pastes the path, and sets the Karabiner variable `clip_image_path` to 1; while it is 1, the Cmd+Shift+V rule runs `~/.local/bin/ss-paste-image.sh` (swaps the path for the image, restores the path 3 s later), waits 300 ms, then sends Ctrl+V in WezTerm (Claude Code's image paste) or Cmd+V elsewhere. If the clipboard no longer holds an image path, the script sets the variable back to 0 and Cmd+Shift+V is the normal one again. Neither script is in this repo.

YUNZII M1 mouse (vendor 9639, product 64108; the rule is limited to it with `device_if`): the back side button is `button4` (held past 250 ms = held Right Shift, which is Handy's push-to-talk dictation shortcut; tapped = Enter), the front side button is `button5` (runs `open -g hammerspoon://wez-toggle`: `hammerspoon/wez-bubble.lua` hides WezTerm when it is in front — hide, not minimize, so there is no animation — otherwise shows it, restores minimized windows and brings it forward). The wheel click (`button3`) runs `hammerspoon://wez-layout`: with a WezTerm window on screen it switches it between the right third and the whole screen (still floating); otherwise it is a normal middle click.

Karabiner does not notice edits to the symlinked file. After editing, reload it: `launchctl kickstart -k gui/$(id -u)/org.pqrs.service.agent.Karabiner-Console-User-Server-v3` (check `~/.local/share/karabiner/log/console_user_server.log` for a new "Load ..." line).
