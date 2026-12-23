// vii set up as an IDE: language servers, formatters and linters for Go,
// templ, TypeScript/JavaScript, Svelte, HTML/CSS/JSON, Nix, Lua, SQL,
// Docker and optionally Python, plus tree-sitter highlighting, git
// signs, pickers and the usual editing helpers.
//
// The Nix module puts every tool on PATH and passes biome configs and the
// Python switch through the environment.
package main

import (
	"context"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"strings"

	"github.com/jim-ww/vii/comment"
	"github.com/jim-ww/vii/editor"
	"github.com/jim-ww/vii/format"
	"github.com/jim-ww/vii/git"
	"github.com/jim-ww/vii/highlight"
	"github.com/jim-ww/vii/highlight/chroma"
	"github.com/jim-ww/vii/highlight/treesitter"
	"github.com/jim-ww/vii/lang"
	"github.com/jim-ww/vii/lint"
	"github.com/jim-ww/vii/lsp"
	"github.com/jim-ww/vii/osclip"
	"github.com/jim-ww/vii/osfs"
	"github.com/jim-ww/vii/pairs"
	"github.com/jim-ww/vii/pick"
	"github.com/jim-ww/vii/session"
	"github.com/jim-ww/vii/surround"
	"github.com/jim-ww/vii/term"
	"github.com/jim-ww/vii/text"
)

func main() {
	if err := run(os.Args[1:]); err != nil {
		fmt.Fprintln(os.Stderr, "vii:", err)
		os.Exit(1)
	}
}

var python = os.Getenv("VII_PYTHON") == "1"

func run(args []string) error {
	fsys := osfs.FS{}
	b := editor.NewBuffer("", text.FromBytes(nil))
	if len(args) > 0 {
		var err error
		if b, err = editor.OpenBuffer(fsys, args[0]); err != nil {
			return err
		}
	}
	e := editor.New(b)
	e.FS = fsys
	for _, path := range args[1:] {
		if _, err := e.OpenFile(path); err != nil {
			return err
		}
	}
	if c := osclip.Detect(); c != nil {
		e.Registers.Clipboard = c
	}
	e.Gutter = []editor.GutterColumn{
		editor.Signs{Cells: 1, Sources: []string{git.Source}},
		editor.Signs{Cells: 2, Sources: []string{"diagnostics"}},
		editor.LineNumbers{Relative: true, Style: editor.Style{Dim: true}, Current: editor.Style{Bold: true}},
	}
	e.AddDecorator("search", editor.SearchHighlight(editor.Style{Reverse: true, Dim: true}))
	e.AddDecorator("brackets", editor.MatchingBracket(editor.Style{Bold: true, Underline: editor.UnderlineSolid}))

	servers := lsp.New(lspConfig())
	fmtCfg := format.Defaults()
	fmtCfg.Formatters = formatters()
	if err := e.Use(
		lang.Bundle(),
		highlight.Bundle(highlight.Defaults(highlight.Chain(treesitter.New(), chroma.Engine{}))),
		servers,
		format.Bundle(fmtCfg),
		lint.Bundle(linters()...),
		git.Bundle(git.Defaults()),
		pick.Bundle(pick.Defaults()),
		session.Bundle(session.Defaults()),
		comment.Bundle("gc"),
		pairs.Bundle(),
		surround.Bundle(),
		templGenerate(),
	); err != nil {
		return err
	}
	e.StatusLine = statusLine(servers)
	defer e.Close()
	return term.Run(e)
}

// statusLine: mode, file, servers and diagnostic counts on the left;
// pending keys, selections and position on the right.
func statusLine(servers *lsp.LSP) editor.Bar {
	return func(c *editor.Context, w *editor.Window, width int) []editor.Span {
		spans := editor.DefaultStatusLine(c, w, width)
		if s := servers.Status(w.Buffer()); s != "" {
			spans = append(spans[:1:1], editor.Span{Text: " » " + s}, spans[1])
		}
		return spans
	}
}

func lspConfig() lsp.Config {
	cfg := lsp.Defaults()
	usesTailwind := func(root string) bool {
		return lsp.FileExists(root, "tailwind.config.js", "tailwind.config.ts", "tailwind.config.cjs", "tailwind.config.mjs") ||
			lsp.FileContains(root, "package.json", "tailwindcss")
	}
	cfg.Servers = []lsp.Server{
		{
			Name: "gopls", Command: []string{"gopls", "-remote=auto"}, Languages: []string{"go", "gomod"}, Roots: []string{"go.work", "go.mod", ".git"},
			FormatOnSave: true, OrganizeImports: true,
			Settings: map[string]any{"gopls": map[string]any{
				"gofumpt":     true,
				"staticcheck": true,
				"hints": map[string]any{
					"parameterNames": true, "assignVariableTypes": true, "compositeLiteralFields": true,
					"constantValues": true, "functionTypeParameters": true, "rangeVariableTypes": true,
				},
			}},
		},
		{Name: "templ", Command: []string{"templ", "lsp"}, Languages: []string{"templ"}, Roots: []string{"go.mod", ".git"}},
		{Name: "typescript", Command: []string{"typescript-language-server", "--stdio"}, Languages: []string{"typescript", "tsx", "javascript", "jsx"}, Roots: []string{"tsconfig.json", "package.json", ".git"}},
		{Name: "svelte", Command: []string{"svelteserver", "--stdio"}, Languages: []string{"svelte"}, Roots: []string{"package.json", ".git"}},
		{Name: "html", Command: []string{"vscode-html-language-server", "--stdio"}, Languages: []string{"html"}, Roots: []string{"package.json", ".git"}},
		{Name: "css", Command: []string{"vscode-css-language-server", "--stdio"}, Languages: []string{"css", "scss"}, Roots: []string{"package.json", ".git"}},
		{Name: "json", Command: []string{"vscode-json-language-server", "--stdio"}, Languages: []string{"json", "jsonc"}, Roots: []string{"package.json", ".git"}},
		{
			Name: "tailwind", Command: []string{"tailwindcss-language-server", "--stdio"},
			Languages: []string{"html", "css", "scss", "typescript", "tsx", "javascript", "jsx", "svelte", "templ"},
			Roots:     []string{"tailwind.config.js", "tailwind.config.ts", "package.json", ".git"},
			When:      usesTailwind,
			Settings:  map[string]any{"tailwindCSS": map[string]any{"includeLanguages": map[string]any{"templ": "html"}}},
		},
		{
			Name: "nil", Command: []string{"nil"}, Languages: []string{"nix"}, Roots: []string{"flake.nix", ".git"},
			Settings: map[string]any{"nil": map[string]any{"nix": map[string]any{"flake": map[string]any{"autoArchive": false}}}},
		},
		{Name: "sqls", Command: []string{"sqls"}, Languages: []string{"sql"}, Roots: []string{".git"}},
		{Name: "docker", Command: []string{"docker-langserver", "--stdio"}, Languages: []string{"dockerfile"}, Roots: []string{".git"}},
		{Name: "compose", Command: []string{"docker-compose-langserver", "--stdio"}, Languages: []string{"dockercompose"}, Roots: []string{".git"}},
	}
	if python {
		cfg.Servers = append(cfg.Servers, lsp.Server{
			Name: "basedpyright", Command: []string{"basedpyright-langserver", "--stdio"}, Languages: []string{"python"},
			Roots: []string{"pyproject.toml", "setup.py", "requirements.txt", ".git"},
		})
	}
	return cfg
}

// biome returns a biome command with the config directory from the given
// environment variable, if set (the Nix module provides configs for
// tailwind class sorting and full HTML/Svelte support).
func biome(configEnv string, args ...string) []string {
	cmd := append([]string{"biome"}, args...)
	if dir := os.Getenv(configEnv); dir != "" {
		cmd = append(cmd, "--config-path="+dir)
	}
	return cmd
}

// hasBiomeConfig reports whether the file's project has its own biome
// config, which then wins over the module's.
func hasBiomeConfig(path string) bool {
	for d := filepath.Dir(path); ; d = filepath.Dir(d) {
		for _, n := range []string{"biome.json", "biome.jsonc"} {
			if _, err := os.Stat(filepath.Join(d, n)); err == nil {
				return true
			}
		}
		if p := filepath.Dir(d); p == d {
			return false
		}
	}
}

func biomeFor(env string) func(string) []string {
	return func(path string) []string {
		if hasBiomeConfig(path) {
			return []string{"biome", "format", "--stdin-file-path=" + path}
		}
		return biome(env, "format", "--stdin-file-path="+path)
	}
}

func formatters() []format.Formatter {
	fs := []format.Formatter{
		{Name: "templ", Languages: []string{"templ"}, Command: func(path string) []string { return []string{"templ", "fmt", "-stdin-filepath", path} }},
		{Name: "biome", Languages: []string{"typescript", "tsx", "javascript", "jsx", "json", "jsonc", "css"}, Command: biomeFor("VII_BIOME_SORT")},
		{Name: "biome", Languages: []string{"html"}, Command: biomeFor("VII_BIOME_HTML")},
		{Name: "biome", Languages: []string{"svelte"}, Command: biomeFor("VII_BIOME_SVELTE")},
		{Name: "nixfmt", Languages: []string{"nix"}, Command: func(string) []string { return []string{"nixfmt"} }},
		{Name: "stylua", Languages: []string{"lua"}, Command: func(path string) []string { return []string{"stylua", "--stdin-filepath", path, "-"} }},
	}
	if python {
		fs = append(fs, format.Formatter{Name: "ruff", Languages: []string{"python"}, Command: func(path string) []string {
			return []string{"ruff", "format", "--stdin-filename", path, "-"}
		}})
	}
	return fs
}

func linters() []lint.Linter {
	ls := []lint.Linter{
		{
			Name: "golangci-lint", Languages: []string{"go"}, OnOpen: true, OnSave: true,
			Command: func(string) []string {
				return []string{"golangci-lint", "run", "--output.json.path=stdout", "--output.text.path=", "--show-stats=false", "."}
			},
			Parse: lint.ParseGolangci,
		},
		{
			Name: "biome", Languages: []string{"typescript", "tsx", "javascript", "jsx", "json", "jsonc", "css"}, Stdin: true, OnOpen: true, OnChange: true,
			Command: func(path string) []string {
				if hasBiomeConfig(path) {
					return []string{"biome", "lint", "--reporter=github", "--stdin-file-path=" + path}
				}
				return biome("VII_BIOME_SORT", "lint", "--reporter=github", "--stdin-file-path="+path)
			},
			Parse: lint.ParseGitHub,
		},
	}
	if python {
		ls = append(ls, lint.Linter{
			Name: "ruff", Languages: []string{"python"}, Stdin: true, OnOpen: true, OnChange: true,
			Command: func(path string) []string {
				return []string{"ruff", "check", "--output-format=concise", "--stdin-filename", path, "-"}
			},
			Parse: lint.ParseLines,
		})
	}
	return ls
}

// templGenerate runs templ generate for a saved .templ file, so the
// generated Go code (and gopls) stay current.
func templGenerate() editor.Package {
	return editor.PackageFunc("templ-generate", func(e *editor.Editor) error {
		e.Subscribe(func(c *editor.Context, ev editor.Event) {
			saved, ok := ev.(editor.BufferSaved)
			if !ok || saved.Buffer.Language() == nil || saved.Buffer.Language().Name != "templ" {
				return
			}
			path, _ := filepath.Abs(saved.Buffer.Path)
			editor.Go(c, editor.TaskOptions{Name: "templ generate", Source: "templ-generate", Key: "templ-generate"},
				func(ctx context.Context, _ text.Text) (string, error) {
					out, err := exec.CommandContext(ctx, "templ", "generate", "-f", path).CombinedOutput()
					if err != nil {
						return "", fmt.Errorf("%s", strings.TrimSpace(string(out)))
					}
					return "", nil
				},
				func(c *editor.Context, _ string, err error) {
					if err != nil {
						first, _, _ := strings.Cut(err.Error(), "\n")
						c.Message("templ generate: %s", first)
					}
				})
		})
		return nil
	})
}
