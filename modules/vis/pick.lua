local menu = require('menu')

local M = {}

local function sh(s)
	return "'" .. s:gsub("'", "'\\''") .. "'"
end

local function dir()
	local path = vis.win and vis.win.file.path
	return path and path:match('^(.*)/') or '.'
end

local function join(root, rel)
	return (root:sub(-1) == '/' and root or root .. '/') .. rel
end

function M.root()
	local _, out = vis:pipe('', 'cd ' .. sh(dir()) .. ' && git rev-parse --show-toplevel 2>/dev/null || pwd')
	return (out or '.'):gsub('\n$', '')
end

local function find_win(path)
	for w in vis:windows() do
		if w.file.path == path then
			return w
		end
	end
	return nil
end

local jumps = {}

local function push_jump(win)
	if win and win.file.path then
		local top = jumps[#jumps]
		local line = win.selection.line
		if not (top and top.path == win.file.path and top.line == line) then
			jumps[#jumps + 1] = { path = win.file.path, line = line, col = win.selection.col }
			if #jumps > 100 then
				table.remove(jumps, 1)
			end
		end
	end
end

local function go(path, line, col)
	local existing = path and find_win(path)
	if existing then
		vis.win = existing
	elseif path and (not vis.win or vis.win.file.path ~= path) then
		if vis.win and vis.win.file.path then
			vis.events.emit('pick-leave', vis.win)
		end
		vis:command(((vis.win and vis.win.file.modified) and 'open ' or 'e ') .. sh(path))
	end
	if line and vis.win then
		local n = math.max(#vis.win.file.lines, 1)
		vis.win.selection:to(math.min(math.max(tonumber(line) or 1, 1), n), math.max(tonumber(col) or 1, 1))
	end
end

function M.open(path, line, col)
	local win = vis.win
	local moving = (path and (not win or win.file.path ~= path)) or (line and win and tonumber(line) ~= win.selection.line)
	if moving then
		push_jump(win)
	end
	go(path, line, col)
end

function M.back()
	local pos = table.remove(jumps)
	if not pos then
		return vis:info('jump history is empty')
	end
	go(pos.path, pos.line, pos.col)
end

local function run(cmd, input)
	local status, out = vis:pipe(input or '', cmd, true)
	vis:redraw()
	if status ~= 0 or not out or out == '' then
		return nil
	end
	return (out:gsub('\n$', ''))
end

function M.files()
	local root = M.root()
	local _, out = vis:pipe('', 'cd ' .. sh(root) .. ' && rg --files --hidden -g "!.git"')
	if not out or out == '' then
		return vis:info('no files found')
	end
	local items = {}
	for line in out:gmatch('([^\n]+)\n?') do
		items[#items + 1] = { text = line, rel = line }
	end
	local choice = menu.select(items, {
		height = 20,
		preview = 'head -n 200 -- {1} 2>/dev/null',
		extra = { '--scheme=path' },
		cwd = root,
	})
	if choice then
		M.open(join(root, choice.rel))
	end
end

local function grep(query, fixed)
	local root = M.root()
	local rg = 'rg --column --line-number --no-heading --color=always --smart-case --hidden -g "!.git"'
	local preview = 'f={1}; n={2}; s=$((n>12?n-12:1)); e=$((n+18)); [ -f "$f" ] && sed -n "${s},${e}p" "$f" 2>/dev/null'
	local style = table.concat({
		'--ansi --layout=reverse --border=rounded --info=inline-right --no-scrollbar',
		'--height=20 --margin=1,4,1,4 --delimiter : --nth 4.. --pointer=">" --gutter=" "',
		'--preview=' .. sh(preview) .. ' --preview-window=right,50%,border-left',
	}, ' ')
	local cmd
	if fixed then
		cmd = 'cd ' .. sh(root) .. ' && ' .. rg .. ' -wF -- ' .. sh(query) .. ' | fzf ' .. style
	else
		local bind = sh('start,change:reload:' .. rg .. ' -- {q} || true')
		cmd = 'cd ' .. sh(root) .. ' && fzf ' .. style .. ' --disabled --bind ' .. bind
	end
	local out = run(cmd)
	if out then
		local path, line, col = out:match('^(.-):(%d+):(%d+):')
		if path then
			M.open(join(root, path), line, col)
		end
	end
end

function M.grep()
	grep()
end

function M.grep_word()
	local win = vis.win
	local range = win.file:text_object_word(win.selection.pos)
	if range then
		grep(win.file:content(range), true)
	end
end

function M.lines()
	local file = vis.win.file
	local items = {}
	for i = 1, #file.lines do
		items[i] = { text = string.format('%4d  %s', i, file.lines[i]), line = i }
	end
	local choice = menu.select(items, { width = 110, height = 18 })
	if choice then
		vis.win.selection:to(choice.line, 1)
	end
end

function M.windows()
	local items = {}
	for w in vis:windows() do
		local name = w.file.name or '[No Name]'
		local n = w.selection.line
		local from, to = math.max(1, n - 12), math.min(#w.file.lines, n + 12)
		local preview = {}
		for i = from, to do
			preview[#preview + 1] = (i == n and '> ' or '  ') .. string.format('%4d %s', i, w.file.lines[i])
		end
		items[#items + 1] = {
			text = name .. (w.file.modified and ' [+]' or '') .. '  \27[2m' .. (w.file.path or '') .. '\27[0m',
			doc = table.concat(preview, '\n'),
			win = w,
		}
	end
	local choice = menu.select(items, { height = 14 })
	if choice and choice.win then
		vis.win = choice.win
		choice.win:draw()
	end
end

function M.explorer()
	local path = vis.win and vis.win.file.path or M.root()
	local out = run('lf -selection-path=/dev/stdout ' .. sh(path) .. ' </dev/tty 2>/dev/tty')
	if out and out ~= '' then
		M.open(out:match('^[^\n]*'))
	end
end

function M.shell(cmd)
	run('cd ' .. sh(M.root()) .. ' && { ' .. (cmd or '"${SHELL:-sh}"') .. '; } </dev/tty >/dev/tty 2>&1')
	vis.events.emit('pick-shell')
end

return M
