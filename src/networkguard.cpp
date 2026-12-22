/**
 * Tibia GIMUD Server - a free and open-source MMORPG server emulator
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
 */

#include "otpch.h"

#include "networkguard.h"

#include "connection.h"
#include "database.h"
#include "game.h"
#include "player.h"
#include "remotelogratelimiter.h"
#include "tools.h"

extern Game g_game;

namespace {

const std::size_t MAX_ADDRESSES = 65536; // of each kind
const uint32_t REFUSALS_BEFORE_BLOCK = 60;
const std::chrono::seconds FIRST_BLOCK(60);
const uint8_t MAX_BLOCK_DOUBLINGS = 4; // up to 16 minutes
const double BAD_REQUEST_COST = 4;
const uint32_t KNOWN_ADDRESS_DAYS = 30;

const uint64_t ATTACK_REFUSALS_PER_CHECK = 100;
const uint32_t QUIET_CHECKS_TO_END = 12; // one minute

double secondsBetween(NetworkGuard::Clock::time_point from, NetworkGuard::Clock::time_point to)
{
	return to > from ? std::chrono::duration<double>(to - from).count() : 0;
}

void tellStaff(const std::string& text)
{
	std::cout << text << std::endl;
	for (const auto& it : g_game.getPlayers()) {
		if (it.second->isAccessPlayer()) {
			it.second->sendTextMessage(MESSAGE_STATUS_CONSOLE_RED, text);
		}
	}
}

void setField(lua_State* L, const char* key, double value)
{
	lua_pushnumber(L, value);
	lua_setfield(L, -2, key);
}

}

constexpr uint32_t NetworkGuard::CHECK_INTERVAL;

NetworkGuard& NetworkGuard::getInstance()
{
	static NetworkGuard guard;
	return guard;
}

void NetworkGuard::configure(const Settings& newSettings)
{
	std::lock_guard<std::mutex> lock(mutex);
	settings = newSettings;
	requestTokens = settings.newRequestsPerSecond * 3;
	requestsRefilledAt = Clock::now();
}

void NetworkGuard::loadKnownAddresses()
{
	std::ostringstream query;
	query << "SELECT `lastip`, MAX(`lastlogin`) AS `seen` FROM `players` WHERE `lastip` <> 0 AND `lastlogin` > "
	      << (time(nullptr) - static_cast<time_t>(KNOWN_ADDRESS_DAYS) * 24 * 60 * 60)
	      << " GROUP BY `lastip` ORDER BY `seen` DESC LIMIT " << MAX_ADDRESSES;
	DBResult_ptr result = Database::getInstance()->storeQuery(query.str());
	if (!result) {
		return;
	}

	const auto now = Clock::now();
	std::lock_guard<std::mutex> lock(mutex);
	do {
		addKnown(result->getNumber<uint32_t>("lastip"), now);
	} while (result->next());
}

NetworkGuard::Address& NetworkGuard::getAddress(uint32_t ip, Clock::time_point now)
{
	auto it = addresses.find(ip);
	if (it != addresses.end()) {
		auto& recent = it->second.known ? recentKnown : recentUnknown;
		recent.splice(recent.end(), recent, it->second.position);
		return it->second;
	}

	if (recentUnknown.size() >= MAX_ADDRESSES) {
		addresses.erase(recentUnknown.front());
		recentUnknown.pop_front();
	}
	Address& address = addresses[ip];
	address.tokens = settings.connectionBurst;
	address.refilledAt = now;
	address.position = recentUnknown.insert(recentUnknown.end(), ip);
	return address;
}

void NetworkGuard::refill(Address& address, Clock::time_point now) const
{
	address.tokens += secondsBetween(address.refilledAt, now) * settings.connectionsPerSecond;
	address.refilledAt = now;
	if (address.tokens >= settings.connectionBurst) {
		address.tokens = settings.connectionBurst;
		address.refusals = 0;
	}
}

void NetworkGuard::addKnown(uint32_t ip, Clock::time_point now)
{
	if (ip == 0) {
		return;
	}
	Address& address = getAddress(ip, now);
	if (address.known) {
		return;
	}
	if (recentKnown.size() >= MAX_ADDRESSES) {
		addresses.erase(recentKnown.front());
		recentKnown.pop_front();
	}
	recentKnown.splice(recentKnown.end(), recentUnknown, address.position);
	address.known = true;
	address.blockedUntil = Clock::time_point();
	address.blocks = 0;
}

bool NetworkGuard::allowConnection(uint32_t ip, Clock::time_point now)
{
	if (ip == 0) {
		return false;
	}

	uint32_t blockSeconds = 0;
	{
		std::lock_guard<std::mutex> lock(mutex);
		Address& address = getAddress(ip, now);
		if (address.blockedUntil > now) {
			++counters.blocked;
			return false;
		}

		refill(address, now);
		if (address.tokens >= 1) {
			address.tokens -= 1;
			++counters.accepted;
			return true;
		}

		++counters.throttled;
		if (address.known || ++address.refusals < REFUSALS_BEFORE_BLOCK) {
			return false;
		}

		const auto duration = FIRST_BLOCK * (1 << address.blocks);
		if (address.blocks < MAX_BLOCK_DOUBLINGS) {
			++address.blocks;
		}
		address.blockedUntil = now + duration;
		address.refusals = 0;
		blockSeconds = static_cast<uint32_t>(duration.count());
	}

	std::uint64_t suppressedMessages = 0;
	if (remoteDiagnosticLogRateLimiter().allow(suppressedMessages)) {
		std::cout << "[NetworkGuard] " << convertIPToString(ip) << " blocked for " << blockSeconds << " seconds: too many connections." << std::endl;
	}
	return false;
}

bool NetworkGuard::allowRequest(uint32_t ip, Clock::time_point now)
{
	std::lock_guard<std::mutex> lock(mutex);
	auto it = addresses.find(ip);
	if (it != addresses.end() && it->second.known) {
		return true;
	}

	requestTokens = std::min(settings.newRequestsPerSecond * 3,
	                         requestTokens + secondsBetween(requestsRefilledAt, now) * settings.newRequestsPerSecond);
	requestsRefilledAt = now;
	if (requestTokens < 1) {
		++counters.requests;
		return false;
	}
	requestTokens -= 1;
	return true;
}

void NetworkGuard::onLogin(uint32_t ip)
{
	std::lock_guard<std::mutex> lock(mutex);
	addKnown(ip, Clock::now());
}

void NetworkGuard::onBadRequest(uint32_t ip, Clock::time_point now)
{
	if (ip == 0) {
		return;
	}
	std::lock_guard<std::mutex> lock(mutex);
	Address& address = getAddress(ip, now);
	refill(address, now);
	address.tokens = std::max(address.tokens - BAD_REQUEST_COST, -settings.connectionBurst);
}

bool NetworkGuard::isKnown(uint32_t ip) const
{
	std::lock_guard<std::mutex> lock(mutex);
	auto it = addresses.find(ip);
	return it != addresses.end() && it->second.known;
}

std::size_t NetworkGuard::countBlocked(Clock::time_point now) const
{
	std::lock_guard<std::mutex> lock(mutex);
	return std::count_if(addresses.begin(), addresses.end(), [now](const std::pair<const uint32_t, Address>& entry) {
		return entry.second.blockedUntil > now;
	});
}

void NetworkGuard::check()
{
	const auto now = Clock::now();
	const uint64_t refused = counters.refused();
	const uint64_t recent = refused - refusedAtLastCheck;
	refusedAtLastCheck = refused;

	if (recent >= ATTACK_REFUSALS_PER_CHECK) {
		quietChecks = 0;
		if (!underAttack) {
			underAttack = true;
			++attacks;
			attackStartedAt = now;
			refusedAtStart = refused - recent;
			std::ostringstream text;
			text << "[NetworkGuard] Connection flood started: " << recent << " connections refused in "
			     << CHECK_INTERVAL / 1000 << " seconds. Use /netguard for details.";
			tellStaff(text.str());
		}
	} else if (underAttack && ++quietChecks >= QUIET_CHECKS_TO_END) {
		underAttack = false;
		std::ostringstream text;
		text << "[NetworkGuard] Connection flood ended after "
		     << static_cast<uint64_t>(secondsBetween(attackStartedAt, now)) / 60 << " minutes: "
		     << refused - refusedAtStart << " connections refused.";
		tellStaff(text.str());
	}
}

int NetworkGuard::luaGetStats(lua_State* L)
{
	// getNetworkGuardStats() -> table, counters since the server started
	NetworkGuard& guard = getInstance();
	const auto now = Clock::now();
	const std::size_t blockedAddresses = guard.countBlocked(now);
	const ConnectionManager::Usage usage = ConnectionManager::getInstance().getUsage();

	lua_createtable(L, 0, 14);
	setField(L, "accepted", guard.counters.accepted);
	setField(L, "throttled", guard.counters.throttled);
	setField(L, "blocked", guard.counters.blocked);
	setField(L, "requests", guard.counters.requests);
	setField(L, "crowded", guard.counters.crowded);
	setField(L, "silent", guard.counters.silent);
	setField(L, "blockedAddresses", blockedAddresses);
	setField(L, "connections", usage.open);
	setField(L, "maxConnections", usage.limit);
	setField(L, "waiting", usage.waiting);
	setField(L, "attacks", guard.attacks);
	setField(L, "attackSeconds", guard.underAttack ? secondsBetween(guard.attackStartedAt, now) : 0);
	{
		std::lock_guard<std::mutex> lock(guard.mutex);
		setField(L, "knownAddresses", guard.recentKnown.size());
	}
	return 1;
}

void NetworkGuard::registerLua(lua_State* L)
{
	lua_register(L, "getNetworkGuardStats", NetworkGuard::luaGetStats);
}
