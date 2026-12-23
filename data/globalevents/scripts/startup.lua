function onStartup()
	-- Door texts of the free houses and the house save after the rent of the boot.
	if HouseMenu then
		HouseMenu.onStartup()
	end

	math.randomseed(os.mtime())
	
	db.query("TRUNCATE TABLE `players_online`")
	db.asyncQuery("DELETE FROM `players` WHERE `deletion` != 0 AND `deletion` < " .. os.time())
	-- Market offers and deliveries of characters that no longer exist (deleted
	-- above or by hand): the offers close and the deliveries nobody can collect go.
	db.asyncQuery("UPDATE `market_offers` SET `status` = 2 WHERE `status` = 1 AND `owner_guid` NOT IN (SELECT `id` FROM `players`)")
	db.asyncQuery("DELETE FROM `market_claims` WHERE `player_guid` NOT IN (SELECT `id` FROM `players`)")
	-- Answers kept so that a repeated Market request is not paid twice; nobody repeats an old one.
	db.asyncQuery("DELETE FROM `market_requests` WHERE `created_at` < NOW() - INTERVAL 30 DAY")
	db.asyncQuery("DELETE FROM `ip_bans` WHERE `expires_at` != 0 AND `expires_at` <= " .. os.time())

	-- Move expired bans to ban history
	local resultId = db.storeQuery("SELECT * FROM `account_bans` WHERE `expires_at` != 0 AND `expires_at` <= " .. os.time())
	if resultId ~= false then
		repeat
			local accountId = result.getDataInt(resultId, "account_id")
			db.asyncQuery("INSERT INTO `account_ban_history` (`account_id`, `reason`, `banned_at`, `expired_at`, `banned_by`) VALUES (" .. accountId .. ", " .. db.escapeString(result.getDataString(resultId, "reason")) .. ", " .. result.getDataLong(resultId, "banned_at") .. ", " .. result.getDataLong(resultId, "expires_at") .. ", " .. result.getDataInt(resultId, "banned_by") .. ")")
			db.asyncQuery("DELETE FROM `account_bans` WHERE `account_id` = " .. accountId)
		until not result.next(resultId)
		result.free(resultId)
	end
end