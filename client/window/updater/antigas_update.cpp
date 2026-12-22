// Antigas_update.exe: installs a client update that the game (modules/updater) downloaded.
//
// The game cannot write to its own folder, so it stores the new files in its data folder
// (%APPDATA%\OTClientV8\<name>\antigas-update), copies this program next to them, starts it
// and closes. This program then:
//   1. finds the game folder from the process id the game left in request.txt and waits for it to close;
//   2. checks the ECDSA signature of the new client.files.json with the pinned release key
//      (the same key and format as tools/ReleaseSigner "sign-files");
//   3. checks the size and SHA-256 of every file of the new list, downloaded or already installed;
//      (files that do not match are listed in repair.txt and the game downloads them again, once);
//   4. only if everything matches, copies the files into the game folder (init.lua and
//      client.files.json last, so an interrupted copy is simply done again next time),
//      deletes files the new version no longer ships and opens the game again.
// Files that fail any check are never copied, so files dropped in the data folder by
// anything else cannot reach the game folder through here.
#define WIN32_LEAN_AND_MEAN
#define _CRT_SECURE_NO_WARNINGS
#include <windows.h>
#include <bcrypt.h>
#include <wincrypt.h>
#include <string>
#include <vector>
#include <algorithm>

#pragma comment(lib, "bcrypt.lib")
#pragma comment(lib, "crypt32.lib")
#pragma comment(lib, "user32.lib")

#ifndef ANTIGAS_RELEASE_KEY
#define ANTIGAS_RELEASE_KEY "MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAELyhqZ/vlL8gMrlo3VHBmfALsf3k/RZaJyErvum5sJjUFabJRQqVtzn4j9JqR/iYgU5VRyuKiG0tRP6pCo4btJg=="
#endif

static const char kPrefix[] = "ANTIGAS-CLIENT-FILES-V1";
static const char kAlgorithm[] = "ECDSA-P256-SHA256-P1363";
static const wchar_t kListName[] = L"client.files.json";
static const wchar_t kOldSuffix[] = L".antigas-old";

struct Entry { std::string path; long long size = -1; std::string sha256; };
struct List { long long version = -1; std::string algorithm, signature; std::vector<Entry> files; };

static std::wstring g_log;

static void note(const std::wstring& line) { g_log += line; g_log += L"\r\n"; }

static void writeLog(const std::wstring& dir)
{
    std::wstring path = dir + L"antigas-update.log";
    HANDLE f = CreateFileW(path.c_str(), GENERIC_WRITE, 0, NULL, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, NULL);
    if (f == INVALID_HANDLE_VALUE) return;
    int n = WideCharToMultiByte(CP_UTF8, 0, g_log.c_str(), (int)g_log.size(), NULL, 0, NULL, NULL);
    std::string utf8(n, 0);
    WideCharToMultiByte(CP_UTF8, 0, g_log.c_str(), (int)g_log.size(), &utf8[0], n, NULL, NULL);
    DWORD written;
    WriteFile(f, utf8.data(), (DWORD)utf8.size(), &written, NULL);
    CloseHandle(f);
}

static std::wstring widen(const std::string& s)
{
    if (s.empty()) return L"";
    int n = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, s.data(), (int)s.size(), NULL, 0);
    if (n <= 0) return L"";
    std::wstring w(n, 0);
    MultiByteToWideChar(CP_UTF8, 0, s.data(), (int)s.size(), &w[0], n);
    return w;
}

static bool readAll(const std::wstring& path, std::string& out, DWORD limit)
{
    HANDLE f = CreateFileW(path.c_str(), GENERIC_READ, FILE_SHARE_READ, NULL, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, NULL);
    if (f == INVALID_HANDLE_VALUE) return false;
    LARGE_INTEGER size;
    bool ok = GetFileSizeEx(f, &size) && size.QuadPart <= limit;
    if (ok) {
        out.assign((size_t)size.QuadPart, 0);
        DWORD got = 0;
        ok = size.QuadPart == 0 || (ReadFile(f, &out[0], (DWORD)size.QuadPart, &got, NULL) && got == (DWORD)size.QuadPart);
    }
    CloseHandle(f);
    return ok;
}

// ---- minimal JSON reader for the client.files.json format ----
struct Json {
    const char* p; const char* end; bool bad = false;
    void ws() { while (p < end && (*p == ' ' || *p == '\n' || *p == '\r' || *p == '\t')) ++p; }
    bool eat(char c) { ws(); if (p < end && *p == c) { ++p; return true; } return false; }
    static int hex(char c) { return c >= '0' && c <= '9' ? c - '0' : c >= 'a' && c <= 'f' ? c - 'a' + 10 : c >= 'A' && c <= 'F' ? c - 'A' + 10 : -1; }
    std::string str() {
        std::string s;
        if (!eat('"')) { bad = true; return s; }
        while (p < end && *p != '"') {
            char c = *p++;
            if ((unsigned char)c < 0x20) { bad = true; return s; }
            if (c != '\\') { s += c; continue; }
            if (p >= end) { bad = true; return s; }
            c = *p++;
            switch (c) {
            case '"': case '\\': case '/': s += c; break;
            case 'n': s += '\n'; break; case 't': s += '\t'; break; case 'r': s += '\r'; break;
            case 'b': s += '\b'; break; case 'f': s += '\f'; break;
            case 'u': {
                if (end - p < 4) { bad = true; return s; }
                unsigned v = 0;
                for (int i = 0; i < 4; ++i) { int h = hex(p[i]); if (h < 0) { bad = true; return s; } v = v * 16 + h; }
                p += 4;
                if (v >= 0xD800 && v <= 0xDFFF) { bad = true; return s; } // never in our lists
                if (v < 0x80) s += (char)v;
                else if (v < 0x800) { s += (char)(0xC0 | (v >> 6)); s += (char)(0x80 | (v & 0x3F)); }
                else { s += (char)(0xE0 | (v >> 12)); s += (char)(0x80 | ((v >> 6) & 0x3F)); s += (char)(0x80 | (v & 0x3F)); }
                break;
            }
            default: bad = true; return s;
            }
        }
        if (p >= end) bad = true; else ++p;
        return s;
    }
    long long num() {
        ws();
        long long v = 0; int digits = 0;
        while (p < end && *p >= '0' && *p <= '9' && digits < 15) { v = v * 10 + (*p++ - '0'); ++digits; }
        if (!digits || (p < end && *p >= '0' && *p <= '9')) bad = true;
        return v;
    }
    void skip() { // any value we do not use
        ws();
        if (p >= end) { bad = true; return; }
        if (*p == '"') { str(); return; }
        if (*p == '{' || *p == '[') {
            char close = *p == '{' ? '}' : ']';
            ++p;
            if (eat(close)) return;
            do { if (close == '}') { str(); if (!eat(':')) { bad = true; return; } } skip(); } while (!bad && eat(','));
            if (!eat(close)) bad = true;
            return;
        }
        while (p < end && *p != ',' && *p != '}' && *p != ']') ++p;
    }
};

static bool parseList(const std::string& text, List& list)
{
    Json j{ text.data(), text.data() + text.size() };
    if (text.size() >= 3 && (unsigned char)text[0] == 0xEF) j.p += 3; // BOM
    if (!j.eat('{')) return false;
    do {
        std::string key = j.str();
        if (j.bad || !j.eat(':')) return false;
        if (key == "version") list.version = j.num();
        else if (key == "signatureAlgorithm") list.algorithm = j.str();
        else if (key == "signature") list.signature = j.str();
        else if (key == "files") {
            if (!j.eat('[')) return false;
            if (!j.eat(']')) {
                do {
                    Entry e;
                    if (!j.eat('{')) return false;
                    do {
                        std::string k = j.str();
                        if (j.bad || !j.eat(':')) return false;
                        if (k == "path") e.path = j.str();
                        else if (k == "size") e.size = j.num();
                        else if (k == "sha256") e.sha256 = j.str();
                        else j.skip();
                    } while (!j.bad && j.eat(','));
                    if (j.bad || !j.eat('}')) return false;
                    list.files.push_back(e);
                    if (list.files.size() > 20000) return false;
                } while (j.eat(','));
                if (!j.eat(']')) return false;
            }
        } else j.skip();
    } while (!j.bad && j.eat(','));
    return !j.bad && j.eat('}');
}

static bool safePath(const std::string& path)
{
    if (path.empty() || path.size() >= 260 || path[0] == '/') return false;
    size_t start = 0;
    for (;;) {
        size_t slash = path.find('/', start);
        std::string part = path.substr(start, slash == std::string::npos ? std::string::npos : slash - start);
        if (part.empty() || part == "." || part == "..") return false;
        if (slash == std::string::npos) break;
        start = slash + 1;
    }
    for (char c : path) if ((unsigned char)c < 0x20 || c == '\\' || c == ':') return false;
    return true;
}

static bool validEntries(const List& list)
{
    if (list.version < 1 || list.files.empty() || list.algorithm != kAlgorithm) return false;
    for (const Entry& e : list.files) {
        if (!safePath(e.path) || e.size < 0 || e.sha256.size() != 64) return false;
        for (char c : e.sha256) if (!((c >= '0' && c <= '9') || (c >= 'a' && c <= 'f'))) return false;
    }
    return true;
}

// ---- crypto (Windows CNG) ----
static bool sha256(const void* data, size_t size, unsigned char out[32])
{
    BCRYPT_ALG_HANDLE alg;
    if (BCryptOpenAlgorithmProvider(&alg, BCRYPT_SHA256_ALGORITHM, NULL, 0)) return false;
    BCRYPT_HASH_HANDLE h;
    bool ok = !BCryptCreateHash(alg, &h, NULL, 0, NULL, 0, 0);
    if (ok) {
        ok = !BCryptHashData(h, (PUCHAR)data, (ULONG)size, 0) && !BCryptFinishHash(h, out, 32, 0);
        BCryptDestroyHash(h);
    }
    BCryptCloseAlgorithmProvider(alg, 0);
    return ok;
}

static std::string toHex(const unsigned char* b, size_t n)
{
    static const char d[] = "0123456789abcdef";
    std::string s;
    for (size_t i = 0; i < n; ++i) { s += d[b[i] >> 4]; s += d[b[i] & 15]; }
    return s;
}

// Size and SHA-256 of a file, read in pieces. Empty string if it cannot be read.
static std::string fileSha256(const std::wstring& path, long long& size)
{
    size = -1;
    HANDLE f = CreateFileW(path.c_str(), GENERIC_READ, FILE_SHARE_READ, NULL, OPEN_EXISTING, FILE_FLAG_SEQUENTIAL_SCAN, NULL);
    if (f == INVALID_HANDLE_VALUE) return "";
    BY_HANDLE_FILE_INFORMATION info;
    if (!GetFileInformationByHandle(f, &info) || (info.dwFileAttributes & FILE_ATTRIBUTE_REPARSE_POINT)) { CloseHandle(f); return ""; }
    BCRYPT_ALG_HANDLE alg;
    BCRYPT_HASH_HANDLE h = NULL;
    std::string result;
    if (!BCryptOpenAlgorithmProvider(&alg, BCRYPT_SHA256_ALGORITHM, NULL, 0)) {
        if (!BCryptCreateHash(alg, &h, NULL, 0, NULL, 0, 0)) {
            std::vector<unsigned char> buf(256 * 1024);
            long long total = 0;
            DWORD got;
            bool ok = true;
            while ((ok = ReadFile(f, buf.data(), (DWORD)buf.size(), &got, NULL) != 0) && got) {
                total += got;
                if (BCryptHashData(h, buf.data(), got, 0)) { ok = false; break; }
            }
            unsigned char out[32];
            if (ok && !BCryptFinishHash(h, out, 32, 0)) { result = toHex(out, 32); size = total; }
            BCryptDestroyHash(h);
        }
        BCryptCloseAlgorithmProvider(alg, 0);
    }
    CloseHandle(f);
    return result;
}

static bool base64(const std::string& text, std::vector<unsigned char>& out)
{
    DWORD n = 0;
    if (!CryptStringToBinaryA(text.c_str(), (DWORD)text.size(), CRYPT_STRING_BASE64, NULL, &n, NULL, NULL)) return false;
    out.resize(n);
    return CryptStringToBinaryA(text.c_str(), (DWORD)text.size(), CRYPT_STRING_BASE64, out.data(), &n, NULL, NULL) != 0 && (out.resize(n), true);
}

static bool verifySignature(const List& list)
{
    std::vector<Entry> files = list.files;
    std::sort(files.begin(), files.end(), [](const Entry& a, const Entry& b) { return a.path < b.path; });
    std::string canonical = std::string(kPrefix) + "\n" + std::to_string(list.version) + "\n";
    for (const Entry& e : files) canonical += e.path + "\n" + std::to_string(e.size) + "\n" + e.sha256 + "\n";

    std::vector<unsigned char> key, signature;
    if (!base64(ANTIGAS_RELEASE_KEY, key) || !base64(list.signature, signature) || signature.size() != 64) return false;
    CERT_PUBLIC_KEY_INFO* info = NULL;
    DWORD infoSize = 0;
    if (!CryptDecodeObjectEx(X509_ASN_ENCODING, X509_PUBLIC_KEY_INFO, key.data(), (DWORD)key.size(),
                             CRYPT_DECODE_ALLOC_FLAG, NULL, &info, &infoSize)) return false;
    BCRYPT_KEY_HANDLE handle = NULL;
    bool ok = CryptImportPublicKeyInfoEx2(X509_ASN_ENCODING, info, 0, NULL, &handle) != 0;
    LocalFree(info);
    if (!ok) return false;
    unsigned char hash[32];
    ok = sha256(canonical.data(), canonical.size(), hash) &&
         BCryptVerifySignature(handle, NULL, hash, 32, signature.data(), 64, 0) == 0;
    BCryptDestroyKey(handle);
    return ok;
}

// ---- files ----
static std::wstring nativePath(const std::wstring& root, const std::string& relative)
{
    std::wstring w = widen(relative);
    std::replace(w.begin(), w.end(), L'/', L'\\');
    return root + w;
}

static void makeParents(const std::wstring& path)
{
    for (size_t i = path.find(L'\\', 3); i != std::wstring::npos; i = path.find(L'\\', i + 1))
        CreateDirectoryW(path.substr(0, i).c_str(), NULL);
}

// Copies source over target. A file in use (another game window still open keeps the .exe
// and the .dll) cannot be overwritten but can be renamed, so it is moved aside first.
static bool install(const std::wstring& source, const std::wstring& target)
{
    makeParents(target);
    std::wstring temp = target + L".antigas-new";
    if (!CopyFileW(source.c_str(), temp.c_str(), FALSE)) return false;
    if (MoveFileExW(temp.c_str(), target.c_str(), MOVEFILE_REPLACE_EXISTING | MOVEFILE_WRITE_THROUGH)) return true;
    std::wstring aside = target + kOldSuffix + std::to_wstring(GetTickCount());
    if (MoveFileExW(target.c_str(), aside.c_str(), 0) &&
        MoveFileExW(temp.c_str(), target.c_str(), MOVEFILE_WRITE_THROUGH)) {
        MoveFileExW(aside.c_str(), NULL, MOVEFILE_DELAY_UNTIL_REBOOT); // may need admin; also cleaned next update
        return true;
    }
    DeleteFileW(temp.c_str());
    return false;
}

static void removeTree(const std::wstring& dir)
{
    WIN32_FIND_DATAW fd;
    HANDLE find = FindFirstFileW((dir + L"\\*").c_str(), &fd);
    if (find != INVALID_HANDLE_VALUE) {
        do {
            std::wstring name = fd.cFileName;
            if (name == L"." || name == L"..") continue;
            std::wstring path = dir + L"\\" + name;
            if ((fd.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) && !(fd.dwFileAttributes & FILE_ATTRIBUTE_REPARSE_POINT)) removeTree(path);
            else DeleteFileW(path.c_str());
        } while (FindNextFileW(find, &fd));
        FindClose(find);
    }
    RemoveDirectoryW(dir.c_str());
}

// Lists the files that failed the check, so the game downloads them again even when its own
// list says they did not change (deleted by an antivirus, edited by the player...).
// False if that was already tried for this version or the list could not be saved.
static bool askRepair(const std::wstring& stage, long long version, const std::string& paths)
{
    const std::wstring file = stage + L"repair.txt";
    const std::string header = "version=" + std::to_string(version) + "\n";
    std::string before;
    const bool tried = readAll(file, before, 8 << 20) && before.compare(0, header.size(), header) == 0;
    const std::string text = header + paths;
    HANDLE f = CreateFileW(file.c_str(), GENERIC_WRITE, 0, NULL, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, NULL);
    if (f == INVALID_HANDLE_VALUE) return false;
    DWORD written = 0;
    const bool ok = WriteFile(f, text.data(), (DWORD)text.size(), &written, NULL) && written == text.size();
    CloseHandle(f);
    return ok && !tried;
}

// Leftovers of files that were in use during an earlier update.
static void removeOldCopies(const std::wstring& gameDir)
{
    WIN32_FIND_DATAW fd;
    HANDLE find = FindFirstFileW((gameDir + L"*" + kOldSuffix + L"*").c_str(), &fd);
    if (find == INVALID_HANDLE_VALUE) return;
    do { DeleteFileW((gameDir + fd.cFileName).c_str()); } while (FindNextFileW(find, &fd));
    FindClose(find);
}

static std::wstring g_desktop;
static HANDLE g_mutex = NULL;

static void releaseMutex()
{
    if (!g_mutex) return;
    ReleaseMutex(g_mutex);
    CloseHandle(g_mutex);
    g_mutex = NULL;
}

static void openGame(const std::wstring& exe, const std::wstring& dir)
{
    STARTUPINFOW si = { sizeof(si) };
    // Same desktop as this program (and as the game that started it).
    if (!g_desktop.empty()) si.lpDesktop = &g_desktop[0];
    PROCESS_INFORMATION pi;
    std::wstring cmd = L"\"" + exe + L"\"";
    if (CreateProcessW(exe.c_str(), &cmd[0], NULL, NULL, FALSE, 0, NULL, dir.c_str(), &si, &pi)) {
        CloseHandle(pi.hThread);
        CloseHandle(pi.hProcess);
    } else note(L"could not open the game again: " + std::to_wstring(GetLastError()));
}

static int fail(const std::wstring& stageRoot, const std::wstring& message, const std::wstring& exe, const std::wstring& gameDir)
{
    note(L"FAILED: " + message);
    writeLog(stageRoot);
    releaseMutex(); // a message left open must not hold the next update
    MessageBoxW(NULL, (message + L"\n\nThe game will open without the update and try again next time. "
                        L"If this keeps happening, download the client again from https://tibia74.tech").c_str(),
                L"Antigas update", MB_OK | MB_ICONWARNING | MB_TOPMOST | MB_SETFOREGROUND);
    if (!exe.empty()) {
        // Tells the game to open without trying again this time; otherwise a bad release
        // would show this message forever and nobody could play.
        HANDLE skip = CreateFileW((stageRoot + L"skip.txt").c_str(), GENERIC_WRITE, 0, NULL, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, NULL);
        if (skip != INVALID_HANDLE_VALUE) { DWORD written; WriteFile(skip, "1", 1, &written, NULL); CloseHandle(skip); }
        openGame(exe, gameDir);
    }
    return 1;
}

int WINAPI wWinMain(HINSTANCE, HINSTANCE, PWSTR, int)
{
    wchar_t buf[MAX_PATH * 2];
    HDESK desk = GetThreadDesktop(GetCurrentThreadId());
    DWORD need = 0;
    if (desk && GetUserObjectInformationW(desk, UOI_NAME, buf, sizeof(buf), &need)) g_desktop = buf;

    DWORD n = GetModuleFileNameW(NULL, buf, MAX_PATH * 2);
    if (!n || n >= MAX_PATH * 2) return 2;
    std::wstring dataDir(buf);
    dataDir.resize(dataDir.find_last_of(L'\\') + 1);
    std::wstring stage = dataDir + L"antigas-update\\";
    note(L"data folder: " + dataDir + L", desktop: " + g_desktop);

    std::string request;
    if (!readAll(stage + L"request.txt", request, 4096)) return 3; // nothing to do
    DWORD pid = 0; long long wanted = -1;
    {
        size_t at = request.find("pid=");
        if (at != std::string::npos) pid = strtoul(request.c_str() + at + 4, NULL, 10);
        at = request.find("version=");
        if (at != std::string::npos) wanted = _strtoi64(request.c_str() + at + 8, NULL, 10);
    }

    std::wstring exe, gameDir;
    HANDLE game = pid ? OpenProcess(SYNCHRONIZE | PROCESS_QUERY_LIMITED_INFORMATION, FALSE, pid) : NULL;
    if (game) {
        DWORD size = MAX_PATH * 2;
        if (QueryFullProcessImageNameW(game, 0, buf, &size)) {
            exe = buf;
            gameDir = exe.substr(0, exe.find_last_of(L'\\') + 1);
        }
    }
    DeleteFileW((stage + L"request.txt").c_str()); // one attempt per request
    if (exe.empty()) {
        if (game) CloseHandle(game);
        return fail(stage, L"Could not find the game folder.", L"", L"");
    }
    note(L"game: " + exe);
    if (WaitForSingleObject(game, 60000) != WAIT_OBJECT_0) {
        CloseHandle(game);
        return fail(stage, L"The game did not close.", L"", L"");
    }
    CloseHandle(game);

    // Only one copy at a time (two game windows updating at once). Taken after the game was
    // found, because the game waits for request.txt to go away before it closes.
    g_mutex = CreateMutexW(NULL, FALSE, L"Local\\AntigasClientInstall");
    if (g_mutex) {
        DWORD wait = WaitForSingleObject(g_mutex, 120000);
        if (wait != WAIT_OBJECT_0 && wait != WAIT_ABANDONED) {
            CloseHandle(g_mutex);
            g_mutex = NULL;
            return fail(stage, L"Another update is still running.", exe, gameDir);
        }
    }

    // The installed list says what is there now; it must exist (the game checks it too).
    std::string text;
    List installed, update;
    if (readAll(gameDir + kListName, text, 8 << 20)) parseList(text, installed);
    if (wanted > 0 && installed.version >= wanted) { // another window installed it while this one waited
        note(L"already on v" + std::to_wstring(installed.version));
        writeLog(dataDir);
        releaseMutex();
        openGame(exe, gameDir);
        return 0;
    }
    if (!readAll(stage + kListName, text, 8 << 20) || !parseList(text, update) || !validEntries(update))
        return fail(stage, L"The update list is damaged.", exe, gameDir);
    if (!verifySignature(update))
        return fail(stage, L"The update list is not signed by Antigas.", exe, gameDir);
    if (update.version != wanted || update.version <= installed.version)
        return fail(stage, L"The update list is not the expected version.", exe, gameDir);
    note(L"update v" + std::to_wstring(installed.version) + L" -> v" + std::to_wstring(update.version) + L", " +
         std::to_wstring(update.files.size()) + L" files");

    // Check everything before touching the game folder.
    std::vector<std::pair<std::wstring, std::wstring>> copies; // staged -> target
    std::string damaged, firstDamaged;
    for (const Entry& e : update.files) {
        std::wstring staged = nativePath(stage + L"files\\", e.path);
        std::wstring target = nativePath(gameDir, e.path);
        long long size;
        if (GetFileAttributesW(staged.c_str()) != INVALID_FILE_ATTRIBUTES) {
            if (fileSha256(staged, size) == e.sha256 && size == e.size) { copies.push_back({ staged, target }); continue; }
            note(L"staged file does not match: " + widen(e.path));
        }
        if (fileSha256(target, size) != e.sha256 || size != e.size) {
            note(L"missing or changed: " + widen(e.path));
            if (firstDamaged.empty()) firstDamaged = e.path;
            damaged += e.path + "\n";
        }
    }
    if (!damaged.empty()) {
        if (!askRepair(stage, update.version, damaged))
            return fail(stage, L"A file of the update did not download correctly:\n" + widen(firstDamaged), exe, gameDir);
        note(L"opening the game again to download these files");
        writeLog(dataDir);
        releaseMutex();
        openGame(exe, gameDir);
        return 0;
    }
    // init.lua carries APP_VERSION: copied last, so a copy cut in half is redone next time.
    std::stable_partition(copies.begin(), copies.end(), [&](const std::pair<std::wstring, std::wstring>& c) {
        return _wcsicmp(c.second.c_str(), (gameDir + L"init.lua").c_str()) != 0;
    });

    removeOldCopies(gameDir);
    for (const auto& c : copies) {
        if (!install(c.first, c.second))
            return fail(stage, L"Could not replace a file in the game folder:\n" + c.second +
                        L"\n\nIf the game is in Program Files, move it to another folder (for example Documents).", exe, gameDir);
        note(L"installed " + c.second);
    }

    // Files shipped before and gone now (only names from the installed, signed list).
    if (verifySignature(installed)) {
        for (const Entry& old : installed.files) {
            bool kept = false;
            for (const Entry& e : update.files) if (_stricmp(e.path.c_str(), old.path.c_str()) == 0) { kept = true; break; }
            if (!kept && safePath(old.path) && DeleteFileW(nativePath(gameDir, old.path).c_str())) note(L"removed " + widen(old.path));
        }
    }
    if (!install(stage + kListName, gameDir + kListName))
        return fail(stage, L"Could not save the new file list.", exe, gameDir);

    note(L"done");
    removeTree(stage.substr(0, stage.size() - 1));
    writeLog(dataDir);
    releaseMutex();
    openGame(exe, gameDir);
    return 0;
}
