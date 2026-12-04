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

local function biome(path)
	return {
		key = 'biome:' .. path,
		cmd = 'biome lint --reporter=github ' .. sh(path) .. ' 2>/dev/null',
		owns = function(p)
			return p == path
		end,
		parse = function(line)
			local kind, rule, file, l, el, col, ec, msg =
				line:match('^::(%w+) title=([^,]+),file=(.-),line=(%d+),endLine=(%d+),col=(%d+),endColumn=(%d+)::(.*)$')
			if file then
				return file, {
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

function M.run(file)
	local path = file.path
	local linter = path and M.by_ext[path:match('%.([^./]+)$') or '']
	if not linter then
		return
	end
	local job = linter(path)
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

vis.events.subscribe(vis.events.WIN_OPEN, function(win)
	M.run(win.file)
end)

vis.events.subscribe(vis.events.FILE_SAVE_POST, function(file)
	M.run(file)
end)

return M
