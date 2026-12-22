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

#ifndef FS_NETWORKGUARD_H_5C1E7A90B24D4F0E9A6D3B8F27C415AD
#define FS_NETWORKGUARD_H_5C1E7A90B24D4F0E9A6D3B8F27C415AD

#include <lua.hpp>

#include <atomic>
#include <chrono>
#include <cstdint>
#include <list>
#include <mutex>
#include <unordered_map>

// Keeps the login and game ports usable during a flood of connections, logins
// or status queries. Two rules drive it:
//
// - Every address has an allowance of new connections (a token bucket). An
//   address that keeps going far over it is blocked for a while.
// - An address where somebody logged in with the right password in the last 30
//   days is "known". The other addresses share one allowance of requests per
//   second, so a botnet uses up that allowance and not the one of the players.
//
// Only new connections are limited: nobody already playing is disconnected, and
// a known address (which may be a shared one) is slowed down but never blocked.
//
// The network thread asks, the dispatcher thread reports logins and logs.
class NetworkGuard
{
	public:
		typedef std::chrono::steady_clock Clock;

		struct Settings {
			double connectionBurst = 40;     // connections an address may open at once
			double connectionsPerSecond = 3; // and how fast that allowance comes back
			double newRequestsPerSecond = 300; // logins and queries of all the unknown addresses together
		};

		struct Counters {
			std::atomic<uint64_t> accepted{0};
			std::atomic<uint64_t> throttled{0};     // over the allowance of the address
			std::atomic<uint64_t> blocked{0};       // address blocked for a while
			std::atomic<uint64_t> requests{0};      // over the shared allowance of unknown addresses
			std::atomic<uint64_t> crowded{0};       // too many connections open
			std::atomic<uint64_t> silent{0};        // idle connection closed to make room

			uint64_t refused() const {
				return throttled + blocked + requests + crowded + silent;
			}
		};

		static NetworkGuard& getInstance();

		void configure(const Settings& newSettings);

		// Reads the addresses of the characters that logged in recently.
		void loadKnownAddresses();

		// A new connection of this address may be served.
		bool allowConnection(uint32_t ip, Clock::time_point now = Clock::now());
		// The first packet of a connection may be processed (decryption, database).
		bool allowRequest(uint32_t ip, Clock::time_point now = Clock::now());

		void onLogin(uint32_t ip);
		// Wrong password or a packet no client sends: costs extra allowance.
		void onBadRequest(uint32_t ip, Clock::time_point now = Clock::now());
		bool isKnown(uint32_t ip) const;

		Counters counters;

		// Dispatcher thread, every CHECK_INTERVAL: logs and tells the staff when an attack starts and ends.
		void check();
		static constexpr uint32_t CHECK_INTERVAL = 5000;

		static void registerLua(lua_State* L);

	private:
		struct Address {
			double tokens = 0;
			Clock::time_point refilledAt;
			Clock::time_point blockedUntil;
			uint32_t refusals = 0; // since the allowance was last full
			uint8_t blocks = 0;
			bool known = false;
			std::list<uint32_t>::iterator position;
		};

		NetworkGuard() = default;

		Address& getAddress(uint32_t ip, Clock::time_point now);
		void refill(Address& address, Clock::time_point now) const;
		void addKnown(uint32_t ip, Clock::time_point now);
		std::size_t countBlocked(Clock::time_point now) const;

		static int luaGetStats(lua_State* L);

		mutable std::mutex mutex;
		Settings settings;
		std::unordered_map<uint32_t, Address> addresses;
		// Least recently seen first; the known ones have their own list so that a
		// flood of new addresses never pushes them out.
		std::list<uint32_t> recentUnknown;
		std::list<uint32_t> recentKnown;

		double requestTokens = 0;
		Clock::time_point requestsRefilledAt;

		// Dispatcher thread only.
		bool underAttack = false;
		uint32_t quietChecks = 0;
		uint64_t refusedAtLastCheck = 0;
		uint64_t refusedAtStart = 0;
		uint64_t attacks = 0;
		Clock::time_point attackStartedAt;
};

#endif
