local CHANNEL_HELP = 7

local muted = Condition(CONDITION_CHANNELMUTEDTICKS, CONDITIONID_DEFAULT)
muted:setParameter(CONDITION_PARAM_SUBID, CHANNEL_HELP)
muted:setParameter(CONDITION_PARAM_TICKS, 3600000)

-- Short introduction of the automatic tutor, only for the player who opens the
-- channel, in the last language that player used with it (English at first).
-- Accents are written as Latin-1 codes, the encoding of the client.
local INTRO_DELAY = 600 -- ms: onJoin runs before the client opens the tab
local intro = {
	en = "Hi! I am an automatic tutor, not a person. Ask your question here, in English, portugu\234s or espa\241ol: I answer in this channel and send the details in private.",
	pt = "Oi! Sou um tutor autom\225tico, n\227o uma pessoa. Escreva sua d\250vida aqui: eu respondo neste canal e mando os detalhes no privado.",
	es = "\161Hola! Soy un tutor autom\225tico, no una persona. Escribe tu duda aqu\237: respondo en este canal y env\237o los detalles en privado.",
}
local introPending = {}

local function sendIntro(cid)
	introPending[cid] = nil
	local player = Player(cid)
	if player and HelpTutor.isMember(player) then
		local text = intro[HelpTutor.lastLanguage[player:getGuid()]] or intro.en
		player:sendChannelMessage(HELP_TUTOR_NAME, text, TALKTYPE_CHANNEL_O, CHANNEL_HELP)
	end
end

function onJoin(player)
	HelpTutor.onJoin(player)
	local cid = player:getId()
	if not introPending[cid] then
		introPending[cid] = true
		addEvent(sendIntro, INTRO_DELAY, cid)
	end
	return true
end

function onLeave(player)
	HelpTutor.onLeave(player)
	return true
end

function onSpeak(player, type, message)
	local playerAccountType = player:getAccountType()
	if player:getLevel() == 1 and playerAccountType == ACCOUNT_TYPE_NORMAL then
		player:sendCancelMessage("You may not speak into channels as long as you are on level 1.")
		return false
	end

	if player:getCondition(CONDITION_CHANNELMUTEDTICKS, CONDITIONID_DEFAULT, CHANNEL_HELP) then
		player:sendCancelMessage("You are muted from the Help channel for using it inappropriately.")
		return false
	end

	if playerAccountType >= ACCOUNT_TYPE_TUTOR then
		if string.sub(message, 1, 6) == "!mute " then
			local targetName = string.sub(message, 7)
			local target = Player(targetName)
			if target ~= nil then
				if playerAccountType > target:getAccountType() then
					if not target:getCondition(CONDITION_CHANNELMUTEDTICKS, CONDITIONID_DEFAULT, CHANNEL_HELP) then
						target:addCondition(muted)
						sendChannelMessage(CHANNEL_HELP, TALKTYPE_CHANNEL_R1, target:getName() .. " has been muted by " .. player:getName() .. " for using Help Channel inappropriately.")
					else
						player:sendCancelMessage("That player is already muted.")
					end
				else
					player:sendCancelMessage("You are not authorized to mute that player.")
				end
			else
				player:sendCancelMessage(RETURNVALUE_PLAYERWITHTHISNAMEISNOTONLINE)
			end
			return false
		elseif string.sub(message, 1, 8) == "!unmute " then
			local targetName = string.sub(message, 9)
			local target = Player(targetName)
			if target ~= nil then
				if playerAccountType > target:getAccountType() then
					if target:getCondition(CONDITION_CHANNELMUTEDTICKS, CONDITIONID_DEFAULT, CHANNEL_HELP) then
						target:removeCondition(CONDITION_CHANNELMUTEDTICKS, CONDITIONID_DEFAULT, CHANNEL_HELP)
						sendChannelMessage(CHANNEL_HELP, TALKTYPE_CHANNEL_R1, target:getName() .. " has been unmuted by " .. player:getName() .. ".")
					else
						player:sendCancelMessage("That player is not muted.")
					end
				else
					player:sendCancelMessage("You are not authorized to unmute that player.")
				end
			else
				player:sendCancelMessage(RETURNVALUE_PLAYERWITHTHISNAMEISNOTONLINE)
			end
			return false
		end
	end

	if not HelpTutor.isMember(player) then
		return false
	end

	-- One message per minute in Help (staff and tutors are exempt); the
	-- automatic tutor answers the message (data/custom/helptutor/lib.lua).
	local wait = HelpTutor.cooldownLeft(player)
	if wait > 0 then
		local texts = HelpTutor.texts[HelpTutor.languageOf(player, message)]
		player:sendCancelMessage(string.format(texts.cooldown, wait))
		return false
	end
	HelpTutor.markSpoke(player)
	HelpTutor.onPlayerMessage(player, message)

	if type == TALKTYPE_CHANNEL_Y then
		if playerAccountType >= ACCOUNT_TYPE_TUTOR or getPlayerFlagValue(player, PlayerFlag_TalkOrangeHelpChannel) then
			type = TALKTYPE_CHANNEL_O
		end
	elseif type == TALKTYPE_CHANNEL_O then
		if playerAccountType < ACCOUNT_TYPE_TUTOR and not getPlayerFlagValue(player, PlayerFlag_TalkOrangeHelpChannel) then
			type = TALKTYPE_CHANNEL_Y
		end
	elseif type == TALKTYPE_CHANNEL_R1 then
		if playerAccountType < ACCOUNT_TYPE_GAMEMASTER and not getPlayerFlagValue(player, PlayerFlag_CanTalkRedChannel) then
			if playerAccountType >= ACCOUNT_TYPE_TUTOR or getPlayerFlagValue(player, PlayerFlag_TalkOrangeHelpChannel) then
				type = TALKTYPE_CHANNEL_O
			else
				type = TALKTYPE_CHANNEL_Y
			end
		end
	end
	return type
end
