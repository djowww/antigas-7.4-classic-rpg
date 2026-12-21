// capguard: makes screen captures of the game window come out black, and closes
// the game while a known bot runs on the computer.
//
// Windows only accepts SetWindowDisplayAffinity from the process that owns the window,
// so this has to run inside the client. Antigas_gl.exe already imports dbghelp.dll (crash
// reports); this DLL sits next to it under that name, passes every dbghelp function on to
// the real Windows DLL, and protects the windows of its own process.
// The bot check reads only process names (like Task Manager) and the list of libraries
// loaded in this process. It does not depend on the launcher, so it also works when
// Antigas_gl.exe is opened without the launcher.
// It also opens the Guardian session the launcher used to open alone (src/guardian.cpp on the
// server): it asks the game server for a token, keeps it alive and leaves it in
// guardian-<pid>.session for the client module game_guardian, which sends it after login.
// The server drops players without a session, so a client without this DLL cannot play.
// No hooks, no access to any other process. Build: build.ps1 (32-bit).
#include <winsock2.h>
#include <ws2tcpip.h>
#include <windows.h>
#include <tlhelp32.h>
#include <stdio.h>
#include <string.h>
#include <stdlib.h>

static HMODULE g_real;

// Called by the generated stubs (exports.inc) the first time each function is used.
extern "C" FARPROC __cdecl capguard_resolve(const char* name)
{
    if (!g_real) {
        char path[MAX_PATH + 16];
        UINT n = GetSystemDirectoryA(path, MAX_PATH);
        if (n && n < MAX_PATH) {
            lstrcatA(path, "\\dbghelp.dll");
            g_real = LoadLibraryA(path);
        }
    }
    FARPROC p = g_real ? GetProcAddress(g_real, name) : NULL;
    if (!p) {
        OutputDebugStringA("capguard: dbghelp function not available\n");
        TerminateProcess(GetCurrentProcess(), 0xC0000139);
    }
    return p;
}

#include "exports.inc"

// Only with the environment variable CAPGUARD_LOG set: %TEMP%\capguard.log.
static void log_line(HWND h, BOOL ok, DWORD err, DWORD affinity)
{
    if (!GetEnvironmentVariableA("CAPGUARD_LOG", NULL, 0)) return;
    char path[MAX_PATH + 16];
    DWORD n = GetTempPathA(MAX_PATH, path);
    if (!n || n >= MAX_PATH) return;
    lstrcatA(path, "capguard.log");
    FILE* f = NULL;
    if (fopen_s(&f, path, "a") || !f) return;
    SYSTEMTIME t; GetLocalTime(&t);
    fprintf(f, "%04d-%02d-%02d %02d:%02d:%02d pid=%lu hwnd=%p set=%d error=%lu affinity=%lu\n",
        t.wYear, t.wMonth, t.wDay, t.wHour, t.wMinute, t.wSecond,
        GetCurrentProcessId(), (void*)h, ok, err, affinity);
    fclose(f);
}

static HWND g_lastFailed;

static BOOL CALLBACK protect(HWND h, LPARAM)
{
    DWORD pid = 0;
    GetWindowThreadProcessId(h, &pid);
    if (pid != GetCurrentProcessId() || !IsWindowVisible(h)) return TRUE;
    DWORD now = 0;
    if (GetWindowDisplayAffinity(h, &now) && now == WDA_MONITOR) return TRUE;
    BOOL ok = SetWindowDisplayAffinity(h, WDA_MONITOR);
    DWORD err = ok ? 0 : GetLastError();
    GetWindowDisplayAffinity(h, &now);
    if (ok || g_lastFailed != h) log_line(h, ok, err, now);
    g_lastFailed = ok ? NULL : h;
    return TRUE;
}

// ---- bot check -----------------------------------------------------------------------
// The bots of launcher/AntigasLauncher/ProcessScanner.cs (BotProcesses) and, since v150, macro
// tools too (AutoHotkey, X-Mouse Button Control, Auto Recorder and similar). The launcher and
// the server only note macro tools; the client closes the game while one is open.
struct BotName { const char* name; bool prefix; const char* label; };
static const BotName kBots[] = {
    { "elfbot", true, "ElfBot" }, { "bbot", false, "BBot" }, { "windbot", true, "WindBot" },
    { "ibot", false, "iBot" }, { "magebot", true, "MageBot" }, { "tibiaauto", true, "Tibia Auto" },
    { "tibiabot", true, "TibiaBot" }, { "neobot", true, "NeoBot" }, { "redbot", true, "RedBot" },
    { "blackd", false, "Blackd Proxy" }, { "blackdproxy", true, "Blackd Proxy" }, { "xenobot", true, "XenoBot" }, { "rifbot", true, "RifBot" },
    { "candybot", true, "CandyBot" }, { "cheatengine", true, "Cheat Engine" },
    { "otclientbot", true, "OTClient bot" }, { "kingbot", true, "KingBot" },
    { "riftbot", true, "RiftBot" }, { "tibiang", true, "TibiaNG" }, { "ngbot", true, "NG Bot" },
    // Macro, mouse and recording tools.
    { "xmouse", true, "X-Mouse Button Control" }, { "autorecorder", true, "Auto Recorder" },
    { "automouse", true, "Auto Mouse Recorder" }, { "mouserecorder", true, "Mouse Recorder" },
    { "macro", true, "a macro tool" }, { "autohotkey", true, "AutoHotkey" },
    { "tinytask", true, "TinyTask" }, { "pulover", true, "Pulover's Macro Creator" },
    { "uopilot", true, "UoPilot" }, { "autoit3", true, "AutoIt" },
    { "ghostmouse", true, "GhostMouse" }, { "autoclicker", true, "Auto Clicker" },
    { "opautoclicker", true, "OP Auto Clicker" },
};
// Words in the file name of a library loaded into the game from outside the client
// and Windows folders (launcher: BotLibrary).
static const char* const kLibraryWords[] = { "bot", "cheat", "inject", "speedhack", "trainer" };

// Lower case letters and digits only, without the extension: "Cheat Engine.exe" -> "cheatengine".
static void normalize(const wchar_t* in, char* out, size_t size)
{
    size_t n = 0;
    const wchar_t* dot = wcsrchr(in, L'.');
    for (const wchar_t* c = in; *c && c != dot && n + 1 < size; ++c) {
        wchar_t w = *c;
        if (w >= L'A' && w <= L'Z') w = w - L'A' + L'a';
        if ((w >= L'a' && w <= L'z') || (w >= L'0' && w <= L'9')) out[n++] = (char)w;
    }
    out[n] = 0;
}

static const char* botProcess(const char* name)
{
    for (const BotName& b : kBots) {
        size_t len = strlen(b.name);
        if (b.prefix ? strncmp(name, b.name, len) == 0 : strcmp(name, b.name) == 0) return b.label;
    }
    return NULL;
}

static bool startsWithI(const wchar_t* text, const wchar_t* prefix)
{
    size_t n = wcslen(prefix);
    return n > 0 && _wcsnicmp(text, prefix, n) == 0;
}

static wchar_t g_clientDir[MAX_PATH + 1];
static wchar_t g_windowsDir[MAX_PATH + 1];

static void initFolders()
{
    DWORD n = GetModuleFileNameW(NULL, g_clientDir, MAX_PATH);
    if (n && n < MAX_PATH) {
        wchar_t* slash = wcsrchr(g_clientDir, L'\\');
        if (slash) slash[1] = 0;
    } else {
        g_clientDir[0] = 0;
    }
    UINT w = GetWindowsDirectoryW(g_windowsDir, MAX_PATH - 1);
    if (w && w < MAX_PATH - 1) lstrcatW(g_windowsDir, L"\\");
    else g_windowsDir[0] = 0;
}

// Writes the name of what was found into found (UTF-16) and returns true.
static bool findBot(wchar_t* found, size_t size)
{
    if (IsDebuggerPresent()) {
        lstrcpynW(found, L"a debugger", (int)size);
        return true;
    }

    HANDLE snap = CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
    if (snap != INVALID_HANDLE_VALUE) {
        PROCESSENTRY32W pe; pe.dwSize = sizeof(pe);
        for (BOOL ok = Process32FirstW(snap, &pe); ok; ok = Process32NextW(snap, &pe)) {
            char name[64];
            normalize(pe.szExeFile, name, sizeof(name));
            if (const char* label = botProcess(name)) {
                CloseHandle(snap);
                // "AutoHotkey (AutoHotkey64.exe)": the player sees which program to close.
                wchar_t text[96];
                MultiByteToWideChar(CP_ACP, 0, label, -1, text, _countof(text));
                _snwprintf_s(found, size, _TRUNCATE, L"%ls (%ls)", text, pe.szExeFile);
                return true;
            }
        }
        CloseHandle(snap);
    }

    snap = CreateToolhelp32Snapshot(TH32CS_SNAPMODULE | TH32CS_SNAPMODULE32, GetCurrentProcessId());
    if (snap != INVALID_HANDLE_VALUE) {
        MODULEENTRY32W me; me.dwSize = sizeof(me);
        for (BOOL ok = Module32FirstW(snap, &me); ok; ok = Module32NextW(snap, &me)) {
            if (startsWithI(me.szExePath, g_clientDir) || startsWithI(me.szExePath, g_windowsDir)) continue;
            char name[64];
            normalize(me.szModule, name, sizeof(name));
            for (const char* word : kLibraryWords) {
                if (strstr(name, word)) {
                    CloseHandle(snap);
                    lstrcpynW(found, me.szModule, (int)size);
                    return true;
                }
            }
        }
        CloseHandle(snap);
    }
    return false;
}

static BOOL CALLBACK hideOwn(HWND h, LPARAM)
{
    DWORD pid = 0;
    GetWindowThreadProcessId(h, &pid);
    if (pid == GetCurrentProcessId() && IsWindowVisible(h)) ShowWindow(h, SW_HIDE);
    return TRUE;
}

// The message box only blocks this thread: the game would stay connected behind the
// hidden window (and a bot with it) for as long as nobody clicks OK.
static DWORD WINAPI closeLater(LPVOID)
{
    Sleep(10000);
    TerminateProcess(GetCurrentProcess(), 0);
    return 0;
}

static void refuse(const wchar_t* what)
{
    if (GetEnvironmentVariableA("CAPGUARD_LOG", NULL, 0)) {
        char path[MAX_PATH + 16];
        DWORD n = GetTempPathA(MAX_PATH, path);
        FILE* f = NULL;
        if (n && n < MAX_PATH && (lstrcatA(path, "capguard.log"), !fopen_s(&f, path, "a")) && f) {
            fprintf(f, "pid=%lu closed: %ls\n", GetCurrentProcessId(), what);
            fclose(f);
        }
    }
    HANDLE t = CreateThread(NULL, 0, closeLater, NULL, 0, NULL);
    if (t) CloseHandle(t);
    else TerminateProcess(GetCurrentProcess(), 0);
    // The game window is borderless fullscreen and would cover the message.
    EnumWindows(hideOwn, 0);
    wchar_t text[512];
    _snwprintf_s(text, _countof(text), _TRUNCATE,
        L"Antigas was closed because %ls is running on this computer.\n\n"
        L"Bots and cheat tools are not allowed. Close it and open the game again.\n"
        L"The game closes by itself in a few seconds.", what);
    MessageBoxW(NULL, text, L"Antigas", MB_OK | MB_ICONWARNING | MB_TOPMOST | MB_SETFOREGROUND);
    TerminateProcess(GetCurrentProcess(), 0);
}

// ---- Guardian session ----------------------------------------------------------------
// The same requests as launcher/AntigasLauncher/GuardianClient.cs, on the status port of
// the server the client logs in to (first entry of Servers in init.lua).
static const int kTokenLength = 32;

// Finds a line like `  Name = "host:port:version"` after "Servers" in init.lua.
static bool readEndpoint(char* host, size_t hostSize, char* port, size_t portSize)
{
    wchar_t path[MAX_PATH + 16];
    lstrcpynW(path, g_clientDir, MAX_PATH);
    lstrcatW(path, L"init.lua");
    HANDLE f = CreateFileW(path, GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE, NULL, OPEN_EXISTING, 0, NULL);
    if (f == INVALID_HANDLE_VALUE) return false;
    static char text[256 * 1024];
    DWORD size = 0;
    BOOL ok = ReadFile(f, text, sizeof(text) - 1, &size, NULL);
    CloseHandle(f);
    if (!ok) return false;
    text[size] = 0;
    const char* line = strstr(text, "Servers");
    if (!line) return false;
    for (line = strchr(line, '\n'); line; line = strchr(line, '\n')) {
        const char* c = ++line;
        while (*c == ' ' || *c == '\t') ++c;
        if (!((*c >= 'A' && *c <= 'Z') || (*c >= 'a' && *c <= 'z') || *c == '_')) continue;
        while ((*c >= 'A' && *c <= 'Z') || (*c >= 'a' && *c <= 'z') || (*c >= '0' && *c <= '9') || *c == '_') ++c;
        while (*c == ' ' || *c == '\t') ++c;
        if (*c++ != '=') continue;
        while (*c == ' ' || *c == '\t') ++c;
        if (*c++ != '"') continue;
        size_t n = 0;
        while (((*c >= 'A' && *c <= 'Z') || (*c >= 'a' && *c <= 'z') || (*c >= '0' && *c <= '9') || *c == '.' || *c == '-') && n + 1 < hostSize)
            host[n++] = *c++;
        host[n] = 0;
        if (n == 0 || *c++ != ':') continue;
        n = 0;
        while (*c >= '0' && *c <= '9' && n + 1 < portSize) port[n++] = *c++;
        port[n] = 0;
        if (n == 0 || *c != ':') continue;
        return true;
    }
    return false;
}

// Sends one request and reads the answer (the server closes the connection after it).
static int exchange(const char* host, const char* port, const unsigned char* body, int bodySize, unsigned char* answer, int answerSize)
{
    addrinfo hints = {}, *list = NULL;
    hints.ai_family = AF_INET;
    hints.ai_socktype = SOCK_STREAM;
    hints.ai_protocol = IPPROTO_TCP;
    if (getaddrinfo(host, port, &hints, &list) || !list) return -1;
    SOCKET s = socket(list->ai_family, list->ai_socktype, list->ai_protocol);
    int total = -1;
    if (s != INVALID_SOCKET) {
        DWORD timeout = 6000;
        setsockopt(s, SOL_SOCKET, SO_RCVTIMEO, (const char*)&timeout, sizeof(timeout));
        setsockopt(s, SOL_SOCKET, SO_SNDTIMEO, (const char*)&timeout, sizeof(timeout));
        if (connect(s, list->ai_addr, (int)list->ai_addrlen) == 0) {
            // Packet: length (2 bytes), protocol 0xFF (status), then the request.
            unsigned char packet[512];
            int size = 3 + bodySize;
            packet[0] = (unsigned char)((1 + bodySize) & 0xFF);
            packet[1] = (unsigned char)((1 + bodySize) >> 8);
            packet[2] = 0xFF;
            memcpy(packet + 3, body, bodySize);
            if (send(s, (const char*)packet, size, 0) == size) {
                total = 0;
                while (total < answerSize) {
                    int r = recv(s, (char*)answer + total, answerSize - total, 0);
                    if (r <= 0) break;
                    total += r;
                }
            }
        }
        closesocket(s);
    }
    freeaddrinfo(list);
    return total;
}

static const char kDetail[] = "client";

// New session: writes the token (32 hex digits) and returns the heartbeat interval in seconds.
static int issueSession(const char* host, const char* port, char* token)
{
    unsigned char body[16 + sizeof(kDetail)];
    int n = 0;
    body[n++] = 'G'; body[n++] = 1;
    body[n++] = 0; body[n++] = 0; // launcher version 0: the session comes from the client itself
    body[n++] = 0; body[n++] = 0; // client version
    body[n++] = 0;                // flags: nothing found (a bot closes the game instead)
    body[n++] = (unsigned char)(sizeof(kDetail) - 1); body[n++] = 0;
    memcpy(body + n, kDetail, sizeof(kDetail) - 1); n += sizeof(kDetail) - 1;
    unsigned char answer[64];
    int got = exchange(host, port, body, n, answer, sizeof(answer));
    if (got < 7 + kTokenLength || answer[0] != 'G' || answer[1] != 1 || answer[2] != 0) return 0;
    for (int i = 0; i < kTokenLength; ++i) {
        char c = (char)answer[7 + i];
        if (!((c >= '0' && c <= '9') || (c >= 'a' && c <= 'f'))) return 0;
        token[i] = c;
    }
    token[kTokenLength] = 0;
    int interval = answer[5] | (answer[6] << 8);
    return interval < 15 ? 15 : interval > 600 ? 600 : interval;
}

// 1: alive, 0: the server no longer knows the token, -1: no answer.
static int heartbeat(const char* host, const char* port, const char* token)
{
    unsigned char body[16 + kTokenLength + sizeof(kDetail)];
    int n = 0;
    body[n++] = 'G'; body[n++] = 2;
    body[n++] = kTokenLength; body[n++] = 0;
    memcpy(body + n, token, kTokenLength); n += kTokenLength;
    body[n++] = 0;
    body[n++] = (unsigned char)(sizeof(kDetail) - 1); body[n++] = 0;
    memcpy(body + n, kDetail, sizeof(kDetail) - 1); n += sizeof(kDetail) - 1;
    unsigned char answer[16];
    int got = exchange(host, port, body, n, answer, sizeof(answer));
    if (got < 3 || answer[0] != 'G' || answer[1] != 2) return -1;
    return answer[2] == 0 ? 1 : 0;
}

static void sessionPath(wchar_t* path, DWORD pid)
{
    _snwprintf_s(path, MAX_PATH + 32, _TRUNCATE, L"%lsguardian-%lu.session", g_clientDir, pid);
}

static void writeToken(const char* token)
{
    wchar_t path[MAX_PATH + 32], temp[MAX_PATH + 40];
    sessionPath(path, GetCurrentProcessId());
    _snwprintf_s(temp, _countof(temp), _TRUNCATE, L"%ls.tmp", path);
    HANDLE f = CreateFileW(temp, GENERIC_WRITE, 0, NULL, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, NULL);
    if (f == INVALID_HANDLE_VALUE) return;
    DWORD written = 0;
    BOOL ok = WriteFile(f, token, kTokenLength, &written, NULL) && written == (DWORD)kTokenLength;
    CloseHandle(f);
    if (ok) MoveFileExW(temp, path, MOVEFILE_REPLACE_EXISTING);
    else DeleteFileW(temp);
}

// Files of clients that are no longer running (a closed game leaves its file behind).
static void removeOldTokens()
{
    wchar_t pattern[MAX_PATH + 32];
    _snwprintf_s(pattern, _countof(pattern), _TRUNCATE, L"%lsguardian-*.session*", g_clientDir);
    WIN32_FIND_DATAW fd;
    HANDLE find = FindFirstFileW(pattern, &fd);
    if (find == INVALID_HANDLE_VALUE) return;
    do {
        DWORD pid = wcstoul(fd.cFileName + 9, NULL, 10);
        if (pid == GetCurrentProcessId()) continue;
        HANDLE p = pid ? OpenProcess(SYNCHRONIZE, FALSE, pid) : NULL;
        bool running = p && WaitForSingleObject(p, 0) == WAIT_TIMEOUT;
        if (p) CloseHandle(p);
        if (!running) {
            wchar_t path[MAX_PATH + 32];
            _snwprintf_s(path, _countof(path), _TRUNCATE, L"%ls%ls", g_clientDir, fd.cFileName);
            DeleteFileW(path);
        }
    } while (FindNextFileW(find, &fd));
    FindClose(find);
}

static DWORD WINAPI guardianSession(LPVOID)
{
    char host[254], port[8];
    if (!readEndpoint(host, sizeof(host), port, sizeof(port))) return 0;
    WSADATA wsa;
    if (WSAStartup(MAKEWORD(2, 2), &wsa)) return 0;
    removeOldTokens();
    char token[kTokenLength + 1] = {};
    int interval = 60;
    for (;;) {
        if (!token[0]) {
            int got = issueSession(host, port, token);
            if (!got) { Sleep(10000); continue; } // server down or busy: try again
            interval = got;
            writeToken(token); // game_guardian sends the new token, also in the middle of a game
        } else if (heartbeat(host, port, token) == 0) {
            token[0] = 0; // the server restarted or forgot the session
            continue;
        }
        Sleep(interval * 1000);
    }
}

// Keeps checking: the window can be recreated, and re-reading the flag costs nothing.
// Bots are looked for every 3 s (a process list takes about a millisecond).
static DWORD WINAPI guard(LPVOID)
{
    initFolders();
    HANDLE t = CreateThread(NULL, 0, guardianSession, NULL, 0, NULL);
    if (t) CloseHandle(t);
    for (unsigned tick = 0;; ++tick) {
        if (tick % 6 == 0) {
            wchar_t found[MAX_PATH + 1];
            if (findBot(found, _countof(found))) refuse(found);
        }
        EnumWindows(protect, 0);
        Sleep(500);
    }
}

BOOL WINAPI DllMain(HINSTANCE self, DWORD reason, LPVOID)
{
    if (reason == DLL_PROCESS_ATTACH) {
        DisableThreadLibraryCalls(self);
        HANDLE t = CreateThread(NULL, 0, guard, NULL, 0, NULL);
        if (t) CloseHandle(t);
    }
    return TRUE;
}