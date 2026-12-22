local menu = require('menu')
local pick = require('pick')

local M = {}

local MAX = 500
local state_dir = (os.getenv('XDG_STATE_HOME') or ((os.getenv('HOME') or '/tmp') .. '/.local/state')) .. '/vis'
local state_file = state_dir .. '/positions'

local function read_state()
	local list, seen = {}, {}
	local f = io.open(state_file, 'r')
	if not f then
		return list
	end
	for l in f:lines() do
		local path, line, col = l:match('^(.-)\t(%d+)\t(%d+)$')
		if path and not seen[path] then
			seen[path] = true
			list[#list + 1] = { path = path, line = tonumber(line), col = tonumber(col) }
		end
	end
	f:close()
	return list
end

local recent = read_state()
local touched = {}

local function remember(win)
	local path = win and win.file and win.file.path
	if not path then
		return
	end
	for i, e in ipairs(recent) do
		if e.path == path then
			table.remove(recent, i)
			break
		end
	end
	local entry = { path = path, line = win.selection.line, col = win.selection.col }
	table.insert(recent, 1, entry)
	touched[path] = entry
end

local function save()
	if not next(touched) then
		return
	end
	local merged, seen = {}, {}
	local function add(e)
		if not seen[e.path] and #merged < MAX then
			seen[e.path] = true
			merged[#merged + 1] = e
		end
	end
	for _, e in ipairs(recent) do
		if touched[e.path] then
			add(e)
		end
	end
	for _, e in ipairs(read_state()) do
		add(e)
	end
	os.execute("mkdir -p '" .. state_dir:gsub("'", "'\\''") .. "'")
	local tmp = state_file .. '.' .. tostring(os.time()) .. '.tmp'
	local f = io.open(tmp, 'w')
	if not f then
		return
	end
	for _, e in ipairs(merged) do
		f:write(e.path, '\t', e.line, '\t', e.col, '\n')
	end
	f:close()
	os.rename(tmp, state_file)
end

vis.events.subscribe(vis.events.WIN_OPEN, function(win)
	local path = win.file.path
	if not path or win.selection.pos ~= 0 then
		return
	end
	for _, e in ipairs(recent) do
		if e.path == path then
			local n = #win.file.lines
			if e.line <= n then
				win.selection:to(e.line, e.col)
			end
			break
		end
	end
end)

vis.events.subscribe('pick-leave', remember)
vis.events.subscribe(vis.events.WIN_CLOSE, remember)
vis.events.subscribe(vis.events.QUIT, function()
	for win in vis:windows() do
		remember(win)
	end
	save()
end)

function M.recent()
	local root = pick.root()
	local current = vis.win and vis.win.file.path
	local items = {}
	for _, e in ipairs(recent) do
		if e.path ~= current then
			local f = io.open(e.path, 'r')
			if f then
				f:close()
				local inside = e.path:sub(1, #root + 1) == root .. '/'
				local name = inside and e.path:sub(#root + 2) or e.path
				items[#items + 1] = { text = name, path = e.path, inside = inside }
			end
		end
		if #items >= 200 then
			break
		end
	end
	table.sort(items, function(a, b)
		return a.inside and not b.inside
	end)
	if #items == 0 then
		return vis:info('no recent files')
	end
	local choice = menu.select(items, {
		height = 20,
		preview = 'head -n 200 -- {1} 2>/dev/null',
		extra = { '--scheme=path' },
		cwd = root,
	})
	if choice then
		pick.open(choice.path)
	end
end

-- reload files changed on disk

local MAX_COMPARE = 2 * 1024 * 1024
local known = {}
local last_check = 0

local function read_disk(path)
	local f = io.open(path, 'rb')
	if not f then
		return nil
	end
	local size = f:seek('end')
	local data
	if size and size <= MAX_COMPARE then
		f:seek('set')
		data = f:read('a')
	end
	f:close()
	return { size = size, data = data }
end

local function disk_changed(path)
	local now = read_disk(path)
	if not now then
		return false
	end
	local was = known[path]
	if not was then
		known[path] = now
		return false
	end
	return now.size ~= was.size or now.data ~= was.data, now
end

local function prune()
	local open = {}
	for win in vis:windows() do
		if win.file.path then
			open[win.file.path] = true
		end
	end
	for path in pairs(known) do
		if not open[path] then
			known[path] = nil
		end
	end
end

function M.check()
	last_check = os.time()
	prune()
	local prev = vis.win
	for win in vis:windows() do
		local file = win.file
		local changed, now = false, nil
		if file.path then
			changed, now = disk_changed(file.path)
		end
		if changed then
			known[file.path] = now
			if file.modified then
				vis:info((file.name or file.path) .. ' changed on disk, buffer has unsaved changes')
			else
				local line, col = win.selection.line, win.selection.col
				vis.win = win
				vis:command('e!')
				local n = math.max(#win.file.lines, 1)
				win.selection:to(math.min(line, n), col)
				vis.events.emit(vis.events.WIN_OPEN, win)
			end
		end
	end
	if prev and vis.win ~= prev then
		vis.win = prev
	end
end

vis.events.subscribe(vis.events.WIN_OPEN, function(win)
	if win.file.path then
		known[win.file.path] = read_disk(win.file.path)
	end
end)

vis.events.subscribe(vis.events.FILE_SAVE_POST, function(_, path)
	if path then
		known[path] = read_disk(path)
	end
end)

local pending

vis.events.subscribe(vis.events.WIN_HIGHLIGHT, function()
	if pending or os.time() - last_check < 2 then
		return
	end
	last_check = os.time()
	for win in vis:windows() do
		if win.file.path and disk_changed(win.file.path) then
			pending = vis:communicate('session-reload', 'true')
			return
		end
	end
end)

vis.events.subscribe(vis.events.PROCESS_RESPONSE, function(name, event)
	if name == 'session-reload' and (event == 'EXIT' or event == 'SIGNAL') then
		pending = nil
		M.check()
	end
end)

vis.events.subscribe('pick-shell', M.check)

vis:map(vis.modes.NORMAL, ' sr', M.recent, 'recent files')

return M
