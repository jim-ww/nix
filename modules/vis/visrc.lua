require('vis')

local M = vis.modes
local pick = require('pick')
require('lsp')
require('diag')
require('lint')
require('fmt')
require('vis-pairs')
require('vis-surround')
require('vis-commentary')
require('git')
require('complete')
require('hints')
require('ux')
require('status')
require('delve')
require('md')
require('session')
require('templ')
if vis:module_exist('python') then
	require('python')
end

local ft = vis.ftdetect
ft.filetypes.markdown = { name = { '%.md%.age$' } }
ft.extensions.svelte = 'svelte'
ft.extensions.tmpl = 'html'
ft.extensions.gohtml = 'html'
ft.extensions.templ = 'templ'
for _, name in ipairs({ 'docker-compose.yml', 'docker-compose.yaml', 'compose.yml', 'compose.yaml' }) do
	ft.filenames[name] = 'dockercompose'
end

vis.events.subscribe(vis.events.INIT, function()
	vis:command('set theme stylix')
	vis:command('set autoindent on')
	vis:command('set ignorecase on')
	vis:command('set escdelay 25')

	local clip = {
		y = 'vis-operator-yank',
		d = 'vis-operator-delete',
		p = 'vis-put-after',
		P = 'vis-put-before',
	}
	for _, mode in ipairs({ M.NORMAL, M.VISUAL, M.VISUAL_LINE }) do
		for k, action in pairs(clip) do
			vis:map(mode, k, '"+<' .. action .. '>')
		end
	end
	vis:map(M.NORMAL, 'x', '"+<vis-delete-char-next>')

	vis:map(M.NORMAL, '<C-j>', '<C-w>j', 'next window')
	vis:map(M.NORMAL, '<C-k>', '<C-w>k', 'previous window')
	vis:map(M.NORMAL, ' ?', ':help<Enter>', 'help')

	vis:map(M.NORMAL, ' sf', pick.files, 'find file')
	vis:map(M.NORMAL, ' sg', pick.grep, 'grep in project')
	vis:map(M.NORMAL, ' sw', pick.grep_word, 'grep word under cursor')
	vis:map(M.NORMAL, ' /', pick.lines, 'find line in file')
	vis:map(M.NORMAL, '  ', pick.windows, 'switch window')
	vis:map(M.NORMAL, '\\', pick.explorer, 'file explorer')
	vis:map(M.NORMAL, ' t', function() pick.shell() end, 'shell')
	vis:map(M.NORMAL, ' ac', function() pick.shell('bwrap-cwd claude') end, 'claude')
end)

local indent = {
	go = { 'off', 4 },
	templ = { 'off', 4 },
	make = { 'off', 4 },
	makefile = { 'off', 8 },
	lua = { 'off', 4 },
	javascript = { 'off', 2 },
	typescript = { 'off', 2 },
	json = { 'off', 2 },
	css = { 'off', 2 },
	html = { 'off', 2 },
	svelte = { 'off', 2 },
	python = { 'on', 4 },
	rust = { 'on', 4 },
}

local function detect_indent(lines)
	local tabs, spaces, width = 0, 0, nil
	for i = 1, math.min(#lines, 300) do
		local l = lines[i]
		if l:byte(1) == 9 then
			tabs = tabs + 1
		else
			local sp = l:match('^( +)[^ *]')
			if sp and #sp >= 2 then
				spaces = spaces + 1
				if not width or #sp < width then
					width = #sp
				end
			end
		end
	end
	if tabs > spaces then
		return 'off'
	elseif spaces > tabs and width and width <= 8 then
		return 'on', width
	end
end

vis.events.subscribe(vis.events.WIN_OPEN, function(win)
	local prev = vis.win
	vis.win = win
	vis:command('set numbers on')
	vis:command('set relativenumbers on')
	vis:command('set cursorline on')
	vis:command('set showtabs on')
	vis.win = prev
	local ind = indent[win.syntax or ''] or { 'on', 2 }
	local expand, width = detect_indent(win.file.lines)
	win.options.expandtab = (expand or ind[1]) == 'on'
	win.options.tabwidth = (expand == 'on' and width) or ind[2]
end)
