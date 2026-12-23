// vii set up as an IDE. The Nix module puts every tool on PATH and passes
// the biome configs and the Python switch through the environment.
package main

import (
	"os"

	"github.com/jim-ww/vii/app"
	"github.com/jim-ww/vii/comment"
	"github.com/jim-ww/vii/editor"
	"github.com/jim-ww/vii/git"
	"github.com/jim-ww/vii/highlight"
	"github.com/jim-ww/vii/highlight/chroma"
	"github.com/jim-ww/vii/highlight/treesitter"
	"github.com/jim-ww/vii/lang"
	"github.com/jim-ww/vii/lang/biome"
	"github.com/jim-ww/vii/lang/docker"
	"github.com/jim-ww/vii/lang/golang"
	"github.com/jim-ww/vii/lang/lua"
	"github.com/jim-ww/vii/lang/nix"
	"github.com/jim-ww/vii/lang/python"
	"github.com/jim-ww/vii/lang/sql"
	"github.com/jim-ww/vii/lang/svelte"
	"github.com/jim-ww/vii/lang/tailwind"
	"github.com/jim-ww/vii/lang/templ"
	"github.com/jim-ww/vii/lang/typescript"
	"github.com/jim-ww/vii/lang/web"
	"github.com/jim-ww/vii/pairs"
	"github.com/jim-ww/vii/pick"
	"github.com/jim-ww/vii/session"
	"github.com/jim-ww/vii/surround"
	"github.com/jim-ww/vii/x/lspstatus"
	"github.com/jim-ww/vii/x/trailing"
	"github.com/jim-ww/vii/x/yankflash"
)

func main() {
	// Biome configs used when a project has none: tailwind class
	// sorting, HTML formatting, full Svelte support.
	sort := biome.Options{Command: "biome", ConfigDir: os.Getenv("VII_BIOME_SORT")}
	html := biome.Options{Command: "biome", ConfigDir: os.Getenv("VII_BIOME_HTML")}
	svelteCfg := biome.Options{Command: "biome", ConfigDir: os.Getenv("VII_BIOME_SVELTE")}

	pkgs := []editor.Package{
		ui(),
		lang.Bundle(),
		highlight.Bundle(treesitter.New(), chroma.Engine{}),
		golang.Bundle(),
		templ.Bundle(),
		typescript.With(sort).Bundle(),
		svelte.With(svelteCfg).Bundle(),
		web.With(sort, html).Bundle(),
		tailwind.Bundle(),
		nix.Bundle(),
		lua.Bundle(),
		sql.Bundle(),
		docker.Bundle(),
		git.Bundle(),
		pick.Bundle(),
		session.Bundle(),
		comment.Bundle(),
		pairs.Bundle(),
		surround.Bundle(),
		yankflash.Bundle(),
		trailing.Bundle(),
		lspstatus.Bundle(),
	}
	if os.Getenv("VII_PYTHON") == "1" {
		pkgs = append(pkgs, python.Bundle())
	}
	app.Run(pkgs...)
}

// ui: git and diagnostic signs, relative numbers, search and bracket
// highlights.
func ui() editor.Package {
	return editor.PackageFunc("ui", func(e *editor.Editor) error {
		e.Gutter = []editor.GutterColumn{
			editor.Signs{Cells: 1, Sources: []string{git.Source}},
			editor.Signs{Cells: 2, Sources: []string{"diagnostics"}},
			editor.LineNumbers{Relative: true, Style: editor.Style{Dim: true}, Current: editor.Style{Bold: true}},
		}
		e.AddDecorator("search", editor.SearchHighlight(editor.Style{Reverse: true, Dim: true}))
		e.AddDecorator("brackets", editor.MatchingBracket(editor.Style{Bold: true, Underline: editor.UnderlineSolid}))
		return nil
	})
}
