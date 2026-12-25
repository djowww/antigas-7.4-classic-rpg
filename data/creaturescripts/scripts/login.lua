-- The 7.4 servers told the last visit in German time, "14. Dec 2004 20:15:30 CET".
-- Worked out here because %Z depends on the system: Windows spells the zone out.
local function formatLastVisit(timestamp)
	local utc = os.date("!*t", timestamp)
	-- Summer time runs from the last Sunday of March to the last Sunday of
	-- October, both at 01:00 UTC.
	local summer = utc.month > 3 and utc.month < 10
	if utc.month == 3 or utc.month == 10 then
		local lastSundayPassed = utc.day - (utc.wday - 1) >= 25 and (utc.wday > 1 or utc.hour >= 1)
		summer = lastSundayPassed == (utc.month == 3)
	end
	return os.date("!%d. %b %Y %H:%M:%S ", timestamp + (summer and 7200 or 3600)) .. (summer and "CEST" or "CET")
end

function onLogin(player)
	local loginStr = "Welcome to Antigas 7.4\nOfficial client: Antigas 7.4 - https://tibia74.tech/?jogar=1#download"
	if player:getLastLoginSaved() <= 0 then
		player:sendOutfitWindow()
	else
		player:openChannel(4)
		player:openChannel(6)
		player:openChannel(7)
	end
	player:sendTextMessage(MESSAGE_STATUS_DEFAULT, loginStr)
	if player:getLastLoginSaved() > 0 then
		player:sendTextMessage(MESSAGE_STATUS_DEFAULT, "Your last visit in Tibia: " .. formatLastVisit(player:getLastLoginSaved()) .. ".")
	end
	player:openChannel(10)

	local completedBestiaries, migrated = AntigasBestiary.migrateCompletedCount(player)
	if migrated and completedBestiaries > 0 then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format(
			"Bestiary XP bonus synchronized: +%.1f%% permanent bonus from %d completed bestiaries.",
			completedBestiaries * 0.2,
			completedBestiaries
		))
	end
	
	-- Promotion
	if player:isPremium() then
		if player:getVocation():getId() ~= 0 and player:getVocation():getId() < 5 and player:getStorageValue(30018) == 1 then
			player:setVocation(player:getVocation():getId() + 4)
		end
	else
		if player:getVocation():getId() ~= 0 and player:getVocation():getId() > 4 then
			player:setVocation(player:getVocation():getId() - 4)
		end
	end

	-- 7.4 Premium System
    local premiumTowns = {'Edron', 'Ankrahmun', 'Darashia'}
 
    if player:isPremium() then
        player:setStorageValue(43434, 1)
    elseif player:getStorageValue(43434) == 1 then
        player:setStorageValue(43434, 0)
        local town = player:getTown()
        if isInArray(premiumTowns, town:getName()) then
            local defaultTown = Town("Thais")
            player:teleportTo(defaultTown:getTemplePosition())
            player:setTown(defaultTown)
            defaultTown:getTemplePosition():sendMagicEffect(CONST_ME_TELEPORT)
        elseif town:getName() ~= "Rookgaard" then
            player:teleportTo(town:getTemplePosition())
            town:getTemplePosition():sendMagicEffect(CONST_ME_TELEPORT)
        end
    end

	-- No bank in 7.4: an old bank balance goes to the depot as coins. After the
	-- premium check above, or the gold of an expired premium would land in the
	-- depot of a premium town the character was just moved out of.
	Economy.moveOldBank(player)
	
	if (player:getGroup():getId() >= 3) then
        player:setGhostMode(true)
        player:sendExtendedOpcode(133, "1") -- cliente libera andar por paredes em /ghost
    end
	
	if (player:getAccountType() == ACCOUNT_TYPE_TUTOR) then
        local msg = [[:: Tutor Rules ::

1. 3 Warnings you lose the job.
2. Without parallel conversations with players in Help, if the player starts offending, you simply mute it.
3. Be educated with the players in Help and especially in the Private, try to help as much as possible.
4. Always be on time, if you do not have a justification you will be removed from the staff.
5. Help is only allowed to ask questions related to tibia.
6. It is not allowed to divulge time up or to help in quest.
7. You are not allowed to sell items in the Help.
8. If the player encounters a bug, ask to go to the website to send a ticket and explain in detail.
9. If no tutor is online, communicate with a CM in-game or on TS and stay in Help until someone logs in, if possible.
10. Use clear Portuguese in Help so players can understand the support.
11. Report tutor misconduct to a superior with a screenshot.

- Commands -
Mute Player: /mute nick, 90 (90 minutes).
Unmute Player: /unmute nick.
- Commands -]]
        player:popupFYI(msg)
    end
	
	-- Events
	player:registerEvent("PlayerDeath")
	player:registerEvent("Bounty")
	player:registerEvent("Shop")
	player:registerEvent("Market")
	player:registerEvent("Spell")
	player:registerEvent('KillDeathCount')
	player:registerEvent("Bestiary")
	player:registerEvent("ItemRaritySync")
	player:registerEvent("QuestLog")
	player:registerEvent("RegenStatus")
	player:registerEvent("GhostWalk")
	player:registerEvent("GmCommands")
	player:registerEvent("BotInspect")
	player:registerEvent("Guardian")
	player:registerEvent("HouseMenu")
	player:registerEvent("Furniture")
	player:registerEvent("HumanCheck")
	player:registerEvent("InfoPanel")
	Guardian.onLogin(player)
	player:registerEvent("DisconnectGuard")
	DisconnectGuard.onLogin(player)
	player:registerEvent("BestiaryKill")
	player:registerEvent("AchievementsKill")
	player:registerEvent("AchievementsDeath")
	player:registerEvent("AchievementsAdvance")
	player:registerEvent("AchievementsOpcode")
	player:registerEvent("AchievementsLogout")
	AntigasAchievements.applySpeed(player)
	player:registerEvent("TaskBoardKill")
	player:registerEvent("TaskBoard")
	player:registerEvent("TaskBoardLogout")
	player:registerEvent("DailyRewards")
	player:registerEvent("DailyRewardsLogout")
	player:registerEvent("Guilds")
	player:registerEvent("GuildsLogout")
	Guilds.onLogin(player)
	player:registerEvent("CampTraining")
	player:registerEvent("CampTrainingLogout")
	CampTraining.onLogin(player)
	player:registerEvent("ExplorationAdvance")
	player:registerEvent("ExplorationOpcode")
	ExplorationChests.apply(player)
	return true
end
