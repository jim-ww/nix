local M = {}

local function sh(s)
	return "'" .. s:gsub("'", "'\\''") .. "'"
end

local function cursor_col(win)
	local line = win.file.lines[win.selection.line] or ''
	local tw = win.options.tabwidth or 8
	local col = 0
	for ch in line:sub(1, win.selection.col - 1):gmatch('[^\128-\191][\128-\191]*') do
		col = ch == '\t' and (col - col % tw + tw) or col + 1
	end
	local gutter = 0
	if win.options.numbers or win.options.relativenumbers then
		gutter = #tostring(win.viewport.lines.finish) + 1
	end
	return gutter + col
end

local function field(s)
	return (s:gsub('[\t\r]', ' '):gsub('\n', '\31'))
end

function M.select(items, opts)
	opts = opts or {}
	local win = vis.win
	local has_doc = false
	local lines = {}
	for i, item in ipairs(items) do
		local doc = item.doc or ''
		has_doc = has_doc or doc ~= ''
		lines[i] = field(item.text:gsub('\n', ' ')) .. '\t' .. i .. '\t' .. field(doc)
	end
	local has_preview = has_doc or opts.preview ~= nil
	local width = math.min(win.width, opts.width or (has_preview and 120 or 60))
	local left = math.max(0, math.min(cursor_col(win) - (opts.offset or 0), win.width - width))
	local right = math.max(0, win.width - left - width)
	local cmd = {
		'fzf --ansi --layout=reverse --border=rounded --info=inline-right --no-scrollbar',
		"--delimiter='\t' --with-nth=1 --nth=1 --accept-nth=2 --tiebreak=begin,index --prompt='' --pointer='>' --gutter=' '",
		'--height=' .. math.min(#items + 4, opts.height or 14),
		'--margin=0,' .. right .. ',0,' .. left,
		'--bind=tab:accept --exit-0',
		'--query=' .. sh(opts.query or ''),
	}
	if opts.select1 then
		cmd[#cmd + 1] = '--select-1'
	end
	if opts.preview then
		cmd[#cmd + 1] = '--preview=' .. sh(opts.preview) .. ' --preview-window=right,50%,wrap,border-left'
	elseif has_doc then
		cmd[#cmd + 1] = "--preview='printf %s {3} | tr \"\\037\" \"\\n\"' --preview-window=right,55%,wrap,border-left"
	end
	if opts.extra then
		for _, arg in ipairs(opts.extra) do
			cmd[#cmd + 1] = arg
		end
	end
	local prefix = opts.cwd and ('cd ' .. sh(opts.cwd) .. ' && ') or ''
	local status, out = vis:pipe(table.concat(lines, '\n'), prefix .. table.concat(cmd, ' '))
	vis:redraw()
	if status ~= 0 or not out then
		return nil
	end
	return items[tonumber(out:match('(%d+)'))]
end

local function markdown(text)
	local out, code = {}, false
	for raw in (text .. '\n'):gmatch('([^\n]*)\n') do
		local l = raw
		if l:match('^%s*```') then
			code = not code
		elseif code then
			out[#out + 1] = '\27[36m' .. l .. '\27[0m'
		elseif l:match('^%s*%-%-%-+%s*$') then
			out[#out + 1] = '\27[2m' .. string.rep('─', 40) .. '\27[0m'
		else
			l = l:gsub('%[([^%]]*)%]%(([^)]*)%)', function(label, url)
				return '\27[4m' .. (label ~= '' and label or url) .. '\27[24m'
			end)
			l = l:gsub('`([^`]+)`', '\27[36m%1\27[39m'):gsub('%*%*([^*]+)%*%*', '\27[1m%1\27[22m')
			l = l:gsub('%*([^*%s][^*]*)%*', '\27[3m%1\27[23m'):gsub('\\([%p])', '%1')
			out[#out + 1] = l:match('^%s*$') and '' or l
		end
	end
	return out
end

function M.view(text, opts)
	opts = opts or {}
	local win = vis.win
	local lines
	if opts.markdown then
		lines = markdown(text)
	else
		lines = {}
		for l in (text .. '\n'):gmatch('([^\n]*)\n') do
			lines[#lines + 1] = l
		end
	end
	while #lines > 0 and lines[1] == '' do
		table.remove(lines, 1)
	end
	while #lines > 0 and lines[#lines] == '' do
		lines[#lines] = nil
	end
	local width = math.min(win.width, 90)
	local left = math.max(0, math.min(cursor_col(win), win.width - width))
	local cmd = table.concat({
		'fzf --ansi --layout=reverse --border=rounded --no-input --no-sort --no-scrollbar --disabled',
		"--pointer=' ' --gutter=' ' --no-info --wrap --color=bg+:-1",
		'--height=' .. math.min(#lines + 2, 20),
		'--margin=0,' .. math.max(0, win.width - left - width) .. ',0,' .. left,
		'--bind=j:down,k:up,q:abort,enter:abort',
	}, ' ')
	vis:pipe(table.concat(lines, '\n'), cmd)
	vis:redraw()
end

return M
