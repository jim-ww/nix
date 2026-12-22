local lspc = require('plugins/vis-lspc')
local diag = require('diag')
local lsp = require('lsp')
local hints = require('hints')
local menu = require('menu')

local M = {}

local mode_names = {
	[vis.modes.OPERATOR_PENDING] = 'OP',
	[vis.modes.VISUAL] = 'VISUAL',
	[vis.modes.VISUAL_LINE] = 'VISUAL-LINE',
	[vis.modes.INSERT] = 'INSERT',
	[vis.modes.REPLACE] = 'REPLACE',
}

local function server_names(win)
	local names = {}
	local path = win.file.path
	local open = path and lspc.open_files[path]
	for ls in pairs(open and open.language_servers or {}) do
		names[#names + 1] = ls.name .. (ls.initialized and '' or '…')
	end
	table.sort(names)
	return table.concat(names, '+')
end

vis.events.subscribe(vis.events.WIN_STATUS, function(win)
	local file, sel = win.file, win.selection
	local left = {}
	if vis.win == win then
		local mode = mode_names[vis.mode]
		if mode then
			left[#left + 1] = mode
		end
	end
	left[#left + 1] = (file.name or '[No Name]') .. (file.modified and ' [+]' or '')

	local servers = server_names(win)
	if servers ~= '' then
		left[#left + 1] = '[' .. servers .. ']'
	end

	if file.path then
		local e, w = 0, 0
		for _, d in ipairs(diag.list(win)) do
			if d.severity == 1 then
				e = e + 1
			elseif d.severity == 2 then
				w = w + 1
			end
		end
		if e > 0 or w > 0 then
			local parts = {}
			if e > 0 then
				parts[#parts + 1] = 'E:' .. e
			end
			if w > 0 then
				parts[#parts + 1] = 'W:' .. w
			end
			left[#left + 1] = table.concat(parts, ' ')
		end
	end

	local pct = file.size == 0 and '0' or math.ceil(sel.pos / file.size * 100)
	local right_base = pct .. '% « ' .. sel.line .. ', ' .. sel.col
	local hint = hints.line(win) or ''
	local room = win.width - #table.concat(left, ' » ') - #right_base - 12
	if #hint > room then
		hint = hint:sub(1, math.max(room - 1, 0)):gsub('[\192-\255][\128-\191]*$', '') .. '…'
	end
	if hint == '' then
		room = 0
	end
	local left_text = ' ' .. table.concat(left, ' » ') .. ' '
	local right_text = (hint ~= '' and (' ' .. hint .. '  ') or '') .. ' ' .. right_base .. ' '
	win:status(left_text, right_text)
end)

vis:map(vis.modes.NORMAL, ' li', function()
	local win = vis.win
	local lines = {
		'syntax: ' .. tostring(win.syntax),
		'path: ' .. tostring(win.file.path),
		'LSP map entry: ' .. tostring(win.syntax and lspc.ls_map[win.syntax] and lspc.ls_map[win.syntax].name or 'none'),
		'attached initialized servers: ' .. tostring(#lsp.servers(win)),
	}
	for name, ls in pairs(lspc.running) do
		lines[#lines + 1] = string.format(
			'server %s: initialized=%s, open_here=%s, root=%s',
			name,
			tostring(ls.initialized),
			tostring(win.file and ls:is_file_opened(win.file) or false),
			tostring(ls.rootUri or 'none')
		)
	end
	menu.view(table.concat(lines, '\n'))
end, 'language server status')

return M
