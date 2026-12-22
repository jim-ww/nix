local c = require('colors')
local lspc = require('plugins/vis-lspc')
local menu = require('menu')

local M = {}

M.lint = {}
M.virtual = true

local names = { 'E', 'W', 'I', 'H' }
local colors = { c.base08, c.base0A, c.base0C, c.base0C }
local styles, vt_styles

local function word_end(line, col)
	local _, e = line:find('^[%w_]+', col)
	return (e or col) + 1
end

function M.list(win)
	local path = win.file.path
	local out = {}
	local open = path and lspc.open_files[path]
	for _, list in pairs(open and open.diagnostics or {}) do
		for _, d in ipairs(list) do
			local s, e = d.range.start, d.range['end']
			out[#out + 1] = {
				line = s.line + 1,
				col = s.character + 1,
				end_line = e.line + 1,
				end_col = e.character + 1,
				severity = type(d.severity) == 'number' and math.min(math.max(math.floor(d.severity), 1), 4) or 1,
				message = tostring(d.message),
				source = type(d.source) == 'string' and d.source or nil,
				lsp = d,
			}
		end
	end
	for _, d in ipairs(path and M.lint[path] or {}) do
		out[#out + 1] = d
	end
	table.sort(out, function(a, b)
		return a.line < b.line or (a.line == b.line and a.col < b.col)
	end)
	return out
end

local function format(d)
	return names[d.severity] .. ' ' .. d.message:gsub('\n.*', '') .. (d.source and (' (' .. d.source .. ')') or '')
end

function M.at_line(win, line)
	local out = {}
	for _, d in ipairs(M.list(win)) do
		if line >= d.line and line <= (d.end_line or d.line) then
			out[#out + 1] = d
		end
	end
	return out
end

function M.show_line()
	local win = vis.win
	local ds = M.at_line(win, win.selection.line)
	if #ds == 0 then
		return vis:info('no diagnostics')
	end
	local msgs = {}
	for i, d in ipairs(ds) do
		msgs[i] = format(d)
	end
	if #ds == 1 and not ds[1].message:find('\n') and #msgs[1] < win.width - 4 then
		vis:info(msgs[1])
	else
		local full = {}
		for i, d in ipairs(ds) do
			full[i] = names[d.severity] .. ' ' .. d.message .. (d.source and (' (' .. d.source .. ')') or '')
		end
		menu.view(table.concat(full, '\n'))
	end
end

local function jump(dir)
	return function()
		local win = vis.win
		local line, col = win.selection.line, win.selection.col
		local list = M.list(win)
		local target
		for i = dir > 0 and 1 or #list, dir > 0 and #list or 1, dir do
			local d = list[i]
			local after = d.line > line or (d.line == line and d.col > col)
			local before = d.line < line or (d.line == line and d.col < col)
			if (dir > 0 and after) or (dir < 0 and before) then
				target = d
				break
			end
		end
		target = target or list[dir > 0 and 1 or #list]
		if target then
			win.selection:to(target.line, target.col)
			vis:info(format(target))
		end
	end
end

function M.pick()
	local win = vis.win
	local items = {}
	for i, d in ipairs(M.list(win)) do
		local color = ({ '31', '33', '36', '36' })[d.severity]
		items[i] = {
			text = '\27[' .. color .. 'm' .. names[d.severity] .. '\27[0m ' .. d.line .. ':' .. d.col .. ' ' .. format(d):sub(3),
			doc = d.message:find('\n') and d.message or nil,
			d = d,
		}
	end
	if #items == 0 then
		return vis:info('no diagnostics')
	end
	local choice = menu.select(items, { width = 100 })
	if choice then
		win.selection:to(choice.d.line, choice.d.col)
	end
end

local function display_width(text, tw)
	local w = 0
	for ch in text:gmatch('[^\128-\191][\128-\191]*') do
		w = ch == '\t' and (w - w % tw + tw) or w + 1
	end
	return w
end

local function truncate(text, room)
	local n, i = 0, 1
	for ch, nxt in text:gmatch('([^\128-\191][\128-\191]*)()') do
		n = n + 1
		if n == room then
			return text:sub(1, i - 1) .. '…'
		end
		i = nxt
	end
	return text
end

local function virtual_text(win, list)
	local vp = win.viewport
	local first, last = vp.lines.start, vp.lines.finish
	local best = {}
	for _, d in ipairs(list) do
		if d.line >= first and d.line <= last then
			local b = best[d.line]
			if not b then
				best[d.line] = { d = d, n = 1 }
			else
				b.n = b.n + 1
				if d.severity < b.d.severity then
					b.d = d
				end
			end
		end
	end
	if not next(best) then
		return
	end
	if not vt_styles then
		vt_styles = {}
		for i, col in ipairs(colors) do
			vt_styles[i] = vis.ui:style_push('italics,fore:' .. col)
		end
	end
	local typing = vis.win == win and (vis.mode == vis.modes.INSERT or vis.mode == vis.modes.REPLACE)
	local cur = win.selection.line
	local tw = win.options.tabwidth or 8
	local vw = vp.width or win.width
	for line, b in pairs(best) do
		if not (typing and line == cur) then
			local col = display_width(win.file.lines[line] or '', tw) + 2
			local room = vw - col
			if room > 8 then
				local msg = '■ ' .. b.d.message:gsub('%s*\n.*', '') .. (b.n > 1 and (' (+' .. (b.n - 1) .. ')') or '')
				win:line_draw(line, col, truncate(msg, room), vt_styles[b.d.severity])
			end
		end
	end
end

vis.events.subscribe(vis.events.WIN_HIGHLIGHT, function(win)
	local list = win.file.path and M.list(win)
	if not list or #list == 0 then
		return
	end
	if not styles then
		styles = {}
		for i, col in ipairs(colors) do
			styles[i] = vis.ui:style_push('underlined,fore:' .. col)
		end
	end
	local vp = win.viewport
	local pos, p = {}, vp.bytes.start
	for n = vp.lines.start, vp.lines.finish do
		pos[n] = p
		p = p + #(win.file.lines[n] or '') + 1
	end
	for _, d in ipairs(list) do
		local el = d.end_line or d.line
		if pos[d.line] or pos[el] then
			local line = win.file.lines[d.line] or ''
			local ec = d.end_col
			if not ec or (el == d.line and ec <= d.col) then
				el, ec = d.line, word_end(line, d.col)
			end
			local start = (pos[d.line] or vp.bytes.start) + d.col - 1
			local finish = (pos[el] or vp.bytes.finish) + ec - 2
			if finish < start then
				finish = start
			end
			win:style(styles[d.severity] or styles[1], start, finish)
		end
	end
	if M.virtual and win.line_draw then
		virtual_text(win, list)
	end
end)

lspc.highlight_diagnostics = false

local N = vis.modes.NORMAL
vis:map(N, ']d', jump(1), 'next diagnostic')
vis:map(N, '[d', jump(-1), 'previous diagnostic')
vis:map(N, ' q', M.show_line, 'line diagnostics')
vis:map(N, ' sd', M.pick, 'list diagnostics')
vis:map(N, ' id', function()
	M.virtual = not M.virtual
	vis:info('inline diagnostics ' .. (M.virtual and 'on' or 'off'))
	vis:redraw()
end, 'toggle inline diagnostics')

return M
