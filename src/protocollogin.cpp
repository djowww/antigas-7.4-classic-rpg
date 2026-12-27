/**
 * Tibia GIMUD Server - a free and open-source MMORPG server emulator
 * Copyright (C) 2017  Alejandro Mujica <alejandrodemujica@gmail.com>
 *
 * This program is free software; you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation; either version 2 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License along
 * with this program; if not, write to the Free Software Foundation, Inc.,
 * 51 Franklin Street, Fifth Floor, Boston, MA 02110-1301 USA.
 */

#include "otpch.h"

#include "protocollogin.h"

#include "networkguard.h"
#include "outputmessage.h"
#include "tasks.h"

#include "configmanager.h"
#include "iologindata.h"
#include "ban.h"
#include "game.h"
#include "scheduler.h"
#include "database.h"
#include "vocation.h"
#include "luascript.h"
#include "tools.h"

extern ConfigManager g_config;
extern Game g_game;
extern Vocations g_vocations;
extern LuaEnvironment g_luaEnvironment;

namespace {

struct CharacterDetails {
	uint16_t level = 1;
	uint16_t lookType = 136;
	uint8_t lookHead = 0;
	uint8_t lookBody = 0;
	uint8_t lookLegs = 0;
	uint8_t lookFeet = 0;
	std::string vocation;
	std::string town;
};

// Accounts with more characters than this get the plain list only, so the
// login reply always fits in one network message.
const size_t maxDetailedCharacters = 50;

uint8_t clampLookColor(int64_t value)
{
	return static_cast<uint8_t>(std::max<int64_t>(0, std::min<int64_t>(132, value)));
}

bool loadCharacterDetails(uint32_t accountId, std::map<std::string, CharacterDetails>& details)
{
	std::ostringstream query;
	query << "SELECT `name`, `level`, `vocation`, `looktype`, `lookhead`, `lookbody`, `looklegs`, `lookfeet`, `town_id` FROM `players` WHERE `account_id` = " << accountId;
	bool success = false;
	DBResult_ptr result = Database::getInstance()->storeQuery(query.str(), &success);
	if (!success || !result) {
		return false;
	}

	do {
		CharacterDetails row;
		row.level = static_cast<uint16_t>(std::max<int64_t>(1, std::min<int64_t>(std::numeric_limits<uint16_t>::max(), result->getNumber<int64_t>("level"))));
		row.lookType = static_cast<uint16_t>(std::max<int64_t>(0, std::min<int64_t>(std::numeric_limits<uint16_t>::max(), result->getNumber<int64_t>("looktype"))));
		row.lookHead = clampLookColor(result->getNumber<int64_t>("lookhead"));
		row.lookBody = clampLookColor(result->getNumber<int64_t>("lookbody"));
		row.lookLegs = clampLookColor(result->getNumber<int64_t>("looklegs"));
		row.lookFeet = clampLookColor(result->getNumber<int64_t>("lookfeet"));

		if (const Vocation* vocation = g_vocations.getVocation(result->getNumber<uint16_t>("vocation"))) {
			row.vocation = vocation->getVocName();
		}
		if (const Town* town = g_game.map.towns.getTown(result->getNumber<uint32_t>("town_id"))) {
			row.town = town->getName();
		}
		details[result->getString("name")] = std::move(row);
	} while (result->next());
	return true;
}

void reportAuthentication(uint32_t ip, AuthenticationStatus status)
{
	if (status == AuthenticationStatus::Success) {
		NetworkGuard::getInstance().onLogin(ip);
	} else if (status == AuthenticationStatus::InvalidCredentials) {
		NetworkGuard::getInstance().onBadRequest(ip);
	}
}

// Rename or delete one character of the account from the character list
// (data/custom/charmanage/lib.lua). The Lua function returns "" when it did
// it, or the message for the player.
std::string luaCharacterAction(uint32_t accountId, const std::string& action, const std::string& name, const std::string& newName)
{
	const std::string unavailable = "This server cannot change characters right now.";
	lua_State* L = g_luaEnvironment.getLuaState();
	if (!L) {
		return unavailable;
	}

	lua_getglobal(L, "onLoginCharacterAction");
	if (!lua_isfunction(L, -1)) {
		lua_pop(L, 1);
		return unavailable;
	}

	if (!g_luaEnvironment.reserveScriptEnv()) {
		lua_pop(L, 1);
		return unavailable;
	}

	lua_pushnumber(L, accountId);
	LuaScriptInterface::pushString(L, action);
	LuaScriptInterface::pushString(L, name);
	LuaScriptInterface::pushString(L, newName);

	std::string answer = unavailable;
	const int size = lua_gettop(L);
	if (LuaScriptInterface::protectedCall(L, 4, 1) != 0) {
		LuaScriptInterface::reportError(nullptr, LuaScriptInterface::getString(L, -1));
	} else if (lua_isstring(L, -1)) {
		answer = LuaScriptInterface::getString(L, -1);
	}
	lua_pop(L, 1);
	if (lua_gettop(L) + 4 + 1 != size) {
		LuaScriptInterface::reportError(nullptr, "Stack size changed!");
	}
	g_luaEnvironment.resetScriptEnv();
	return answer;
}

}

void ProtocolLogin::disconnectClient(const std::string& message)
{
	auto output = OutputMessagePool::getOutputMessage();

	output->addByte(0x0A);
	output->addString(message);
	send(output);

	disconnect();
}

void ProtocolLogin::characterAction(uint32_t accountNumber, const std::string& password, const std::string& action,
                                    const std::string& name, const std::string& newName)
{
	if (g_config.getBoolean(ConfigManager::BLOCK_LOGIN)) {
		disconnectClient(g_config.getString(ConfigManager::BLOCK_LOGIN_TEXT));
		return;
	}

	// Same password check (and failure delay) as the character list; the list
	// that follows checks it again and is what the client shows.
	const uint32_t wait = WrongPasswordGuard::getInstance().getWait(getIP(), accountNumber);
	if (wait != 0) {
		disconnectClient(WrongPasswordGuard::getMessage(wait));
		return;
	}

	AuthenticationResult authentication = IOLoginData::loginserverAuthentication(accountNumber, password);
	const auto failureDelay = getAccountAuthenticationFailureLimiter().processResult(accountNumber, authentication.status);
	reportAuthentication(getIP(), authentication.status);
	WrongPasswordGuard::getInstance().onResult(getIP(), accountNumber, authentication.status);
	if (authentication.status != AuthenticationStatus::Success) {
		const std::string message = authenticationFailureMessage(authentication.status);
		if (failureDelay.count() > 0) {
			SchedulerTask* task = nullptr;
			try {
				const std::shared_ptr<ProtocolLogin> self = std::static_pointer_cast<ProtocolLogin>(shared_from_this());
				task = createSchedulerTask(static_cast<uint32_t>(failureDelay.count()), [self, message]() {
					if (!self->isConnectionExpired()) {
						self->disconnectClient(message);
					}
				});
				if (g_scheduler.addEvent(task) != 0) {
					return;
				}
				task = nullptr;
			} catch (...) {
				delete task;
			}
		}
		disconnectClient(message);
		return;
	}

	const std::string answer = luaCharacterAction(authentication.account.id, action, name, newName);
	if (!answer.empty()) {
		disconnectClient(answer);
		return;
	}
	getCharacterList(accountNumber, password);
}

void ProtocolLogin::getCharacterList(uint32_t accountNumber, const std::string& password)
{
	if (g_config.getBoolean(ConfigManager::BLOCK_LOGIN)) {
		disconnectClient(g_config.getString(ConfigManager::BLOCK_LOGIN_TEXT));
		return;
	}

	const uint32_t wait = WrongPasswordGuard::getInstance().getWait(getIP(), accountNumber);
	if (wait != 0) {
		disconnectClient(WrongPasswordGuard::getMessage(wait));
		return;
	}

	AuthenticationResult authentication = IOLoginData::loginserverAuthentication(accountNumber, password);
	const auto failureDelay = getAccountAuthenticationFailureLimiter().processResult(accountNumber, authentication.status);
	reportAuthentication(getIP(), authentication.status);
	WrongPasswordGuard::getInstance().onResult(getIP(), accountNumber, authentication.status);
	if (authentication.status != AuthenticationStatus::Success) {
		const std::string message = authenticationFailureMessage(authentication.status);
		if (failureDelay.count() > 0) {
			SchedulerTask* task = nullptr;
			try {
				const std::shared_ptr<ProtocolLogin> self = std::static_pointer_cast<ProtocolLogin>(shared_from_this());
				task = createSchedulerTask(static_cast<uint32_t>(failureDelay.count()), [self, message]() {
					if (!self->isConnectionExpired()) {
						self->disconnectClient(message);
					}
				});
				if (g_scheduler.addEvent(task) != 0) {
					return;
				}
				task = nullptr; // addEvent consumes the task when it returns zero
			} catch (...) {
				delete task;
			}
		}
		disconnectClient(message);
		return;
	}
	Account& account = authentication.account;

	auto output = OutputMessagePool::getOutputMessage();

	//Update premium days
	Game::updatePremium(account);

	const std::string& motd = g_config.getString(ConfigManager::MOTD);
	if (!motd.empty()) {
		//Add MOTD
		output->addByte(0x14);

		std::ostringstream ss;
		ss << g_game.getMotdNum() << "\n" << motd;
		output->addString(ss.str());
	}

	uint8_t size = std::min<size_t>(std::numeric_limits<uint8_t>::max(), account.characters.size());

	//Add character details (only for clients that asked; sent before the list so
	//the client has them when the list arrives)
	if (characterDetails && size > 0 && size <= maxDetailedCharacters) {
		std::map<std::string, CharacterDetails> details;
		if (loadCharacterDetails(account.id, details)) {
			output->addByte(0x66);
			output->addByte(size);
			for (uint8_t i = 0; i < size; i++) {
				auto it = details.find(account.characters[i]);
				if (it == details.end()) {
					output->addByte(0x00);
					continue;
				}

				const CharacterDetails& row = it->second;
				output->addByte(0x01);
				output->add<uint16_t>(row.level);
				output->addString(row.vocation);
				output->add<uint16_t>(row.lookType);
				output->addByte(row.lookHead);
				output->addByte(row.lookBody);
				output->addByte(row.lookLegs);
				output->addByte(row.lookFeet);
				output->addString(row.town);
			}
		}
	}

	//Add char list
	output->addByte(0x64);

	output->addByte(size);
	for (uint8_t i = 0; i < size; i++) {
		output->addString(account.characters[i]);
		output->addString(g_config.getString(ConfigManager::SERVER_NAME));
		output->add<uint32_t>(inet_addr(g_config.getString(ConfigManager::IP).c_str()));
		output->add<uint16_t>(g_config.getNumber(ConfigManager::GAME_PORT));
	}

	//Add premium days
	if (g_config.getBoolean(ConfigManager::FREE_PREMIUM)) {
		output->add<uint16_t>(0xFFFF);
	} else {
		output->add<uint16_t>(account.premiumDays);
	}

	send(output);

	disconnect();
}

void ProtocolLogin::onRecvFirstMessage(NetworkMessage& msg)
{
	if (g_game.getGameState() == GAME_STATE_SHUTDOWN) {
		disconnect();
		return;
	}

	msg.skipBytes(2); // client OS

	/*uint16_t version =*/ msg.get<uint16_t>();
	msg.skipBytes(12);

	/*
	 * Skipped bytes:
	 * 4 bytes: protocolVersion
	 * 12 bytes: dat, spr, pic signatures (4 bytes each)
	 */
	
	// Public version marker, not a secret or account authentication factor.
	// Check before RSA decoding so old clients receive a useful update notice.
	if (msg.getString() != "Antigas-26") {
		disconnectClient("Please download Antigas client v26 or newer at https://tibia74.tech");
		return;
	}
	
	const auto rsaStart = msg.getBufferPosition();
	if (!Protocol::RSA_decrypt(msg)) {
		NetworkGuard::getInstance().onBadRequest(getIP());
		disconnect();
		return;
	}

	uint32_t key[4];
	key[0] = msg.get<uint32_t>();
	key[1] = msg.get<uint32_t>();
	key[2] = msg.get<uint32_t>();
	key[3] = msg.get<uint32_t>();
	enableXTEAEncryption();
	setXTEAKey(key);


	if (g_game.getGameState() == GAME_STATE_STARTUP) {
		disconnectClient("Gameworld is starting up. Please wait.");
		return;
	}

	if (g_game.getGameState() == GAME_STATE_MAINTAIN) {
		disconnectClient("Gameworld is under maintenance.\nPlease re-connect in a while.");
		return;
	}
	
	const std::string customMessage = g_config.getString(ConfigManager::BLOCK_LOGIN_TEXT);
	if (g_config.getBoolean(ConfigManager::BLOCK_LOGIN)) {
		disconnectClient(customMessage);
		return;
	}

    uint32_t accountNumber = msg.get<uint32_t>();
	if (!accountNumber) {
		disconnectClient("Invalid account number.");
		return;
	}

	std::string password = msg.getString();
	if (password.empty()) {
		disconnectClient("Invalid password.");
		return;
	}
	
	// Optional client markers after the password. The random RSA padding of
	// clients that send neither does not match them.
	uint16_t markerLength = msg.get<uint16_t>();
	if (markerLength == 5 && msg.getString(5) == "OTCv8") {
		otclientV8 = msg.get<uint16_t>(); // 253, 260, 261, ...
	} else if (markerLength == 4) {
		const std::string marker = msg.getString(4);
		if (marker == "ACL1") {
			characterDetails = true; // Antigas character list v1
		} else if (marker == "ACM1") {
			// Antigas character action: rename or delete from the character
			// list. Only a digest fits in the RSA block; the request follows it
			// in the clear and has to match the digest.
			characterDetails = true;
			const std::string digest = msg.getString();
			const auto rsaEnd = rsaStart + 128;
			if (msg.isOverrun() || msg.getBufferPosition() > rsaEnd || digest.size() != 16) {
				disconnect();
				return;
			}
			msg.skipBytes(static_cast<int16_t>(rsaEnd - msg.getBufferPosition()));
			characterRequest = msg.getString();
			if (characterRequest.empty() || characterRequest.size() > 120 ||
			    transformToSHA1(characterRequest).substr(0, 16) != asLowerCaseString(digest)) {
				disconnectClient("The request was damaged on the way. Please try again.");
				return;
			}
			hasCharacterRequest = true;
		}
	}
	// First packets retain their absolute end; the XTEA cursor helper uses a
	// different length convention and would allow four undeclared bytes here.
	if (msg.isOverrun() || msg.getBufferPosition() > msg.getLength()) {
		disconnect();
		return;
	}

	BanInfo banInfo;
	auto connection = getConnection();
	if (!connection) {
		return;
	}
	const auto ipBan = IOBan::lookupIpBan(connection->getIP(), banInfo);
	if (ipBan == BanLookupResult::Error) {
		disconnectClient("Login temporarily unavailable. Please try again later.");
		return;
	}
	if (ipBan == BanLookupResult::Banned) {
		if (banInfo.reason.empty()) {
			banInfo.reason = "(none)";
		}
		std::ostringstream ss;
		ss << "Your IP has been " << (banInfo.expiresAt > 0 ? "banned until " + formatDateShort(banInfo.expiresAt) : std::string("permanently banned")) << " by " << banInfo.bannedBy << ".\n\nReason specified:\n" << banInfo.reason;
		disconnectClient(ss.str());
		return;
	}

	auto thisPtr = std::static_pointer_cast<ProtocolLogin>(shared_from_this());
	if (hasCharacterRequest) {
		// "rename\nOld Name\nNew Name" or "delete\nName"
		std::vector<std::string> parts;
		std::string::size_type start = 0;
		while (parts.size() < 4) {
			const auto end = characterRequest.find('\n', start);
			parts.push_back(characterRequest.substr(start, end == std::string::npos ? std::string::npos : end - start));
			if (end == std::string::npos) {
				break;
			}
			start = end + 1;
		}
		const std::string action = parts[0];
		const std::string name = parts.size() > 1 ? parts[1] : "";
		const std::string newName = parts.size() > 2 ? parts[2] : "";
		g_dispatcher.addTask(createTask([thisPtr, accountNumber, password, action, name, newName]() {
			thisPtr->characterAction(accountNumber, password, action, name, newName);
		}));
		return;
	}
	g_dispatcher.addTask(createTask(std::bind(&ProtocolLogin::getCharacterList, thisPtr, accountNumber, password)));
}
