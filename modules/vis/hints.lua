local lsp = require('lsp')

local M = { enabled = false }

local cache = {}
local requested = {}

local function label(h)
	if type(h.label) == 'string' then
		return h.label
	end
	local parts = {}
	for _, p in ipairs(h.label or {}) do
		parts[#parts + 1] = p.value
	end
	return table.concat(parts)
end

function M.refresh(win)
	win = win or vis.win
	local path = win and win.file.path
	if not M.enabled or not path then
		return
	end
	local vp = win.viewport
	local key = vp.lines.start .. ':' .. vp.lines.finish .. ':' .. win.file.size
	if requested[path] == key then
		return
	end
	requested[path] = key
	lsp.request(win, 'inlayHint', {
		range = {
			start = { line = vp.lines.start - 1, character = 0 },
			['end'] = { line = vp.lines.finish, character = 0 },
		},
	}, function(result)
		local lines = {}
		for _, h in ipairs(result or {}) do
			local n = h.position.line + 1
			lines[n] = lines[n] or {}
			table.insert(lines[n], h)
		end
		for _, list in pairs(lines) do
			table.sort(list, function(a, b)
				return a.position.character < b.position.character
			end)
		end
		cache[path] = lines
		vis:redraw()
	end)
end

function M.line(win)
	local lines = M.enabled and win.file.path and cache[win.file.path]
	local list = lines and lines[win.selection.line]
	if not list then
		return nil
	end
	local out = {}
	for i, h in ipairs(list) do
		out[i] = label(h):gsub('^%s+', ''):gsub('%s+$', '')
	end
	return table.concat(out, ' · ')
end

local modes = {
	[vis.modes.NORMAL] = '',
	[vis.modes.OPERATOR_PENDING] = '',
	[vis.modes.VISUAL] = 'VISUAL',
	[vis.modes.VISUAL_LINE] = 'VISUAL-LINE',
	[vis.modes.INSERT] = 'INSERT',
	[vis.modes.REPLACE] = 'REPLACE',
}

vis.events.subscribe(vis.events.WIN_STATUS, function(win)
	local hint = M.line(win)
	if not hint then
		return
	end
	local file, sel = win.file, win.selection
	local left = {}
	local mode = modes[vis.mode]
	if mode and mode ~= '' and vis.win == win then
		left[#left + 1] = mode
	end
	left[#left + 1] = (file.name or '[No Name]') .. (file.modified and ' [+]' or '')
	local pct = file.size == 0 and '0' or math.ceil((sel.pos or 0) / file.size * 100)
	local right = pct .. '% « ' .. sel.line .. ', ' .. sel.col
	local room = win.width - #table.concat(left, ' » ') - #right - 12
	if #hint > room then
		hint = hint:sub(1, math.max(room, 0)) .. '…'
	end
	win:status(' ' .. table.concat(left, ' » ') .. ' ', ' ' .. hint .. '  ' .. right .. ' ')
end)

vis.events.subscribe(vis.events.WIN_HIGHLIGHT, function(win)
	if M.enabled and vis.mode ~= vis.modes.INSERT then
		M.refresh(win)
	end
end)

vis:map(vis.modes.NORMAL, ' th', function()
	M.enabled = not M.enabled
	requested = {}
	if M.enabled then
		M.refresh()
	end
	vis:info('inlay hints ' .. (M.enabled and 'on' or 'off'))
end, 'toggle inlay hints')

return M
