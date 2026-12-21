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

vis.events.subscribe(vis.events.WIN_HIGHLIGHT, function(win)
	if M.enabled and vis.mode ~= vis.modes.INSERT then
		M.refresh(win)
	end
end)

vis:map(vis.modes.NORMAL, ' ih', function()
	M.enabled = not M.enabled
	requested = {}
	if M.enabled then
		M.refresh()
	end
	vis:info('inlay hints ' .. (M.enabled and 'on' or 'off'))
end, 'toggle inlay hints')

return M
