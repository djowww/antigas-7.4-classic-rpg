// capguard: makes screen captures of the game window come out black.
//
// Windows only accepts SetWindowDisplayAffinity from the process that owns the window,
// so this has to run inside the client. Antigas_gl.exe already imports dbghelp.dll (crash
// reports); this DLL sits next to it under that name, passes every dbghelp function on to
// the real Windows DLL, and protects the windows of its own process.
// No hooks, no network, no access to any other process. Build: build.ps1 (32-bit).
#include <windows.h>
#include <stdio.h>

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

// Keeps checking: the window can be recreated, and re-reading the flag costs nothing.
static DWORD WINAPI guard(LPVOID)
{
    for (;;) {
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