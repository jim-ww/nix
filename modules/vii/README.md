# vii

vii set up as an IDE. `config/main.go` is the configuration: a Go program passing vii packages (languages under `lang/`, UI extras under `x/`) to `app.Run`. The module builds it against the vii checkout (`git+file:///home/jim/Projects/nix/vii`) and wraps it with every tool on its PATH.

Update after changing vii: `nix flake update vii`, then rebuild. `vendorHash` only changes when vii's external dependencies change.

## Editing

- vim grammar with vis-style multiple selections: `<C-n>` select word / next match, `<C-x>` skip, `<C-p>` remove, `<C-j>`/`<C-k>` add cursors, `<Esc>` keep the primary
- structural regex: `:x/re/`, `:y/re/`, `:g/re/`, `:v/re/` with `c/…/`, `i/…/`, `a/…/`, `d`
- `gc` comments, auto-closing pairs, `ds(` `cs([` and visual `S(` surround
- system clipboard for yanks and line deletes; small deletes go to `"-`
- indentation detected per file
- yanked text flashes; trailing whitespace is marked (not while typing at it)

## Navigation

| Key | Action |
|---|---|
| `␣sf` / `␣sg` / `␣sw` | find file / live grep / grep word under cursor |
| `␣/` / `␣sb` / `␣sr` | lines of the buffer / buffers / recent files |
| `gd gD grr gri grt` | definition, declaration, references, implementation, type definition |
| `gO` | document symbols |
| `<C-o>` / `<C-i>` | jump back / forward |
| `]d [d` / `]c [c` | next/previous diagnostic / git hunk |
| `:keys` | all bindings with where they come from |

Cursor positions are remembered per file.

## Language servers

- completion while typing (merged across servers, snippets, auto-imports), `<C-Space>` on demand; `<C-n>`/`<C-p>` and `<CR>`/`<Tab>` in the menu
- `K` hover (falls back across servers, e.g. tailwind on classes), `grn` rename, `gra` code actions
- diagnostics: curly underline, sign, message at line end; `<C-w>d` line details, `:diagnostics` list
- `␣ih` inlay hints, `␣f` format, `:lsp-info`, `:lsp-restart`

| Language | Server | Format on save | Lint |
|---|---|---|---|
| Go | gopls (shared daemon, gofumpt, staticcheck, hints) | gofumpt + organize imports | golangci-lint on open/save |
| templ | templ + tailwind | templ fmt | |
| TS/JS | typescript-language-server + tailwind | biome (+ tailwind class sort) | biome while typing |
| Svelte | svelteserver + tailwind | biome (full support) | |
| HTML/CSS/JSON | vscode servers (+ tailwind) | biome | biome while typing |
| Nix | nil | nixfmt | |
| Lua | lua-language-server | stylua | |
| SQL, Dockerfile, compose | sqls, docker, compose | | |
| Python (`vii.python.enable`) | basedpyright | ruff format | ruff while typing |

Tailwind attaches only in projects using it. A project's own `biome.json` wins over the module's configs. `templ generate` runs after saving a `.templ` file. Trailing whitespace and extra final newlines are trimmed on save.

## Git

Signs for added, changed and deleted lines, updated while typing. `␣hp` previews and `␣hr` resets a hunk, `␣hb` blames the line.
