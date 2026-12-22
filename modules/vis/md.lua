local c = require('colors')

local M = { enabled = true }

local styles
local function style(spec)
	styles = styles or {}
	if not styles[spec] then
		styles[spec] = vis.ui:style_push(spec)
	end
	return styles[spec]
end

local function fg(col, extra)
	return style('fore:' .. col .. ',back:' .. c.base00 .. (extra and (',' .. extra) or ''))
end

local S = {}
local function init_styles()
	S.text = fg(c.base05)
	S.bold = fg(c.base05, 'bold')
	S.italic = fg(c.base05, 'italics')
	S.bolditalic = fg(c.base05, 'bold,italics')
	S.strike = fg(c.base03, 'dim')
	S.code = style('fore:' .. c.base0B .. ',back:' .. c.base01)
	S.link = fg(c.base0C, 'underlined')
	S.dim = fg(c.base03)
	S.bullet = fg(c.base0E)
	S.quote = fg(c.base04, 'italics')
	S.border = fg(c.base03)
	S.th = fg(c.base0D, 'bold')
	S.h = {
		fg(c.base0D, 'bold'),
		fg(c.base0E, 'bold'),
		fg(c.base0C, 'bold'),
		fg(c.base0A, 'bold'),
		fg(c.base09, 'bold'),
		fg(c.base08, 'bold'),
	}
end

local function width(s)
	return #s:gsub('[\128-\191]', '')
end

local function segw(segs)
	local w = 0
	for _, sg in ipairs(segs) do
		w = w + width(sg[1])
	end
	return w
end

local function add(segs, text, st)
	if text ~= '' then
		segs[#segs + 1] = { text, st }
	end
end

local emph = {
	{ '***', 'bolditalic' },
	{ '___', 'bolditalic' },
	{ '**', 'bold' },
	{ '__', 'bold' },
	{ '~~', 'strike' },
	{ '*', 'italic' },
	{ '_', 'italic' },
}

local function inline(s, base, segs)
	segs = segs or {}
	base = base or 'text'
	local buf, i, n = {}, 1, #s
	local function flush()
		add(segs, table.concat(buf), S[base])
		buf = {}
	end
	while i <= n do
		local ch = s:sub(i, i)
		local matched = false
		if ch == '\\' and s:sub(i + 1, i + 1):match('%p') then
			buf[#buf + 1] = s:sub(i + 1, i + 1)
			i = i + 2
			matched = true
		elseif ch == '`' then
			local ticks = s:match('^`+', i)
			local e = s:find(ticks, i + #ticks, true)
			if e then
				flush()
				add(segs, s:sub(i + #ticks, e - 1), S.code)
				i = e + #ticks
				matched = true
			end
		elseif ch == '[' or (ch == '!' and s:sub(i + 1, i + 1) == '[') then
			local img = ch == '!'
			local label, url, e = s:match('^%[([^%]]*)%]%(([^)]*)%)()', img and i + 1 or i)
			if not label then
				label, e = s:match('^%[([^%]]+)%]%[[^%]]*%]()', img and i + 1 or i)
			end
			if label then
				flush()
				if img then
					add(segs, '▣ ', S.dim)
					add(segs, label ~= '' and label or (url or ''), S.link)
				else
					inline(label, 'link', segs)
				end
				i = e
				matched = true
			end
		elseif ch == '<' then
			local url, e = s:match('^<(%a[%w+.-]*:[^%s>]+)>()', i)
			if url then
				flush()
				add(segs, url, S.link)
				i = e
				matched = true
			end
		elseif ch == '*' or ch == '_' or ch == '~' then
			for _, em in ipairs(emph) do
				local d = em[1]
				if s:sub(i, i + #d - 1) == d and not s:sub(i + #d, i + #d):match('%s') then
					local word = ch == '_' and i > 1 and s:sub(i - 1, i - 1):match('%w')
					local e = not word and s:find(d, i + #d + 1, true)
					while e and s:sub(e - 1, e - 1):match('%s') do
						e = s:find(d, e + 1, true)
					end
					if e and not (ch == '_' and s:sub(e + #d, e + #d):match('%w')) then
						flush()
						inline(s:sub(i + #d, e - 1), base == 'link' and 'link' or em[2], segs)
						i = e + #d
						matched = true
						break
					end
				end
			end
		end
		if not matched then
			buf[#buf + 1] = ch
			i = i + 1
		end
	end
	flush()
	return segs
end

local function split_row(line)
	local s = line:gsub('^%s*|', ''):gsub('|%s*$', '')
	local cells, buf, i, code = {}, {}, 1, false
	while i <= #s do
		local ch = s:sub(i, i)
		if ch == '\\' and s:sub(i + 1, i + 1) == '|' then
			buf[#buf + 1] = '|'
			i = i + 2
		else
			if ch == '`' then
				code = not code
			end
			if ch == '|' and not code then
				cells[#cells + 1] = table.concat(buf)
				buf = {}
			else
				buf[#buf + 1] = ch
			end
			i = i + 1
		end
	end
	cells[#cells + 1] = table.concat(buf)
	for k, v in ipairs(cells) do
		cells[k] = v:match('^%s*(.-)%s*$')
	end
	return cells
end

local function is_sep(line)
	if not line or not line:find('-', 1, true) or not line:find('|', 1, true) and not line:match('^%s*:?%-+:?%s*$') then
		return false
	end
	for _, cell in ipairs(split_row(line)) do
		if not cell:match('^:?%-+:?$') then
			return false
		end
	end
	return true
end

local function render_table(rows, aligns)
	local ncol = 0
	for _, r in ipairs(rows) do
		ncol = math.max(ncol, #r)
	end
	local widths = {}
	for j = 1, ncol do
		widths[j] = 1
		for _, r in ipairs(rows) do
			if r[j] then
				widths[j] = math.max(widths[j], segw(r[j]))
			end
		end
	end
	local out = {}
	for k, r in ipairs(rows) do
		local segs = {}
		if r == 'sep' then
			local parts = {}
			for j = 1, ncol do
				local a = aligns[j]
				parts[j] = (a == 'left' or a == 'center') and ':' or '─'
				parts[j] = parts[j] .. string.rep('─', widths[j]) .. ((a == 'right' or a == 'center') and ':' or '─')
			end
			add(segs, '├' .. table.concat(parts, '┼') .. '┤', S.border)
		else
			add(segs, '│', S.border)
			for j = 1, ncol do
				local cell = r[j] or {}
				local pad = widths[j] - segw(cell)
				local a = aligns[j]
				local l = a == 'right' and pad or a == 'center' and math.floor(pad / 2) or 0
				add(segs, string.rep(' ', l + 1), S.text)
				for _, sg in ipairs(cell) do
					segs[#segs + 1] = (k == 1 and sg[2] == S.text) and { sg[1], S.th } or sg
				end
				add(segs, string.rep(' ', pad - l + 1), S.text)
				add(segs, '│', S.border)
			end
		end
		out[k] = segs
	end
	return out
end

local bullets = { '•', '◦', '▪' }

local function render_line(line, vw)
	local hashes, title = line:match('^(#+)%s+(.-)%s*#*%s*$')
	if hashes and #hashes <= 6 then
		local st = S.h[#hashes]
		local segs = {}
		add(segs, string.rep('▎', 1) .. string.rep(' ', #hashes - 1) .. ' ', st)
		for _, sg in ipairs(inline(title)) do
			segs[#segs + 1] = { sg[1], sg[2] == S.text and st or sg[2] }
		end
		return segs
	end
	if line:match('^ ? ? ?%-%-%-+%s*$') or line:match('^ ? ? ?%*%*%*+%s*$') or line:match('^ ? ? ?___+%s*$') then
		return { { string.rep('─', vw), S.border } }
	end
	local q, rest = line:match('^(%s*>[>%s]*)(.*)$')
	if q then
		local depth = select(2, q:gsub('>', ''))
		local segs = {}
		add(segs, string.rep('▎ ', depth), S.dim)
		return inline(rest, 'quote', segs)
	end
	local ind, mark, body = line:match('^(%s*)([-*+])%s+(.*)$')
	if ind then
		local segs = {}
		local lvl = math.floor(#ind:gsub('\t', '  ') / 2) % #bullets + 1
		add(segs, ind, S.text)
		local box, after = body:match('^%[([ xX])%]%s+(.*)$')
		if box then
			add(segs, box == ' ' and '☐ ' or '☑ ', S.bullet)
			return inline(after, box == ' ' and 'text' or 'strike', segs)
		end
		add(segs, bullets[lvl] .. ' ', S.bullet)
		return inline(body, 'text', segs)
	end
	local num, obody = line:match('^(%s*%d+[.)])%s+(.*)$')
	if num then
		local segs = {}
		add(segs, num .. ' ', S.bullet)
		return inline(obody, 'text', segs)
	end
	return inline(line)
end

local function draw(win, lineno, segs, vw)
	local col = 0
	for _, sg in ipairs(segs) do
		local text = sg[1]:gsub('\t', string.rep(' ', win.options.tabwidth))
		if not win:line_draw(lineno, col, text, sg[2]) then
			return
		end
		col = col + width(text)
	end
	if col < vw then
		win:line_draw(lineno, col, string.rep(' ', vw - col), S.text)
	end
end

vis.events.subscribe(vis.events.WIN_HIGHLIGHT, function(win)
	if not M.enabled or win.syntax ~= 'markdown' or not win.line_draw then
		return
	end
	if not S.text then
		init_styles()
	end
	local lines = win.file.lines
	local vp = win.viewport
	local first, last, vw = vp.lines.start, vp.lines.finish, vp.width

	local raw = {}
	if vis.win == win then
		if vis.mode == vis.modes.VISUAL or vis.mode == vis.modes.VISUAL_LINE then
			return
		end
		for s in win:selections_iterator() do
			raw[s.line] = true
		end
	end

	local fence
	for l = 1, first - 1 do
		local f = lines[l]:match('^%s*(```+)') or lines[l]:match('^%s*(~~~+)')
		if f and (not fence or (f:sub(1, 1) == fence:sub(1, 1) and #f >= #fence)) then
			fence = not fence and f or nil
		end
	end

	local start = first
	if not fence then
		while start > 1 and lines[start - 1]:find('|', 1, true) and not lines[start - 1]:match('^%s*$') do
			start = start - 1
		end
	end

	local l = start
	while l <= last do
		local line = lines[l]
		local f = line:match('^%s*(```+)') or line:match('^%s*(~~~+)')
		if f and (not fence or (f:sub(1, 1) == fence:sub(1, 1) and #f >= #fence)) then
			if l >= first and not raw[l] then
				local lang = not fence and line:match('^%s*[`~]+%s*(%S+)') or nil
				local segs = {}
				if lang then
					add(segs, '── ' .. lang .. ' ', S.dim)
				end
				add(segs, string.rep('─', vw - segw(segs)), S.dim)
				draw(win, l, segs, vw)
			end
			fence = not fence and f or nil
			l = l + 1
		elseif fence then
			l = l + 1
		elseif line:find('|', 1, true) and is_sep(lines[l + 1]) then
			local e = l + 2
			while lines[e] and lines[e]:find('|', 1, true) and not lines[e]:match('^%s*$') do
				e = e + 1
			end
			e = e - 1
			local touched = false
			for k = l, e do
				touched = touched or raw[k]
			end
			if not touched then
				local aligns = {}
				for j, cell in ipairs(split_row(lines[l + 1])) do
					local lc, rc = cell:sub(1, 1) == ':', cell:sub(-1) == ':'
					aligns[j] = lc and rc and 'center' or rc and 'right' or lc and 'left' or nil
				end
				local rows = {}
				for k = l, e do
					if k == l + 1 then
						rows[#rows + 1] = 'sep'
					else
						local cells = {}
						for j, cell in ipairs(split_row(lines[k])) do
							cells[j] = inline(cell)
						end
						rows[#rows + 1] = cells
					end
				end
				for k, segs in ipairs(render_table(rows, aligns)) do
					local ln = l + k - 1
					if ln >= first and ln <= last then
						draw(win, ln, segs, vw)
					end
				end
			end
			l = e + 1
		else
			if l >= first and not raw[l] and line ~= '' then
				draw(win, l, render_line(line, vw), vw)
			end
			l = l + 1
		end
	end
end)

vis:map(vis.modes.NORMAL, ' m', function()
	M.enabled = not M.enabled
	vis:info('markdown render ' .. (M.enabled and 'on' or 'off'))
	vis:redraw()
end, 'toggle markdown render')

return M
