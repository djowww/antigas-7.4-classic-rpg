// Discord Rich Presence for Antigas, run by Antigas_window.exe on its own thread.
// The client (modules/client_discord) writes antigas_discord.txt next to this helper
// (the client's settings folder) with key=value lines; this thread sends it to the
// Discord desktop app over its local pipe (\\.\pipe\discord-ipc-N). Without Discord
// open nothing happens. When the game closes, the helper exits and Discord clears it.
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.IO.Pipes;
using System.Text;
using System.Threading;

static class DiscordPresence
{
    const string StatusFile = "antigas_discord.txt";
    static NamedPipeClientStream pipe;
    static string connectedId;
    static string lastSent;
    static DateTime nextConnect = DateTime.MinValue;
    static int nonce;

    public static void Start()
    {
        var t = new Thread(Loop);
        t.IsBackground = true;
        t.Start();
    }

    static void Loop()
    {
        string path = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, StatusFile);
        while (true)
        {
            try { Tick(path); }
            catch (Exception e) { Log(e.Message); Close(); }
            Thread.Sleep(2000);
        }
    }

    [Conditional("DEBUGLOG")]
    static void Log(string m) { File.AppendAllText(Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "antigas_discord.log"), DateTime.Now.ToString("HH:mm:ss ") + m + "\r\n"); }

    static Dictionary<string, string> ReadStatus(string path)
    {
        var d = new Dictionary<string, string>();
        if (!File.Exists(path)) return d;
        string text;
        using (var fs = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete))
        using (var sr = new StreamReader(fs, Encoding.UTF8)) text = sr.ReadToEnd();
        foreach (string raw in text.Split('\n'))
        {
            string line = raw.TrimEnd('\r');
            int eq = line.IndexOf('=');
            if (eq > 0) d[line.Substring(0, eq).Trim()] = line.Substring(eq + 1).Trim();
        }
        return d;
    }

    static string Get(Dictionary<string, string> d, string k)
    {
        string v;
        return d.TryGetValue(k, out v) ? v : "";
    }

    static void Tick(string path)
    {
        var s = ReadStatus(path);
        string id = Get(s, "client_id");
        Process[] games = Process.GetProcessesByName("Antigas_gl");
        int pid = games.Length > 0 ? games[0].Id : 0;
        foreach (var g in games) g.Dispose();

        if (id.Length == 0 || Get(s, "enabled") == "0" || pid == 0)
        {
            if (pipe != null) { Send(1, Wrap(pid, "null")); Close(); }
            return;
        }
        if (pipe == null || connectedId != id)
        {
            Close();
            if (DateTime.UtcNow < nextConnect) return;
            nextConnect = DateTime.UtcNow.AddSeconds(15);
            if (!Connect(id)) return;
        }

        string act = Activity(s);
        if (act == lastSent) return;
        Send(1, Wrap(pid, act));
        Log("sent " + act);
        lastSent = act;
    }

    static bool Connect(string id)
    {
        for (int i = 0; i < 10; i++)
        {
            var p = new NamedPipeClientStream(".", "discord-ipc-" + i, PipeDirection.InOut, PipeOptions.None);
            try { p.Connect(150); }
            catch (Exception e) { if (i == 0) Log("connect: " + e.Message); p.Dispose(); continue; }
            pipe = p;
            try
            {
                Send(0, "{\"v\":1,\"client_id\":" + Q(id) + "}");
                connectedId = id;
                Log("connected discord-ipc-" + i);
                lastSent = null;
                return true;
            }
            catch (Exception e) { Log("handshake: " + e.Message); Close(); }
        }
        return false;
    }

    static void Close()
    {
        if (pipe != null) { try { pipe.Dispose(); } catch { } }
        pipe = null;
        connectedId = null;
        lastSent = null;
    }

    // Frame: opcode (int32 LE), length (int32 LE), UTF-8 JSON. Reads Discord's answer back.
    static void Send(int op, string json)
    {
        if (pipe == null) return;
        byte[] body = Encoding.UTF8.GetBytes(json);
        byte[] frame = new byte[8 + body.Length];
        BitConverter.GetBytes(op).CopyTo(frame, 0);
        BitConverter.GetBytes(body.Length).CopyTo(frame, 4);
        body.CopyTo(frame, 8);
        pipe.Write(frame, 0, frame.Length);
        pipe.Flush();

        byte[] head = ReadExact(8);
        int rop = BitConverter.ToInt32(head, 0);
        int len = BitConverter.ToInt32(head, 4);
        if (len < 0 || len > 1 << 20) throw new IOException("bad frame");
        ReadExact(len);
        if (rop == 2) throw new IOException("closed by Discord"); // CLOSE: wrong client id etc.
    }

    static byte[] ReadExact(int n)
    {
        byte[] b = new byte[n];
        int got = 0;
        while (got < n)
        {
            int r = pipe.Read(b, got, n - got);
            if (r <= 0) throw new IOException("pipe closed");
            got += r;
        }
        return b;
    }

    static string Wrap(int pid, string activity)
    {
        return "{\"cmd\":\"SET_ACTIVITY\",\"args\":{\"pid\":" + pid + ",\"activity\":" + activity + "},\"nonce\":\"" + (++nonce) + "\"}";
    }

    static string Activity(Dictionary<string, string> s)
    {
        var sb = new StringBuilder();
        {
            sb.Append("{\"type\":0");
            Field(sb, "details", Get(s, "details"));
            Field(sb, "state", Get(s, "state"));
            long start;
            if (long.TryParse(Get(s, "start"), out start) && start > 0)
                sb.Append(",\"timestamps\":{\"start\":").Append(start).Append('}');
            string img = Get(s, "large_image");
            if (img.Length > 0)
            {
                sb.Append(",\"assets\":{\"large_image\":").Append(Q(img));
                if (Get(s, "large_text").Length > 0) sb.Append(",\"large_text\":").Append(Q(Cut(Get(s, "large_text"))));
                sb.Append('}');
            }
            string label = Get(s, "button_label"), url = Get(s, "button_url");
            if (label.Length > 0 && url.StartsWith("https://"))
                sb.Append(",\"buttons\":[{\"label\":").Append(Q(Cut(label, 32))).Append(",\"url\":").Append(Q(url)).Append("}]");
            sb.Append('}');
        }
        return sb.ToString();
    }

    static void Field(StringBuilder sb, string key, string value)
    {
        if (value.Length >= 2) sb.Append(",\"").Append(key).Append("\":").Append(Q(Cut(value)));
    }

    static string Cut(string v, int max = 128) { return v.Length > max ? v.Substring(0, max) : v; }

    static string Q(string v)
    {
        var sb = new StringBuilder("\"");
        foreach (char c in v)
        {
            if (c == '"' || c == '\\') sb.Append('\\').Append(c);
            else if (c < 0x20) sb.AppendFormat("\\u{0:x4}", (int)c);
            else sb.Append(c);
        }
        return sb.Append('"').ToString();
    }
}
