-- Rename and Delete buttons of the character list. The request goes to the
-- login server with the account and password of the list
-- (ProtocolLogin:characterAction); the server answers with the new list or
-- the reason (data/custom/charmanage/lib.lua). The character has to be logged out.
CharManage = {}

local window
local mode            -- 'rename' or 'delete'
local characterName   -- the character the window is about
local protocol

local function setStatus(text, good)
  if not window then return end
  local label = window:getChildById('statusLabel')
  label:setColor(good and '#60D060' or '#E0B040')
  label:setText(text or '')
end

local function createWindow()
  if window then return end
  g_ui.importStyle('charmanage')
  window = g_ui.createWidget('CharManageWindow', rootWidget)
end

local function open(kind)
  if CharacterList.isEntering() then return end
  local name = CharacterList.getSelectedName()
  if not name then
    return displayErrorBox(tr('Error'), tr('Choose a character first.'))
  end
  createWindow()
  mode, characterName = kind, name
  local edit = window:getChildById('nameEdit')
  edit:setText('')
  if kind == 'rename' then
    window:setText(tr('Rename Character'))
    window:getChildById('introLabel'):setText(tr('New name for %s:', name))
    window:getChildById('noteLabel'):setText(tr('3 to 25 letters. The first name change of your account is free. After that, each change uses a Name Change Scroll from the Store, kept by this character in its backpack or depot.'))
    window:getChildById('confirmButton'):setText(tr('Rename'))
  else
    window:setText(tr('Delete Character'))
    window:getChildById('introLabel'):setText(tr('Delete %s for good?\nIts items, gold and depots are lost.\nType the name to confirm:', name))
    window:getChildById('noteLabel'):setText(tr('First settle any house, guild leadership\nor open Market offers of this character.'))
    window:getChildById('confirmButton'):setText(tr('Delete'))
  end
  setStatus('')
  window:show()
  window:raise()
  window:focus()
  edit:focus()
end

function CharManage.showRename() open('rename') end
function CharManage.showDelete() open('delete') end

function CharManage.hide()
  if protocol then
    protocol:cancelLogin()
    protocol = nil
  end
  if window then window:hide() end
  if CharacterList.isVisible() then CharacterList.show() end
end

function CharManage.terminate()
  if protocol then protocol:cancelLogin() protocol = nil end
  if window then window:destroy() window = nil end
end

local function loginServer()
  local params = (G.host or ''):split(':')
  local port = tonumber(params[2] or '')
  if not params[1] or params[1] == '' or not port then return nil end
  return params[1], port
end

local function done(characters, account, newName)
  window:hide()
  if newName then
    g_settings.set('last-used-character', newName)
  end
  CharacterList.create(characters, account)
  CharacterList.show()
  if newName then
    displayInfoBox(tr('Character renamed'), tr('%s is now called %s.', characterName, newName))
  else
    displayInfoBox(tr('Character deleted'), tr('%s was deleted.', characterName))
  end
end

function CharManage.submit()
  if not window or not window:isVisible() or protocol then return end
  local typed = window:getChildById('nameEdit'):getText():trim()
  local request, newName
  if mode == 'rename' then
    if not typed:match('^%a[%a ]*$') or #typed < 3 or #typed > 25 or typed:find('  ', 1, true) then
      return setStatus(tr('A name has 3 to 25 letters (A-Z) and single spaces.'))
    end
    newName = typed
    request = 'rename\n' .. characterName .. '\n' .. typed
  else
    if typed:lower() ~= characterName:lower() then
      return setStatus(tr('Type the name exactly as it is: %s', characterName))
    end
    request = 'delete\n' .. characterName
  end

  local host, port = loginServer()
  if not host then
    return setStatus(tr('This server does not allow it here.'))
  end

  setStatus(tr('Please wait...'), true)
  local current = ProtocolLogin.create()
  protocol = current
  current.onLoginError = function(_, message)
    if protocol ~= current then return end
    protocol = nil
    setStatus(message)
  end
  current.onCharacterList = function(_, characters, account)
    if protocol ~= current then return end
    protocol = nil
    -- the server writes the name with capital initials
    local saved = newName
    if saved then
      for _, info in ipairs(characters) do
        if info.name:lower() == saved:lower() then saved = info.name end
      end
    end
    done(characters, account, saved)
  end
  current:characterAction(host, port, G.account, G.password, request)
end
