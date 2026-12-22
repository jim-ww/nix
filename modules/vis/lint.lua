local diag = require('diag')

local M = {}

local function sh(s)
	return "'" .. s:gsub("'", "'\\''") .. "'"
end

local function golangci(path)
	local dir = path:match('^(.*)/')
	return {
		key = 'go:' .. dir,
		cmd = 'cd ' .. sh(dir) .. ' && golangci-lint run --output.text.path=stdout --output.text.print-issued-lines=false'
			.. ' --output.text.colors=false --show-stats=false --issues-exit-code=0 --path-mode=abs . 2>/dev/null',
		owns = function(p)
			return p:match('^(.*)/') == dir and p:match('%.go$')
		end,
		parse = function(line)
			local file, l, col, msg, src = line:match('^(/[^:]+%.go):(%d+):(%d+): (.*) %(([%w_-]+)%)$')
			if file and src ~= 'typecheck' then
				return file, { line = tonumber(l), col = tonumber(col), severity = 2, message = msg, source = src }
			end
		end,
	}
end

local tmp_seq = 0

local function biome(path, file)
	local target = path
	if file then
		tmp_seq = tmp_seq + 1
		local dir, ext = path:match('^(.*)/'), path:match('%.([^./]+)$')
		target = dir .. '/.vis-lint-' .. tmp_seq .. '.' .. ext
		local f = io.open(target, 'w')
		if not f then
			return nil
		end
		f:write(file:content(0, file.size))
		f:close()
	end
	return {
		key = 'biome:' .. path,
		cmd = 'biome lint --reporter=github ' .. sh(target) .. ' 2>/dev/null'
			.. (file and ('; rm -f ' .. sh(target)) or ''),
		owns = function(p)
			return p == path
		end,
		parse = function(line)
			local kind, rule, file, l, el, col, ec, msg =
				line:match('^::(%w+) title=([^,]+),file=(.-),line=(%d+),endLine=(%d+),col=(%d+),endColumn=(%d+)::(.*)$')
			if file then
				return (file == target and path or file), {
					line = tonumber(l),
					col = tonumber(col),
					end_line = tonumber(el),
					end_col = tonumber(ec),
					severity = kind == 'error' and 1 or 2,
					message = msg,
					source = rule:gsub('^lint/', ''),
				}
			end
		end,
	}
end

M.by_ext = {
	go = golangci,
	js = biome,
	jsx = biome,
	ts = biome,
	tsx = biome,
	css = biome,
	json = biome,
	html = biome,
}

local running, latest, seq = {}, {}, 0

function M.run(file, live)
	local path = file.path
	local linter = path and M.by_ext[path:match('%.([^./]+)$') or '']
	if not linter or (live and linter ~= biome) then
		return
	end
	local job = linter(path, live and file or nil)
	if not job then
		return
	end
	local prev = latest[job.key] and running[latest[job.key]]
	if prev then
		prev.fd:close()
	end
	seq = seq + 1
	local name = 'lint:' .. seq
	job.out = {}
	job.fd = vis:communicate(name, job.cmd)
	running[name] = job
	latest[job.key] = name
end

vis.events.subscribe(vis.events.PROCESS_RESPONSE, function(name, event, _, msg)
	local job = running[name]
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
	running[name] = nil
	if event == 'SIGNAL' or latest[job.key] ~= name then
		return
	end
	for p in pairs(diag.lint) do
		if job.owns(p) then
			diag.lint[p] = nil
		end
	end
	for line in (table.concat(job.out) .. '\n'):gmatch('([^\n]*)\n') do
		local file, d = job.parse(line)
		if file then
			diag.lint[file] = diag.lint[file] or {}
			table.insert(diag.lint[file], d)
		end
	end
	vis:redraw()
end)

local gen, timer, timer_gen, timer_name, sizes, synced = 0, nil, 0, nil, {}, {}

local function flush()
	local win = vis.win
	local file = win and win.file
	if not file or not file.path then
		return
	end
	local path = file.path
	local text = file:content(0, file.size)
	if synced[path] == text then
		return
	end
	synced[path] = text
	for _, ls in ipairs(require('lsp').servers(win)) do
		if ls:is_file_opened(file) then
			ls:send_did_change(file)
			ls:request_diagnostics(win)
		end
	end
	M.run(file, true)
	vis.events.emit('buffer-changed', file)
end

local function arm()
	timer_gen = gen
	seq = seq + 1
	timer_name = 'lint-timer:' .. seq
	timer = vis:communicate(timer_name, 'sleep 0.3')
end

local function changed()
	gen = gen + 1
	if not timer then
		arm()
	end
end

vis.events.subscribe(vis.events.PROCESS_RESPONSE, function(name, event)
	if name ~= timer_name or (event ~= 'EXIT' and event ~= 'SIGNAL') then
		return
	end
	timer = nil
	if timer_gen ~= gen then
		arm()
	else
		flush()
	end
end)

vis.events.subscribe(vis.events.INPUT, function()
	local win = vis.win
	local path = win.file.path
	if vis.mode == vis.modes.INSERT or vis.mode == vis.modes.REPLACE then
		local list = path and diag.lint[path]
		if list then
			local line = win.selection.line
			for i = #list, 1, -1 do
				if list[i].line == line then
					table.remove(list, i)
				end
			end
		end
	end
	changed()
end)

vis.events.subscribe(vis.events.WIN_HIGHLIGHT, function(win)
	local file = win.file
	if file.path and sizes[file.path] ~= file.size then
		local first = sizes[file.path] == nil
		sizes[file.path] = file.size
		if not first then
			changed()
		end
	end
end)

vis.events.subscribe(vis.events.WIN_OPEN, function(win)
	M.run(win.file)
end)

vis.events.subscribe(vis.events.FILE_SAVE_POST, function(file)
	M.run(file)
end)

return M
