# vii

vii set up as an IDE through vii's home-manager module (`programs.vii`), with the habits of the vis setup. `default.nix` is the whole configuration; the module generates vii's `main.go` from it, builds it and puts the tools on vii's PATH. Python is enabled in `home.nix`.

Update after changing vii: `nix flake update vii`, then rebuild. The first build after a vii change compiles vii's Go build cache (about a minute); configuration changes rebuild in seconds.

## Keys

| Key | Action |
|---|---|
| `\` | lf, opening the chosen file |
| `␣t` / `␣ac` / `␣hd` | shell / claude / `git diff HEAD` of the file |
| `␣sf` `␣sg` `␣sw` `␣/` `␣sr` | files / grep / word / lines / recent files |
| `␣␣` | buffers |
| `␣?` | all bindings; Enter runs one |
| `<C-q>` in a picker / `]q` `[q` / `:copen` | send its places to the quickfix list / step through it / list it |
| `:cdo s/old/new/g` then `:wa` | replace across every quickfix place (grep → `<C-q>` → `:cdo`) |
| `gf` | open the file under the cursor (at `:line:col`) |
| `<C-j>` / `<C-k>` | next / previous window |
| `<C-o>` / `<C-t>` / `grb` | jump back |
| `gd gD grr gri grt gO K grn gra` | language server navigation, hover, rename, code actions |
| `␣ss` | search the project's symbols (gopls) |
| `]d [d` / `␣q` / `␣sd` / `␣id` | diagnostics: next, previous / line / list / toggle text |
| `]c [c` / `␣hp` `␣hr` `␣hb` | git hunks / preview, reset, blame |
| `␣f` / `␣ih` / `␣li` | format / inlay hints / server info |
| `gc` / `ds` `cs` `S` | comments / surround |
| `␣b` / `␣B` / `F5` | breakpoint / conditional breakpoint / debug with delve |
| `␣gt` / `␣gT` | go test at the cursor / all tests |
| `␣m` | toggle markdown rendering |
| insert `<C-s>` | signature help (also after `(` and `,`) |
| insert `M-b` `M-f` `M-BS` | word back, forward, delete |

## Behaviour

- Theme from stylix; tabs shown with `›`; cursor line; trailing whitespace marked; yanks flash.
- Completion while typing, format on save, linting while typing (biome, ruff) or on save (golangci-lint).
- Files changed by other programs reload; cursor positions are remembered.
- Status line: mode (not in normal mode), file, servers, diagnostic counts, position.
- Markdown is rendered in place on lines without the cursor.
