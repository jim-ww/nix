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

function M.select(items, opts)
	opts = opts or {}
	local win = vis.win
	local dir
	local lines = {}
	for i, item in ipairs(items) do
		lines[i] = item.text:gsub('[\t\n]', ' ') .. '\t' .. i
		if item.doc and item.doc ~= '' then
			if not dir then
				local _, out = vis:pipe('', 'mktemp -d')
				dir = out:gsub('\n$', '')
			end
			local f = io.open(dir .. '/' .. i, 'w')
			if f then
				f:write(item.doc)
				f:close()
			end
		end
	end
	local has_preview = dir ~= nil or opts.preview ~= nil
	local width = has_preview and math.min(win.width, opts.width or 120) or math.min(win.width, opts.width or 60)
	local left = math.max(0, math.min(cursor_col(win) - (opts.offset or 0), win.width - width))
	local right = math.max(0, win.width - left - width)
	local cmd = {
		'fzf --ansi --layout=reverse --border=rounded --info=inline-right --no-scrollbar',
		"--delimiter='\t' --with-nth=1 --nth=1 --tiebreak=begin,index --prompt='' --pointer='>'",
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
	elseif dir then
		cmd[#cmd + 1] = "--preview='cat " .. dir .. "/{2} 2>/dev/null' --preview-window=right,55%,wrap,border-left"
	end
	if opts.extra then
		for _, arg in ipairs(opts.extra) do
			cmd[#cmd + 1] = arg
		end
	end
	local status, out = vis:pipe(table.concat(lines, '\n'), table.concat(cmd, ' '))
	if dir then
		vis:pipe('', 'rm -rf ' .. sh(dir))
	end
	vis:redraw()
	if status ~= 0 or not out then
		return nil
	end
	return items[tonumber(out:match('\t(%d+)\n?$'))]
end

function M.view(text)
	local win = vis.win
	local lines = {}
	for l in (text .. '\n'):gmatch('([^\n]*)\n') do
		lines[#lines + 1] = l:match('^```') and ('\27[2m' .. l .. '\27[0m') or l
	end
	while #lines > 0 and lines[#lines] == '' do
		lines[#lines] = nil
	end
	local width = math.min(win.width, 90)
	local left = math.max(0, math.min(cursor_col(win), win.width - width))
	local cmd = table.concat({
		'fzf --ansi --layout=reverse --border=rounded --no-input --no-sort --no-scrollbar --disabled',
		"--pointer=' ' --no-info --wrap",
		'--height=' .. math.min(#lines + 2, 20),
		'--margin=0,' .. math.max(0, win.width - left - width) .. ',0,' .. left,
		'--bind=j:down,k:up,q:abort,enter:abort',
	}, ' ')
	vis:pipe(table.concat(lines, '\n'), cmd)
	vis:redraw()
end

return M
