local menu = require('menu')

local M = {}

local function char_class(text, i)
	local c = text:sub(i, i)
	if c:match('%s') then
		return 'space'
	end
	if c:match('[%w_]') or string.byte(c) >= 128 then
		return 'word'
	end
	return 'punct'
end

function M.word_back(text, pos)
	local i = math.min(pos, #text)
	while i >= 1 and char_class(text, i) == 'space' do
		i = i - 1
	end
	if i < 1 then
		return 0
	end
	local cls = char_class(text, i)
	while i >= 1 and char_class(text, i) == cls do
		i = i - 1
	end
	return i
end

function M.word_fwd(text, pos)
	local i = math.max(pos, 0) + 1
	if i > #text then
		return #text
	end
	local cls = char_class(text, i)
	if cls ~= 'space' then
		while i <= #text and char_class(text, i) == cls do
			i = i + 1
		end
	end
	while i <= #text and char_class(text, i) == 'space' do
		i = i + 1
	end
	return i - 1
end

local function back_word()
	local win = vis.win
	local file = win.file
	local pos = win.selection.pos
	local target = M.word_back(file:content(0, file.size), pos)
	win.selection.pos = target
	win:draw()
end

local function fwd_word()
	local win = vis.win
	local file = win.file
	local pos = win.selection.pos
	local target = M.word_fwd(file:content(0, file.size), pos)
	win.selection.pos = target
	win:draw()
end

local function delete_word_back()
	local win = vis.win
	local file = win.file
	local pos = win.selection.pos
	local target = M.word_back(file:content(0, file.size), pos)
	if target < pos then
		file:delete(target, pos - target)
		win.selection.pos = target
		win:draw()
	end
end

for _, mode in ipairs({ vis.modes.INSERT, vis.modes.REPLACE }) do
	vis:map(mode, '<M-Left>', back_word, 'jump word backward')
	vis:map(mode, '<M-b>', back_word, 'jump word backward')
	vis:map(mode, '<C-Left>', back_word, 'jump word backward')
	vis:map(mode, '<M-Right>', fwd_word, 'jump word forward')
	vis:map(mode, '<M-f>', fwd_word, 'jump word forward')
	vis:map(mode, '<C-Right>', fwd_word, 'jump word forward')
	vis:map(mode, '<M-Backspace>', delete_word_back, 'delete word backward')
end

local custom = { '^ ', '^%[', '^%]', '^gr', '^g[dDiO]$', '^K$', '^<C%-[ot%]]>$', '^<F%d+>$' }

function M.keymap()
	local items = {}
	for key, help in pairs(vis:mappings(vis.modes.NORMAL)) do
		local mine = false
		for _, pat in ipairs(custom) do
			mine = mine or key:match(pat) ~= nil
		end
		if mine and help ~= '' then
			items[#items + 1] = { text = string.format('%-6s %s', (key:gsub(' ', '␣')), help), key = key }
		end
	end
	table.sort(items, function(a, b)
		return a.key < b.key
	end)
	local choice = menu.select(items, { width = 60, height = 30 })
	if choice then
		vis:feedkeys(choice.key)
	end
end

vis:map(vis.modes.NORMAL, ' ?', M.keymap, 'list key bindings')

return M
