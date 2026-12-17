-- Create Account (simplified): account, password and first character, right on the login screen.
-- Uses the site's API (same database and rules as the form on tibia74.tech).
CreateAccount = {}

local window
local busy = false

local PUBLIC_API = "https://tibia74.tech/api/create-account.php"

-- Only the public client creates accounts: the localhost and test clients
-- point to 127.0.0.1 and have their own databases.
local function apiUrl()
  if Services and Services.createAccountApi and Services.createAccountApi ~= "" then
    return Services.createAccountApi
  end
  for _, server in pairs(Servers or {}) do
    if type(server) == "string" and server:find("tibia74.tech", 1, true) then
      return PUBLIC_API
    end
  end
  return ""
end

function CreateAccount.isAvailable()
  return apiUrl() ~= ""
end

local function setStatus(text, good)
  if not window then return end
  local label = window:getChildById('statusLabel')
  label:setColor(good and '#60D060' or '#E0B040')
  label:setText(text or '')
end

function CreateAccount.show()
  if not CreateAccount.isAvailable() then return end
  if not window then
    g_ui.importStyle('createaccount')
    window = g_ui.createWidget('CreateAccountWindow', rootWidget)
    local sexBox = window:getChildById('sexBox')
    sexBox:addOption(tr('Male'), '1')
    sexBox:addOption(tr('Female'), '0')
  end
  setStatus('')
  window:show()
  window:raise()
  window:focus()
  window:getChildById('accountEdit'):focus()
end

function CreateAccount.hide()
  if window then
    window:hide()
  end
end

function CreateAccount.terminate()
  if window then
    window:destroy()
    window = nil
  end
  busy = false
end

local function field(id)
  return window:getChildById(id):getText()
end

function CreateAccount.submit()
  if not window or busy then return end
  local account = field('accountEdit'):trim()
  local password = field('passwordEdit')
  local confirm = field('passwordConfirmEdit')
  local name = field('characterEdit'):trim()
  local sexBox = window:getChildById('sexBox')
  local sex = sexBox:getCurrentOption() and sexBox:getCurrentOption().data or '1'

  if not account:match('^[1-9]%d%d%d%d%d%d?%d?%d?$') then
    return setStatus(tr('Choose a 6 to 9 digit account number without a leading zero.'))
  end
  if #password < 8 or #password > 64 then
    return setStatus(tr('Use a password of 8 to 64 characters.'))
  end
  if password ~= confirm then
    return setStatus(tr('Passwords do not match.'))
  end
  if not name:match('^%a[%a ]+$') or #name < 3 or #name > 25 then
    return setStatus(tr('Choose a 3 to 25 letter-and-space character name.'))
  end

  busy = true
  setStatus(tr('Creating account...'), true)
  HTTP.postJSON(apiUrl(), {
    account_name = account, password = password, password_confirm = confirm,
    character_name = name, sex = sex
  }, function(data, err)
    busy = false
    if not window then return end
    if err or type(data) ~= 'table' then
      return setStatus(tr('Could not reach the server. Try again in a moment.'))
    end
    if not data.ok then
      return setStatus(tostring(data.message or tr('Registration could not be completed.')))
    end
    EnterGame.fillAccount(account, password)
    window:hide()
    displayInfoBox(tr('Account created'), tostring(data.message) .. '\n\n' .. tr('Press Login to enter the game.'))
  end)
end
