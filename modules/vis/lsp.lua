local c = require('colors')
local lspc = require('plugins/vis-lspc')
local M = vis.modes

lspc.menu_cmd = 'fzf'
lspc.message_level = 2
lspc.autoconfirm_edits = true
lspc.highlight_diagnostics = 'range'
lspc.diagnostic_styles = {
	error = 'underlined,fore:' .. c.base08,
	warning = 'underlined,fore:' .. c.base0A,
	information = 'underlined,fore:' .. c.base0C,
	hint = 'underlined,fore:' .. c.base0C,
}
lspc.universal_root_globs = { '.git' }
lspc.fallback_dirname_as_root = true

local ts = { name = 'typescript', cmd = 'typescript-language-server --stdio', roots = { 'package.json', 'tsconfig.json' } }

lspc.ls_map = {
	go = {
		name = 'gopls',
		cmd = 'gopls -remote=auto',
		roots = { 'go.work', 'go.mod' },
		settings = { gopls = { gofumpt = true } },
	},
	nix = { name = 'nil', cmd = 'nil', settings = { ['nil'] = { nix = { flake = { autoArchive = false } } } } },
	sql = { name = 'sqls', cmd = 'sqls' },
	javascript = ts,
	typescript = ts,
	html = { name = 'html', cmd = 'vscode-html-language-server --stdio' },
	css = { name = 'css', cmd = 'vscode-css-language-server --stdio' },
	json = { name = 'json', cmd = 'vscode-json-language-server --stdio' },
}

for _, key in ipairs({ 'gr', 'gi', ' D', ' e', ' n', ' N', ' o', '<F2>', '<F3>', '<C-K>' }) do
	vis:unmap(M.NORMAL, key)
end

local function cmd(c)
	return function()
		vis:command(c)
	end
end

vis:map(M.NORMAL, 'grr', cmd('lspc-references'), 'references')
vis:map(M.NORMAL, 'gri', cmd('lspc-implementation'), 'implementation')
vis:map(M.NORMAL, 'grd', cmd('lspc-definition'), 'definition')
vis:map(M.NORMAL, 'grD', cmd('lspc-declaration'), 'declaration')
vis:map(M.NORMAL, 'grt', cmd('lspc-typeDefinition'), 'type definition')
vis:map(M.NORMAL, 'grn', ':lspc-rename ', 'rename')
vis:map(M.NORMAL, 'gO', cmd('lspc-navigate-symbols'), 'document symbols')
vis:map(M.NORMAL, ']d', cmd('lspc-next-diagnostic'), 'next diagnostic')
vis:map(M.NORMAL, '[d', cmd('lspc-prev-diagnostic'), 'previous diagnostic')
vis:map(M.NORMAL, ' q', cmd('lspc-show-diagnostics'), 'line diagnostics')
