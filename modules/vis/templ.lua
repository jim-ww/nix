local lspc = require('plugins/vis-lspc')

local jobs, latest, seq = {}, {}, 0

local function sh(s)
	return "'" .. s:gsub("'", "'\\''") .. "'"
end

local function notify_gopls(path)
	local uri = lspc.path_to_uri(path)
	for _, ls in pairs(lspc.running) do
		if ls.name == 'gopls' and ls.initialized then
			ls:send_notification('workspace/didChangeWatchedFiles', { changes = { { uri = uri, type = 2 } } })
		end
	end
end

vis.events.subscribe(vis.events.FILE_SAVE_POST, function(_, path)
	if not path or not path:match('%.templ$') then
		return
	end
	local prev = latest[path] and jobs[latest[path]]
	if prev then
		prev.fd:close()
	end
	seq = seq + 1
	local name = 'templ-generate:' .. seq
	local dir = path:match('^(.*)/') or '.'
	local fd = vis:communicate(name, 'cd ' .. sh(dir) .. ' && templ generate -f ' .. sh(path) .. ' 2>&1')
	if fd then
		jobs[name] = { fd = fd, out = {}, path = path }
		latest[path] = name
	end
end)

vis.events.subscribe(vis.events.PROCESS_RESPONSE, function(name, event, code, msg)
	local job = jobs[name]
	if not job then
		return
	end
	if event == 'STDOUT' or event == 'STDERR' then
		job.out[#job.out + 1] = msg
		return
	end
	if event ~= 'EXIT' and event ~= 'SIGNAL' then
		return
	end
	jobs[name] = nil
	if latest[job.path] ~= name then
		return
	end
	latest[job.path] = nil
	if event == 'SIGNAL' then
		return
	end
	if code ~= 0 then
		local out = table.concat(job.out)
		local first = out:match('[^\n]*[Ee]rror[^\n]*') or out:match('[^\n]+') or ('exit ' .. tostring(code))
		return vis:info('templ generate: ' .. first)
	end
	notify_gopls((job.path:gsub('%.templ$', '_templ.go')))
end)
