{ ttt-src, ttt-vim }:
{
  pkgs,
  lib,
  config,
  ...
}:
let
  c = config.lib.stylix.colors.withHashtag;

  tttPkg = ttt-src.packages.${pkgs.stdenv.hostPlatform.system}.default.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [
      ./tabbar-multiple.patch
      ./explorer-toggle-hidden.patch
      ./explorer-file-ops.patch
      ./editor-focus-fallback.patch
      ./single-panel-borderless.patch
      ./clipboard-async.patch
    ];
  });

  keyToken =
    name:
    {
      leader = " ";
      Tab = "tab";
      "S-Tab" = "backtab";
      "C-h" = "backspace";
    }
    .${name} or (
      if lib.hasPrefix "C-" name then
        "ctrl-${lib.toLower (lib.removePrefix "C-" name)}"
      else
        throw "ttt: unknown key <${name}>"
    );

  keyTokens =
    keys:
    lib.concatMap (
      part:
      if builtins.isList part then [ (keyToken (builtins.head part)) ] else lib.stringToCharacters part
    ) (builtins.split "<([^>]+)>" keys);

  map' = keys: cmds: desc: {
    keys = keyTokens keys;
    cmds = lib.toList cmds;
    disp = builtins.replaceStrings [ "<leader>" ] [ "<space>" ] keys;
    inherit desc;
  };

  mappings = [
    (map' "<leader>?" "@help" "this help")
    (map' "<leader>sf" "file.quickOpen" "find file")
    (map' "<leader>sg" "sidebar.search" "grep in project")
    (map' "<leader>sr" "sidebar.searchReplace" "search & replace in project")
    (map' "<leader>ss" "command.palette" "command palette (type ? for help)")
    (map' "<leader>sk" "view.keybindings" "all ttt keybindings")
    (map' "<leader>sd" "panel.diagnostics" "diagnostics")
    (map' "<leader>sh" "help.welcome" "welcome page")
    (map' "<leader>/" "search.find" "find in file")
    (map' "<leader>q" "panel.diagnostics" "diagnostics")
    (map' "<leader>f" "editor.formatExternal" "format file")
    (map' "<leader>e" "sidebar.explorer" "file explorer")
    (map' "<leader>gg" "sidebar.changes" "git changes")
    (map' "<leader>o" "sidebar.outline" "outline")
    (map' "<leader>b" "sidebar.toggle" "toggle sidebar")
    (map' "<leader>t" "terminal.toggle" "toggle terminal")
    (map' "<C-Space>" "terminal.toggle" "toggle terminal (ctrl+`)")
    (map' "<leader>x" "tab.close" "close tab")
    (map' "<leader>u" "tab.reopenClosed" "reopen closed tab")
    (map' "<Tab>" "tab.next" "next tab")
    (map' "<S-Tab>" "tab.prev" "previous tab")
    (map' "\\" "sidebar.explorer" "file explorer")
    (map' "<C-h>" "focus.editorLeft" "focus left pane / file tree")
    (map' "<C-j>" "focus.editorDown" "focus pane below / bottom panel")
    (map' "<C-k>" "focus.editorUp" "focus pane above")
    (map' "<C-l>" "focus.editorRight" "focus right pane")
    (map' "grr" "editor.findReferences" "references")
    (map' "gri" "editor.goToImplementation" "implementation")
    (map' "grd" "editor.goToDefinition" "definition")
    (map' "grt" "editor.goToTypeDefinition" "type definition")
    (map' "grn" "editor.rename" "rename")
    (map' "gra" "editor.codeActions" "code actions")
    (map' "gO" "sidebar.outline" "outline")
    (map' "K" "editor.hover" "hover")
  ];

  hints = [
    [
      "<C-l>"
      "anywhere outside code: back to code"
    ]
    [
      "sidebar"
      "j/k move, l/Enter open, h collapse, H hidden, a new (name/ = dir), r rename, d delete, R reload"
    ]
    [
      "gt / gT"
      "next / previous tab"
    ]
    [
      ":"
      "s/pat/rep/gci  w  q  wq  e file  noh  reg  marks"
    ]
    [
      "<C-t>"
      "toggle terminal (also inside terminal)"
    ]
  ];

  keymapLayer = ''
    ;(function()
    	local maps = ${lib.generators.toLua { } mappings}
    	local seqs, prefixes, help = {}, {}, {}
    	for _, m in ipairs(maps) do
    		seqs[table.concat(m.keys, "\1")] = m.cmds
    		for i = 1, #m.keys - 1 do
    			prefixes[table.concat(m.keys, "\1", 1, i)] = true
    		end
    		help[#help + 1] = { key = m.disp, value = m.desc }
    	end
    	for _, h in ipairs(${lib.generators.toLua { } hints}) do
    		help[#help + 1] = { key = h[1], value = h[2] }
    	end
    	local nav = { [" "] = true, tab = true, backtab = true, backspace = true }
    	local buf = {}
    	events.on("key.press", function(ev)
    		if not state.enabled then
    			return false
    		end
    		local tok = token_of(ev)
    		if (ev.rune == " " or ev.rune == "`") and ev.mod and ev.mod:find("ctrl", 1, true) then
    			tok = "ctrl-space"
    		end
    		local text = line_count() > 0
    		if #buf == 0 then
    			if not text then
    				if not (nav[tok] or tok:match("^ctrl%-")) then
    					return false
    				end
    			elseif state.mode ~= "normal" or has_pending() or state.macro.playing > 0 then
    				return dispatch(tok)
    			end
    		end
    		if #buf > 0 and ESCAPE_TOKENS[tok] then
    			buf = {}
    			return true
    		end
    		buf[#buf + 1] = tok
    		local key = table.concat(buf, "\1")
    		local cmds = seqs[key]
    		if cmds then
    			buf = {}
    			for _, c in ipairs(cmds) do
    				if c == "@help" then
    					ttt.show_info("Keys", help)
    					break
    				end
    				if ttt.exec_command(c) then
    					break
    				end
    			end
    			return true
    		end
    		if prefixes[key] then
    			return true
    		end
    		local pending = buf
    		buf = {}
    		if not text then
    			return false
    		end
    		for i = 1, #pending - 1 do
    			dispatch(pending[i])
    		end
    		return dispatch(tok)
    	end)
    end)()
  '';

  tttVim = pkgs.stdenvNoCC.mkDerivation {
    pname = "ttt-vim";
    version = "0-unstable-${builtins.substring 0 8 ttt-vim.lastModifiedDate}";
    src = ttt-vim;
    patches = [
      ./vim-open-indent.patch
      ./vim-yank-highlight.patch
    ];
    postPatch = ''
      substituteInPlace init.lua --replace-fail 'events.on("key.press", on_key)' ${lib.escapeShellArg keymapLayer}
    '';
    installPhase = ''
      install -Dm644 -t $out init.lua plugin.ttt.json
    '';
  };

  tools = with pkgs; [
    ripgrep
    gopls
    delve
    nil
    templ
    sqls
    typescript-language-server
    vscode-langservers-extracted
    svelte-language-server
    gofumpt
    nixfmt
    stylua
    biome
    ruff
  ];

  ttt =
    pkgs.runCommand "ttt-wrapped"
      {
        nativeBuildInputs = [ pkgs.makeWrapper ];
        meta.mainProgram = "ttt";
      }
      ''
        makeWrapper ${lib.getExe tttPkg} $out/bin/ttt \
          --add-flags "--plugin ${tttVim}/init.lua" \
          --suffix PATH : ${lib.makeBinPath tools}
      '';

  markdownFences = [
    "go"
    "shell"
    "json"
    "yaml"
    "unknown"
  ];

  markdownGrammar =
    pkgs.runCommand "ttt-markdown-grammar.json"
      {
        nativeBuildInputs = [ pkgs.jq ];
        fences = builtins.toJSON markdownFences;
        filter = ''
          def fence: ltrimstr("fenced_code_block_");
          .repository.fenced_code_block.patterns |= map(select(.include | ltrimstr("#") | fence | IN($fences[])))
          | .repository |= with_entries(select((.key | startswith("fenced_code_block_") | not) or (.key | fence | IN($fences[]))))
          | walk(if type == "object" and .include == "text.html.derivative" then del(.include) else . end)
        '';
      }
      ''
        gzip -dc ${tttPkg.goModules}/github.com/eugenioenko/textmate-go/grammars/data/markdown.json.gz \
          | jq --argjson fences "$fences" "$filter" > $out
      '';

  goGrammar = f: {
    path = "${pkgs.vscode-extensions.golang.go}/share/vscode/extensions/golang.Go/syntaxes/${f}.tmGrammar.json";
    language = f;
    fileTypes = [ f ];
  };

  stdio = cmd: [
    cmd
    "--stdio"
  ];

  biomeFmt = "biome format --stdin-file-path {file}";

  settings = {
    theme = "stylix";
    vim.clipboard = true;
    explorer = {
      showHidden = false;
      useTrash = false;
    };
    appearance.icons = "nerd-font";
    sidebar.tabStyle = "icon";
    autocomplete.debounce = 0;
    editor = {
      autoClosing = {
        brackets = true;
        quotes = true;
      };
      indentGuides = true;
      focusOnOpen = true;
      menuBar = false;
      tabBarStyle = "multiple";
      formatOnSave = true;
      trimTrailingWhitespace = true;
      insertFinalNewline = true;
      cursorStyle = "block";
      grammars = [
        {
          path = "${markdownGrammar}";
          fileTypes = [
            "md"
            "markdown"
          ];
        }
        (goGrammar "go.mod")
        (goGrammar "go.sum")
      ];
    };
    lsp = {
      codeActionsOnSave = [ "source.organizeImports" ];
      servers = {
        go = {
          command = [ "gopls" ];
          languages.".go" = "go";
          rootMarkers = [
            "go.work"
            "go.mod"
            ".git"
          ];
        };
        nix = {
          command = [ "nil" ];
          languages.".nix" = "nix";
        };
        templ = {
          command = [
            "templ"
            "lsp"
          ];
          languages.".templ" = "templ";
        };
        sql = {
          command = [ "sqls" ];
          languages.".sql" = "sql";
        };
        typescript = {
          command = stdio "typescript-language-server";
          languages = {
            ".ts" = "typescript";
            ".tsx" = "typescriptreact";
            ".js" = "javascript";
            ".jsx" = "javascriptreact";
          };
        };
        json = {
          command = stdio "vscode-json-language-server";
          languages.".json" = "json";
        };
        html = {
          command = stdio "vscode-html-language-server";
          languages.".html" = "html";
        };
        css = {
          command = stdio "vscode-css-language-server";
          languages.".css" = "css";
        };
        svelte = {
          command = stdio "svelteserver";
          languages.".svelte" = "svelte";
        };
      };
    };
    formatters = {
      go = "gofumpt";
      nix = "nixfmt";
      lua = "stylua -";
      templ = "templ fmt";
      py = "ruff format -";
      js = biomeFmt;
      jsx = biomeFmt;
      ts = biomeFmt;
      tsx = biomeFmt;
      css = biomeFmt;
      json = biomeFmt;
    };
  };

  keybindings = {
    "debug.stepIn" = "f1";
    "debug.stepOver" = "f2";
    "debug.stepOut" = "f3";
    "editor.rename" = "";
    "editor.focus" = "ctrl+l";
    "terminal.toggle" = [
      "ctrl+t"
      "ctrl+`"
    ];
    "editor.goToImplementation" = "shift+f12";
    "editor.formatDocument" = "";
    "editor.formatExternal" = "";
    "editor.formatSelection" = "";
    "editor.organizeImports" = "";
    "editor.fixAll" = "";
    "editor.findReferences" = "";
    "editor.goToTypeDefinition" = "";
  };

  fg = v: { fg = v; };
  bg = v: { bg = v; };

  theme = {
    default = {
      fg = c.base05;
      bg = c.base00;
    };
    success = fg c.base0B;
    danger = fg c.base08;
    warning = fg c.base0A;
    border = fg c.base03;
    borderActive = fg c.base0D;
    statusBar = {
      fg = c.base04;
      bg = c.base01;
    };
    tabs = {
      active = {
        fg = c.base05;
        bg = c.base00;
        bold = true;
      };
      inactive = {
        fg = c.base03;
        bg = c.base01;
      };
    };
    sidebar = {
      header = {
        fg = c.base0D;
        bold = true;
      };
      item = { };
      selected = {
        fg = c.base05;
        bg = c.base02;
      };
    };
    dialog = {
      input = { };
      item = { };
      selected = {
        fg = c.base05;
        bg = c.base02;
      };
      muted = fg c.base03;
    };
    editor = {
      lineNumber = fg c.base03;
      activeLine = bg c.base01;
      selection = bg c.base02;
      searchMatch = {
        fg = c.base00;
        bg = c.base0A;
      };
      searchActive = {
        fg = c.base00;
        bg = c.base09;
      };
    };
    menu = {
      item = { };
      active = {
        fg = c.base05;
        bg = c.base02;
        bold = true;
      };
    };
    diff = {
      added = bg c.base01;
      deleted = bg c.base01;
      modified = bg c.base01;
    };
    scrollbar = {
      fg = c.base03;
      bg = c.base01;
    };
    syntax = {
      comment = fg c.base03;
      string = fg c.base0B;
      keyword = fg c.base0E;
      number = fg c.base09;
      operator = fg c.base0C;
      function = fg c.base0D;
      type = fg c.base0A;
      builtin = fg c.base0C;
      variable = fg c.base05;
      punctuation = fg c.base05;
      tag = fg c.base08;
      attribute = fg c.base0A;
      regexp = fg c.base0C;
      heading = {
        fg = c.base0D;
        bold = true;
      };
      bold = {
        fg = c.base05;
        bold = true;
      };
      italic = {
        fg = c.base05;
        italic = true;
      };
      quote = fg c.base03;
      inserted = fg c.base0B;
      deleted = fg c.base08;
      invalid = fg c.base08;
      control = fg c.base0E;
      storage = fg c.base0E;
      constant = fg c.base09;
      escape = fg c.base0C;
      parameter = fg c.base08;
      property = fg c.base0C;
      self = fg c.base08;
      namespace = fg c.base0A;
      decorator = fg c.base0F;
      link = fg c.base0D;
      code = fg c.base0B;
      interpolation = fg c.base0F;
      selector = fg c.base0E;
      readonlyVariable = fg c.base09;
    };
    terminal = {
      black = c.base00;
      red = c.base08;
      green = c.base0B;
      yellow = c.base0A;
      blue = c.base0D;
      magenta = c.base0E;
      cyan = c.base0C;
      white = c.base05;
      brightBlack = c.base03;
      brightRed = c.base08;
      brightGreen = c.base0B;
      brightYellow = c.base0A;
      brightBlue = c.base0D;
      brightMagenta = c.base0E;
      brightCyan = c.base0C;
      brightWhite = c.base07;
    };
  };
  settingsFile = pkgs.writeText "ttt-settings.json" (builtins.toJSON settings);
in
{
  home.packages = [ ttt ];

  xdg.configFile = {
    "ttt/keybindings.json".text = builtins.toJSON keybindings;
    "ttt/themes/stylix.json".text = builtins.toJSON theme;
  };

  home.activation.tttSettings = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    f=${config.xdg.configHome}/ttt/settings.json
    favs=$(${lib.getExe pkgs.jq} -c '.welcome.favorites // []' "$f" 2>/dev/null || echo '[]')
    tmp=$(mktemp)
    ${lib.getExe pkgs.jq} --argjson favs "$favs" '.welcome.favorites = $favs' ${settingsFile} > "$tmp"
    run mkdir -p "$(dirname "$f")"
    run rm -f "$f"
    run install -m644 "$tmp" "$f"
    rm -f "$tmp"
  '';
}
