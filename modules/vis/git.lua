local c = require('colors')
local pick = require('pick')
local menu = require('menu')

local M = {}

local hunks = {}
local styles

local function sh(s)
	return "'" .. s:gsub("'", "'\\''") .. "'"
end

local function split(path)
	return path:match('^(.*)/([^/]*)$')
end

local function git(path, args)
	local dir, name = split(path)
	local status, out = vis:pipe('', 'cd ' .. sh(dir) .. ' && git --no-pager ' .. args .. ' -- ' .. sh(name) .. ' 2>/dev/null')
	return status == 0 and out or nil
end

local function parse(out)
	local list, h = {}, nil
	for line in out:gmatch('([^\n]*)\n') do
		local oc, ns, nc = line:match('^@@ %-%d+,?(%d*) %+(%d+),?(%d*) @@')
		if ns then
			oc, ns, nc = tonumber(oc) or 1, tonumber(ns), tonumber(nc) or 1
			local start = math.max(ns, 1)
			h = {
				at = ns,
				count = nc,
				start = start,
				finish = start + math.max(nc, 1) - 1,
				kind = oc == 0 and 'add' or nc == 0 and 'delete' or 'change',
				old = {},
				text = { line },
			}
			list[#list + 1] = h
		elseif h then
			h.text[#h.text + 1] = line
			if line:sub(1, 1) == '-' then
				h.old[#h.old + 1] = line:sub(2)
			end
		end
	end
	return list
end

local function refresh(file)
	local path = file.path
	if not path then
		return
	end
	local dir, name = split(path)
	local _, out = vis:pipe(
		file:content(0, file.size),
		'cd '
			.. sh(dir)
			.. ' && t=$(mktemp) && trap \'rm -f "$t"\' EXIT && git show HEAD:./'
			.. sh(name)
			.. ' > "$t" 2>/dev/null && diff -U0 "$t" -'
	)
	hunks[path] = parse(out or '')
end

local jobs, latest, seq = {}, {}, 0

local function refresh_async(file)
	local path = file.path
	if not path then
		return
	end
	local tmp = os.tmpname()
	local f = io.open(tmp, 'w')
	if not f then
		return
	end
	f:write(file:content(0, file.size))
	f:close()
	local prev = latest[path] and jobs[latest[path]]
	if prev then
		prev.fd:close()
	end
	local dir, name = split(path)
	seq = seq + 1
	local pname = 'git-diff:' .. seq
	local fd = vis:communicate(
		pname,
		'cd ' .. sh(dir) .. ' && h=$(mktemp) && trap \'rm -f "$h"\' EXIT && git show HEAD:./' .. sh(name)
			.. ' > "$h" 2>/dev/null && diff -U0 "$h" ' .. sh(tmp)
	)
	if not fd then
		os.remove(tmp)
		return
	end
	jobs[pname] = { fd = fd, out = {}, path = path, tmp = tmp }
	latest[path] = pname
end

vis.events.subscribe(vis.events.PROCESS_RESPONSE, function(name, event, _, msg)
	local job = jobs[name]
	if not job then
		return
	end
	if event == 'STDOUT' then
		job.out[#job.out + 1] = msg
		return
	end
	if event ~= 'EXIT' and event ~= 'SIGNAL' then
		return
	end
	jobs[name] = nil
	os.remove(job.tmp)
	if latest[job.path] ~= name then
		return
	end
	latest[job.path] = nil
	if event == 'EXIT' then
		hunks[job.path] = parse(table.concat(job.out))
		vis:redraw()
	end
end)

vis.events.subscribe('buffer-changed', refresh_async)

local function current(win)
	refresh(win.file)
	local line = win.selection.line
	for _, h in ipairs(hunks[win.file.path] or {}) do
		if line >= h.start and line <= h.finish then
			return h
		end
	end
end

local function jump(dir)
	return function()
		local win = vis.win
		refresh(win.file)
		local list = hunks[win.file.path] or {}
		local line = win.selection.line
		local target
		for i = dir > 0 and 1 or #list, dir > 0 and #list or 1, dir do
			local h = list[i]
			if (dir > 0 and h.start > line) or (dir < 0 and h.finish < line) then
				target = h
				break
			end
		end
		if target then
			win.selection:to(target.start, 1)
		end
	end
end

local function line_pos(file, line)
	local pos = 0
	for i = 1, line - 1 do
		pos = pos + #file.lines[i] + 1
	end
	return pos
end

local function reset()
	local win = vis.win
	local h = current(win)
	if not h then
		return
	end
	local file = win.file
	local old = #h.old > 0 and table.concat(h.old, '\n') .. '\n' or ''
	if h.count == 0 then
		file:insert(line_pos(file, h.at + 1), old)
	else
		local from = line_pos(file, h.at)
		file:delete(from, line_pos(file, h.at + h.count) - from)
		file:insert(from, old)
	end
	win.selection:to(h.start, 1)
	refresh(file)
end

local function preview()
	local h = current(vis.win)
	if h then
		local colored = {}
		for i, l in ipairs(h.text) do
			local c = ({ ['+'] = '32', ['-'] = '31', ['@'] = '36' })[l:sub(1, 1)]
			colored[i] = c and ('\27[' .. c .. 'm' .. l .. '\27[0m') or l
		end
		menu.view(table.concat(colored, '\n'))
	end
end

local function blame()
	local win = vis.win
	local n = win.selection.line
	local out = win.file.path and git(win.file.path, 'blame --porcelain -L ' .. n .. ',' .. n .. ' HEAD')
	if not out then
		return vis:info('not committed')
	end
	local author = out:match('\nauthor ([^\n]*)')
	local time = tonumber(out:match('\nauthor%-time (%d+)'))
	local summary = out:match('\nsummary ([^\n]*)')
	vis:info(string.format('%s %s, %s: %s', out:sub(1, 8), author, os.date('%Y-%m-%d', time), summary))
end

vis.events.subscribe(vis.events.WIN_HIGHLIGHT, function(win)
	local list = win.file.path and hunks[win.file.path]
	if not list or #list == 0 then
		return
	end
	styles = styles
		or {
			add = vis.ui:style_push('back:' .. c.base0B),
			change = vis.ui:style_push('back:' .. c.base0A),
			delete = vis.ui:style_push('back:' .. c.base08),
		}
	local vp = win.viewport
	local kinds, pos = {}, {}
	for _, h in ipairs(list) do
		for n = math.max(h.start, vp.lines.start), math.min(h.finish, vp.lines.finish) do
			kinds[n] = h.kind
		end
	end
	local p = vp.bytes.start
	for n = vp.lines.start, vp.lines.finish do
		pos[n] = p
		p = p + #(win.file.lines[n] or '') + 1
	end
	for n, kind in pairs(kinds) do
		win:style(styles[kind], pos[n], pos[n])
	end
end)

vis.events.subscribe(vis.events.WIN_OPEN, function(win)
	refresh(win.file)
end)

vis.events.subscribe(vis.events.FILE_SAVE_POST, function(file)
	refresh(file)
end)

local N = vis.modes.NORMAL
vis:map(N, ']c', jump(1), 'next git hunk')
vis:map(N, '[c', jump(-1), 'previous git hunk')
vis:map(N, ' hp', preview, 'preview git hunk')
vis:map(N, ' hr', reset, 'reset git hunk')
vis:map(N, ' hb', blame, 'blame line')
vis:map(N, ' hd', function()
	local path = vis.win.file.path
	if path then
		local dir, name = split(path)
		pick.shell('cd ' .. sh(dir) .. ' && git diff HEAD -- ' .. sh(name))
	end
end, 'diff file against HEAD')

return M
