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
// No hooks, no network, no access to any other process. Build: build.ps1 (32-bit).
#include <windows.h>
#include <tlhelp32.h>
#include <stdio.h>
#include <string.h>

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

// Keeps checking: the window can be recreated, and re-reading the flag costs nothing.
// Bots are looked for every 3 s (a process list takes about a millisecond).
static DWORD WINAPI guard(LPVOID)
{
    initFolders();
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