-- Empty local test schema. No production data. GOD login (Gamemaster on Antigas): 1 / 1. Test login (Samples): 2 / 2
SET FOREIGN_KEY_CHECKS=0;
CREATE TABLE `accounts` (
  `id` int(11) NOT NULL,
  `password` char(40) NOT NULL,
  `type` int(11) NOT NULL DEFAULT 1,
  `premdays` int(11) NOT NULL DEFAULT 0,
  `lastday` int(10) unsigned NOT NULL DEFAULT 0,
  `email` varchar(255) NOT NULL DEFAULT '',
  `key` varchar(64) NOT NULL DEFAULT '',
  `blocked` tinyint(1) NOT NULL DEFAULT 0 COMMENT 'internal usage',
  `created` int(11) NOT NULL DEFAULT 0,
  `rlname` varchar(255) NOT NULL DEFAULT '',
  `location` varchar(255) NOT NULL DEFAULT '',
  `country` varchar(3) NOT NULL DEFAULT '',
  `web_lastlogin` int(11) NOT NULL DEFAULT 0,
  `web_flags` int(11) NOT NULL DEFAULT 0,
  `email_hash` varchar(32) NOT NULL DEFAULT '',
  `email_new` varchar(255) NOT NULL DEFAULT '',
  `email_new_time` int(11) NOT NULL DEFAULT 0,
  `email_code` varchar(255) NOT NULL DEFAULT '',
  `email_next` int(11) NOT NULL DEFAULT 0,
  `premium_points` int(11) NOT NULL DEFAULT 0,
  `email_verified` tinyint(1) NOT NULL DEFAULT 0,
  `vote` int(11) NOT NULL DEFAULT 0,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3 COLLATE=utf8mb3_general_ci;

CREATE TABLE `players` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `name` varchar(255) NOT NULL,
  `group_id` int(11) NOT NULL DEFAULT 1,
  `account_id` int(11) NOT NULL DEFAULT 0,
  `level` int(11) NOT NULL DEFAULT 1,
  `vocation` int(11) NOT NULL DEFAULT 0,
  `health` int(11) NOT NULL DEFAULT 150,
  `healthmax` int(11) NOT NULL DEFAULT 150,
  `experience` bigint(20) NOT NULL DEFAULT 0,
  `lookbody` int(11) NOT NULL DEFAULT 0,
  `lookfeet` int(11) NOT NULL DEFAULT 0,
  `lookhead` int(11) NOT NULL DEFAULT 0,
  `looklegs` int(11) NOT NULL DEFAULT 0,
  `looktype` int(11) NOT NULL DEFAULT 136,
  `lookaddons` int(11) NOT NULL DEFAULT 0,
  `maglevel` int(11) NOT NULL DEFAULT 0,
  `mana` int(11) NOT NULL DEFAULT 0,
  `manamax` int(11) NOT NULL DEFAULT 0,
  `manaspent` int(11) unsigned NOT NULL DEFAULT 0,
  `soul` int(10) unsigned NOT NULL DEFAULT 0,
  `town_id` int(11) NOT NULL DEFAULT 0,
  `posx` int(11) NOT NULL DEFAULT 0,
  `posy` int(11) NOT NULL DEFAULT 0,
  `posz` int(11) NOT NULL DEFAULT 0,
  `conditions` blob NOT NULL,
  `cap` int(11) NOT NULL DEFAULT 0,
  `sex` int(11) NOT NULL DEFAULT 0,
  `lastlogin` bigint(20) unsigned NOT NULL DEFAULT 0,
  `lastip` int(10) unsigned NOT NULL DEFAULT 0,
  `save` tinyint(1) NOT NULL DEFAULT 1,
  `skull` tinyint(1) NOT NULL DEFAULT 0,
  `skulltime` int(11) NOT NULL DEFAULT 0,
  `lastlogout` bigint(20) unsigned NOT NULL DEFAULT 0,
  `blessings` tinyint(2) NOT NULL DEFAULT 0,
  `onlinetime` int(11) NOT NULL DEFAULT 0,
  `deletion` bigint(15) NOT NULL DEFAULT 0,
  `balance` bigint(20) unsigned NOT NULL DEFAULT 0,
  `skill_fist` int(10) unsigned NOT NULL DEFAULT 10,
  `skill_fist_tries` bigint(20) unsigned NOT NULL DEFAULT 0,
  `skill_club` int(10) unsigned NOT NULL DEFAULT 10,
  `skill_club_tries` bigint(20) unsigned NOT NULL DEFAULT 0,
  `skill_sword` int(10) unsigned NOT NULL DEFAULT 10,
  `skill_sword_tries` bigint(20) unsigned NOT NULL DEFAULT 0,
  `skill_axe` int(10) unsigned NOT NULL DEFAULT 10,
  `skill_axe_tries` bigint(20) unsigned NOT NULL DEFAULT 0,
  `skill_dist` int(10) unsigned NOT NULL DEFAULT 10,
  `skill_dist_tries` bigint(20) unsigned NOT NULL DEFAULT 0,
  `skill_shielding` int(10) unsigned NOT NULL DEFAULT 10,
  `skill_shielding_tries` bigint(20) unsigned NOT NULL DEFAULT 0,
  `skill_fishing` int(10) unsigned NOT NULL DEFAULT 10,
  `skill_fishing_tries` bigint(20) unsigned NOT NULL DEFAULT 0,
  `deleted` tinyint(1) NOT NULL DEFAULT 0,
  `created` int(11) NOT NULL DEFAULT 0,
  `hidden` tinyint(1) NOT NULL DEFAULT 0,
  `comment` text NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `name` (`name`),
  KEY `account_id` (`account_id`),
  KEY `vocation` (`vocation`),
  CONSTRAINT `players_ibfk_1` FOREIGN KEY (`account_id`) REFERENCES `accounts` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3 COLLATE=utf8mb3_general_ci;

CREATE TABLE `account_bans` (
  `account_id` int(11) NOT NULL,
  `reason` varchar(255) NOT NULL,
  `banned_at` bigint(20) NOT NULL,
  `expires_at` bigint(20) NOT NULL,
  `banned_by` int(11) NOT NULL,
  PRIMARY KEY (`account_id`),
  KEY `banned_by` (`banned_by`),
  CONSTRAINT `account_bans_ibfk_1` FOREIGN KEY (`account_id`) REFERENCES `accounts` (`id`) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT `account_bans_ibfk_2` FOREIGN KEY (`banned_by`) REFERENCES `players` (`id`) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3 COLLATE=utf8mb3_general_ci;

CREATE TABLE `account_ban_history` (
  `id` int(10) unsigned NOT NULL AUTO_INCREMENT,
  `account_id` int(11) NOT NULL,
  `reason` varchar(255) NOT NULL,
  `banned_at` bigint(20) NOT NULL,
  `expired_at` bigint(20) NOT NULL,
  `banned_by` int(11) NOT NULL,
  PRIMARY KEY (`id`),
  KEY `account_id` (`account_id`),
  KEY `banned_by` (`banned_by`),
  CONSTRAINT `account_ban_history_ibfk_1` FOREIGN KEY (`account_id`) REFERENCES `accounts` (`id`) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT `account_ban_history_ibfk_2` FOREIGN KEY (`banned_by`) REFERENCES `players` (`id`) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3 COLLATE=utf8mb3_general_ci;

CREATE TABLE `account_viplist` (
  `account_id` int(11) NOT NULL COMMENT 'id of account whose viplist entry it is',
  `player_id` int(11) NOT NULL COMMENT 'id of target player of viplist entry',
  `description` varchar(128) NOT NULL DEFAULT '',
  `icon` tinyint(2) unsigned NOT NULL DEFAULT 0,
  `notify` tinyint(1) NOT NULL DEFAULT 0,
  UNIQUE KEY `account_player_index` (`account_id`,`player_id`),
  KEY `player_id` (`player_id`),
  CONSTRAINT `account_viplist_ibfk_1` FOREIGN KEY (`account_id`) REFERENCES `accounts` (`id`) ON DELETE CASCADE,
  CONSTRAINT `account_viplist_ibfk_2` FOREIGN KEY (`player_id`) REFERENCES `players` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3 COLLATE=utf8mb3_general_ci;

CREATE TABLE `guild_membership` (
  `player_id` int(11) NOT NULL,
  `guild_id` int(11) NOT NULL,
  `rank_id` int(11) NOT NULL,
  `nick` varchar(15) NOT NULL DEFAULT '',
  PRIMARY KEY (`player_id`),
  KEY `guild_id` (`guild_id`),
  KEY `rank_id` (`rank_id`),
  CONSTRAINT `guild_membership_ibfk_1` FOREIGN KEY (`player_id`) REFERENCES `players` (`id`) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT `guild_membership_ibfk_2` FOREIGN KEY (`guild_id`) REFERENCES `guilds` (`id`) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT `guild_membership_ibfk_3` FOREIGN KEY (`rank_id`) REFERENCES `guild_ranks` (`id`) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3 COLLATE=utf8mb3_general_ci;

CREATE TABLE `guild_ranks` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `guild_id` int(11) NOT NULL COMMENT 'guild',
  `name` varchar(255) NOT NULL COMMENT 'rank name',
  `level` int(11) NOT NULL COMMENT 'rank level - leader, vice, member, maybe something else',
  PRIMARY KEY (`id`),
  KEY `guild_id` (`guild_id`),
  CONSTRAINT `guild_ranks_ibfk_1` FOREIGN KEY (`guild_id`) REFERENCES `guilds` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3 COLLATE=utf8mb3_general_ci;

CREATE TABLE `guilds` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `name` varchar(255) NOT NULL,
  `ownerid` int(11) NOT NULL,
  `creationdata` int(11) NOT NULL,
  `motd` varchar(255) NOT NULL DEFAULT '',
  `description` text NOT NULL,
  `logo_name` varchar(255) NOT NULL DEFAULT 'default.gif',
  PRIMARY KEY (`id`),
  UNIQUE KEY `name` (`name`),
  UNIQUE KEY `ownerid` (`ownerid`),
  CONSTRAINT `guilds_ibfk_1` FOREIGN KEY (`ownerid`) REFERENCES `players` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3 COLLATE=utf8mb3_general_ci;

CREATE TABLE `guild_antigas` (
  `guild_id` int(11) NOT NULL,
  `kind` tinyint NOT NULL DEFAULT 1,
  `crest` varchar(24) NOT NULL DEFAULT '1,2,1,1,5,4',
  `motto` varchar(60) NOT NULL DEFAULT '',
  `level` tinyint unsigned NOT NULL DEFAULT 1,
  `xp` bigint unsigned NOT NULL DEFAULT 0,
  `fund` bigint unsigned NOT NULL DEFAULT 0,
  `dues` int unsigned NOT NULL DEFAULT 0,
  `share` tinyint unsigned NOT NULL DEFAULT 30,
  `salary_officer` int unsigned NOT NULL DEFAULT 0,
  `salary_soldier` int unsigned NOT NULL DEFAULT 0,
  `recruiting` tinyint NOT NULL DEFAULT 1,
  `last_week` int unsigned NOT NULL DEFAULT 0,
  PRIMARY KEY (`guild_id`),
  CONSTRAINT `guild_antigas_fk` FOREIGN KEY (`guild_id`) REFERENCES `guilds` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3;

CREATE TABLE `guild_member_antigas` (
  `player_id` int(11) NOT NULL,
  `guild_id` int(11) NOT NULL,
  `donated` bigint unsigned NOT NULL DEFAULT 0,
  `missed` tinyint unsigned NOT NULL DEFAULT 0,
  `dues_week` int unsigned NOT NULL DEFAULT 0,
  `salary_pending` bigint unsigned NOT NULL DEFAULT 0,
  `joined` int unsigned NOT NULL DEFAULT 0,
  PRIMARY KEY (`player_id`),
  KEY `guild_id` (`guild_id`),
  CONSTRAINT `guild_member_antigas_fk1` FOREIGN KEY (`player_id`) REFERENCES `players` (`id`) ON DELETE CASCADE,
  CONSTRAINT `guild_member_antigas_fk2` FOREIGN KEY (`guild_id`) REFERENCES `guilds` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3;

CREATE TABLE `guild_requests` (
  `guild_id` int(11) NOT NULL,
  `player_id` int(11) NOT NULL,
  `invite` tinyint NOT NULL DEFAULT 0,
  `created` int unsigned NOT NULL DEFAULT 0,
  PRIMARY KEY (`guild_id`, `player_id`),
  KEY `player_id` (`player_id`),
  CONSTRAINT `guild_requests_fk1` FOREIGN KEY (`player_id`) REFERENCES `players` (`id`) ON DELETE CASCADE,
  CONSTRAINT `guild_requests_fk2` FOREIGN KEY (`guild_id`) REFERENCES `guilds` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3;

CREATE TABLE `guild_log` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `guild_id` int(11) NOT NULL,
  `at` int unsigned NOT NULL DEFAULT 0,
  `text` varchar(160) NOT NULL DEFAULT '',
  PRIMARY KEY (`id`),
  KEY `guild_id` (`guild_id`),
  CONSTRAINT `guild_log_fk` FOREIGN KEY (`guild_id`) REFERENCES `guilds` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3;

CREATE TABLE `guild_owed` (
  `player_id` int(11) NOT NULL,
  `amount` bigint unsigned NOT NULL DEFAULT 0,
  PRIMARY KEY (`player_id`),
  CONSTRAINT `guild_owed_fk` FOREIGN KEY (`player_id`) REFERENCES `players` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3;

CREATE TABLE `house_lists` (
  `house_id` int(11) NOT NULL,
  `listid` int(11) NOT NULL,
  `list` text NOT NULL,
  KEY `house_id` (`house_id`),
  CONSTRAINT `house_lists_ibfk_1` FOREIGN KEY (`house_id`) REFERENCES `houses` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3 COLLATE=utf8mb3_general_ci;

CREATE TABLE `houses` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `owner` int(11) NOT NULL,
  `paid` int(10) unsigned NOT NULL DEFAULT 0,
  `warnings` int(11) NOT NULL DEFAULT 0,
  `name` varchar(255) NOT NULL,
  `rent` int(11) NOT NULL DEFAULT 0,
  `town_id` int(11) NOT NULL DEFAULT 0,
  `bid` int(11) NOT NULL DEFAULT 0,
  `bid_end` int(11) NOT NULL DEFAULT 0,
  `last_bid` int(11) NOT NULL DEFAULT 0,
  `highest_bidder` int(11) NOT NULL DEFAULT 0,
  `size` int(11) NOT NULL DEFAULT 0,
  `beds` int(11) NOT NULL DEFAULT 0,
  PRIMARY KEY (`id`),
  KEY `owner` (`owner`),
  KEY `town_id` (`town_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3 COLLATE=utf8mb3_general_ci;

CREATE TABLE `ip_bans` (
  `ip` int(10) unsigned NOT NULL,
  `reason` varchar(255) NOT NULL,
  `banned_at` bigint(20) NOT NULL,
  `expires_at` bigint(20) NOT NULL,
  `banned_by` int(11) NOT NULL,
  PRIMARY KEY (`ip`),
  KEY `banned_by` (`banned_by`),
  CONSTRAINT `ip_bans_ibfk_1` FOREIGN KEY (`banned_by`) REFERENCES `players` (`id`) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3 COLLATE=utf8mb3_general_ci;

CREATE TABLE `market_claims` (
  `id` int(10) unsigned NOT NULL AUTO_INCREMENT,
  `player_guid` int(10) unsigned NOT NULL,
  `kind` tinyint(3) unsigned NOT NULL COMMENT '0 = item, 1 = currency',
  `item_id` smallint(5) unsigned NOT NULL DEFAULT 0,
  `item_subtype` smallint(6) NOT NULL DEFAULT -1,
  `item_count` int(10) unsigned NOT NULL DEFAULT 0,
  `currency_id` smallint(5) unsigned NOT NULL DEFAULT 0,
  `currency_amount` int(10) unsigned NOT NULL DEFAULT 0,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  PRIMARY KEY (`id`),
  KEY `market_claim_owner` (`player_guid`,`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE `market_history` (
  `id` int(10) unsigned NOT NULL AUTO_INCREMENT,
  `player_guid` int(10) unsigned NOT NULL,
  `offer_id` int(10) unsigned NOT NULL,
  `event_type` varchar(16) NOT NULL,
  `item_id` smallint(5) unsigned NOT NULL,
  `item_name` varchar(100) NOT NULL,
  `quantity` int(10) unsigned NOT NULL,
  `unit_price` int(10) unsigned NOT NULL,
  `currency_id` smallint(5) unsigned NOT NULL,
  `total` int(10) unsigned NOT NULL,
  `claim_id` int(10) unsigned NOT NULL,
  `destination` varchar(32) NOT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  PRIMARY KEY (`id`),
  KEY `player_history` (`player_guid`,`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3 COLLATE=utf8mb3_general_ci;

CREATE TABLE `market_offers` (
  `id` int(10) unsigned NOT NULL AUTO_INCREMENT,
  `owner_guid` int(10) unsigned NOT NULL,
  `side` tinyint(3) unsigned NOT NULL COMMENT '0 = sell item, 1 = buy item',
  `item_id` smallint(5) unsigned NOT NULL,
  `item_subtype` smallint(6) NOT NULL DEFAULT -1,
  `item_name` varchar(100) NOT NULL,
  `category` varchar(24) NOT NULL,
  `remaining` int(10) unsigned NOT NULL,
  `unit_price` int(10) unsigned NOT NULL,
  `currency_id` smallint(5) unsigned NOT NULL,
  `status` tinyint(3) unsigned NOT NULL DEFAULT 1 COMMENT '1 = active, 2 = completed/cancelled',
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  PRIMARY KEY (`id`),
  KEY `market_browse` (`status`,`category`,`currency_id`,`item_id`),
  KEY `market_owner` (`owner_guid`,`status`),
  KEY `market_match` (`status`,`side`,`item_id`,`item_subtype`,`currency_id`),
  KEY `market_catalog_prices` (`status`,`item_id`,`currency_id`,`side`,`unit_price`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE `market_requests` (
  `player_guid` int(10) unsigned NOT NULL,
  `request_id` varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `action` varchar(16) NOT NULL,
  `request_json` text NOT NULL,
  `response` varchar(512) NOT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  PRIMARY KEY (`player_guid`,`request_id`),
  KEY `market_requests_date` (`created_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE `player_containers` (
  `player_id` int(12) NOT NULL,
  `index` int(12) NOT NULL,
  KEY `player_id` (`player_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3 COLLATE=utf8mb3_general_ci;

CREATE TABLE `player_deaths` (
  `player_id` int(11) NOT NULL,
  `time` bigint(20) unsigned NOT NULL DEFAULT 0,
  `level` int(11) NOT NULL DEFAULT 1,
  `killed_by` varchar(255) NOT NULL,
  `is_player` tinyint(1) NOT NULL DEFAULT 1,
  `mostdamage_by` varchar(100) NOT NULL,
  `mostdamage_is_player` tinyint(1) NOT NULL DEFAULT 0,
  `unjustified` tinyint(1) NOT NULL DEFAULT 0,
  `mostdamage_unjustified` tinyint(1) NOT NULL DEFAULT 0,
  KEY `player_id` (`player_id`),
  KEY `killed_by` (`killed_by`),
  KEY `mostdamage_by` (`mostdamage_by`),
  KEY `death_owner_time` (`player_id`,`time`),
  CONSTRAINT `player_deaths_ibfk_1` FOREIGN KEY (`player_id`) REFERENCES `players` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3 COLLATE=utf8mb3_general_ci;

CREATE TABLE `player_depotitems` (
  `player_id` int(11) NOT NULL,
  `sid` int(11) NOT NULL COMMENT 'any given range eg 0-100 will be reserved for depot lockers and all > 100 will be then normal items inside depots',
  `pid` int(11) NOT NULL DEFAULT 0,
  `itemtype` smallint(6) NOT NULL,
  `count` int(5) NOT NULL DEFAULT 0,
  `attributes` blob NOT NULL,
  UNIQUE KEY `player_id_2` (`player_id`,`sid`),
  CONSTRAINT `player_depotitems_ibfk_1` FOREIGN KEY (`player_id`) REFERENCES `players` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3 COLLATE=utf8mb3_general_ci;

CREATE TABLE `player_items` (
  `player_id` int(11) NOT NULL DEFAULT 0,
  `pid` int(11) NOT NULL DEFAULT 0,
  `sid` int(11) NOT NULL DEFAULT 0,
  `itemtype` smallint(6) NOT NULL DEFAULT 0,
  `count` int(5) NOT NULL DEFAULT 0,
  `attributes` blob NOT NULL,
  KEY `player_id` (`player_id`),
  KEY `sid` (`sid`),
  CONSTRAINT `player_items_ibfk_1` FOREIGN KEY (`player_id`) REFERENCES `players` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3 COLLATE=utf8mb3_general_ci;

CREATE TABLE `player_murders` (
  `id` bigint(20) NOT NULL AUTO_INCREMENT,
  `player_id` int(11) NOT NULL,
  `date` bigint(20) NOT NULL,
  PRIMARY KEY (`id`),
  KEY `player_id` (`player_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3 COLLATE=utf8mb3_general_ci;

CREATE TABLE `player_namelocks` (
  `player_id` int(11) NOT NULL,
  `reason` varchar(255) NOT NULL,
  `namelocked_at` bigint(20) NOT NULL,
  `namelocked_by` int(11) NOT NULL,
  PRIMARY KEY (`player_id`),
  KEY `namelocked_by` (`namelocked_by`),
  CONSTRAINT `player_namelocks_ibfk_1` FOREIGN KEY (`player_id`) REFERENCES `players` (`id`) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT `player_namelocks_ibfk_2` FOREIGN KEY (`namelocked_by`) REFERENCES `players` (`id`) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3 COLLATE=utf8mb3_general_ci;

CREATE TABLE `player_spells` (
  `player_id` int(11) NOT NULL,
  `name` varchar(255) NOT NULL,
  KEY `player_id` (`player_id`),
  CONSTRAINT `player_spells_ibfk_1` FOREIGN KEY (`player_id`) REFERENCES `players` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3 COLLATE=utf8mb3_general_ci;

CREATE TABLE `player_storage` (
  `player_id` int(11) NOT NULL DEFAULT 0,
  `key` int(10) unsigned NOT NULL DEFAULT 0,
  `value` int(11) NOT NULL DEFAULT 0,
  PRIMARY KEY (`player_id`,`key`),
  CONSTRAINT `player_storage_ibfk_1` FOREIGN KEY (`player_id`) REFERENCES `players` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3 COLLATE=utf8mb3_general_ci;

CREATE TABLE `players_online` (
  `player_id` int(11) NOT NULL,
  PRIMARY KEY (`player_id`)
) ENGINE=MEMORY DEFAULT CHARSET=utf8mb3 COLLATE=utf8mb3_general_ci;

-- Disconnect protection (data/custom/disconnect).
CREATE TABLE `disconnect_drops` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `account_id` int(11) NOT NULL,
  `time` int(11) NOT NULL,
  `mass` tinyint(1) NOT NULL DEFAULT 0,
  PRIMARY KEY (`id`), KEY `account_time` (`account_id`, `time`), KEY `time` (`time`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3;

CREATE TABLE `disconnect_deaths` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `account_id` int(11) NOT NULL,
  `player_name` varchar(255) NOT NULL,
  `time` int(11) NOT NULL,
  `dropped_at` int(11) NOT NULL,
  `protected` tinyint(1) NOT NULL DEFAULT 0,
  `mass` tinyint(1) NOT NULL DEFAULT 0,
  `reason` varchar(255) NOT NULL DEFAULT '',
  `details` varchar(255) NOT NULL DEFAULT '',
  PRIMARY KEY (`id`), KEY `account_time` (`account_id`, `time`), KEY `dropped_at` (`dropped_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3;

CREATE TABLE `server_config` (
  `config` varchar(50) NOT NULL,
  `value` varchar(256) NOT NULL DEFAULT '',
  PRIMARY KEY (`config`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3 COLLATE=utf8mb3_general_ci;

CREATE TABLE `shop_history` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `account` int(11) NOT NULL,
  `player` int(11) NOT NULL,
  `date` datetime NOT NULL,
  `title` varchar(100) NOT NULL,
  `cost` int(11) NOT NULL,
  `details` text DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `account` (`account`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3 COLLATE=utf8mb3_general_ci;

CREATE TABLE `tile_store` (
  `house_id` int(11) NOT NULL,
  `data` longblob NOT NULL,
  KEY `house_id` (`house_id`),
  CONSTRAINT `tile_store_ibfk_1` FOREIGN KEY (`house_id`) REFERENCES `houses` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3 COLLATE=utf8mb3_general_ci;
SET FOREIGN_KEY_CHECKS=1;

INSERT INTO server_config VALUES ('db_version','0');
INSERT INTO accounts (id,password,type,premdays) VALUES (1,SHA1('1'),5,0),(2,SHA1('2'),1,0);
INSERT INTO players (id,name,account_id,group_id,town_id,posx,posy,posz,cap,conditions,comment,sex,looktype)
 VALUES (1,'Gamemaster on Antigas',1,3,1,32369,32241,7,400,X'','Local developer character',1,75);
-- Official test account 2 / 2: one sample per vocation. Level 8 = arrived from Rookgaard,
-- level 20 = promoted. Health, mana and capacity follow data/XML/vocations.xml.
INSERT INTO players (name,account_id,group_id,level,vocation,health,healthmax,experience,looktype,lookhead,lookbody,looklegs,lookfeet,maglevel,mana,manamax,soul,town_id,posx,posy,posz,conditions,cap,sex,lastlogin,skill_fist,skill_club,skill_sword,skill_axe,skill_dist,skill_shielding,comment) VALUES ('Sample Rookgaard',2,1,1,0,150,150,0,128,78,68,58,95,0,0,0,100,11,32097,32219,7,X'',400,1,0,10,10,10,10,10,10,'Official test sample');
SET @s=LAST_INSERT_ID();
INSERT INTO players (name,account_id,group_id,level,vocation,health,healthmax,experience,looktype,lookhead,lookbody,looklegs,lookfeet,maglevel,mana,manamax,soul,town_id,posx,posy,posz,conditions,cap,sex,lastlogin,skill_fist,skill_club,skill_sword,skill_axe,skill_dist,skill_shielding,comment) VALUES ('Sample Sorcerer',2,1,8,1,185,185,4200,130,78,68,58,95,3,35,35,100,1,32369,32241,7,X'',470,1,1797800000,12,12,12,12,14,15,'Official test sample');
SET @s=LAST_INSERT_ID();
INSERT INTO player_items (player_id,pid,sid,itemtype,count,attributes) VALUES (@s,1,101,3355,1,X''),(@s,3,102,2854,1,X''),(@s,4,103,3361,1,X''),(@s,5,104,3059,1,X''),(@s,7,105,3559,1,X''),(@s,8,106,3552,1,X''),(@s,102,107,3003,1,X''),(@s,102,108,3457,1,X''),(@s,102,109,2920,1,X''),(@s,102,110,3725,10,X''),(@s,102,111,3031,100,X''),(@s,102,112,3198,5,X''),(@s,102,113,3198,5,X''),(@s,102,114,2874,10,X''),(@s,102,115,2874,10,X'');
INSERT INTO player_spells (player_id,name) VALUES (@s,'Energy Beam'),(@s,'Fire Wave'),(@s,'Great Energy Beam'),(@s,'Energy Wave'),(@s,'Ultimate Explosion'),(@s,'Find Person'),(@s,'Light'),(@s,'Light Healing'),(@s,'Magic Rope'),(@s,'Antidote'),(@s,'Intense Healing'),(@s,'Levitate'),(@s,'Force Strike'),(@s,'Energy Strike'),(@s,'Great Light'),(@s,'Magic Shield'),(@s,'Flame Strike'),(@s,'Haste'),(@s,'Ultimate Healing'),(@s,'Strong Haste'),(@s,'Creature Illusion'),(@s,'Summon Creature'),(@s,'Cancel Invisibility'),(@s,'Ultimate Light'),(@s,'Invisible'),(@s,'Poison Field'),(@s,'Light Magic Missile'),(@s,'Heavy Magic Missile'),(@s,'Fire Field'),(@s,'Fireball'),(@s,'Energy Field'),(@s,'Great Fireball'),(@s,'Firebomb'),(@s,'Poison Wall'),(@s,'Explosion'),(@s,'Fire Wall'),(@s,'Energybomb'),(@s,'Energy Wall'),(@s,'Sudden Death'),(@s,'Animate Dead'),(@s,'Destroy Field'),(@s,'Desintegrate'),(@s,'Soulfire'),(@s,'Magic Wall');
INSERT INTO players (name,account_id,group_id,level,vocation,health,healthmax,experience,looktype,lookhead,lookbody,looklegs,lookfeet,maglevel,mana,manamax,soul,town_id,posx,posy,posz,conditions,cap,sex,lastlogin,skill_fist,skill_club,skill_sword,skill_axe,skill_dist,skill_shielding,comment) VALUES ('Sample Druid',2,1,8,2,185,185,4200,133,78,68,58,95,3,35,35,100,1,32369,32241,7,X'',470,1,1797800000,12,12,12,12,14,15,'Official test sample');
SET @s=LAST_INSERT_ID();
INSERT INTO player_items (player_id,pid,sid,itemtype,count,attributes) VALUES (@s,1,101,3355,1,X''),(@s,3,102,2854,1,X''),(@s,4,103,3361,1,X''),(@s,5,104,3059,1,X''),(@s,7,105,3559,1,X''),(@s,8,106,3552,1,X''),(@s,102,107,3003,1,X''),(@s,102,108,3457,1,X''),(@s,102,109,2920,1,X''),(@s,102,110,3725,10,X''),(@s,102,111,3031,100,X''),(@s,102,112,3198,5,X''),(@s,102,113,3152,1,X''),(@s,102,114,3152,1,X''),(@s,102,115,2874,10,X''),(@s,102,116,2874,10,X'');
INSERT INTO player_spells (player_id,name) VALUES (@s,'Heal Friend'),(@s,'Undead Legion'),(@s,'Mass Healing'),(@s,'Poison Storm'),(@s,'Food'),(@s,'Find Person'),(@s,'Light'),(@s,'Light Healing'),(@s,'Magic Rope'),(@s,'Antidote'),(@s,'Intense Healing'),(@s,'Levitate'),(@s,'Force Strike'),(@s,'Energy Strike'),(@s,'Great Light'),(@s,'Magic Shield'),(@s,'Flame Strike'),(@s,'Haste'),(@s,'Ultimate Healing'),(@s,'Strong Haste'),(@s,'Creature Illusion'),(@s,'Summon Creature'),(@s,'Ultimate Light'),(@s,'Invisible'),(@s,'Poison Field'),(@s,'Light Magic Missile'),(@s,'Heavy Magic Missile'),(@s,'Fire Field'),(@s,'Fireball'),(@s,'Energy Field'),(@s,'Great Fireball'),(@s,'Envenom'),(@s,'Poisonbomb'),(@s,'Firebomb'),(@s,'Poison Wall'),(@s,'Explosion'),(@s,'Fire Wall'),(@s,'Energy Wall'),(@s,'Antidote Rune'),(@s,'Intense Healing Rune'),(@s,'Ultimate Healing Rune'),(@s,'Convince Creature'),(@s,'Animate Dead'),(@s,'Chameleon'),(@s,'Destroy Field'),(@s,'Desintegrate'),(@s,'Soulfire'),(@s,'Paralyze');
INSERT INTO players (name,account_id,group_id,level,vocation,health,healthmax,experience,looktype,lookhead,lookbody,looklegs,lookfeet,maglevel,mana,manamax,soul,town_id,posx,posy,posz,conditions,cap,sex,lastlogin,skill_fist,skill_club,skill_sword,skill_axe,skill_dist,skill_shielding,comment) VALUES ('Sample Paladin',2,1,8,3,185,185,4200,129,78,68,58,95,1,35,35,100,1,32369,32241,7,X'',470,1,1797800000,12,15,15,15,30,25,'Official test sample');
SET @s=LAST_INSERT_ID();
INSERT INTO player_items (player_id,pid,sid,itemtype,count,attributes) VALUES (@s,1,101,3352,1,X''),(@s,3,102,2854,1,X''),(@s,4,103,3358,1,X''),(@s,6,104,3350,1,X''),(@s,7,105,3558,1,X''),(@s,8,106,3552,1,X''),(@s,10,107,3447,100,X''),(@s,102,108,3003,1,X''),(@s,102,109,3457,1,X''),(@s,102,110,2920,1,X''),(@s,102,111,3725,10,X''),(@s,102,112,3031,100,X''),(@s,102,113,3277,1,X'');
INSERT INTO player_spells (player_id,name) VALUES (@s,'Food'),(@s,'Find Person'),(@s,'Light'),(@s,'Light Healing'),(@s,'Magic Rope'),(@s,'Antidote'),(@s,'Intense Healing'),(@s,'Levitate'),(@s,'Great Light'),(@s,'Magic Shield'),(@s,'Haste'),(@s,'Ultimate Healing'),(@s,'Invisible'),(@s,'Conjure Arrow'),(@s,'Poisoned Arrow'),(@s,'Explosive Arrow'),(@s,'Conjure Bolt'),(@s,'Light Magic Missile'),(@s,'Heavy Magic Missile'),(@s,'Fireball'),(@s,'Destroy Field'),(@s,'Desintegrate');
INSERT INTO players (name,account_id,group_id,level,vocation,health,healthmax,experience,looktype,lookhead,lookbody,looklegs,lookfeet,maglevel,mana,manamax,soul,town_id,posx,posy,posz,conditions,cap,sex,lastlogin,skill_fist,skill_club,skill_sword,skill_axe,skill_dist,skill_shielding,comment) VALUES ('Sample Knight',2,1,8,4,185,185,4200,131,78,68,58,95,0,35,35,100,1,32369,32241,7,X'',470,1,1797800000,15,30,30,30,15,30,'Official test sample');
SET @s=LAST_INSERT_ID();
INSERT INTO player_items (player_id,pid,sid,itemtype,count,attributes) VALUES (@s,1,101,3354,1,X''),(@s,3,102,2854,1,X''),(@s,4,103,3359,1,X''),(@s,5,104,3409,1,X''),(@s,6,105,3264,1,X''),(@s,7,106,3372,1,X''),(@s,8,107,3552,1,X''),(@s,102,108,3003,1,X''),(@s,102,109,3457,1,X''),(@s,102,110,2920,1,X''),(@s,102,111,3725,10,X''),(@s,102,112,3031,100,X''),(@s,102,113,3286,1,X'');
INSERT INTO player_spells (player_id,name) VALUES (@s,'Berserk'),(@s,'Find Person'),(@s,'Light'),(@s,'Light Healing'),(@s,'Magic Rope'),(@s,'Antidote'),(@s,'Levitate'),(@s,'Great Light'),(@s,'Haste');
INSERT INTO players (name,account_id,group_id,level,vocation,health,healthmax,experience,looktype,lookhead,lookbody,looklegs,lookfeet,maglevel,mana,manamax,soul,town_id,posx,posy,posz,conditions,cap,sex,lastlogin,skill_fist,skill_club,skill_sword,skill_axe,skill_dist,skill_shielding,comment) VALUES ('Sample Master Sorcerer',2,1,20,5,245,245,98800,130,78,68,58,95,20,395,395,100,1,32369,32241,7,X'',590,1,1797800000,15,14,14,14,18,20,'Official test sample');
SET @s=LAST_INSERT_ID();
INSERT INTO player_items (player_id,pid,sid,itemtype,count,attributes) VALUES (@s,1,101,3574,1,X''),(@s,3,102,2854,1,X''),(@s,4,103,3567,1,X''),(@s,5,104,3059,1,X''),(@s,7,105,3362,1,X''),(@s,8,106,3552,1,X''),(@s,102,107,3003,1,X''),(@s,102,108,3457,1,X''),(@s,102,109,2920,1,X''),(@s,102,110,3725,10,X''),(@s,102,111,3031,100,X''),(@s,102,112,3155,1,X''),(@s,102,113,3155,1,X''),(@s,102,114,3155,1,X''),(@s,102,115,3191,2,X''),(@s,102,116,3191,2,X''),(@s,102,117,3160,1,X''),(@s,102,118,3160,1,X''),(@s,102,119,2874,10,X''),(@s,102,120,2874,10,X''),(@s,102,121,2874,10,X''),(@s,102,122,3031,100,X'');
INSERT INTO player_spells (player_id,name) VALUES (@s,'Energy Beam'),(@s,'Fire Wave'),(@s,'Great Energy Beam'),(@s,'Energy Wave'),(@s,'Ultimate Explosion'),(@s,'Find Person'),(@s,'Light'),(@s,'Light Healing'),(@s,'Magic Rope'),(@s,'Antidote'),(@s,'Intense Healing'),(@s,'Levitate'),(@s,'Force Strike'),(@s,'Energy Strike'),(@s,'Great Light'),(@s,'Magic Shield'),(@s,'Flame Strike'),(@s,'Haste'),(@s,'Ultimate Healing'),(@s,'Strong Haste'),(@s,'Creature Illusion'),(@s,'Summon Creature'),(@s,'Cancel Invisibility'),(@s,'Ultimate Light'),(@s,'Invisible'),(@s,'Enchant Staff'),(@s,'Poison Field'),(@s,'Light Magic Missile'),(@s,'Heavy Magic Missile'),(@s,'Fire Field'),(@s,'Fireball'),(@s,'Energy Field'),(@s,'Great Fireball'),(@s,'Firebomb'),(@s,'Poison Wall'),(@s,'Explosion'),(@s,'Fire Wall'),(@s,'Energybomb'),(@s,'Energy Wall'),(@s,'Sudden Death'),(@s,'Animate Dead'),(@s,'Destroy Field'),(@s,'Desintegrate'),(@s,'Soulfire'),(@s,'Magic Wall');
INSERT INTO player_storage (player_id,`key`,value) VALUES (@s,30018,1);
INSERT INTO players (name,account_id,group_id,level,vocation,health,healthmax,experience,looktype,lookhead,lookbody,looklegs,lookfeet,maglevel,mana,manamax,soul,town_id,posx,posy,posz,conditions,cap,sex,lastlogin,skill_fist,skill_club,skill_sword,skill_axe,skill_dist,skill_shielding,comment) VALUES ('Sample Elder Druid',2,1,20,6,245,245,98800,133,78,68,58,95,20,395,395,100,1,32369,32241,7,X'',590,1,1797800000,15,14,14,14,18,20,'Official test sample');
SET @s=LAST_INSERT_ID();
INSERT INTO player_items (player_id,pid,sid,itemtype,count,attributes) VALUES (@s,1,101,3574,1,X''),(@s,3,102,2854,1,X''),(@s,4,103,3567,1,X''),(@s,5,104,3059,1,X''),(@s,7,105,3362,1,X''),(@s,8,106,3552,1,X''),(@s,102,107,3003,1,X''),(@s,102,108,3457,1,X''),(@s,102,109,2920,1,X''),(@s,102,110,3725,10,X''),(@s,102,111,3031,100,X''),(@s,102,112,3155,1,X''),(@s,102,113,3155,1,X''),(@s,102,114,3191,2,X''),(@s,102,115,3191,2,X''),(@s,102,116,3160,1,X''),(@s,102,117,3160,1,X''),(@s,102,118,3160,1,X''),(@s,102,119,2874,10,X''),(@s,102,120,2874,10,X''),(@s,102,121,2874,10,X''),(@s,102,122,3031,100,X'');
INSERT INTO player_spells (player_id,name) VALUES (@s,'Heal Friend'),(@s,'Undead Legion'),(@s,'Mass Healing'),(@s,'Wild Growth'),(@s,'Poison Storm'),(@s,'Food'),(@s,'Find Person'),(@s,'Light'),(@s,'Light Healing'),(@s,'Magic Rope'),(@s,'Antidote'),(@s,'Intense Healing'),(@s,'Levitate'),(@s,'Force Strike'),(@s,'Energy Strike'),(@s,'Great Light'),(@s,'Magic Shield'),(@s,'Flame Strike'),(@s,'Haste'),(@s,'Ultimate Healing'),(@s,'Strong Haste'),(@s,'Creature Illusion'),(@s,'Summon Creature'),(@s,'Ultimate Light'),(@s,'Invisible'),(@s,'Poison Field'),(@s,'Light Magic Missile'),(@s,'Heavy Magic Missile'),(@s,'Fire Field'),(@s,'Fireball'),(@s,'Energy Field'),(@s,'Great Fireball'),(@s,'Envenom'),(@s,'Poisonbomb'),(@s,'Firebomb'),(@s,'Poison Wall'),(@s,'Explosion'),(@s,'Fire Wall'),(@s,'Energy Wall'),(@s,'Antidote Rune'),(@s,'Intense Healing Rune'),(@s,'Ultimate Healing Rune'),(@s,'Convince Creature'),(@s,'Animate Dead'),(@s,'Chameleon'),(@s,'Destroy Field'),(@s,'Desintegrate'),(@s,'Soulfire'),(@s,'Paralyze');
INSERT INTO player_storage (player_id,`key`,value) VALUES (@s,30018,1);
INSERT INTO players (name,account_id,group_id,level,vocation,health,healthmax,experience,looktype,lookhead,lookbody,looklegs,lookfeet,maglevel,mana,manamax,soul,town_id,posx,posy,posz,conditions,cap,sex,lastlogin,skill_fist,skill_club,skill_sword,skill_axe,skill_dist,skill_shielding,comment) VALUES ('Sample Royal Paladin',2,1,20,7,305,305,98800,129,78,68,58,95,8,215,215,100,1,32369,32241,7,X'',710,1,1797800000,15,20,20,20,60,45,'Official test sample');
SET @s=LAST_INSERT_ID();
INSERT INTO player_items (player_id,pid,sid,itemtype,count,attributes) VALUES (@s,1,101,3375,1,X''),(@s,3,102,2854,1,X''),(@s,4,103,3370,1,X''),(@s,6,104,3349,1,X''),(@s,7,105,3557,1,X''),(@s,8,106,3552,1,X''),(@s,10,107,3450,100,X''),(@s,102,108,3003,1,X''),(@s,102,109,3457,1,X''),(@s,102,110,2920,1,X''),(@s,102,111,3725,10,X''),(@s,102,112,3031,100,X''),(@s,102,113,3191,2,X''),(@s,102,114,3191,2,X''),(@s,102,115,3160,1,X''),(@s,102,116,3160,1,X''),(@s,102,117,3031,100,X'');
INSERT INTO player_spells (player_id,name) VALUES (@s,'Food'),(@s,'Find Person'),(@s,'Light'),(@s,'Light Healing'),(@s,'Magic Rope'),(@s,'Antidote'),(@s,'Intense Healing'),(@s,'Levitate'),(@s,'Great Light'),(@s,'Magic Shield'),(@s,'Haste'),(@s,'Ultimate Healing'),(@s,'Invisible'),(@s,'Conjure Arrow'),(@s,'Poisoned Arrow'),(@s,'Explosive Arrow'),(@s,'Conjure Bolt'),(@s,'Power Bolt'),(@s,'Light Magic Missile'),(@s,'Heavy Magic Missile'),(@s,'Fireball'),(@s,'Destroy Field'),(@s,'Desintegrate');
INSERT INTO player_storage (player_id,`key`,value) VALUES (@s,30018,1);
INSERT INTO players (name,account_id,group_id,level,vocation,health,healthmax,experience,looktype,lookhead,lookbody,looklegs,lookfeet,maglevel,mana,manamax,soul,town_id,posx,posy,posz,conditions,cap,sex,lastlogin,skill_fist,skill_club,skill_sword,skill_axe,skill_dist,skill_shielding,comment) VALUES ('Sample Elite Knight',2,1,20,8,365,365,98800,131,78,68,58,95,4,95,95,100,1,32369,32241,7,X'',770,1,1797800000,20,60,60,60,20,55,'Official test sample');
SET @s=LAST_INSERT_ID();
INSERT INTO player_items (player_id,pid,sid,itemtype,count,attributes) VALUES (@s,1,101,3351,1,X''),(@s,3,102,2854,1,X''),(@s,4,103,3370,1,X''),(@s,5,104,3416,1,X''),(@s,6,105,3280,1,X''),(@s,7,106,3371,1,X''),(@s,8,107,3552,1,X''),(@s,102,108,3003,1,X''),(@s,102,109,3457,1,X''),(@s,102,110,2920,1,X''),(@s,102,111,3725,10,X''),(@s,102,112,3031,100,X''),(@s,102,113,3160,1,X''),(@s,102,114,3160,1,X''),(@s,102,115,3160,1,X''),(@s,102,116,3282,1,X''),(@s,102,117,3031,100,X'');
INSERT INTO player_spells (player_id,name) VALUES (@s,'Challenge'),(@s,'Berserk'),(@s,'Find Person'),(@s,'Light'),(@s,'Light Healing'),(@s,'Magic Rope'),(@s,'Antidote'),(@s,'Levitate'),(@s,'Great Light'),(@s,'Haste');
INSERT INTO player_storage (player_id,`key`,value) VALUES (@s,30018,1);
