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
	make = { 'off', 4 },
	makefile = { 'off', 8 },
	python = { 'on', 4 },
	rust = { 'on', 4 },
}

vis.events.subscribe(vis.events.WIN_OPEN, function(win)
	local prev = vis.win
	vis.win = win
	vis:command('set numbers on')
	vis:command('set relativenumbers on')
	vis:command('set cursorline on')
	vis:command('set showtabs on')
	local ind = indent[win.syntax or '']
	win.options.tabwidth = ind and ind[2] or 2
	win.options.expandtab = (not ind) or (ind[1] == 'on')
	vis.win = prev
end)
