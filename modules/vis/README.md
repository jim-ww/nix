# vis

vis 0.9 (unstable) set up as a small IDE: Lua modules with one job each, a patched vis-lspc, and C patches to vis itself. Installed by Nix with every external tool on vis's PATH, themed by stylix.

## Editing

- Plain vis: structural regex (sam-style commands), multiple cursors, operators, text objects
- vis-pairs (auto-closing brackets/quotes), vis-surround, vis-commentary (`gc`, with nix/templ/svelte/compose added)
- system clipboard by default: `y d p P x` go through wl-clipboard
- insert mode: `M-b`/`M-f`/`C-←`/`C-→` word jumps, `M-Backspace` deletes a word
- indentation detected from each file (tabs or spaces, and width), falling back to per-language defaults
- relative line numbers, cursorline, visible tabs, 25ms escape delay, ignorecase

## Navigation

All pickers are fzf popups placed at the cursor, most with a preview.

| Key | Action |
|---|---|
| `␣sf` / `␣sg` / `␣sw` | find file / live grep / grep word under cursor (project root = git root) |
| `␣/` | find line in file |
| `␣sr` | recent files, current project first |
| `␣␣` | switch window |
| `\` | lf file explorer |
| `gd gD gr gi grt` | definition, declaration, references, implementation, type definition |
| `gO` | document symbols |
| `<C-o>` / `<C-t>` | jump back, across files and pickers |
| `]d [d` / `]c [c` | next/previous diagnostic / git hunk |
| `C-j C-k` | next/previous window |
| `␣?` | searchable list of custom bindings, runs the selected one |

- the cursor position is remembered per file across sessions (`$XDG_STATE_HOME/vis/positions`)
- opening a file reuses the current window, or splits if the buffer has unsaved changes

## LSP

- **completion**: `Tab` after a word character or `.`, or `C-Space`. Results from all attached servers are merged, ranked by what you typed and capped, shown with kind icons and docs. The cursor lands at the first snippet tabstop; additional edits (auto-imports) are applied
- **signature help**: pops up after `(` and `,`, or on `C-s`
- **hover** (`K`): rendered markdown; falls back to the other attached servers (e.g. tailwind on class names)
- **rename** (`grn`): prompt prefilled with the current name, works across files
- **code actions** (`gra`): quickfixes listed first
- **diagnostics**: colored underline, message at the end of the line (`␣id` toggles), error/warning counts in the statusline, `␣q` shows the current line's messages, `␣sd` lists them all
- **inlay hints** (`␣ih`): current line, shown in the statusline
- `␣li`: language server status
- a crashed server is cleaned up; servers ignore Ctrl-C; tailwind attaches only when the project uses tailwind

## Languages

| Language | Server | Format on save | Lint | Extras |
|---|---|---|---|---|
| Go | gopls (shared daemon, gofumpt, hints) | gofumpt + organize imports | golangci-lint on open/save | delve `F5`, breakpoints `␣b` `␣B`, `␣gt` / `␣gT` go test |
| templ | templ lsp + tailwind | templ fmt | templ | `templ generate` on save, gopls notified |
| TS/JS | typescript-language-server + tailwind | biome + tailwind class sort | biome while typing | |
| Svelte | svelteserver + tailwind | biome (full support) + class sort | | |
| HTML/CSS/JSON | vscode servers (+ tailwind) | biome | biome while typing | |
| Python (optional) | basedpyright | ruff format | ruff check | |
| Nix | nil | nixfmt | | |
| Lua | | stylua | | |
| SQL, Dockerfile, compose | sqls, docker, compose servers | | | |
| Markdown | | | | headings, tables, code fences rendered inline (`␣m`) |

Extra lexers: svelte, templ, docker-compose. Every file gets trailing whitespace and extra final newlines trimmed on save. `␣f` formats without saving.

## Git

- signs on changed lines (added/changed/deleted), updated while typing
- `]c [c` jump between hunks, `␣hp` preview a hunk, `␣hr` reset a hunk
- `␣hb` blames the current line, `␣hd` shows the file's diff against HEAD

## Terminal

- `␣t` shell at the project root, `␣ac` claude in a bwrap sandbox
- after a shell command, or when a file changes on disk (checked every 2s while active), unmodified buffers reload; a buffer with unsaved changes gets one warning

## Statusline

`MODE » file [+] » [servers] » E:n W:n … inlay hint … % « line, col`. A server name shows `…` while it is starting.

## Performance and reliability

- LSP JSON through lua-cjson, linear-time message parser, completion lists filtered before display (tailwind's ~19k items open in ~1s)
- lint, git diff and templ generate run in the background, debounced, with outdated runs cancelled
- idle CPU 0, ~2ms per key on a 24k-line file
- vis C patches: subprocess list race, no hang when the terminal closes mid-pipe, no hang on files ending in an incomplete UTF-8 sequence, `line_draw` Lua API (used for inline diagnostics and markdown)

## Structure

- separate flake input (`path:./modules/vis`), so run `nix flake update vis` before rebuilding
- the wrapper puts the tools on PATH and sets `VIS_BIOME_*` config paths and `VIS_CJSON`
- patched sources: vis (`vis-*.patch`, `API=3247`, no curses), vis-lspc (`lspc-*.patch`), vis-commentary
- one Lua module per concern: `lsp`, `complete`, `diag`, `lint`, `fmt`, `git`, `pick`, `menu`, `session`, `status`, `hints`, `delve`, `templ`, `md`, `ux`, `python`. They talk through custom events (`pick-leave`, `pick-shell`, `buffer-changed`)
- `vis.python.enable` installs basedpyright and ruff and loads `python.lua`
