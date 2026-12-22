local c = require('colors')
local pick = require('pick')

local M = {}

local points = {}
local style

local function sh(s)
	return "'" .. s:gsub("'", "'\\''") .. "'"
end

local function line_of(file, pos)
	local _, n = file:content(0, pos):gsub('\n', '')
	return n + 1
end

local function line_start(win)
	local pos = win.selection.pos - (win.selection.col - 1)
	local indent = (win.file.lines[win.selection.line] or ''):match('^%s*')
	return pos + #indent
end

local function list(file)
	local out = {}
	for _, bp in ipairs(points[file.path] or {}) do
		local pos = file:mark_get(bp.mark)
		if pos then
			out[#out + 1] = { line = line_of(file, pos), pos = pos, cond = bp.cond, bp = bp }
		end
	end
	return out
end

local function toggle(cond)
	local win = vis.win
	local file = win.file
	if not file.path or not file.path:match('%.go$') then
		return vis:info('breakpoints only in go files')
	end
	local line = win.selection.line
	points[file.path] = points[file.path] or {}
	for i, b in ipairs(list(file)) do
		if b.line == line then
			if cond then
				b.bp.cond = cond
				return vis:info('breakpoint condition: ' .. cond)
			end
			table.remove(points[file.path], i)
			return vis:info('breakpoint removed')
		end
	end
	table.insert(points[file.path], { mark = file:mark_set(line_start(win)), cond = cond })
	vis:info('breakpoint at line ' .. line .. (cond and (' if ' .. cond) or ''))
end

local function enclosing_test(win)
	for n = win.selection.line, 1, -1 do
		local name = (win.file.lines[n] or ''):match('^func%s+(Test[%w_]*)%s*%(')
		if name then
			return name
		end
	end
end

function M.start()
	local win = vis.win
	local file = win.file
	if not file.path or not file.path:match('%.go$') then
		return vis:info('not a go file')
	end
	if file.modified then
		vis:command('w')
	end
	local _, script = vis:pipe('', 'mktemp')
	script = script:gsub('\n$', '')
	local f = io.open(script, 'w')
	local id = 0
	for path, _ in pairs(points) do
		for w in vis:windows() do
			if w.file.path == path then
				for _, b in ipairs(list(w.file)) do
					id = id + 1
					f:write('break ' .. path .. ':' .. b.line .. '\n')
					if b.cond then
						f:write('condition ' .. id .. ' ' .. b.cond .. '\n')
					end
				end
				break
			end
		end
	end
	f:write('continue\n')
	f:close()
	local dir = file.path:match('^(.*)/')
	local cmd
	if file.path:match('_test%.go$') then
		local test = enclosing_test(win)
		cmd = 'dlv test --init ' .. sh(script) .. ' ' .. sh(dir)
		if test then
			cmd = cmd .. ' -- -test.run ' .. sh('^' .. test .. '$')
		end
	else
		cmd = 'dlv debug --init ' .. sh(script) .. ' ' .. sh(dir)
	end
	pick.shell('(' .. cmd .. '; rm -f ' .. sh(script) .. ')')
end

vis.events.subscribe(vis.events.WIN_HIGHLIGHT, function(win)
	local bps = win.file.path and points[win.file.path]
	if not bps or #bps == 0 then
		return
	end
	style = style or vis.ui:style_push('back:' .. c.base0E .. ',fore:' .. c.base00 .. ',bold')
	local vp = win.viewport.bytes
	for _, b in ipairs(list(win.file)) do
		if b.pos >= vp.start and b.pos <= vp.finish then
			win:style(style, b.pos, b.pos)
		end
	end
end)

local function run_tests(all)
	local win = vis.win
	local path = win.file.path
	if not path or not path:match('%.go$') then
		return vis:info('not a go file')
	end
	if win.file.modified then
		vis:command('w')
	end
	local cmd
	if all then
		cmd = 'go test ./...'
	else
		local test = path:match('_test%.go$') and enclosing_test(win)
		cmd = 'cd ' .. sh(path:match('^(.*)/')) .. ' && go test -v' .. (test and (' -run ' .. sh('^' .. test .. '$')) or '') .. ' .'
	end
	pick.shell('printf "\\033[H\\033[2J"; (' .. cmd .. '); s=$?; printf "\\n\\033[2m[exit %s] press enter\\033[0m" "$s"; read -r _')
end

vis:command_register('break-if', function(argv)
	toggle(table.concat(argv, ' '))
end, 'set breakpoint with condition')

local N = vis.modes.NORMAL
vis:map(N, ' b', function()
	toggle()
end, 'toggle breakpoint')
vis:map(N, ' B', ':break-if ', 'conditional breakpoint')
vis:map(N, '<F5>', M.start, 'debug with delve')
vis:map(N, ' gt', function()
	run_tests(false)
end, 'go test: current test or package')
vis:map(N, ' gT', function()
	run_tests(true)
end, 'go test: whole module')

return M
