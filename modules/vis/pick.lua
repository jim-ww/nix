local M = {}

local function sh(s)
	return "'" .. s:gsub("'", "'\\''") .. "'"
end

local function dir()
	local path = vis.win and vis.win.file.path
	return path and path:match('^(.*)/') or '.'
end

function M.root()
	local _, out = vis:pipe('', 'cd ' .. sh(dir()) .. ' && git rev-parse --show-toplevel 2>/dev/null || pwd')
	return (out or '.'):gsub('\n$', '')
end

function M.open(path, line, col)
	local win = vis.win
	if win and win.file.path ~= path then
		vis:command((win.file.modified and 'open ' or 'e ') .. sh(path))
	end
	if line then
		vis.win.selection:to(tonumber(line), tonumber(col) or 1)
	end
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
	local out = run('cd ' .. sh(root) .. ' && rg --files --hidden -g "!.git" | fzf --scheme=path')
	if out then
		M.open(root .. '/' .. out)
	end
end

local function grep(query, fixed)
	local root = M.root()
	local rg = 'rg --column --line-number --no-heading --color=always --smart-case --hidden -g "!.git"'
	local cmd
	if fixed then
		cmd = rg .. ' -wF -- ' .. sh(query) .. ' | fzf --ansi --delimiter : --nth 4..'
	else
		cmd = 'fzf --ansi --disabled --delimiter : --bind ' .. sh('start,change:reload:' .. rg .. ' -- {q} || true')
	end
	local out = run('cd ' .. sh(root) .. ' && ' .. cmd)
	if out then
		local path, line, col = out:match('^(.-):(%d+):(%d+):')
		if path then
			M.open(root .. '/' .. path, line, col)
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
	local out = run('nl -ba -w1 -s: | fzf --delimiter : --nth 2.. --no-sort', file:content(0, file.size))
	if out then
		vis.win.selection:to(tonumber(out:match('^(%d+):')), 1)
	end
end

function M.windows()
	local list, byname = {}, {}
	for win in vis:windows() do
		local name = win.file.name or '[No Name]'
		list[#list + 1] = name
		byname[name] = win
	end
	local out = run('fzf', table.concat(list, '\n'))
	if out and byname[out] then
		vis.win = byname[out]
	end
end

function M.explorer()
	local path = vis.win and vis.win.file.path or M.root()
	local out = run('lf -selection-path=/dev/stdout ' .. sh(path))
	if out then
		M.open(out:match('^[^\n]*'))
	end
end

function M.shell(cmd)
	run('cd ' .. sh(M.root()) .. ' && ' .. (cmd or '"${SHELL:-sh}"') .. ' </dev/tty >/dev/tty 2>&1')
end

return M
