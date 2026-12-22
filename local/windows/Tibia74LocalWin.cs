// Antigas.exe of the Windows package (no Docker): the server panel, Antigas Console.
// Opening it is all a player does: the server starts and then the game opens.
// Everything it uses is in the folder "files" next to it. Starts the portable MariaDB of the folder, creates the database the first time and
// runs the server (tfs.exe) without a console window: its output is shown in the panel,
// with the players online, the last errors and the settings of server\config.lua.
// It also backs up the database, edits accounts and characters, sends commands to the
// running server (through data\custom\panel, which it installs) and lives in the tray.
// The window is in Panel.xaml, embedded in the exe; the Portuguese texts are in PanelText.cs.
using System;
using System.Collections.Concurrent;
using System.Collections.Generic;
using System.Collections.ObjectModel;
using System.ComponentModel;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Net.NetworkInformation;
using System.Net.Sockets;
using System.Numerics;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Documents;
using System.Windows.Markup;
using System.Windows.Shapes;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Threading;

[assembly: AssemblyTitle("Antigas 7.4 Server")]
[assembly: AssemblyProduct("Tibia 7.4 Local")]
[assembly: AssemblyDescription("Panel of the local server: starts the database and the server and shows its console")]
[assembly: AssemblyVersion("4.0.0.0")]
[assembly: AssemblyFileVersion("4.0.0.0")]

public class PlayerRow
{
    public string Name { get; set; }
    public string Level { get; set; }
    public string Vocation { get; set; }
    public string Group { get; set; }
    public string Info { get; set; }
}

public class ErrorRow : INotifyPropertyChanged
{
    string title, detail;
    public string Time { get; set; }
    public Brush Brush { get; set; }
    public bool IsError { get; set; }
    public int Lines;
    public DateTime At;
    public string Title { get { return title; } set { title = value; Changed("Title"); } }
    public string Detail { get { return detail; } set { detail = value; Changed("Detail"); } }
    public event PropertyChangedEventHandler PropertyChanged;
    void Changed(string name) { if (PropertyChanged != null) PropertyChanged(this, new PropertyChangedEventArgs(name)); }
}

public class CharRow
{
    public int Id, AccountId, VocationId, GroupId, TownId, LevelValue;
    public bool Online;
    public string Name { get; set; }
    public string Account { get; set; }
    public string Level { get; set; }
    public string Vocation { get; set; }
    public string Group { get; set; }
}

public class TownRow { public int Id, X, Y, Z; public string Name; }

public class LogFileRow
{
    public string Name { get; set; }
    public string Size { get; set; }
    public string Modified { get; set; }
    public string FullPath { get; set; }
}

// server\config.lua, changed line by line so comments and the other keys stay as they are.
class LuaConfig
{
    readonly string file;
    string text;
    public LuaConfig(string file) { this.file = file; text = File.ReadAllText(file).Replace("\r\n", "\n"); }
    static Regex Line(string key)
    {
        return new Regex("^([ \\t]*" + Regex.Escape(key) + "[ \\t]*=[ \\t]*)(\"(?:[^\"\\\\\\n]|\\\\.)*\"|[^\\n\"-]*?)([ \\t]*(?:--[^\\n]*)?)$", RegexOptions.Multiline);
    }
    public string Get(string key, string fallback)
    {
        Match match = Line(key).Match(text);
        if (!match.Success) return fallback;
        string value = match.Groups[2].Value.Trim();
        if (value.Length >= 2 && value[0] == '"') value = Unescape(value.Substring(1, value.Length - 2));
        return value;
    }
    public int GetInt(string key, int fallback)
    {
        int value;
        return int.TryParse(Get(key, ""), NumberStyles.Integer, CultureInfo.InvariantCulture, out value) ? value : fallback;
    }
    public void Set(string key, string lua)
    {
        Regex line = Line(key);
        if (line.IsMatch(text)) text = line.Replace(text, m => m.Groups[1].Value + lua + m.Groups[3].Value, 1);
        else text = text.TrimEnd('\n') + "\n" + key + " = " + lua + "\n";
    }
    // The game shows one byte per letter: accents are written as \ddd, never as UTF-8.
    public void SetString(string key, string value)
    {
        StringBuilder lua = new StringBuilder("\"");
        foreach (char c in value)
        {
            if (c == '\\' || c == '"') lua.Append('\\').Append(c);
            else if (c < 128) lua.Append(c);
            else lua.Append(c < 256 ? "\\" + (int)c : "?");
        }
        Set(key, lua.Append('"').ToString());
    }
    static string Unescape(string lua)
    {
        return Regex.Replace(lua, @"\\(\d{1,3}|.)", m =>
        {
            int code;
            return int.TryParse(m.Groups[1].Value, out code) ? ((char)code).ToString() : m.Groups[1].Value == "n" ? "\n" : m.Groups[1].Value;
        });
    }
    public void Save() { File.WriteAllText(file, text, new UTF8Encoding(false)); }
}

static class Program
{
    [DllImport("user32.dll")] static extern bool AllowSetForegroundWindow(int process);

    [STAThread]
    static int Main(string[] args)
    {
        string root = System.IO.Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "files");
        string id = "AntigasPanel-" + root.ToLowerInvariant().GetHashCode().ToString("x");
        bool first;
        using (Mutex one = new Mutex(true, id, out first))
        using (EventWaitHandle again = new EventWaitHandle(false, EventResetMode.AutoReset, id + "-again"))
        {
            if (!first)
            {
                // Already open: the panel shows itself and opens the game if it was closed.
                AllowSetForegroundWindow(-1);
                again.Set();
                return 0;
            }
            Application app = new Application();
            app.ShutdownMode = ShutdownMode.OnMainWindowClose;
            Panel panel;
            try { panel = new Panel(root, args); }
            catch (Exception error)
            {
                MessageBox.Show(error.Message, "Antigas 7.4 Server", MessageBoxButton.OK, MessageBoxImage.Error);
                return 1;
            }
            Thread listen = new Thread(() => { while (true) { again.WaitOne(); panel.OpenedAgain(); } });
            listen.IsBackground = true;
            listen.Start();
            app.SessionEnding += (s, e) => panel.WindowsEnding();
            app.DispatcherUnhandledException += (s, e) => { panel.Crash(e.Exception); e.Handled = true; };
            int code = app.Run(panel.Window);
            panel.Leave();
            return code;
        }
    }
}

class Panel
{
    [DllImport("kernel32.dll", SetLastError = true)] static extern bool AttachConsole(uint processId);
    [DllImport("kernel32.dll", SetLastError = true)] static extern bool FreeConsole();
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern bool ShutdownBlockReasonCreate(IntPtr window, string reason);
    [DllImport("user32.dll")] static extern bool ShutdownBlockReasonDestroy(IntPtr window);
    [DllImport("kernel32.dll", SetLastError = true)] static extern bool GenerateConsoleCtrlEvent(uint ctrlEvent, uint processGroupId);
    [DllImport("kernel32.dll", SetLastError = true)] static extern bool SetConsoleCtrlHandler(IntPtr handler, bool add);

    enum State { Stopped, Starting, Online, Stopping }
    class LogLine { public DateTime At; public string Text; public string Kind; public bool Server; }
    static string T(string english) { return Text.T(english); }
    static string T(string english, params object[] values) { return Text.T(english, values); }

    public readonly Window Window;
    readonly string root, dbBin, dbData, serverDir, clientDir, logDir, backupDir, configFile, defaultsFile, iniFile;
    readonly string selfTest;
    int dbPort = 3317, loginPort = 7171, gamePort = 7172, maxPlayers;
    string worldName = "";

    volatile State state = State.Stopped;
    volatile bool busy, stopping, allowClose;
    Process server;
    DateTime startedAt;
    string lastSave;
    int errorCount, warningCount;
    ErrorRow openBlock;
    bool openGame = true, autoStart = true, closing, stopWanted, trayOn = true, notifyOn = true, autoBackup = true, dailyRestart, loading = true;
    string dailyTime = "05:00", friendAddress = "";
    bool friendsOn;
    DateTime? restartAt;
    bool warned3, warned1;
    DateTime lastDaily = DateTime.MinValue, lastBalloon = DateTime.MinValue, lastCpuAt;
    TimeSpan lastCpu;
    bool cpuKnown, trayHintShown;
    string logFilter = "all", logSearch = "";
    int dbJobs, jobs;
    bool restartIsDaily, charsOld, knownPasswords, wasMaximized;
    DateTime configSeen;
    DispatcherTimer searchWait;
    volatile bool dbStartedByJob;
    Process database;
    int databaseBusy;
    readonly object dbGate = new object();
    System.Windows.Forms.NotifyIcon tray;

    readonly List<LogLine> history = new List<LogLine>();
    readonly HashSet<string> consoleOnline = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
    readonly ObservableCollection<CharRow> chars = new ObservableCollection<CharRow>();
    readonly ObservableCollection<LogFileRow> backups = new ObservableCollection<LogFileRow>();
    readonly List<TownRow> towns = new List<TownRow>();
    readonly List<double> hPlayers = new List<double>(), hCpu = new List<double>(), hMem = new List<double>();
    readonly List<KeyValuePair<object, string>> texts = new List<KeyValuePair<object, string>>();
    CharRow editing;

    readonly ConcurrentQueue<LogLine> pending = new ConcurrentQueue<LogLine>();
    readonly ObservableCollection<PlayerRow> players = new ObservableCollection<PlayerRow>();
    readonly ObservableCollection<ErrorRow> errors = new ObservableCollection<ErrorRow>();
    readonly ObservableCollection<ErrorRow> lastErrors = new ObservableCollection<ErrorRow>();
    readonly ObservableCollection<LogFileRow> logFiles = new ObservableCollection<LogFileRow>();
    readonly object fileLock = new object();
    int playersBusy;

    // Controls
    RadioButton navOverview, navConsole, navPlayers, navAccounts, navErrors, navHealth, navBackups, navLogs, navSettings, setNoPvp, setPvp, setEnforced,
        setLangEn, setLangPt;
    Button btnStart, btnStop, btnRestart, btnGame, dlgOk, dlgCancel, btnBroadcast, btnSaveNow, btnReload, btnRestartSoon, btnKick;
    TextBlock cardHealth, accountsNote, backupsNote, chName, healthPlayers, healthCpu, healthMem;
    FrameworkElement pageAccounts, pageHealth, pageBackups, consoleTools, commandRow;
    TextBox txtSearch, txtBroadcast, chLevel, acNumber, acPassword, ncName, setPz, setIdle, setProtection, setRedSkull, setFriendAddress, setDailyTime;
    ComboBox chVocation, chTown, chGroup, ncVocation, setRent;
    CheckBox setOneChar, setLearnSpells, setShowLoot, setFriends, setTray, setNotify, setAutoBackup, setDailyRestart;
    ListView listChars, listBackups, listPlayers;
    Canvas chartPlayers, chartCpu, chartMem;
    TextBlock pageTitle, statusText, navFoot, badgePlayers, badgeErrors, cardPlayers, cardPlayersMax, cardUptime, cardErrors, cardWarnings, cardSave,
        sidePlayersEmpty, sideErrorsEmpty, settingsNote, dlgTitle, dlgText;
    Border statusBadge;
    FrameworkElement pageMain, cardsRow, sideCol, pagePlayers, pageErrors, pageLogs, pageSettings, overlay;
    RichTextBox consoleBox;
    CheckBox chkFollow, setPremium, setOpenGame, setAutoStart;
    TextBox setName, setMaxPlayers, setMotd, setExp, setSkill, setMagic, setLoot, setLoginPort, setGamePort, setDeath;
    ListView listLogs;
    Action dialogOk;

    static readonly Brush InkBrush = Fixed("#2B2B2B"), TimeBrush = Fixed("#767676"), OkBrush = Fixed("#0E6B0E"), WarnBrush = Fixed("#7A4D00"),
        ErrBrush = Fixed("#B3261E"), InfoBrush = Fixed("#005FB8"), PanelBrush = Fixed("#5F5F5F");
    static Brush Fixed(string color) { Brush brush = (Brush)new BrushConverter().ConvertFromString(color); brush.Freeze(); return brush; }

    static readonly Regex ErrorText = new Regex(@"\[Error|Lua Script Error|^\s*>?\s*ERROR|\berror:|\bFATAL\b|stack traceback|attempt to |Failed to |Exception", RegexOptions.IgnoreCase);
    static readonly Regex WarningText = new Regex(@"\[Warning|^\s*>?\s*WARNING|\bwarning:", RegexOptions.IgnoreCase);
    static readonly Regex LoginText = new Regex(@" has logged (in|out)\.?\s*$");

    public Panel(string root, string[] args)
    {
        this.root = root;
        dbBin = System.IO.Path.Combine(root, @"mariadb\bin");
        dbData = System.IO.Path.Combine(root, "database");
        serverDir = System.IO.Path.Combine(root, "server");
        clientDir = System.IO.Path.Combine(root, "client");
        logDir = System.IO.Path.Combine(root, "logs");
        backupDir = System.IO.Path.Combine(root, "backups");
        configFile = System.IO.Path.Combine(serverDir, "config.lua");
        defaultsFile = System.IO.Path.Combine(serverDir, "config.default.lua");
        iniFile = System.IO.Path.Combine(root, "panel.ini");
        for (int i = 0; i + 1 < args.Length; i++) if (args[i] == "--selftest") selfTest = args[i + 1];

        using (Stream xaml = Assembly.GetExecutingAssembly().GetManifestResourceStream("Panel.xaml"))
            Window = (Window)XamlReader.Load(xaml);
        try
        {
            using (System.Drawing.Icon icon = System.Drawing.Icon.ExtractAssociatedIcon(Assembly.GetExecutingAssembly().Location))
                Window.Icon = System.Windows.Interop.Imaging.CreateBitmapSourceFromHIcon(icon.Handle, Int32Rect.Empty, BitmapSizeOptions.FromEmptyOptions());
        }
        catch { }
        Find();
        Wire();

        try { Directory.CreateDirectory(logDir); } catch { }
        // A program opened from some shells ignores Ctrl+C and passes that on to what it
        // starts: the server would never hear the request to save and close.
        SetConsoleCtrlHandler(IntPtr.Zero, false);
        string missing = MissingFile();
        if (missing != null)
        {
            LoadIni();
            ApplyLanguage();
            Say("err", T("Missing package file: {0}", missing));
            Dialog(T("A file of the package is missing"), T("Missing: {0}\n\nExtract the whole zip and open Antigas.exe from inside the folder.", missing), T("Close"), null, () => { allowClose = true; Window.Close(); });
            btnStart.IsEnabled = false;
            return;
        }
        try { if (!File.Exists(defaultsFile)) File.Copy(configFile, defaultsFile); } catch { }
        LoadIni();
        ReadConfig();
        LoadSettingsForm(new LuaConfig(configFile));
        configSeen = File.GetLastWriteTimeUtc(configFile);
        ApplyLanguage();
        loading = false;
        if (!autoStart || selfTest != null) Say("panel", T("The server is stopped. Check Settings if you want to change the world, then press Start."));
        Refresh();
        SetupTray();
        Window.Closed += (s, e) => { if (tray != null) { tray.Visible = false; tray.Dispose(); tray = null; } };
        Window.Loaded += (s, e) => { if (selfTest != null) StartSelfTest(); else if (autoStart) BeginStart(); };
    }

    // ---------------- Window ----------------

    T Get<T>(string name) where T : class { return Window.FindName(name) as T; }

    void Find()
    {
        navOverview = Get<RadioButton>("navOverview"); navConsole = Get<RadioButton>("navConsole"); navPlayers = Get<RadioButton>("navPlayers");
        navErrors = Get<RadioButton>("navErrors"); navLogs = Get<RadioButton>("navLogs"); navSettings = Get<RadioButton>("navSettings");
        btnStart = Get<Button>("btnStart"); btnStop = Get<Button>("btnStop"); btnRestart = Get<Button>("btnRestart"); btnGame = Get<Button>("btnGame");
        pageTitle = Get<TextBlock>("pageTitle"); statusText = Get<TextBlock>("statusText"); statusBadge = Get<Border>("statusBadge"); navFoot = Get<TextBlock>("navFoot");
        badgePlayers = Get<TextBlock>("badgePlayers"); badgeErrors = Get<TextBlock>("badgeErrors");
        cardPlayers = Get<TextBlock>("cardPlayers"); cardPlayersMax = Get<TextBlock>("cardPlayersMax"); cardUptime = Get<TextBlock>("cardUptime");
        cardErrors = Get<TextBlock>("cardErrors"); cardWarnings = Get<TextBlock>("cardWarnings"); cardSave = Get<TextBlock>("cardSave");
        sidePlayersEmpty = Get<TextBlock>("sidePlayersEmpty"); sideErrorsEmpty = Get<TextBlock>("sideErrorsEmpty"); settingsNote = Get<TextBlock>("settingsNote");
        pageMain = Get<FrameworkElement>("pageMain"); cardsRow = Get<FrameworkElement>("cardsRow"); sideCol = Get<FrameworkElement>("sideCol");
        pagePlayers = Get<FrameworkElement>("pagePlayers"); pageErrors = Get<FrameworkElement>("pageErrors"); pageLogs = Get<FrameworkElement>("pageLogs");
        pageSettings = Get<FrameworkElement>("pageSettings"); overlay = Get<FrameworkElement>("overlay");
        consoleBox = Get<RichTextBox>("consoleBox"); chkFollow = Get<CheckBox>("chkFollow"); listLogs = Get<ListView>("listLogs");
        setName = Get<TextBox>("setName"); setMaxPlayers = Get<TextBox>("setMaxPlayers"); setMotd = Get<TextBox>("setMotd"); setExp = Get<TextBox>("setExp");
        setSkill = Get<TextBox>("setSkill"); setMagic = Get<TextBox>("setMagic"); setLoot = Get<TextBox>("setLoot"); setLoginPort = Get<TextBox>("setLoginPort");
        setGamePort = Get<TextBox>("setGamePort"); setDeath = Get<TextBox>("setDeath");
        setNoPvp = Get<RadioButton>("setNoPvp"); setPvp = Get<RadioButton>("setPvp"); setEnforced = Get<RadioButton>("setEnforced");
        setPremium = Get<CheckBox>("setPremium"); setOpenGame = Get<CheckBox>("setOpenGame"); setAutoStart = Get<CheckBox>("setAutoStart");
        dlgTitle = Get<TextBlock>("dlgTitle"); dlgText = Get<TextBlock>("dlgText"); dlgOk = Get<Button>("dlgOk"); dlgCancel = Get<Button>("dlgCancel");
        navAccounts = Get<RadioButton>("navAccounts"); navHealth = Get<RadioButton>("navHealth"); navBackups = Get<RadioButton>("navBackups");
        setLangEn = Get<RadioButton>("setLangEn"); setLangPt = Get<RadioButton>("setLangPt");
        btnBroadcast = Get<Button>("btnBroadcast"); btnSaveNow = Get<Button>("btnSaveNow"); btnReload = Get<Button>("btnReload");
        btnRestartSoon = Get<Button>("btnRestartSoon"); btnKick = Get<Button>("btnKick");
        cardHealth = Get<TextBlock>("cardHealth"); accountsNote = Get<TextBlock>("accountsNote"); backupsNote = Get<TextBlock>("backupsNote");
        chName = Get<TextBlock>("chName"); healthPlayers = Get<TextBlock>("healthPlayers"); healthCpu = Get<TextBlock>("healthCpu"); healthMem = Get<TextBlock>("healthMem");
        pageAccounts = Get<FrameworkElement>("pageAccounts"); pageHealth = Get<FrameworkElement>("pageHealth"); pageBackups = Get<FrameworkElement>("pageBackups");
        consoleTools = Get<FrameworkElement>("consoleTools"); commandRow = Get<FrameworkElement>("commandRow");
        txtSearch = Get<TextBox>("txtSearch"); txtBroadcast = Get<TextBox>("txtBroadcast"); chLevel = Get<TextBox>("chLevel"); acNumber = Get<TextBox>("acNumber");
        acPassword = Get<TextBox>("acPassword"); ncName = Get<TextBox>("ncName"); setPz = Get<TextBox>("setPz"); setIdle = Get<TextBox>("setIdle");
        setProtection = Get<TextBox>("setProtection"); setRedSkull = Get<TextBox>("setRedSkull"); setFriendAddress = Get<TextBox>("setFriendAddress");
        setDailyTime = Get<TextBox>("setDailyTime");
        chVocation = Get<ComboBox>("chVocation"); chTown = Get<ComboBox>("chTown"); chGroup = Get<ComboBox>("chGroup"); ncVocation = Get<ComboBox>("ncVocation");
        setRent = Get<ComboBox>("setRent");
        setOneChar = Get<CheckBox>("setOneChar"); setLearnSpells = Get<CheckBox>("setLearnSpells"); setShowLoot = Get<CheckBox>("setShowLoot"); setFriends = Get<CheckBox>("setFriends"); setTray = Get<CheckBox>("setTray");
        setNotify = Get<CheckBox>("setNotify"); setAutoBackup = Get<CheckBox>("setAutoBackup"); setDailyRestart = Get<CheckBox>("setDailyRestart");
        listChars = Get<ListView>("listChars"); listBackups = Get<ListView>("listBackups"); listPlayers = Get<ListView>("listPlayers");
        chartPlayers = Get<Canvas>("chartPlayers"); chartCpu = Get<Canvas>("chartCpu"); chartMem = Get<Canvas>("chartMem");
    }

    // ---------------- Language ----------------

    static readonly string[] DynamicText = { "pageTitle", "statusText", "navFoot", "badgePlayers", "badgeErrors", "cardPlayers", "cardPlayersMax", "cardUptime",
        "cardErrors", "cardWarnings", "cardSave", "cardHealth", "sidePlayersEmpty", "settingsNote", "accountsNote", "backupsNote", "dlgTitle", "dlgText",
        "chName", "healthPlayers", "healthCpu", "healthMem", "dlgOk", "dlgCancel", "btnRestartSoon" };
    static readonly string[] RentValues = { "never", "daily", "weekly", "monthly", "yearly" };
    static readonly string[] RentNames = { "Never", "Daily", "Weekly", "Monthly", "Yearly" };

    // Remembers the English text of everything written in Panel.xaml.
    void CollectTexts(object node)
    {
        if (node is RichTextBox) return;
        FrameworkElement element = node as FrameworkElement;
        bool dynamic = element != null && Array.IndexOf(DynamicText, element.Name) >= 0;
        TextBlock block = node as TextBlock;
        if (block != null && !dynamic && block.Text.Trim().Length > 1) texts.Add(new KeyValuePair<object, string>(block, block.Text));
        ContentControl content = node as ContentControl;
        if (content != null && !dynamic && content.Content is string) texts.Add(new KeyValuePair<object, string>(content, (string)content.Content));
        ListView list = node as ListView;
        GridView view = list != null ? list.View as GridView : null;
        if (view != null)
            foreach (GridViewColumn column in view.Columns)
                if (column.Header is string) texts.Add(new KeyValuePair<object, string>(column, (string)column.Header));
        DependencyObject parent = node as DependencyObject;
        if (parent != null) foreach (object child in LogicalTreeHelper.GetChildren(parent)) CollectTexts(child);
    }

    void ApplyLanguage()
    {
        if (texts.Count == 0) CollectTexts(Window.Content);
        foreach (KeyValuePair<object, string> pair in texts)
        {
            TextBlock block = pair.Key as TextBlock;
            ContentControl content = pair.Key as ContentControl;
            GridViewColumn column = pair.Key as GridViewColumn;
            if (block != null) block.Text = T(pair.Value);
            else if (content != null) content.Content = T(pair.Value);
            else if (column != null) column.Header = T(pair.Value);
        }
        int rent = setRent.SelectedIndex;
        setRent.Items.Clear();
        foreach (string name in RentNames) setRent.Items.Add(T(name));
        setRent.SelectedIndex = rent < 0 ? 2 : rent;
        setLangPt.IsChecked = Text.Language == "pt"; setLangEn.IsChecked = Text.Language != "pt";
        settingsNote.Text = T("Saved to server\\config.lua. Changes apply the next time the server starts."); settingsNote.Foreground = PanelBrush;
        accountsNote.Text = T("Select a character to edit it."); accountsNote.Foreground = PanelBrush;
        backupsNote.Text = T("A backup holds every account, character, house and item."); backupsNote.Foreground = PanelBrush;
        ShowPage();
        Refresh();
    }

    void SetLanguage(string language)
    {
        if (loading || Text.Language == language) return;
        Text.Language = language;
        SaveIni();
        ApplyLanguage();
    }

    void Wire()
    {
        FlowDocument document = new FlowDocument();
        document.PagePadding = new Thickness(0);
        consoleBox.Document = document;
        Get<ItemsControl>("sidePlayers").ItemsSource = players;
        Get<ItemsControl>("sideErrors").ItemsSource = lastErrors;
        listPlayers.ItemsSource = players;
        listChars.ItemsSource = chars;
        listBackups.ItemsSource = backups;
        foreach (string vocation in Vocations) chVocation.Items.Add(vocation);
        for (int i = 0; i < 5; i++) ncVocation.Items.Add(Vocations[i]);
        ncVocation.SelectedIndex = 0;
        foreach (string group in new string[] { "Player", "Gamemaster", "GOD" }) chGroup.Items.Add(group);
        Get<ListBox>("listErrors").ItemsSource = errors;
        listLogs.ItemsSource = logFiles;

        foreach (RadioButton nav in Pages())
            nav.Checked += (s, e) => ShowPage();
        foreach (RadioButton filter in new RadioButton[] { Get<RadioButton>("fltAll"), Get<RadioButton>("fltErrors"), Get<RadioButton>("fltPlayers"), Get<RadioButton>("fltPanel") })
        {
            RadioButton chosen = filter;
            chosen.Checked += (s, e) => { logFilter = chosen.Name.Substring(3).ToLowerInvariant(); RebuildConsole(); };
        }
        searchWait = new DispatcherTimer();
        searchWait.Interval = TimeSpan.FromMilliseconds(250); // not at every letter: thousands of lines are drawn again
        searchWait.Tick += (s, e) => { searchWait.Stop(); logSearch = txtSearch.Text.Trim(); RebuildConsole(); };
        txtSearch.TextChanged += (s, e) => { searchWait.Stop(); searchWait.Start(); };
        Window.Activated += (s, e) => RereadConfig();
        Window.PreviewKeyDown += (s, e) =>
        {
            if (e.Key != System.Windows.Input.Key.Escape || overlay.Visibility != Visibility.Visible) return;
            e.Handled = true;
            (dlgCancel.Visibility == Visibility.Visible ? dlgCancel : dlgOk).RaiseEvent(new RoutedEventArgs(System.Windows.Controls.Primitives.ButtonBase.ClickEvent));
        };
        btnBroadcast.Click += (s, e) => Broadcast();
        txtBroadcast.KeyDown += (s, e) => { if (e.Key == System.Windows.Input.Key.Enter) Broadcast(); };
        btnSaveNow.Click += (s, e) => SendCommand("save", "");
        btnReload.Click += (s, e) => SendCommand("reload", "");
        btnRestartSoon.Click += (s, e) => { if (restartAt != null) CancelRestart(true); else ScheduleRestart(DateTime.Now.AddMinutes(5)); };
        btnKick.Click += (s, e) =>
        {
            PlayerRow row = listPlayers.SelectedItem as PlayerRow;
            if (row != null) SendCommand("kick", row.Name);
        };
        Get<Button>("btnRefreshChars").Click += (s, e) => LoadChars(null);
        listChars.SelectionChanged += (s, e) => ShowChar(listChars.SelectedItem as CharRow);
        Get<Button>("btnSaveChar").Click += (s, e) => SaveChar();
        Get<Button>("btnCreateAccount").Click += (s, e) => CreateAccount();
        Get<Button>("btnSetPassword").Click += (s, e) => SetPassword();
        Get<Button>("btnCreateChar").Click += (s, e) => CreateChar();
        Get<Button>("btnBackupNow").Click += (s, e) => BackupNow();
        Get<Button>("btnRestore").Click += (s, e) => AskRestore();
        Get<Button>("btnOpenBackups").Click += (s, e) => { try { Directory.CreateDirectory(backupDir); } catch { } Open(backupDir, null); };
        Get<Button>("btnOpenConfig").Click += (s, e) => Open("notepad.exe", "\"" + configFile + "\"");
        Get<Button>("btnFriendFolder").Click += (s, e) => MakeFriendFolder();
        setLangEn.Checked += (s, e) => SetLanguage("en");
        setLangPt.Checked += (s, e) => SetLanguage("pt");
        foreach (Canvas chart in new Canvas[] { chartPlayers, chartCpu, chartMem }) chart.SizeChanged += (s, e) => DrawCharts();
        Window.StateChanged += (s, e) =>
        {
            if (Window.WindowState != WindowState.Minimized) wasMaximized = Window.WindowState == WindowState.Maximized;
            if (tray == null || Window.WindowState != WindowState.Minimized) return;
            Window.Hide();
            if (!trayHintShown) { trayHintShown = true; Balloon(T("Still running"), T("The panel is next to the clock. Double-click the icon to open it."), false); }
        };
        btnStart.Click += (s, e) => BeginStart();
        btnStop.Click += (s, e) => BeginStop(null);
        btnRestart.Click += (s, e) => BeginRestart();
        btnGame.Click += (s, e) => OpenGame();
        Get<Button>("btnCopyLog").Click += (s, e) => Copy(new TextRange(consoleBox.Document.ContentStart, consoleBox.Document.ContentEnd).Text);
        Get<Button>("btnCopyErrors").Click += (s, e) =>
        {
            StringBuilder all = new StringBuilder();
            foreach (ErrorRow row in errors) all.AppendLine(row.Title).AppendLine(row.Detail).AppendLine();
            Copy(all.ToString());
        };
        Get<Button>("btnClearErrors").Click += (s, e) => { errors.Clear(); lastErrors.Clear(); errorCount = 0; warningCount = 0; openBlock = null; Refresh(); };
        Get<Button>("btnOpenLogFolder").Click += (s, e) => Open(logDir, null);
        Get<Button>("btnOpenLog").Click += (s, e) => OpenSelectedLog();
        listLogs.MouseDoubleClick += (s, e) => OpenSelectedLog();
        Get<Button>("btnSave").Click += (s, e) => SaveSettings();
        Get<Button>("btnSaveStart").Click += (s, e) => { if (SaveSettings()) { navOverview.IsChecked = true; if (state == State.Online) BeginRestart(); else BeginStart(); } };
        Get<Button>("btnDefaults").Click += (s, e) =>
        {
            if (!File.Exists(defaultsFile)) { Note(T("The original config.lua of the package was not kept, so there are no defaults to restore."), true); return; }
            LoadSettingsForm(new LuaConfig(defaultsFile));
            setOpenGame.IsChecked = true; setAutoStart.IsChecked = true; setTray.IsChecked = true; setNotify.IsChecked = true; setAutoBackup.IsChecked = true;
            setDailyRestart.IsChecked = false;
            Note(T("The defaults are in the form. Press Save to keep them."), false);
        };
        dlgOk.Click += (s, e) => { overlay.Visibility = Visibility.Collapsed; Action action = dialogOk; dialogOk = null; if (action != null) action(); };
        dlgCancel.Click += (s, e) => { overlay.Visibility = Visibility.Collapsed; dialogOk = null; };
        Window.Closing += OnClosing;

        DispatcherTimer drain = new DispatcherTimer(DispatcherPriority.Background);
        drain.Interval = TimeSpan.FromMilliseconds(120);
        drain.Tick += (s, e) => { try { Drain(); } catch (Exception error) { Crash(error); } }; // a timer whose tick throws stops for good
        drain.Start();
        DispatcherTimer second = new DispatcherTimer();
        second.Interval = TimeSpan.FromSeconds(1);
        int ticks = 0;
        second.Tick += (s, e) => { try { EverySecond(++ticks); } catch { } };
        second.Start();
    }

    RadioButton[] Pages() { return new RadioButton[] { navOverview, navConsole, navPlayers, navAccounts, navErrors, navHealth, navBackups, navLogs, navSettings }; }

    void EverySecond(int ticks)
    {
        if (state != State.Online) { restartAt = null; return; }
        // Closed in the instant between opening its ports and being shown as online.
        Process running = server;
        if (running != null && !busy) { try { if (running.HasExited) { ThreadPool.QueueUserWorkItem(o => ServerExited(running)); return; } } catch { } }
        DateTime now = DateTime.Now;
        TimeSpan up = now - startedAt;
        cardUptime.Text = ((int)up.TotalHours).ToString("00") + ":" + up.Minutes.ToString("00") + ":" + up.Seconds.ToString("00");
        if (ticks % 5 == 0) PollPlayers();
        if (ticks % 2 == 0) SampleHealth();
        if (!busy) WatchDatabase();
        TimeSpan time;
        if (dailyRestart && restartAt == null && TimeSpan.TryParseExact(dailyTime, "hh\\:mm", CultureInfo.InvariantCulture, out time))
        {
            DateTime target = now.Date + time;
            if (target <= now) target = target.AddDays(1); // 00:00 to 00:04: the warning starts on the day before
            if (lastDaily != target.Date && now >= target.AddMinutes(-5)) { lastDaily = target.Date; ScheduleRestart(target); restartIsDaily = restartAt != null; }
        }
        if (restartAt != null)
        {
            double left = (restartAt.Value - now).TotalSeconds;
            if (left <= 0)
            {
                restartAt = null;
                Say("panel", T("Scheduled restart: restarting now."));
                BeginRestart();
            }
            else
            {
                if (left <= 180 && !warned3) { warned3 = true; SendCommand("broadcast", "Server restarts in 3 minutes.", true); }
                if (left <= 60 && !warned1) { warned1 = true; SendCommand("broadcast", "Server restarts in 1 minute. Please go to a safe place.", true); }
            }
            RefreshRestartButton();
        }
    }

    void ScheduleRestart(DateTime at)
    {
        if (state != State.Online || busy) return;
        restartAt = at; restartIsDaily = false;
        double left = (at - DateTime.Now).TotalSeconds;
        warned3 = left <= 180; warned1 = left <= 60;
        int minutes = Math.Max(1, (int)Math.Round(left / 60));
        Say("panel", T("The server restarts at {0}. The players are being warned.", at.ToString("HH:mm:ss")));
        SendCommand("broadcast", "Server restarts in " + minutes + (minutes == 1 ? " minute." : " minutes.") + " It comes back right after.", true);
        RefreshRestartButton();
    }

    void CancelRestart(bool tell)
    {
        if (restartAt == null) return;
        restartAt = null;
        Say("panel", T("Scheduled restart cancelled."));
        if (tell) SendCommand("broadcast", "The server restart was cancelled.", true);
        RefreshRestartButton();
    }

    void RefreshRestartButton()
    {
        if (restartAt == null) { btnRestartSoon.Content = T("Restart in 5 min"); return; }
        TimeSpan left = restartAt.Value - DateTime.Now;
        if (left < TimeSpan.Zero) left = TimeSpan.Zero;
        btnRestartSoon.Content = T("Cancel restart ({0})", ((int)left.TotalMinutes) + ":" + left.Seconds.ToString("00"));
    }

    void ShowPage()
    {
        bool main = navOverview.IsChecked == true || navConsole.IsChecked == true;
        pageMain.Visibility = main ? Visibility.Visible : Visibility.Collapsed;
        Visibility overview = navOverview.IsChecked == true ? Visibility.Visible : Visibility.Collapsed;
        cardsRow.Visibility = overview; sideCol.Visibility = overview;
        pagePlayers.Visibility = navPlayers.IsChecked == true ? Visibility.Visible : Visibility.Collapsed;
        pageErrors.Visibility = navErrors.IsChecked == true ? Visibility.Visible : Visibility.Collapsed;
        pageLogs.Visibility = navLogs.IsChecked == true ? Visibility.Visible : Visibility.Collapsed;
        pageSettings.Visibility = navSettings.IsChecked == true ? Visibility.Visible : Visibility.Collapsed;
        pageAccounts.Visibility = navAccounts.IsChecked == true ? Visibility.Visible : Visibility.Collapsed;
        pageHealth.Visibility = navHealth.IsChecked == true ? Visibility.Visible : Visibility.Collapsed;
        pageBackups.Visibility = navBackups.IsChecked == true ? Visibility.Visible : Visibility.Collapsed;
        Visibility tools = navConsole.IsChecked == true ? Visibility.Visible : Visibility.Collapsed;
        consoleTools.Visibility = tools; commandRow.Visibility = tools;
        // The Overview always shows every line.
        if (navOverview.IsChecked == true && (logFilter != "all" || logSearch.Length > 0))
        {
            Get<RadioButton>("fltAll").IsChecked = true;
            txtSearch.Text = "";
        }
        pageTitle.Text = T(navOverview.IsChecked == true ? "Overview" : navConsole.IsChecked == true ? "Console" : navPlayers.IsChecked == true ? "Players"
            : navAccounts.IsChecked == true ? "Accounts" : navErrors.IsChecked == true ? "Errors" : navHealth.IsChecked == true ? "Health"
            : navBackups.IsChecked == true ? "Backups" : navLogs.IsChecked == true ? "Log files" : "Settings");
        if (loading) return;
        if (navBackups.IsChecked == true) ListBackups();
        // While the server runs the characters change: read again at every visit.
        if (navAccounts.IsChecked == true && (chars.Count == 0 || charsOld || state == State.Online)) LoadChars(null);
        if (navSettings.IsChecked == true) RereadConfig();
        if (navHealth.IsChecked == true) UI(DrawCharts);
        if (navLogs.IsChecked == true) ListLogs();
        if (main && chkFollow.IsChecked == true) consoleBox.ScrollToEnd();
    }

    void UI(Action action) { try { Window.Dispatcher.BeginInvoke(action); } catch { } }

    void Refresh()
    {
        State now = state;
        bool idle = !busy;
        btnStart.IsEnabled = idle && now == State.Stopped;
        btnStop.IsEnabled = idle && now == State.Online;
        btnRestart.IsEnabled = idle && now == State.Online;
        btnGame.IsEnabled = now == State.Online;
        btnStart.Style = (Style)Window.FindResource(now == State.Online ? "Btn" : "BtnPrimary");
        btnStop.Style = (Style)Window.FindResource(now == State.Online ? "BtnPrimary" : "Btn");
        statusText.Text = T(now == State.Online ? "Online" : now == State.Starting ? "Starting" : now == State.Stopping ? "Saving and stopping" : "Stopped");
        bool commands = now == State.Online && idle;
        btnBroadcast.IsEnabled = commands; btnSaveNow.IsEnabled = commands; btnReload.IsEnabled = commands; btnRestartSoon.IsEnabled = commands; btnKick.IsEnabled = commands;
        RefreshRestartButton();
        if (now != State.Online) cardHealth.Text = "";
        if (tray != null)
        {
            string tip = "Antigas 7.4 Server: " + statusText.Text + (now == State.Online ? ", " + players.Count + " online" : "");
            tray.Text = tip.Length > 63 ? tip.Substring(0, 63) : tip;
        }
        statusBadge.Background = Fixed(now == State.Online ? "#DFF6DD" : now == State.Stopped ? "#E6E6E6" : "#FFF4CE");
        statusText.Foreground = Fixed(now == State.Online ? "#0E5C0E" : now == State.Stopped ? "#3B3B3B" : "#6B4A00");
        navFoot.Text = (friendsOn ? friendAddress : "127.0.0.1") + ":" + loginPort + "\n" + T("World: {0}", worldName);
        if (now != State.Online) { cardUptime.Text = "00:00:00"; if (players.Count > 0) players.Clear(); }
        cardPlayers.Text = players.Count.ToString();
        cardPlayersMax.Text = maxPlayers > 0 ? T("of {0}", maxPlayers) : "";
        badgePlayers.Text = players.Count > 0 ? players.Count.ToString() : "";
        sidePlayersEmpty.Visibility = players.Count == 0 ? Visibility.Visible : Visibility.Collapsed;
        sidePlayersEmpty.Text = T(now == State.Online ? "Nobody is online." : "The server is not running.");
        cardErrors.Text = errorCount.ToString();
        cardErrors.Foreground = errorCount > 0 ? ErrBrush : Fixed("#1B1B1B");
        cardWarnings.Text = warningCount == 0 ? "" : warningCount == 1 ? T("and 1 warning") : T("and {0} warnings", warningCount);
        badgeErrors.Text = errorCount > 0 ? errorCount.ToString() : "";
        sideErrorsEmpty.Visibility = lastErrors.Count == 0 ? Visibility.Visible : Visibility.Collapsed;
        cardSave.Text = lastSave ?? T("None yet");
    }

    void Dialog(string title, string text, string ok, string cancel, Action onOk)
    {
        dlgTitle.Text = title; dlgText.Text = text; dlgOk.Content = ok;
        dlgCancel.Visibility = cancel == null ? Visibility.Collapsed : Visibility.Visible;
        if (cancel != null) dlgCancel.Content = cancel;
        dialogOk = onOk;
        overlay.Visibility = Visibility.Visible;
        dlgOk.Focus();
    }

    void OnClosing(object sender, CancelEventArgs e)
    {
        if (allowClose || (state == State.Stopped && !busy && jobs == 0)) return;
        e.Cancel = true;
        if (closing) return;
        Action close = CloseWhenDone;
        if (state != State.Online || players.Count == 0) // nobody to warn
        {
            closing = true;
            Say("panel", T("Closing the panel as soon as the work in progress ends."));
            BeginStop(close);
            return;
        }
        // Only after this event: showing a window that is closing is an error in WPF, and an error here closes it for good.
        UI(() =>
        {
            ShowWindow();
            Dialog(T("Stop the server and close?"), T("The server is running. It will kick the players, save everything and stop, and then this window closes."),
                T("Save, stop and close"), T("Keep it running"), () => { closing = true; BeginStop(close); });
        });
    }

    // A backup or an edit in progress ends first, and turns off the database it used.
    void CloseWhenDone()
    {
        if (jobs == 0) { allowClose = true; Window.Close(); return; }
        Thread wait = new Thread(() => { while (jobs > 0) Thread.Sleep(100); UI(CloseWhenDone); });
        wait.IsBackground = true;
        wait.Start();
    }

    // Windows is shutting down or signing out: it waits while the server saves.
    public void WindowsEnding()
    {
        if (state == State.Stopped && !busy && dbJobs == 0) return;
        IntPtr handle = new System.Windows.Interop.WindowInteropHelper(Window).Handle;
        closing = true; stopWanted = true; allowClose = true;
        ShutdownBlockReasonCreate(handle, T("Saving and stopping the server (this can take some seconds)..."));
        for (int i = 0; i < 600 && (busy || dbJobs > 0); i++) Thread.Sleep(100);
        if (!busy && state == State.Online)
        {
            busy = true;
            try { StopAll(); } catch { }
            busy = false;
        }
        ShutdownBlockReasonDestroy(handle);
    }

    // The window is gone. If an error closed it with the server on, the server still saves and stops: never left running without a panel.
    public void Leave()
    {
        if (state == State.Stopped && !busy && dbJobs == 0) return;
        closing = true; stopWanted = true;
        Say("warn", T("The panel closed with the server on. Saving and stopping it..."));
        for (int i = 0; i < 600 && (busy || dbJobs > 0); i++) Thread.Sleep(100);
        if (state != State.Stopped) { try { StopAll(); } catch (Exception error) { Say("err", error.Message); } }
    }

    public void Crash(Exception error)
    {
        try { File.AppendAllText(System.IO.Path.Combine(logDir, "launcher.log"), DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss ") + "PANEL ERROR " + error + Environment.NewLine); } catch { }
        Say("err", T("Panel error: {0}", error.Message));
    }

    void Copy(string text) { try { Clipboard.SetText(text); } catch { } }

    void Open(string target, string arguments)
    {
        try { if (arguments == null) Process.Start(target); else Process.Start(target, arguments); }
        catch (Exception error) { Say("err", T("Could not open {0}: {1}", target, error.Message)); }
    }

    void ListLogs() { ListFiles(logFiles, logDir, "*"); }
    void ListBackups() { ListFiles(backups, backupDir, "*.sql"); }

    void ListFiles(ObservableCollection<LogFileRow> rows, string folder, string pattern)
    {
        rows.Clear();
        try
        {
            List<FileInfo> files = new List<FileInfo>(new DirectoryInfo(folder).GetFiles(pattern));
            files.Sort((a, b) => b.LastWriteTime.CompareTo(a.LastWriteTime));
            foreach (FileInfo file in files)
                rows.Add(new LogFileRow { Name = file.Name, FullPath = file.FullName, Modified = file.LastWriteTime.ToString("yyyy-MM-dd HH:mm:ss"),
                    Size = file.Length < 1024 ? file.Length + " bytes" : file.Length < 1048576 ? (file.Length / 1024.0).ToString("0.0") + " KB" : (file.Length / 1048576.0).ToString("0.0") + " MB" });
        }
        catch { }
    }

    void OpenSelectedLog()
    {
        LogFileRow row = listLogs.SelectedItem as LogFileRow;
        if (row != null) Open("notepad.exe", "\"" + row.FullPath + "\"");
    }

    // ---------------- Console ----------------

    void Say(string kind, string text)
    {
        // Two commands answered at the same moment must not lose a line.
        lock (fileLock)
        {
            try { File.AppendAllText(System.IO.Path.Combine(logDir, "launcher.log"), DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss ") + text + Environment.NewLine); } catch { }
        }
        pending.Enqueue(new LogLine { At = DateTime.Now, Text = text, Kind = kind });
    }

    void ServerLine(string text)
    {
        DateTime now = DateTime.Now;
        lock (fileLock)
        {
            try { File.AppendAllText(System.IO.Path.Combine(logDir, "server-" + now.ToString("yyyy-MM-dd") + ".log"), now.ToString("HH:mm:ss ") + text + Environment.NewLine, new UTF8Encoding(false)); } catch { }
        }
        pending.Enqueue(new LogLine { At = now, Text = text, Server = true });
    }

    void Drain()
    {
        if (pending.IsEmpty) return;
        bool follow = chkFollow.IsChecked == true;
        BlockCollection blocks = consoleBox.Document.Blocks;
        LogLine line;
        int count = 0;
        while (count++ < 500 && pending.TryDequeue(out line))
        {
            if (line.Text.Trim().Length == 0) continue; // blank lines stay only in the log file
            if (line.Server) line.Kind = Classify(line);
            history.Add(line);
            if (Matches(line)) blocks.Add(Shown(line));
        }
        if (history.Count > 6000) history.RemoveRange(0, history.Count - 5000);
        while (blocks.Count > 1500) blocks.Remove(blocks.FirstBlock);
        if (follow) consoleBox.ScrollToEnd();
        Refresh();
    }

    Paragraph Shown(LogLine line)
    {
        string kind = line.Kind;
        Brush brush = kind == "err" ? ErrBrush : kind == "warn" ? WarnBrush : kind == "ok" ? OkBrush : kind == "info" ? InfoBrush : kind == "panel" ? PanelBrush : InkBrush;
        Paragraph paragraph = new Paragraph();
        paragraph.Margin = new Thickness(0);
        paragraph.LineHeight = 19;
        Run time = new Run(line.At.ToString("HH:mm:ss") + "  ");
        time.Foreground = TimeBrush;
        Run body = new Run(line.Server ? line.Text : "[panel] " + line.Text);
        body.Foreground = brush;
        paragraph.Inlines.Add(time);
        paragraph.Inlines.Add(body);
        return paragraph;
    }

    bool Matches(LogLine line)
    {
        if (logFilter == "errors" && line.Kind != "err" && line.Kind != "warn") return false;
        if (logFilter == "players" && !(line.Server && line.Kind == "info")) return false;
        if (logFilter == "panel" && line.Server) return false;
        return logSearch.Length == 0 || line.Text.IndexOf(logSearch, StringComparison.OrdinalIgnoreCase) >= 0;
    }

    void RebuildConsole()
    {
        BlockCollection blocks = consoleBox.Document.Blocks;
        blocks.Clear();
        List<Paragraph> shown = new List<Paragraph>();
        for (int i = history.Count - 1; i >= 0 && shown.Count < 1500; i--)
            if (Matches(history[i])) shown.Add(Shown(history[i]));
        for (int i = shown.Count - 1; i >= 0; i--) blocks.Add(shown[i]);
        consoleBox.ScrollToEnd();
    }

    // Colors a server line and feeds the list of errors. The lines right after an
    // error (file, message, stack traceback) belong to it.
    string Classify(LogLine line)
    {
        string text = line.Text;
        if (text.IndexOf("Saved house items", StringComparison.OrdinalIgnoreCase) >= 0 || text.IndexOf("Server saved", StringComparison.OrdinalIgnoreCase) >= 0)
            lastSave = line.At.ToString("HH:mm");
        // What the panel or a gamemaster says to everyone is never an error of the server.
        if (text.StartsWith("> Panel message to everyone") || text.StartsWith("> Broadcasted message")) { openBlock = null; return ""; }
        bool isError = ErrorText.IsMatch(text), isWarning = !isError && WarningText.IsMatch(text);
        bool inBlock = openBlock != null && (line.At - openBlock.At).TotalSeconds < 2 && openBlock.Lines < 16;
        if (inBlock && text.Trim().Length > 0 && !text.StartsWith(">") && !LoginText.IsMatch(text) && !isWarning && !(isError && text.Contains("[Error")))
        {
            openBlock.Lines++;
            // The line with file.lua:12: says more than "Lua Script Error".
            if (openBlock.Title.StartsWith("Lua Script Error") && Regex.IsMatch(text, @"\.lua:\d+:"))
            {
                openBlock.Detail = openBlock.Detail + "\n" + openBlock.Title;
                openBlock.Title = text.Trim();
            }
            else openBlock.Detail = openBlock.Detail + "\n" + text.TrimEnd();
            return openBlock.IsError ? "err" : "warn";
        }
        openBlock = null;
        if (isError || isWarning)
        {
            ErrorRow row = new ErrorRow { Title = text.Trim(), Time = line.At.ToString("HH:mm:ss"), Detail = line.At.ToString("HH:mm:ss"), IsError = isError,
                Brush = isError ? ErrBrush : WarnBrush, At = line.At, Lines = 1 };
            errors.Insert(0, row);
            lastErrors.Insert(0, row);
            while (lastErrors.Count > 4) lastErrors.RemoveAt(lastErrors.Count - 1);
            while (errors.Count > 500) errors.RemoveAt(errors.Count - 1);
            if (isError) errorCount++; else warningCount++;
            openBlock = row;
            if (isError && state == State.Online) Balloon(T("Server error"), row.Title, true);
            return isError ? "err" : "warn";
        }
        if (text.Contains("Server Online!") || text.Contains("[success]")) return "ok";
        Match login = LoginText.Match(text);
        if (login.Success)
        {
            // An invisible gamemaster is not in the table of players online: the console tells.
            string who = text.Substring(0, login.Index).Trim();
            if (login.Groups[1].Value == "in") consoleOnline.Add(who); else consoleOnline.Remove(who);
            PollPlayers();
            return "info";
        }
        return "";
    }

    // ---------------- Start, stop, restart ----------------

    void RunBusy(Action work, Action after) { RunBusy(work, after, "The server did not start"); }

    void RunBusy(Action work, Action after, string failTitle)
    {
        if (busy) return;
        busy = true;
        Refresh();
        Thread thread = new Thread(() =>
        {
            bool ok = true;
            try { work(); }
            catch (Exception error)
            {
                ok = false;
                if (state != State.Stopped) closing = false; // the X works again
                Say("err", error.Message);
                string message = error.Message;
                UI(() => { ShowWindowIfHidden(); Dialog(T(failTitle), message, "OK", null, null); Balloon(T(failTitle), message, false); });
            }
            busy = false;
            UI(() => { Refresh(); if (ok && after != null) after(); });
        });
        thread.IsBackground = true;
        thread.Start();
    }

    void BeginStart()
    {
        if (state != State.Stopped) return;
        overlay.Visibility = Visibility.Collapsed; dialogOk = null; // an old "did not start" message
        RunBusy(() => StartAll(true), null);
    }

    void BeginStop(Action after)
    {
        if (state == State.Stopped && !busy) { if (after != null) after(); return; }
        if (busy)
        {
            // Starting: waits for it to finish and then stops.
            stopWanted = true;
            Thread wait = new Thread(() => { while (busy) Thread.Sleep(200); UI(() => { stopWanted = false; BeginStop(after); }); });
            wait.IsBackground = true;
            wait.Start();
            return;
        }
        RunBusy(StopAll, after);
    }

    void BeginRestart()
    {
        if (state != State.Online) return;
        restartAt = null;
        RunBusy(() => { state = State.Stopping; UI(Refresh); StopServer(); state = State.Stopped; StartAll(false); }, null);
    }

    void StartAll(bool mayOpenGame)
    {
        state = State.Starting;
        UI(Refresh);
        try
        {
            ReadConfig();
            PatchClientAddress();
            lock (dbGate) { StartDatabase(); dbStartedByJob = false; } // a job of the Accounts page may be turning it off
            bool existed = File.Exists(System.IO.Path.Combine(dbData, "tibia74-schema-ok.txt"));
            PrepareDatabase();
            if (existed && autoBackup) AutoBackup();
            PrepareKey();
            InstallServerScript();
            StartServer();
        }
        catch
        {
            CloseDatabase();
            throw;
        }
        startedAt = DateTime.Now;
        state = State.Online;
        cpuKnown = false;
        Say("ok", knownPasswords ? T("The server is online. Account 2 / password 2 (Samples). GOD: account 1 / password 1 (Gamemaster on Antigas).") : T("The server is online."));
        if (friendsOn && knownPasswords) Say("warn", T("Friends can connect, and accounts 1 (GOD) and 2 still have the passwords everyone knows. Change them in Accounts."));
        if (friendsOn) Say("panel", T("Friends connect to {0}, ports {1} and {2}.", friendAddress, loginPort, gamePort));
        UI(() => { Refresh(); PollPlayers(); LoadTowns(); });
        if (mayOpenGame && openGame && !GameOpen()) UI(() => { if (!stopWanted) OpenGame(); }); // not if Stop or the X was pressed meanwhile
    }

    void StopAll()
    {
        state = State.Stopping;
        UI(Refresh);
        StopServer();
        CloseDatabase();
        Say("panel", T("Server and database stopped."));
    }

    // Turns the database off, or leaves that to the job still using it.
    void CloseDatabase()
    {
        lock (dbGate)
        {
            try { if (dbJobs > 0) dbStartedByJob = true; else StopDatabase(); } catch { }
            charsOld = true;
            state = State.Stopped;
        }
    }

    string MissingFile()
    {
        foreach (string required in new string[] {
            @"mariadb\bin\mariadbd.exe", @"mariadb\bin\mariadb.exe", @"mariadb\bin\mariadb-install-db.exe",
            @"server\tfs.exe", @"server\config.lua", @"server\schema.sql", @"client\Antigas_gl.exe", @"client\init.lua" })
            if (!File.Exists(System.IO.Path.Combine(root, required))) return required;
        return null;
    }

    void ReadConfig()
    {
        LuaConfig config = new LuaConfig(configFile);
        dbPort = config.GetInt("mysqlPort", 3317);
        loginPort = config.GetInt("loginProtocolPort", 7171);
        gamePort = config.GetInt("gameProtocolPort", 7172);
        maxPlayers = config.GetInt("maxPlayers", 0);
        worldName = config.Get("serverName", "Antigas - Local");
        string ip = config.Get("ip", "127.0.0.1");
        friendsOn = ip != "127.0.0.1" && config.Get("bindOnlyGlobalAddress", "true") == "false";
        friendAddress = friendsOn ? ip : "";
    }

    // The client of the folder logs in on the port of config.lua.
    void PatchClientAddress()
    {
        string init = System.IO.Path.Combine(clientDir, "init.lua");
        string text = File.ReadAllText(init);
        string updated = Regex.Replace(text, "\"127\\.0\\.0\\.1:\\d+:772\"", "\"127.0.0.1:" + loginPort + ":772\"");
        if (updated != text) File.WriteAllText(init, updated, new UTF8Encoding(false));
        // The login window of the client only accepts the local address it knows.
        string enter = System.IO.Path.Combine(clientDir, @"modules\client_entergame\entergame.lua");
        bool known = false;
        if (File.Exists(enter))
        {
            text = File.ReadAllText(enter);
            Regex address = new Regex("'127\\.0\\.0\\.1:\\d+:772'");
            known = address.IsMatch(text);
            updated = address.Replace(text, "'127.0.0.1:" + loginPort + ":772'");
            if (updated != text) File.WriteAllText(enter, updated, new UTF8Encoding(false));
        }
        if (!known && loginPort != 7171)
            Say("warn", T("The game of this folder may refuse a login port other than 7171. If it does, set the login port back to 7171 in Settings."));
    }

    bool GameOpen() { return FindProcess("Antigas_gl", System.IO.Path.Combine(clientDir, "Antigas_gl.exe")) != null; }

    // Antigas.exe was opened a second time.
    public void OpenedAgain()
    {
        UI(() =>
        {
            ShowWindow();
            if (busy || closing) return;
            if (state == State.Stopped && autoStart) BeginStart();
            else if (state == State.Online && openGame && !GameOpen()) OpenGame();
        });
    }

    void OpenGame()
    {
        try
        {
            ProcessStartInfo info = new ProcessStartInfo(System.IO.Path.Combine(clientDir, "Antigas_gl.exe"));
            info.WorkingDirectory = clientDir;
            info.UseShellExecute = false;
            Process.Start(info);
            Say("panel", T("Opening the game."));
        }
        catch (Exception error) { Say("err", T("Could not open the game: {0}", error.Message)); }
    }

    // ---------------- Database ----------------

    void StartDatabase()
    {
        if (PortOpen(dbPort))
        {
            database = FindProcess("mariadbd", System.IO.Path.Combine(dbBin, "mariadbd.exe"));
            if (database == null)
                throw new Exception(T("Port {0} is in use by another program (maybe another copy of this package). Close it and press Start again.", dbPort));
            Say("panel", T("The database is already on."));
            return;
        }
        if (!File.Exists(System.IO.Path.Combine(dbData, "my.ini")))
        {
            Say("panel", T("First time: creating the database. This takes about a minute..."));
            if (Directory.Exists(dbData) && Directory.GetFileSystemEntries(dbData).Length > 0)
                throw new Exception(T("The database folder exists but is incomplete (no my.ini). Rename it and press Start again."));
            // Created in a temporary folder: an interrupted installation starts over next time.
            string creating = dbData + ".creating";
            if (Directory.Exists(creating)) Directory.Delete(creating, true);
            if (Directory.Exists(dbData)) Directory.Delete(dbData);
            int code = RunHidden(System.IO.Path.Combine(dbBin, "mariadb-install-db.exe"),
                "--datadir=\"" + creating + "\" --port=" + dbPort, System.IO.Path.Combine(logDir, "database-install.log"));
            if (code != 0) throw new Exception(T("Could not create the database (see logs\\database-install.log)."));
            Directory.Move(creating, dbData);
        }
        Say("panel", T("Starting the database..."));
        ProcessStartInfo info = new ProcessStartInfo(System.IO.Path.Combine(dbBin, "mariadbd.exe"),
            "--defaults-file=\"" + System.IO.Path.Combine(dbData, "my.ini") + "\" --port=" + dbPort +
            " --datadir=\"" + dbData + "\" --bind-address=127.0.0.1" + DatabaseOptions + " --log-error=\"" + System.IO.Path.Combine(logDir, "database.err") + "\"");
        info.WorkingDirectory = root;
        info.UseShellExecute = false;
        info.CreateNoWindow = true;
        database = Process.Start(info);
        for (int i = 0; i < 120 && !PortOpen(dbPort) && !database.HasExited; i++) Thread.Sleep(500);
        if (!PortOpen(dbPort)) throw new Exception(T("The database did not start (see logs\\database.err)."));
    }

    // Same as the production server. The first two are what keeps a confirmed save after a crash or a power cut.
    const string DatabaseOptions = " --innodb-flush-log-at-trx-commit=1 --innodb-doublewrite=ON" +
        " --character-set-server=utf8mb4 --collation-server=utf8mb4_uca1400_ai_ci";

    // The database closed by itself with the server on: opens it again (it recovers alone) and the server reconnects.
    void WatchDatabase()
    {
        if (database == null || !database.HasExited || Interlocked.Exchange(ref databaseBusy, 1) == 1) return;
        ThreadPool.QueueUserWorkItem(o =>
        {
            try { ReopenDatabase(); }
            catch (Exception error) { Say("err", error.Message); Thread.Sleep(10000); }
            Interlocked.Exchange(ref databaseBusy, 0);
        });
    }

    bool ReopenDatabase()
    {
        lock (dbGate)
        {
            if (state == State.Stopped || database == null || !database.HasExited) return false;
            Say("err", T("The database closed by itself. Opening it again..."));
            StartDatabase();
            Say("ok", T("The database is back. Everything that was saved is there."));
            return true;
        }
    }

    void PrepareDatabase()
    {
        string marker = System.IO.Path.Combine(dbData, "tibia74-schema-ok.txt");
        string importing = System.IO.Path.Combine(dbData, "tibia74-schema-importing.txt");
        if (!File.Exists(marker))
        {
            Say("panel", T("Creating the game tables..."));
            // A first start that was interrupted leaves half of the tables and no player yet.
            if (File.Exists(importing)) Sql("DROP DATABASE IF EXISTS tibia_local;", "root", null);
            Sql("CREATE DATABASE IF NOT EXISTS tibia_local CHARACTER SET utf8mb4;\n" +
                "CREATE USER IF NOT EXISTS 'localgame'@'127.0.0.1' IDENTIFIED BY 'localgame';\n" +
                "CREATE USER IF NOT EXISTS 'localgame'@'localhost' IDENTIFIED BY 'localgame';\n" +
                "GRANT ALL PRIVILEGES ON tibia_local.* TO 'localgame'@'127.0.0.1';\n" +
                "GRANT ALL PRIVILEGES ON tibia_local.* TO 'localgame'@'localhost';\nFLUSH PRIVILEGES;\n", "root", null);
            string tables = Sql("SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='tibia_local';", "root", null).Trim();
            if (tables != "0") throw new Exception(T("The database already has tables but was not marked as ready. Nothing was deleted."));
            File.WriteAllText(importing, "");
            Sql(File.ReadAllText(System.IO.Path.Combine(serverDir, "schema.sql")), "localgame", "tibia_local");
            File.WriteAllText(marker, DateTime.Now.ToString("s"));
            File.Delete(importing);
        }
        // The GOD account 1 / 1, only once: what the Accounts page changes later stays.
        string god = System.IO.Path.Combine(dbData, "tibia74-god-ok.txt");
        if (!File.Exists(god))
        {
            if (Sql(GodSql, "localgame", "tibia_local").Contains("dev-other-password"))
                Say("warn", T("Account 1 already exists with another password; the GOD account (1 / 1) was not created."));
            File.WriteAllText(god, "");
        }
        knownPasswords = Sql("SELECT COUNT(*) FROM accounts WHERE id IN (1, 2) AND password = SHA1(id);", "localgame", "tibia_local").Trim() == "2";
        // What the panel asks the running server to do, and the towns the server tells back.
        Sql("CREATE TABLE IF NOT EXISTS panel_commands (id INT AUTO_INCREMENT PRIMARY KEY, command VARCHAR(32) NOT NULL, param VARCHAR(255) NOT NULL DEFAULT '', done TINYINT NOT NULL DEFAULT 0, result VARCHAR(255) NOT NULL DEFAULT '');\n" +
            "CREATE TABLE IF NOT EXISTS panel_towns (id INT PRIMARY KEY, name VARCHAR(64) NOT NULL, x INT NOT NULL, y INT NOT NULL, z INT NOT NULL);\n" +
            "DELETE FROM panel_commands;\n", "localgame", "tibia_local");
    }

    const string GodSql = @"DELIMITER //
BEGIN NOT ATOMIC
  IF NOT EXISTS (SELECT 1 FROM accounts WHERE id = 1) THEN
    INSERT INTO accounts (id,password,type,premdays) VALUES (1,SHA1('1'),5,0);
  END IF;
  IF EXISTS (SELECT 1 FROM accounts WHERE id = 1 AND password = SHA1('1')) THEN
    UPDATE accounts SET type = 5 WHERE id = 1;
    IF NOT EXISTS (SELECT 1 FROM players WHERE name = 'Gamemaster on Antigas') THEN
      UPDATE players SET name = 'Gamemaster on Antigas' WHERE name = 'Dev' AND account_id = 1;
    END IF;
    IF EXISTS (SELECT 1 FROM players WHERE name = 'Gamemaster on Antigas') THEN
      UPDATE players SET account_id = 1, group_id = 3 WHERE name = 'Gamemaster on Antigas';
    ELSE
      INSERT INTO players (name,account_id,group_id,town_id,posx,posy,posz,cap,conditions,comment,sex,looktype)
      VALUES ('Gamemaster on Antigas',1,3,1,32369,32241,7,400,X'','Local developer character',1,75);
    END IF;
    SELECT 'dev-ok';
  ELSE
    SELECT 'dev-other-password';
  END IF;
END//
";

    static string Esc(string value) { return value.Replace("\\", "\\\\").Replace("'", "''"); }

    string Sql(string text, string user, string database) { return Sql(text, null, user, database); }

    // Runs SQL text, or a .sql file sent byte by byte (a backup).
    string Sql(string text, string file, string user, string database)
    {
        string args = "--protocol=TCP -h127.0.0.1 -P" + dbPort + " -u" + user +
            (user == "localgame" ? " -plocalgame" : "") + " -N -B --default-character-set=utf8mb4" +
            (database != null ? " " + database : "");
        ProcessStartInfo info = new ProcessStartInfo(System.IO.Path.Combine(dbBin, "mariadb.exe"), args);
        info.UseShellExecute = false;
        info.CreateNoWindow = true;
        info.RedirectStandardInput = true;
        info.RedirectStandardOutput = true;
        info.RedirectStandardError = true;
        info.StandardOutputEncoding = Encoding.UTF8;
        using (Process process = Process.Start(info))
        {
            StringBuilder error = new StringBuilder();
            process.ErrorDataReceived += (s, e) => { if (e.Data != null && !e.Data.StartsWith("WARNING")) error.AppendLine(e.Data); };
            process.BeginErrorReadLine();
            Thread writer = new Thread(() =>
            {
                try
                {
                    if (file != null)
                    {
                        using (FileStream source = File.OpenRead(file)) source.CopyTo(process.StandardInput.BaseStream);
                        process.StandardInput.BaseStream.Close();
                    }
                    else
                        using (StreamWriter input = new StreamWriter(process.StandardInput.BaseStream, new UTF8Encoding(false)))
                            input.Write(text);
                }
                catch { }
            });
            writer.Start();
            string output = process.StandardOutput.ReadToEnd();
            writer.Join();
            process.WaitForExit();
            if (process.ExitCode != 0)
            {
                // The client repeats the bad query between dashes: only its ERROR line matters.
                string all = error.ToString(), line = Array.Find(all.Split('\n'), x => x.StartsWith("ERROR"));
                throw new Exception(T("Database error: {0}", (line ?? all).Trim()));
            }
            return output;
        }
    }

    void StopDatabase()
    {
        Process database = FindProcess("mariadbd", System.IO.Path.Combine(dbBin, "mariadbd.exe"));
        if (database == null) return;
        RunHidden(System.IO.Path.Combine(dbBin, "mariadb-admin.exe"), "--protocol=TCP -h127.0.0.1 -P" + dbPort + " -uroot shutdown", null);
        database.WaitForExit(30000); // opening again right away needs the port and the files free
    }

    // ---------------- Players online ----------------

    static readonly string[] Vocations = { "None", "Sorcerer", "Druid", "Paladin", "Knight", "Master Sorcerer", "Elder Druid", "Royal Paladin", "Elite Knight" };

    void PollPlayers()
    {
        if (state != State.Online || Interlocked.Exchange(ref playersBusy, 1) == 1) return;
        StringBuilder names = new StringBuilder("''");
        foreach (string name in consoleOnline) names.Append(",'").Append(Esc(name)).Append("'");
        string hiddenText = T("hidden");
        ThreadPool.QueueUserWorkItem(o =>
        {
            List<PlayerRow> rows = null;
            try
            {
                string output = Sql("SELECT p.name, p.level, p.vocation, p.group_id, o.player_id IS NULL FROM players p LEFT JOIN players_online o ON o.player_id = p.id " +
                    "WHERE o.player_id IS NOT NULL OR p.name IN (" + names + ") ORDER BY p.group_id DESC, p.level DESC, p.name;", "localgame", "tibia_local");
                rows = new List<PlayerRow>();
                foreach (string line in output.Split(new char[] { '\n' }, StringSplitOptions.RemoveEmptyEntries))
                {
                    string[] cell = line.TrimEnd('\r').Split('\t');
                    if (cell.Length < 4) continue;
                    int vocation, group;
                    int.TryParse(cell[2], out vocation);
                    int.TryParse(cell[3], out group);
                    string role = group >= 3 ? "GOD" : group == 2 ? "Gamemaster" : "Player";
                    bool hidden = cell.Length > 4 && cell[4] == "1";
                    rows.Add(new PlayerRow { Name = cell[0], Level = cell[1], Group = role + (hidden ? " (" + hiddenText + ")" : ""),
                        Vocation = vocation >= 0 && vocation < Vocations.Length ? Vocations[vocation] : cell[2],
                        Info = (group >= 3 ? "GOD" : group == 2 ? "GM" : "Level " + cell[1]) + (hidden ? " (" + hiddenText + ")" : "") });
                }
            }
            catch { }
            Interlocked.Exchange(ref playersBusy, 0);
            if (rows != null) UI(() =>
            {
                if (state != State.Online) return;
                PlayerRow chosen = listPlayers.SelectedItem as PlayerRow;
                players.Clear();
                foreach (PlayerRow row in rows)
                {
                    players.Add(row);
                    if (chosen != null && row.Name == chosen.Name) listPlayers.SelectedItem = row;
                }
                Refresh();
            });
        });
    }

    // ---------------- RSA key ----------------

    void PrepareKey()
    {
        string keyFile = System.IO.Path.Combine(serverDir, "rsa.txt");
        if (!File.Exists(keyFile))
        {
            Say("panel", T("Generating the RSA key of this installation..."));
            BigInteger p, q;
            do
            {
                using (RSACryptoServiceProvider rsa = new RSACryptoServiceProvider(1024))
                {
                    RSAParameters parameters = rsa.ExportParameters(true);
                    p = FromBigEndian(parameters.P);
                    q = FromBigEndian(parameters.Q);
                }
            } while (p == q || (p * q).ToByteArray().Length != 129); // exactly 1024 bits (+ sign byte)
            File.WriteAllText(keyFile, p.ToString() + "\n" + q.ToString() + "\n", Encoding.ASCII);
        }
        string[] parts = File.ReadAllText(keyFile).Split(new char[] { ' ', '\r', '\n', '\t' }, StringSplitOptions.RemoveEmptyEntries);
        string modulus = (BigInteger.Parse(parts[0]) * BigInteger.Parse(parts[1])).ToString();
        string init = System.IO.Path.Combine(clientDir, "init.lua");
        string text = File.ReadAllText(init);
        string updated = Regex.Replace(text, "ANTIGAS_RSA_PUBLIC_KEY = \"[^\"]+\"", "ANTIGAS_RSA_PUBLIC_KEY = \"" + modulus + "\"");
        if (updated != text) File.WriteAllText(init, updated, new UTF8Encoding(false));
        // Relative to the server folder: the server cannot read a path with letters of another alphabet.
        Environment.SetEnvironmentVariable("ANTIGAS_RSA_KEY_FILE", "rsa.txt");
    }

    static BigInteger FromBigEndian(byte[] bytes)
    {
        byte[] little = new byte[bytes.Length + 1];
        for (int i = 0; i < bytes.Length; i++) little[i] = bytes[bytes.Length - 1 - i];
        return new BigInteger(little);
    }

    // ---------------- Server ----------------

    void StartServer()
    {
        Process old = FindProcess("tfs", System.IO.Path.Combine(serverDir, "tfs.exe"));
        if (old != null)
        {
            Say("warn", T("A server of this folder was already running outside the panel. Saving and stopping it first..."));
            StopProcess(old);
        }
        if (PortOpen(loginPort) || PortOpen(gamePort))
            throw new Exception(T("Ports {0} and {1} are in use by another Tibia server. Close it, or change the ports in Settings, and press Start again.", loginPort, gamePort));
        Say("panel", T("Starting the server. Loading the map takes some seconds..."));
        consoleOnline.Clear();
        ProcessStartInfo info = new ProcessStartInfo(System.IO.Path.Combine(serverDir, "tfs.exe"));
        info.WorkingDirectory = serverDir;
        info.UseShellExecute = false;
        info.CreateNoWindow = true; // a console without a window: the server still receives Ctrl+C
        info.RedirectStandardOutput = true;
        info.RedirectStandardError = true;
        info.RedirectStandardInput = true;
        info.StandardOutputEncoding = Encoding.UTF8;
        info.StandardErrorEncoding = Encoding.UTF8;
        info.EnvironmentVariables["ANTIGAS_PANEL"] = "1"; // tfs.exe only opens from here
        Process process = new Process();
        process.StartInfo = info;
        process.EnableRaisingEvents = true;
        process.OutputDataReceived += (s, e) => { if (e.Data != null) ServerLine(e.Data); };
        process.ErrorDataReceived += (s, e) => { if (e.Data != null) ServerLine(e.Data); };
        process.Exited += (s, e) => ServerExited(process);
        stopping = false;
        server = process;
        process.Start();
        process.BeginOutputReadLine();
        process.BeginErrorReadLine();
        try { process.StandardInput.Close(); } catch { } // "press enter" after a startup error returns at once
        for (int i = 0; i < 480; i++)
        {
            if (process.HasExited) { server = null; throw new Exception(T("The server closed while starting. The console shows why.")); }
            if (PortOpen(loginPort) && PortOpen(gamePort)) return;
            Thread.Sleep(500);
        }
        stopping = true;
        try { process.Kill(); } catch { }
        server = null;
        throw new Exception(T("The server did not open its ports after 4 minutes and was ended. The console shows how far it went."));
    }

    // The server closes by itself at the daily server save: opens it again.
    void ServerExited(Process process)
    {
        if (process != server || stopping || state != State.Online) return;
        bool longRun = (DateTime.Now - startedAt).TotalSeconds > 60, crashed = true;
        try { crashed = process.ExitCode != 0; } catch { }
        server = null;
        if (longRun)
        {
            if (crashed)
            {
                Say("err", T("The server crashed. Opening it again: the last save counts."));
                UI(() => Balloon(T("The server closed"), T("The server crashed. Opening it again: the last save counts."), false));
            }
            else Say("warn", T("The server closed by itself (server save). Opening it again..."));
            Thread.Sleep(3000);
            // Stop pressed during the wait: the server stays closed.
            if (stopping || busy || state != State.Online) return;
            UI(() =>
            {
                if (stopping || busy || state != State.Online) return;
                state = State.Stopped;
                RunBusy(() => StartAll(false), null);
            });
        }
        else
        {
            Say("err", T("The server closed by itself right after starting. The console shows why."));
            UI(() =>
            {
                if (busy || state != State.Online) return;
                RunBusy(() => { state = State.Stopping; CloseDatabase(); }, null);
                Balloon(T("The server closed"), T("The server closed by itself right after starting. The console shows why."), false);
            });
        }
    }

    void StopServer()
    {
        stopping = true;
        Process process = server;
        server = null;
        if (process == null || process.HasExited) return;
        try { if (ReopenDatabase()) Thread.Sleep(2500); } catch (Exception error) { Say("err", error.Message); } // the last save needs it
        Say("panel", T("Saving and stopping the server (this can take some seconds)..."));
        bool clean = StopProcess(process);
        Say(clean ? "panel" : "warn", clean ? T("The server saved and closed.") : T("The server did not answer and was ended (the last automatic save counts)."));
    }

    // Sends Ctrl+C to the console of the server: it kicks the players, saves and closes.
    bool StopProcess(Process process)
    {
        bool sent = false;
        try
        {
            FreeConsole();
            if (AttachConsole((uint)process.Id))
            {
                SetConsoleCtrlHandler(IntPtr.Zero, true); // this panel ignores the Ctrl+C it sends
                sent = GenerateConsoleCtrlEvent(0, 0);
                Thread.Sleep(300);
                FreeConsole();
                // Back to normal: a server started later would inherit "ignore Ctrl+C".
                SetConsoleCtrlHandler(IntPtr.Zero, false);
            }
        }
        catch { }
        bool clean = sent && process.WaitForExit(60000);
        if (!clean) { try { process.Kill(); process.WaitForExit(5000); } catch { } }
        return clean;
    }

    static Process FindProcess(string name, string file)
    {
        string expected = System.IO.Path.GetFullPath(file);
        foreach (Process process in Process.GetProcessesByName(name))
        {
            try
            {
                if (string.Equals(System.IO.Path.GetFullPath(process.MainModule.FileName), expected, StringComparison.OrdinalIgnoreCase))
                    return process;
            }
            catch { }
        }
        return null;
    }

    static bool PortOpen(int port)
    {
        try
        {
            using (TcpClient client = new TcpClient())
            {
                IAsyncResult result = client.BeginConnect("127.0.0.1", port, null, null);
                bool ok = result.AsyncWaitHandle.WaitOne(400) && client.Connected;
                if (ok) client.EndConnect(result);
                return ok;
            }
        }
        catch { return false; }
    }

    int RunHidden(string file, string arguments, string log)
    {
        ProcessStartInfo info = new ProcessStartInfo(file, arguments);
        info.WorkingDirectory = root;
        info.UseShellExecute = false;
        info.CreateNoWindow = true;
        info.RedirectStandardOutput = true;
        info.RedirectStandardError = true;
        using (Process process = Process.Start(info))
        {
            StringBuilder all = new StringBuilder();
            process.OutputDataReceived += (s, e) => { if (e.Data != null) lock (all) all.AppendLine(e.Data); };
            process.ErrorDataReceived += (s, e) => { if (e.Data != null) lock (all) all.AppendLine(e.Data); };
            process.BeginOutputReadLine();
            process.BeginErrorReadLine();
            process.WaitForExit();
            if (log != null) File.WriteAllText(log, all.ToString());
            return process.ExitCode;
        }
    }

    // ---------------- Settings ----------------

    void LoadIni()
    {
        Text.Language = CultureInfo.CurrentUICulture.Name.StartsWith("pt", StringComparison.OrdinalIgnoreCase) ? "pt" : "en";
        try
        {
            if (!File.Exists(iniFile)) return;
            foreach (string line in File.ReadAllLines(iniFile))
            {
                int cut = line.IndexOf('=');
                if (cut < 1) continue;
                string key = line.Substring(0, cut), value = line.Substring(cut + 1).Trim();
                bool on = value == "1";
                if (key == "openGame") openGame = on;
                else if (key == "autoStart") autoStart = on;
                else if (key == "tray") trayOn = on;
                else if (key == "notify") notifyOn = on;
                else if (key == "autoBackup") autoBackup = on;
                else if (key == "dailyRestart") dailyRestart = on;
                else if (key == "dailyTime" && Regex.IsMatch(value, "^([01][0-9]|2[0-3]):[0-5][0-9]$")) dailyTime = value;
                else if (key == "language" && (value == "pt" || value == "en")) Text.Language = value;
            }
        }
        catch { }
    }

    void SaveIni()
    {
        try
        {
            File.WriteAllText(iniFile, "openGame=" + (openGame ? "1" : "0") + "\r\nautoStart=" + (autoStart ? "1" : "0") + "\r\ntray=" + (trayOn ? "1" : "0") +
                "\r\nnotify=" + (notifyOn ? "1" : "0") + "\r\nautoBackup=" + (autoBackup ? "1" : "0") + "\r\ndailyRestart=" + (dailyRestart ? "1" : "0") +
                "\r\ndailyTime=" + dailyTime + "\r\nlanguage=" + Text.Language + "\r\n");
        }
        catch { }
    }

    void LoadSettingsForm(LuaConfig config)
    {
        setName.Text = config.Get("serverName", "Antigas - Local");
        string type = config.Get("worldType", "pvp").ToLowerInvariant();
        setNoPvp.IsChecked = type == "no-pvp"; setEnforced.IsChecked = type == "pvp-enforced"; setPvp.IsChecked = type != "no-pvp" && type != "pvp-enforced";
        setMaxPlayers.Text = config.Get("maxPlayers", "2000");
        setMotd.Text = config.Get("motd", "");
        setExp.Text = config.Get("rateExp", "1"); setSkill.Text = config.Get("rateSkill", "1");
        setMagic.Text = config.Get("rateMagic", "1"); setLoot.Text = config.Get("rateLoot", "1");
        setLoginPort.Text = config.Get("loginProtocolPort", "7171"); setGamePort.Text = config.Get("gameProtocolPort", "7172");
        setPremium.IsChecked = config.Get("freePremium", "true") == "true";
        setDeath.Text = config.Get("deathLosePercent", "10");
        setPz.Text = (config.GetInt("pzLocked", 60000) / 1000).ToString();
        setIdle.Text = config.Get("kickIdlePlayerAfterMinutes", "15");
        setProtection.Text = config.Get("protectionLevel", "1");
        setRedSkull.Text = config.Get("killsDayRedSkull", "3");
        int rent = Array.IndexOf(RentValues, config.Get("houseRentPeriod", "weekly").ToLowerInvariant());
        if (setRent.Items.Count == 0) foreach (string name in RentNames) setRent.Items.Add(T(name));
        setRent.SelectedIndex = rent < 0 ? 0 : rent;
        setOneChar.IsChecked = config.Get("onePlayerOnlinePerAccount", "true") == "true";
        setLearnSpells.IsChecked = config.Get("needLearnSpells", "true") == "true";
        setShowLoot.IsChecked = config.Get("showMonsterLoot", "true") == "true";
        string ip = config.Get("ip", "127.0.0.1");
        bool friends = ip != "127.0.0.1" && config.Get("bindOnlyGlobalAddress", "true") == "false";
        setFriends.IsChecked = friends;
        setFriendAddress.Text = friends ? ip : LanAddress();
        setOpenGame.IsChecked = openGame; setAutoStart.IsChecked = autoStart; setTray.IsChecked = trayOn; setNotify.IsChecked = notifyOn;
        setAutoBackup.IsChecked = autoBackup; setDailyRestart.IsChecked = dailyRestart; setDailyTime.Text = dailyTime;
    }

    // The address of this computer in the home network.
    static string LanAddress()
    {
        try
        {
            foreach (NetworkInterface card in NetworkInterface.GetAllNetworkInterfaces())
            {
                if (card.OperationalStatus != OperationalStatus.Up || card.NetworkInterfaceType == NetworkInterfaceType.Loopback) continue;
                IPInterfaceProperties properties = card.GetIPProperties();
                if (properties.GatewayAddresses.Count == 0) continue;
                foreach (UnicastIPAddressInformation address in properties.UnicastAddresses)
                    if (address.Address.AddressFamily == AddressFamily.InterNetwork) return address.Address.ToString();
            }
        }
        catch { }
        return "";
    }

    void Note(string text, bool bad)
    {
        settingsNote.Text = text;
        settingsNote.Foreground = bad ? ErrBrush : PanelBrush;
    }

    static bool Number(TextBox box, int min, int max, out int value)
    {
        return int.TryParse(box.Text.Trim(), NumberStyles.None, CultureInfo.InvariantCulture, out value) && value >= min && value <= max;
    }

    bool Bad(string text, Control focus)
    {
        Note(text, true);
        if (focus != null) focus.Focus();
        return false;
    }

    // config.lua edited in Notepad: the form shows it, instead of saving the old values over it.
    bool RereadConfig()
    {
        if (loading) return false;
        try
        {
            DateTime changed = File.GetLastWriteTimeUtc(configFile);
            if (changed == configSeen) return false;
            LoadSettingsForm(new LuaConfig(configFile));
            configSeen = changed;
            if (state == State.Stopped && !busy) { ReadConfig(); Refresh(); }
            Note(T("config.lua was changed outside the panel, so the form was read again. Check it and press Save if you change anything."), false);
            return true;
        }
        catch { return false; } // still being written
    }

    bool SaveSettings()
    {
        if (RereadConfig()) return false;
        int max, exp, skill, magic, loot, login, game, death, pz, idle, protection, redSkull;
        string name = setName.Text.Trim();
        if (name.Length == 0) return Bad(T("Give the world a name."), setName);
        if (!Number(setMaxPlayers, 1, 10000, out max)) return Bad(T("Max players must be a number from 1 to 10000."), setMaxPlayers);
        if (!Number(setExp, 1, 1000, out exp)) return Bad(T("The experience rate must be a whole number from 1 to 1000."), setExp);
        if (!Number(setSkill, 1, 1000, out skill)) return Bad(T("The skill rate must be a whole number from 1 to 1000."), setSkill);
        if (!Number(setMagic, 1, 1000, out magic)) return Bad(T("The magic level rate must be a whole number from 1 to 1000."), setMagic);
        if (!Number(setLoot, 1, 1000, out loot)) return Bad(T("The loot rate must be a whole number from 1 to 1000."), setLoot);
        if (!Number(setLoginPort, 1024, 65535, out login)) return Bad(T("The login port must be a number from 1024 to 65535."), setLoginPort);
        if (!Number(setGamePort, 1024, 65535, out game)) return Bad(T("The game port must be a number from 1024 to 65535."), setGamePort);
        if (login == game) return Bad(T("The login port and the game port must be different."), setGamePort);
        if (login == dbPort || game == dbPort) return Bad(T("Port {0} belongs to the database of this package. Choose another one.", dbPort), null);
        if (!Number(setDeath, 0, 100, out death)) return Bad(T("The loss on death must be a number from 0 to 100."), setDeath);
        if (!Number(setPz, 0, 3600, out pz)) return Bad(T("The fight lock must be a number of seconds from 0 to 3600."), setPz);
        if (!Number(setIdle, 1, 1440, out idle)) return Bad(T("The idle time must be a number of minutes from 1 to 1440."), setIdle);
        if (!Number(setProtection, 0, 999, out protection)) return Bad(T("The protection level must be a number from 0 to 999."), setProtection);
        if (!Number(setRedSkull, 1, 999, out redSkull)) return Bad(T("The kills for a red skull must be a number from 1 to 999."), setRedSkull);
        string time = setDailyTime.Text.Trim();
        if (!Regex.IsMatch(time, "^([01][0-9]|2[0-3]):[0-5][0-9]$")) return Bad(T("Write the time of the daily restart as HH:MM, like 05:00."), setDailyTime);
        bool friends = setFriends.IsChecked == true;
        string address = setFriendAddress.Text.Trim();
        // The server tells the game four numbers: a name like myserver.ddns.net would never connect.
        System.Net.IPAddress parsed;
        if (friends && (!Regex.IsMatch(address, @"^[1-9]\d{0,2}(\.\d{1,3}){3}$") || !System.Net.IPAddress.TryParse(address, out parsed)))
            return Bad(T("Write the address your friends will use as four numbers, like 192.168.0.10. A name does not work in this game."), setFriendAddress);
        if (friends && address.StartsWith("127.")) return Bad(T("127.0.0.1 only works on this computer. Write the address of this computer in the network."), setFriendAddress);
        try
        {
            LuaConfig config = new LuaConfig(configFile);
            config.SetString("serverName", name);
            config.SetString("worldType", setNoPvp.IsChecked == true ? "no-pvp" : setEnforced.IsChecked == true ? "pvp-enforced" : "pvp");
            config.Set("maxPlayers", max.ToString());
            config.SetString("motd", setMotd.Text.Trim());
            config.Set("rateExp", exp.ToString()); config.Set("rateSkill", skill.ToString());
            config.Set("rateMagic", magic.ToString()); config.Set("rateLoot", loot.ToString());
            config.Set("loginProtocolPort", login.ToString()); config.Set("statusProtocolPort", login.ToString());
            config.Set("gameProtocolPort", game.ToString());
            config.Set("freePremium", setPremium.IsChecked == true ? "true" : "false");
            config.Set("deathLosePercent", death.ToString());
            config.Set("pzLocked", (pz * 1000).ToString());
            config.Set("kickIdlePlayerAfterMinutes", idle.ToString());
            config.Set("protectionLevel", protection.ToString());
            config.Set("killsDayRedSkull", redSkull.ToString());
            config.SetString("houseRentPeriod", RentValues[setRent.SelectedIndex < 0 ? 2 : setRent.SelectedIndex]);
            config.Set("onePlayerOnlinePerAccount", setOneChar.IsChecked == true ? "true" : "false");
            config.Set("needLearnSpells", setLearnSpells.IsChecked == true ? "true" : "false");
            config.Set("showMonsterLoot", setShowLoot.IsChecked == true ? "true" : "false");
            // The database never leaves this computer, whatever the server answers on.
            config.SetString("ip", friends ? address : "127.0.0.1");
            config.Set("bindOnlyGlobalAddress", friends ? "false" : "true");
            config.Save();
            configSeen = File.GetLastWriteTimeUtc(configFile);
            bool daily = setDailyRestart.IsChecked == true;
            if (daily != dailyRestart || time != dailyTime)
            {
                lastDaily = DateTime.MinValue; // a new time counts today too
                if (restartIsDaily) CancelRestart(true);
            }
            openGame = setOpenGame.IsChecked == true; autoStart = setAutoStart.IsChecked == true; trayOn = setTray.IsChecked == true;
            notifyOn = setNotify.IsChecked == true; autoBackup = setAutoBackup.IsChecked == true; dailyRestart = setDailyRestart.IsChecked == true;
            dailyTime = time;
            SaveIni();
            SetupTray();
        }
        catch (Exception error) { Note(T("Could not save: {0}", error.Message), true); return false; }
        if (state == State.Stopped) { ReadConfig(); Refresh(); }
        Note(state == State.Stopped ? T("Saved. The server will use these settings when it starts.") : T("Saved. Restart the server to use these settings."), false);
        return true;
    }

    // ---------------- Friends ----------------

    // A copy of the game that logs in on the address of this computer, to send to friends.
    void MakeFriendFolder()
    {
        // From the file: what was just saved counts even before the server restarts.
        LuaConfig config = new LuaConfig(configFile);
        string address = config.Get("ip", "127.0.0.1"), target = System.IO.Path.Combine(root, "game-for-friends");
        if (address == "127.0.0.1" || config.Get("bindOnlyGlobalAddress", "true") != "false") { Note(T("Turn on \"Let friends connect\" and press Save first."), true); return; }
        int port = config.GetInt("loginProtocolPort", 7171), worldPort = config.GetInt("gameProtocolPort", 7172);
        Note(T("Making the game folder for friends..."), false);
        Job(() =>
        {
            PrepareKey();
            if (Directory.Exists(target)) Directory.Delete(target, true);
            foreach (string folder in Directory.GetDirectories(clientDir, "*", SearchOption.AllDirectories))
                Directory.CreateDirectory(target + folder.Substring(clientDir.Length));
            Directory.CreateDirectory(target);
            foreach (string file in Directory.GetFiles(clientDir, "*", SearchOption.AllDirectories))
            {
                string extension = System.IO.Path.GetExtension(file).ToLowerInvariant();
                if (extension == ".log" || extension == ".otml" && System.IO.Path.GetFileName(file).ToLowerInvariant() == "config.otml") continue;
                File.Copy(file, target + file.Substring(clientDir.Length));
            }
            foreach (string relative in new string[] { "init.lua", @"modules\client_entergame\entergame.lua" })
            {
                string file = System.IO.Path.Combine(target, relative);
                if (!File.Exists(file)) continue;
                string text = File.ReadAllText(file);
                text = Regex.Replace(text, "([\"'])127\\.0\\.0\\.1:\\d+:772\\1", m => m.Groups[1].Value + address + ":" + port + ":772" + m.Groups[1].Value);
                File.WriteAllText(file, text, new UTF8Encoding(false));
            }
            File.WriteAllText(System.IO.Path.Combine(target, "READ ME.txt"),
                "Antigas 7.4 - game folder to play on a friend's server\r\n\r\nOpen Antigas_gl.exe and log in with the account your friend gave you.\r\n" +
                "The server is at " + address + " (ports " + port + " and " + worldPort + "). It only works while your friend's server is online.\r\n");
        }, error =>
        {
            if (error != null) { Note(T("Could not make the folder: {0}", error), true); return; }
            Note(T("Done. Zip the folder game-for-friends and send it to your friends."), false);
            if (selfTest == null) Open(target, null);
        });
    }

    // ---------------- Tray ----------------

    void SetupTray()
    {
        try
        {
            if (!trayOn)
            {
                if (tray != null) { tray.Visible = false; tray.Dispose(); tray = null; }
                return;
            }
            if (tray != null) return;
            tray = new System.Windows.Forms.NotifyIcon();
            tray.Icon = System.Drawing.Icon.ExtractAssociatedIcon(Assembly.GetExecutingAssembly().Location);
            tray.Text = "Antigas 7.4 Server";
            tray.DoubleClick += (s, e) => ShowWindow();
            tray.BalloonTipClicked += (s, e) => ShowWindow();
            System.Windows.Forms.ContextMenuStrip menu = new System.Windows.Forms.ContextMenuStrip();
            menu.Opening += (s, e) =>
            {
                menu.Items.Clear();
                menu.Items.Add(T("Open the panel"), null, (a, b) => ShowWindow());
                if (state == State.Stopped && !busy) menu.Items.Add(T("Start"), null, (a, b) => BeginStart());
                if (state == State.Online && !busy)
                {
                    menu.Items.Add(T("Open game"), null, (a, b) => OpenGame());
                    menu.Items.Add(T("Restart"), null, (a, b) => BeginRestart());
                    menu.Items.Add(T("Stop"), null, (a, b) => BeginStop(null));
                }
                menu.Items.Add(new System.Windows.Forms.ToolStripSeparator());
                menu.Items.Add(T("Close the panel"), null, (a, b) => { ShowWindow(); Window.Close(); });
                e.Cancel = false;
            };
            tray.ContextMenuStrip = menu;
            tray.Visible = true;
        }
        catch { tray = null; }
    }

    void ShowWindow()
    {
        Window.Show();
        if (Window.WindowState == WindowState.Minimized) Window.WindowState = wasMaximized ? WindowState.Maximized : WindowState.Normal;
        Window.Activate();
    }

    void ShowWindowIfHidden() { if (!Window.IsVisible) ShowWindow(); }

    // A balloon next to the clock, when the window is not the one in use.
    void Balloon(string title, string text, bool limited)
    {
        try
        {
            if (tray == null || !notifyOn || (Window.IsActive && Window.IsVisible)) return;
            if (limited && (DateTime.Now - lastBalloon).TotalSeconds < 60) return;
            lastBalloon = DateTime.Now;
            tray.ShowBalloonTip(6000, title, text.Length > 200 ? text.Substring(0, 200) : text, System.Windows.Forms.ToolTipIcon.None);
        }
        catch { }
    }

    // ---------------- Health ----------------

    void SampleHealth()
    {
        Process process = server;
        if (process == null) return;
        double megabytes;
        TimeSpan cpu;
        try
        {
            process.Refresh();
            if (process.HasExited) return;
            megabytes = process.WorkingSet64 / 1048576.0;
            cpu = process.TotalProcessorTime;
        }
        catch { return; }
        DateTime now = DateTime.Now;
        double percent = 0;
        if (cpuKnown && (now - lastCpuAt).TotalSeconds > 0.2)
            percent = Math.Max(0, Math.Min(100, (cpu - lastCpu).TotalSeconds / (now - lastCpuAt).TotalSeconds / Environment.ProcessorCount * 100));
        lastCpu = cpu; lastCpuAt = now; cpuKnown = true;
        Add(hPlayers, players.Count); Add(hCpu, percent); Add(hMem, megabytes);
        cardHealth.Text = megabytes.ToString("0") + " MB";
        if (navHealth.IsChecked == true) DrawCharts();
    }

    static void Add(List<double> values, double value)
    {
        values.Add(value);
        if (values.Count > 1800) values.RemoveAt(0); // one hour, a sample every 2 seconds
    }

    void DrawCharts()
    {
        healthPlayers.Text = hPlayers.Count == 0 ? "" : T("{0} now", hPlayers[hPlayers.Count - 1].ToString("0"));
        healthCpu.Text = hCpu.Count == 0 ? "" : hCpu[hCpu.Count - 1].ToString("0") + "%";
        healthMem.Text = hMem.Count == 0 ? "" : hMem[hMem.Count - 1].ToString("0") + " MB";
        DrawChart(chartPlayers, hPlayers, 4, "0");
        DrawChart(chartCpu, hCpu, 10, "0'%'");
        DrawChart(chartMem, hMem, 100, "0' MB'");
    }

    void DrawChart(Canvas canvas, List<double> values, double least, string format)
    {
        canvas.Children.Clear();
        double width = canvas.ActualWidth, height = canvas.ActualHeight;
        if (width < 20 || height < 20) return;
        Line floor = new Line();
        floor.X1 = 0; floor.X2 = width; floor.Y1 = height - 1; floor.Y2 = height - 1;
        floor.Stroke = Fixed("#E3E3E3"); floor.StrokeThickness = 1;
        canvas.Children.Add(floor);
        if (values.Count == 0)
        {
            TextBlock empty = new TextBlock();
            empty.Text = T("The chart fills in while the server is online.");
            empty.Foreground = PanelBrush;
            canvas.Children.Add(empty);
            return;
        }
        double top = least;
        foreach (double value in values) if (value > top) top = value;
        top *= 1.15;
        Polyline line = new Polyline();
        line.Stroke = InfoBrush; line.StrokeThickness = 2; line.StrokeLineJoin = PenLineJoin.Round;
        double step = width / 1799.0;
        int count = values.Count;
        PointCollection points = new PointCollection(count);
        for (int i = 0; i < count; i++)
            points.Add(new Point(width - (count - 1 - i) * step, height - 2 - values[i] / top * (height - 20)));
        if (count == 1) points.Add(new Point(width, points[0].Y));
        line.Points = points;
        canvas.Children.Add(line);
        TextBlock label = new TextBlock();
        label.Text = T("highest {0}", values.Max().ToString(format, CultureInfo.InvariantCulture));
        label.Foreground = PanelBrush; label.FontSize = 12;
        canvas.Children.Add(label);
    }

    // ---------------- Work that needs the database ----------------

    void Job(Action work, Action<string> done)
    {
        Interlocked.Increment(ref jobs);
        ThreadPool.QueueUserWorkItem(o =>
        {
            string error = null;
            try { work(); } catch (Exception problem) { error = problem.Message; }
            UI(() => { try { done(error); } catch (Exception problem) { Crash(problem); } finally { Interlocked.Decrement(ref jobs); } });
        });
    }

    // Backups and the Accounts page also work with the server stopped: the database is
    // turned on for the work and off again after it.
    void WithDatabase(Action work)
    {
        lock (dbGate)
        {
            if (!File.Exists(System.IO.Path.Combine(dbData, "tibia74-schema-ok.txt")))
                throw new Exception(T("The database does not exist yet. Press Start once to create it."));
            Interlocked.Increment(ref dbJobs);
            try
            {
                if (!PortOpen(dbPort))
                {
                    if (state != State.Stopped || busy) throw new Exception(T("Wait for the server to finish starting or stopping."));
                    StartDatabase();
                    dbStartedByJob = true;
                }
            }
            catch { Interlocked.Decrement(ref dbJobs); throw; }
        }
        try { work(); }
        finally
        {
            lock (dbGate)
            {
                if (Interlocked.Decrement(ref dbJobs) == 0 && dbStartedByJob)
                {
                    dbStartedByJob = false;
                    if (state == State.Stopped) { try { StopDatabase(); } catch { } }
                }
            }
        }
    }

    // ---------------- Backups ----------------

    void Dump(string file)
    {
        Directory.CreateDirectory(backupDir);
        string log = System.IO.Path.Combine(logDir, "backup.log");
        int code = RunHidden(System.IO.Path.Combine(dbBin, "mariadb-dump.exe"), "--protocol=TCP -h127.0.0.1 -P" + dbPort +
            " -uroot --single-transaction --routines --triggers --hex-blob --default-character-set=utf8mb4 --result-file=\"" + file + "\" tibia_local", log);
        if (code != 0)
        {
            try { File.Delete(file); } catch { }
            throw new Exception(T("The backup failed (see logs\\backup.log)."));
        }
    }

    void AutoBackup()
    {
        try
        {
            Dump(System.IO.Path.Combine(backupDir, "auto-" + DateTime.Now.ToString("yyyy-MM-dd-HHmmss") + ".sql"));
            List<FileInfo> old = new List<FileInfo>(new DirectoryInfo(backupDir).GetFiles("auto-*.sql"));
            old.Sort((a, b) => b.Name.CompareTo(a.Name));
            for (int i = 10; i < old.Count; i++) old[i].Delete();
            Say("panel", T("Backup made before starting (the last 10 are kept in the backups folder)."));
        }
        catch (Exception error) { Say("warn", T("The backup before starting failed: {0}", error.Message)); }
    }

    void BackupNote(string text, bool bad)
    {
        backupsNote.Text = text;
        backupsNote.Foreground = bad ? ErrBrush : PanelBrush;
    }

    void BackupNow()
    {
        string file = System.IO.Path.Combine(backupDir, "backup-" + DateTime.Now.ToString("yyyy-MM-dd-HHmmss") + ".sql");
        BackupNote(T("Making the backup..."), false);
        Job(() => WithDatabase(() => Dump(file)), error =>
        {
            ListBackups();
            if (error != null) { BackupNote(error, true); return; }
            BackupNote(T("Backup saved: {0}", System.IO.Path.GetFileName(file)), false);
            Say("panel", T("Backup saved: {0}", System.IO.Path.GetFileName(file)));
        });
    }

    void AskRestore()
    {
        LogFileRow row = listBackups.SelectedItem as LogFileRow;
        if (row == null) { BackupNote(T("Select a backup in the list first."), true); return; }
        if (state != State.Stopped || busy) { BackupNote(T("Stop the server before restoring a backup."), true); return; }
        Dialog(T("Restore this backup?"), T("Everything goes back to how it was in {0}: accounts, characters, houses and items. The database of now is saved first as a new backup.", row.Name),
            T("Restore"), T("Cancel"), () => Restore(row));
    }

    void LoadDump(string file)
    {
        Sql("DROP DATABASE IF EXISTS tibia_local;\nCREATE DATABASE tibia_local CHARACTER SET utf8mb4;\n", "root", null);
        Sql(null, file, "root", "tibia_local");
    }

    void Restore(LogFileRow row)
    {
        BackupNote(T("Restoring {0}...", row.Name), false);
        RunBusy(() =>
        {
            bool wasOn;
            if (!File.Exists(System.IO.Path.Combine(dbData, "tibia74-schema-ok.txt"))) throw new Exception(T("The database does not exist yet. Press Start once to create it."));
            lock (dbGate) { wasOn = PortOpen(dbPort) && !dbStartedByJob; StartDatabase(); dbStartedByJob = false; }
            try
            {
                string before = System.IO.Path.Combine(backupDir, "before-restore-" + DateTime.Now.ToString("yyyy-MM-dd-HHmmss") + ".sql");
                Dump(before);
                try
                {
                    LoadDump(row.FullPath);
                    if (Sql("SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='tibia_local' AND table_name IN ('accounts','players','player_items');", "root", null).Trim() != "3")
                        throw new Exception(T("This file is not a backup of this server."));
                }
                catch (Exception error)
                {
                    LoadDump(before); // back to how it was
                    throw new Exception(T("Nothing was changed. {0}", error.Message));
                }
                Say("panel", T("Backup restored: {0}", row.Name));
            }
            finally
            {
                if (!wasOn) lock (dbGate) { if (dbJobs > 0) dbStartedByJob = true; else StopDatabase(); }
            }
        }, () => { ListBackups(); chars.Clear(); BackupNote(T("Backup restored: {0}", row.Name), false); }, "The backup was not restored");
    }

    // ---------------- Accounts and characters ----------------

    void AccountNote(string text, bool bad)
    {
        accountsNote.Text = text;
        accountsNote.Foreground = bad ? ErrBrush : PanelBrush;
    }

    void LoadTowns()
    {
        Job(() =>
        {
            Thread.Sleep(1500); // the server writes them right after it opens
            string output = Sql("SELECT id, name, x, y, z FROM panel_towns ORDER BY name;", "localgame", "tibia_local");
            List<TownRow> rows = ParseTowns(output);
            if (rows.Count > 0) lock (towns) { towns.Clear(); towns.AddRange(rows); }
        }, error => { });
    }

    static List<TownRow> ParseTowns(string output)
    {
        List<TownRow> rows = new List<TownRow>();
        foreach (string line in output.Split(new char[] { '\n' }, StringSplitOptions.RemoveEmptyEntries))
        {
            string[] cell = line.TrimEnd('\r').Split('\t');
            if (cell.Length < 5) continue;
            TownRow town = new TownRow { Name = cell[1] };
            int.TryParse(cell[0], out town.Id); int.TryParse(cell[2], out town.X); int.TryParse(cell[3], out town.Y); int.TryParse(cell[4], out town.Z);
            rows.Add(town);
        }
        return rows;
    }

    void LoadChars(string doneNote)
    {
        if (doneNote == null) AccountNote(T("Reading the characters..."), false);
        charsOld = false;
        bool online = state == State.Online;
        string noCharacter = T("(no character yet)");
        Job(() => WithDatabase(() =>
        {
            string output = Sql("SELECT p.id, p.name, p.account_id, p.level, p.vocation, p.group_id, p.town_id, (SELECT COUNT(*) FROM players_online o WHERE o.player_id = p.id) " +
                "FROM players p WHERE p.deleted = 0 ORDER BY p.account_id, p.name;\n" +
                "SELECT 0, '', a.id, 0, 0, 0, 0, 0 FROM accounts a WHERE NOT EXISTS (SELECT 1 FROM players p WHERE p.account_id = a.id AND p.deleted = 0) ORDER BY a.id;", "localgame", "tibia_local");
            List<CharRow> rows = new List<CharRow>();
            foreach (string line in output.Split(new char[] { '\n' }, StringSplitOptions.RemoveEmptyEntries))
            {
                string[] cell = line.TrimEnd('\r').Split('\t');
                if (cell.Length < 8) continue;
                CharRow row = new CharRow { Name = cell[1], Account = cell[2] };
                int.TryParse(cell[0], out row.Id); int.TryParse(cell[2], out row.AccountId); int.TryParse(cell[3], out row.LevelValue);
                int.TryParse(cell[4], out row.VocationId); int.TryParse(cell[5], out row.GroupId); int.TryParse(cell[6], out row.TownId);
                row.Online = online && cell[7] != "0";
                if (row.Id == 0) { row.Name = noCharacter; row.Level = ""; row.Vocation = ""; row.Group = ""; }
                else
                {
                    row.Level = cell[3];
                    row.Vocation = row.VocationId >= 0 && row.VocationId < Vocations.Length ? Vocations[row.VocationId] : cell[4];
                    row.Group = row.GroupId >= 3 ? "GOD" : row.GroupId == 2 ? "Gamemaster" : "Player";
                }
                rows.Add(row);
            }
            List<TownRow> found = new List<TownRow>();
            try { found = ParseTowns(Sql("SELECT id, name, x, y, z FROM panel_towns ORDER BY name;", "localgame", "tibia_local")); } catch { }
            UI(() =>
            {
                if (found.Count > 0) lock (towns) { towns.Clear(); towns.AddRange(found); }
                int keep = editing != null ? editing.Id : 0;
                string typed = acNumber.Text;
                chars.Clear();
                foreach (CharRow row in rows)
                {
                    if (online && consoleOnline.Contains(row.Name)) row.Online = true;
                    chars.Add(row);
                }
                foreach (CharRow row in chars) if (keep != 0 && row.Id == keep) listChars.SelectedItem = row;
                acNumber.Text = typed; // the account being typed stays
            });
        }), error =>
        {
            if (error != null) AccountNote(error, true);
            else AccountNote(doneNote ?? T("Select a character to edit it."), false);
        });
    }

    void ShowChar(CharRow row)
    {
        editing = row != null && row.Id != 0 ? row : null;
        if (row != null) acNumber.Text = row.Account;
        if (editing == null) { chName.Text = ""; chLevel.Text = ""; chVocation.SelectedIndex = -1; chTown.Items.Clear(); chGroup.SelectedIndex = -1; return; }
        chName.Text = row.Name + (row.Online ? "  (" + T("online now") + ")" : "");
        chLevel.Text = row.Level;
        chVocation.SelectedIndex = row.VocationId >= 0 && row.VocationId < Vocations.Length ? row.VocationId : -1;
        chGroup.SelectedIndex = Math.Max(0, Math.Min(2, row.GroupId - 1));
        chTown.Items.Clear();
        lock (towns)
        {
            int selected = -1;
            foreach (TownRow town in towns)
            {
                ComboBoxItem item = new ComboBoxItem { Content = town.Name, Tag = town };
                chTown.Items.Add(item);
                if (town.Id == row.TownId) selected = chTown.Items.Count - 1;
            }
            if (selected < 0)
            {
                chTown.Items.Insert(0, new ComboBoxItem { Content = T("Town {0}", row.TownId), Tag = null });
                selected = 0;
            }
            chTown.SelectedIndex = selected;
        }
    }

    // Health, mana and capacity of a level, as the server gives them level by level.
    static void LevelStats(int level, int vocation, out long experience, out int health, out int mana, out int capacity)
    {
        long l = level;
        experience = (50 * l * l * l - 300 * l * l + 850 * l - 600) / 3;
        int[] hpGain = { 5, 5, 5, 10, 15 }, manaGain = { 5, 30, 30, 15, 5 }, capGain = { 10, 10, 10, 20, 25 };
        int kind = vocation <= 0 ? 0 : (vocation - 1) % 4 + 1;
        int rook = Math.Min(level, 8) - 1, after = kind == 0 ? 0 : Math.Max(0, level - 8);
        if (kind == 0) rook = level - 1;
        health = 150 + 5 * rook + hpGain[kind] * after;
        mana = 5 * rook + manaGain[kind] * after;
        capacity = 400 + 10 * rook + capGain[kind] * after;
    }

    void SaveChar()
    {
        CharRow row = editing;
        if (row == null) { AccountNote(T("Select a character in the list first."), true); return; }
        int level;
        if (!Number(chLevel, 1, 999, out level)) { AccountNote(T("The level must be a number from 1 to 999."), true); chLevel.Focus(); return; }
        int vocation = chVocation.SelectedIndex, group = chGroup.SelectedIndex + 1;
        if (vocation < 0 || group < 1) { AccountNote(T("Choose the vocation and the group."), true); return; }
        ComboBoxItem townItem = chTown.SelectedItem as ComboBoxItem;
        TownRow town = townItem != null ? townItem.Tag as TownRow : null;
        bool online = state == State.Online, hiddenOnline = online && consoleOnline.Contains(row.Name);
        // Only what was changed here: the rest may be newer in the database than in the list.
        StringBuilder sql = new StringBuilder("UPDATE players SET id = id");
        if (group != Math.Max(1, Math.Min(3, row.GroupId))) sql.Append(", group_id = " + group);
        if (vocation != row.VocationId) sql.Append(", vocation = " + vocation);
        if (level != row.LevelValue || vocation != row.VocationId)
        {
            long experience; int health, mana, capacity;
            LevelStats(level, vocation, out experience, out health, out mana, out capacity);
            sql.Append(", level = " + level + ", experience = " + experience + ", health = " + health + ", healthmax = " + health +
                ", mana = " + mana + ", manamax = " + mana + ", cap = " + capacity);
        }
        if (town != null && town.Id != row.TownId)
            sql.Append(", town_id = " + town.Id + ", posx = " + town.X + ", posy = " + town.Y + ", posz = " + town.Z);
        sql.Append(" WHERE id = " + row.Id + ";\n");
        if (vocation != row.VocationId)
        {
            // The promotion the server gives back at login follows the vocation chosen here.
            sql.Append("DELETE FROM player_storage WHERE player_id = " + row.Id + " AND `key` = 30018;\n");
            if (vocation > 4) sql.Append("INSERT INTO player_storage (player_id, `key`, value) VALUES (" + row.Id + ", 30018, 1);\n");
        }
        // The rights of the account follow its strongest character.
        sql.Append("UPDATE accounts a SET a.type = (SELECT CASE MAX(p.group_id) WHEN 3 THEN 5 WHEN 2 THEN 4 ELSE IF(a.type > 3, 1, a.type) END FROM players p WHERE p.account_id = a.id AND p.deleted = 0) WHERE a.id = " + row.AccountId + ";\n");
        string name = row.Name;
        AccountNote(T("Saving {0}...", name), false);
        Job(() => WithDatabase(() =>
        {
            if (hiddenOnline || online && Sql("SELECT COUNT(*) FROM players_online WHERE player_id = " + row.Id + ";", "localgame", "tibia_local").Trim() != "0")
                throw new Exception(T("{0} is in the game. Ask the player to log out, or disconnect it on the Players page.", name));
            Sql(sql.ToString(), "localgame", "tibia_local");
        }), error =>
        {
            if (error != null) { AccountNote(error, true); return; }
            LoadChars(T("{0} was saved.", name));
        });
    }

    bool ReadAccount(bool needPassword, out int account, out string password)
    {
        password = acPassword.Text;
        if (!Number(acNumber, 1, 99999999, out account)) { AccountNote(T("The account number must have only digits, up to 8."), true); acNumber.Focus(); return false; }
        if (needPassword && (password.Length < 1 || password.Trim() != password)) { AccountNote(T("Write the password, without spaces around it."), true); acPassword.Focus(); return false; }
        if (needPassword && !Regex.IsMatch(password, "^[ -~]+$")) { AccountNote(T("Use only letters without accents, numbers and signs in the password: the game cannot send the others."), true); acPassword.Focus(); return false; }
        return true;
    }

    void CreateAccount()
    {
        int account; string password;
        if (!ReadAccount(true, out account, out password)) return;
        Job(() => WithDatabase(() =>
        {
            if (Sql("SELECT COUNT(*) FROM accounts WHERE id = " + account + ";", "localgame", "tibia_local").Trim() != "0")
                throw new Exception(T("Account {0} already exists. Use Change password, or choose another number.", account));
            Sql("INSERT INTO accounts (id, password, type, premdays, created) VALUES (" + account + ", SHA1('" + Esc(password) + "'), 1, 0, UNIX_TIMESTAMP());", "localgame", "tibia_local");
        }), error =>
        {
            if (error != null) { AccountNote(error, true); return; }
            acPassword.Text = "";
            editing = null; acNumber.Text = account.ToString(); // the next character goes in this account
            LoadChars(T("Account {0} created. Now give it a character below.", account));
        });
    }

    void SetPassword()
    {
        int account; string password;
        if (!ReadAccount(true, out account, out password)) return;
        Job(() => WithDatabase(() =>
        {
            if (Sql("SELECT COUNT(*) FROM accounts WHERE id = " + account + ";", "localgame", "tibia_local").Trim() == "0")
                throw new Exception(T("Account {0} does not exist.", account));
            Sql("UPDATE accounts SET password = SHA1('" + Esc(password) + "') WHERE id = " + account + ";", "localgame", "tibia_local");
        }), error =>
        {
            if (error != null) { AccountNote(error, true); return; }
            acPassword.Text = "";
            AccountNote(T("The password of account {0} was changed.", account), false);
        });
    }

    void CreateChar()
    {
        int account; string password;
        if (!ReadAccount(false, out account, out password)) return;
        string name = Regex.Replace(ncName.Text.Trim(), " +", " ");
        if (!Regex.IsMatch(name, "^[A-Z][a-z]+( [A-Za-z][a-z]+){0,3}$") || name.Length < 3 || name.Length > 25)
        {
            AccountNote(T("The name needs 3 to 25 letters, starting with a capital letter, like Bubble or Sir Lancelot."), true);
            ncName.Focus();
            return;
        }
        int vocation = Math.Max(0, ncVocation.SelectedIndex);
        int[] look = { 128, 130, 133, 129, 131 };
        // fist, club, sword, axe, distance, shielding, magic level: as the sample characters
        int[][] skills = { new int[] { 10, 10, 10, 10, 10, 10, 0 }, new int[] { 12, 12, 12, 12, 14, 15, 3 }, new int[] { 12, 12, 12, 12, 14, 15, 3 },
            new int[] { 12, 15, 15, 15, 30, 25, 1 }, new int[] { 15, 30, 30, 30, 15, 30, 0 } };
        int level = vocation == 0 ? 1 : 8;
        long experience; int health, mana, capacity;
        LevelStats(level, vocation, out experience, out health, out mana, out capacity);
        int[] skill = skills[vocation];
        string place = vocation == 0 ? "11,32097,32219,7" : "1,32369,32241,7";
        string sql = "INSERT INTO players (name,account_id,group_id,level,vocation,health,healthmax,experience,looktype,lookhead,lookbody,looklegs,lookfeet,maglevel,mana,manamax,soul," +
            "town_id,posx,posy,posz,conditions,cap,sex,lastlogin,skill_fist,skill_club,skill_sword,skill_axe,skill_dist,skill_shielding,comment,created) VALUES ('" + Esc(name) + "'," +
            account + ",1," + level + "," + vocation + "," + health + "," + health + "," + experience + "," + look[vocation] + ",78,68,58,95," + skill[6] + "," + mana + "," + mana + ",100," +
            place + ",X''," + capacity + ",1,0," + skill[0] + "," + skill[1] + "," + skill[2] + "," + skill[3] + "," + skill[4] + "," + skill[5] + ",'Created in the server panel',UNIX_TIMESTAMP());";
        Job(() => WithDatabase(() =>
        {
            if (Sql("SELECT COUNT(*) FROM accounts WHERE id = " + account + ";", "localgame", "tibia_local").Trim() == "0")
                throw new Exception(T("Account {0} does not exist. Create it first.", account));
            if (Sql("SELECT COUNT(*) FROM players WHERE name = '" + Esc(name) + "';", "localgame", "tibia_local").Trim() != "0")
                throw new Exception(T("There is already a character called {0}.", name));
            Sql(sql, "localgame", "tibia_local");
        }), error =>
        {
            if (error != null) { AccountNote(error, true); return; }
            ncName.Text = "";
            LoadChars(T("{0} was created in account {1}.", name, account));
        });
    }

    // ---------------- Commands to the running server ----------------

    void Broadcast()
    {
        string text = txtBroadcast.Text.Trim();
        if (text.Length == 0 || state != State.Online) return;
        txtBroadcast.Text = "";
        SendCommand("broadcast", text);
    }

    void SendCommand(string command, string param) { SendCommand(command, param, false); }

    // The server reads the table panel_commands every second (data\custom\panel).
    void SendCommand(string command, string param, bool quiet)
    {
        if (state != State.Online) return;
        ThreadPool.QueueUserWorkItem(o =>
        {
            try
            {
                string id = Sql("INSERT INTO panel_commands (command, param) VALUES ('" + Esc(command) + "', '" + Esc(param) + "');\nSELECT LAST_INSERT_ID();", "localgame", "tibia_local").Trim();
                for (int i = 0; i < 16; i++)
                {
                    Thread.Sleep(500);
                    string result = Sql("SELECT result FROM panel_commands WHERE done = 1 AND id = " + id + ";", "localgame", "tibia_local").Trim();
                    if (result.Length == 0) continue;
                    string answer = Answer(command, param, result);
                    if (!quiet || result.StartsWith("error") || result == "unknown") Say(result.StartsWith("ok") ? "panel" : "warn", answer);
                    if (command == "kick") UI(PollPlayers);
                    return;
                }
                if (state == State.Online) Say("warn", T("The server did not answer the command. It may be busy; try again."));
            }
            catch (Exception error) { if (state == State.Online && !busy) Say("err", error.Message); } // not while it is stopping
        });
    }

    static string Answer(string command, string param, string result)
    {
        string[] part = result.Split(new char[] { ':' }, 2);
        string value = part.Length > 1 ? part[1] : "";
        if (part[0] == "ok")
        {
            if (command == "broadcast") return T("Message sent to {0} player(s): {1}", value, param);
            if (command == "save") return T("Server saved: {0} player(s), houses and items.", value);
            if (command == "kick") return T("{0} was disconnected.", param);
            if (command == "reload") return T("Scripts reloaded: {0}.", value);
        }
        if (part[0] == "notfound") return T("{0} is not in the game.", param);
        if (part[0] == "unsupported") return T("This server cannot reload scripts while it runs. Use Restart: it saves, closes and opens again.");
        return T("The server could not run the command ({0}).", result);
    }

    const string ServerScript = @"-- Installed by Antigas.exe (the server panel) every time it starts the server.
-- Runs what the panel asks for through the table panel_commands, and tells the panel
-- the towns of the map. Do not edit: the panel writes this file again.
local handlers = {}

-- What the scripts print reaches the console of the panel at once, not in blocks.
pcall(function() io.stdout:setvbuf('no') end)

-- The game shows one byte per letter: UTF-8 accents become Latin-1.
local function latin(text)
	return (text:gsub('([\194\195])([\128-\191])', function(lead, byte)
		return string.char(byte:byte() + (lead == '\195' and 64 or 0))
	end))
end

handlers.broadcast = function(param)
	if param == '' then
		return 'error:empty'
	end
	broadcastMessage(latin(param), MESSAGE_STATUS_WARNING)
	print('> Panel message to everyone: ' .. param)
	return 'ok:' .. Game.getPlayerCount()
end

handlers.save = function()
	local saved = 0
	for _, player in ipairs(Game.getPlayers()) do
		player:save()
		saved = saved + 1
	end
	saveHouses()
	print('> Server saved by the panel (' .. saved .. ' players).')
	return 'ok:' .. saved
end

handlers.kick = function(param)
	local target = Player(param)
	if not target then
		return 'notfound'
	end
	target:remove()
	print('> ' .. param .. ' was disconnected by the panel.')
	return 'ok'
end

handlers.reload = function()
	if type(Game.reloadScripts) ~= 'function' then
		return 'unsupported'
	end
	Game.reloadScripts()
	return 'ok:actions, movements, talkactions, creaturescripts, spells, monsters, weapons, npcs'
end

function onStartup()
	db.query('DELETE FROM panel_towns')
	for _, town in ipairs(Game.getTowns() or {}) do
		local position = town:getTemplePosition()
		db.query('INSERT INTO panel_towns (id, name, x, y, z) VALUES (' .. town:getId() .. ', ' .. db.escapeString(town:getName()) .. ', ' ..
			position.x .. ', ' .. position.y .. ', ' .. position.z .. ')')
	end
	return true
end

function onThink(interval)
	local resultId = db.storeQuery('SELECT id, command, param FROM panel_commands WHERE done = 0 ORDER BY id LIMIT 5')
	if not resultId then
		return true
	end
	local jobs = {}
	repeat
		jobs[#jobs + 1] = {
			id = result.getDataInt(resultId, 'id'),
			command = result.getDataString(resultId, 'command'),
			param = result.getDataString(resultId, 'param')
		}
	until not result.next(resultId)
	result.free(resultId)
	for _, job in ipairs(jobs) do
		local answer = 'unknown'
		local handler = handlers[job.command]
		if handler then
			local ok, value = pcall(handler, job.param)
			if ok then
				answer = tostring(value)
			else
				answer = 'error'
				print('[Error - panel command ' .. job.command .. '] ' .. tostring(value))
			end
		end
		db.query('UPDATE panel_commands SET done = 1, result = ' .. db.escapeString(answer) .. ' WHERE id = ' .. job.id)
	end
	return true
end
";

    // Puts the script above in the server and registers it in globalevents.xml.
    void InstallServerScript()
    {
        string folder = System.IO.Path.Combine(serverDir, @"data\custom\panel"), script = System.IO.Path.Combine(folder, "globalevent.lua");
        string wanted = ServerScript.Replace("\r\n", "\n");
        Directory.CreateDirectory(folder);
        if (!File.Exists(script) || File.ReadAllText(script) != wanted) File.WriteAllText(script, wanted, new UTF8Encoding(false));
        string list = System.IO.Path.Combine(serverDir, @"data\globalevents\globalevents.xml");
        string xml = File.ReadAllText(list);
        if (xml.Contains("data/custom/panel/globalevent.lua")) return;
        int end = xml.LastIndexOf("</globalevents>", StringComparison.Ordinal);
        if (end < 0) { Say("warn", T("globalevents.xml of the server has another format: the commands of the panel will not work.")); return; }
        string lines = "\t<!-- Server panel (Antigas.exe): commands sent from the panel -->\n" +
            "\t<globalevent type=\"startup\" name=\"PanelTowns\" script=\"data/custom/panel/globalevent.lua\"/>\n" +
            "\t<globalevent name=\"PanelCommands\" interval=\"1000\" script=\"data/custom/panel/globalevent.lua\"/>\n";
        File.WriteAllText(list, xml.Substring(0, end) + lines + xml.Substring(end), new UTF8Encoding(false));
    }

    // ---------------- Test without the screen ----------------
    // --selftest <folder>: obeys the files start, shoot, stop and quit created in the
    // folder, and writes state.txt. Used by the package test on a hidden desktop.

    void StartSelfTest()
    {
        Directory.CreateDirectory(selfTest);
        DispatcherTimer timer = new DispatcherTimer();
        timer.Interval = TimeSpan.FromMilliseconds(500);
        timer.Tick += (s, e) =>
        {
            try { File.WriteAllText(System.IO.Path.Combine(selfTest, "state.txt"), state + (busy ? " busy" : "") + " players=" + players.Count + " errors=" + errorCount + " warnings=" + warningCount); } catch { }
            try { SelfTestTick(); } catch { } // a file still being written is read on the next tick
        };
        timer.Start();
    }

    // Files obeyed: start, restart, stop, quit, close (the X of the window), shoot (a PNG of every page), lines (fed to the
    // console as server output), set (name=value per line, for any control), click (names of
    // buttons, one per line), select (list=index), dialog (presses OK) and command (name|param).
    void SelfTestTick()
    {
        try
        {
            File.WriteAllText(System.IO.Path.Combine(selfTest, "notes.txt"), "settings=" + settingsNote.Text + "\naccounts=" + accountsNote.Text + "\nbackups=" + backupsNote.Text +
                "\ndialog=" + (overlay.Visibility == Visibility.Visible ? dlgTitle.Text : "") + "\nchars=" + chars.Count + "\nbackupFiles=" + backups.Count +
                "\nconsole=" + consoleBox.Document.Blocks.Count + "\ntowns=" + towns.Count + "\nlanguage=" + Text.Language + "\nrestart=" + btnRestartSoon.Content + "\n");
            File.WriteAllLines(System.IO.Path.Combine(selfTest, "untranslated.txt"), Text.Missing());
        }
        catch { }
        if (Take("start")) BeginStart();
        if (Take("restart")) BeginRestart();
        if (Take("stop")) BeginStop(null);
        string[] all = TakeLines("lines");
        if (all != null) foreach (string text in all) ServerLine(text);
        all = TakeLines("set");
        if (all != null)
            foreach (string pair in all)
            {
                int cut = pair.IndexOf('=');
                if (cut < 1) continue;
                object control = Window.FindName(pair.Substring(0, cut));
                string value = pair.Substring(cut + 1);
                if (control is TextBox) ((TextBox)control).Text = value;
                else if (control is ComboBox) ((ComboBox)control).SelectedIndex = int.Parse(value);
                else if (control is System.Windows.Controls.Primitives.ToggleButton) ((System.Windows.Controls.Primitives.ToggleButton)control).IsChecked = value == "1";
            }
        all = TakeLines("select");
        if (all != null)
            foreach (string pair in all)
            {
                int cut = pair.IndexOf('=');
                ListView list = cut > 0 ? Get<ListView>(pair.Substring(0, cut)) : null;
                if (list == null) continue;
                // By position, or by the name of the row.
                int index;
                string wanted = pair.Substring(cut + 1);
                if (int.TryParse(wanted, out index)) { list.SelectedIndex = index; continue; }
                foreach (object item in list.Items)
                {
                    PropertyInfo property = item.GetType().GetProperty("Name");
                    if (property != null && (string)property.GetValue(item, null) == wanted) list.SelectedItem = item;
                }
            }
        all = TakeLines("click");
        if (all != null)
            foreach (string name in all)
            {
                Button button = Get<Button>(name.Trim());
                if (button != null && button.IsEnabled) button.RaiseEvent(new RoutedEventArgs(System.Windows.Controls.Primitives.ButtonBase.ClickEvent));
            }
        all = TakeLines("command");
        if (all != null)
            foreach (string pair in all)
            {
                int cut = pair.IndexOf('|');
                if (cut > 0) SendCommand(pair.Substring(0, cut), pair.Substring(cut + 1));
            }
        if (Take("dialog") && overlay.Visibility == Visibility.Visible) dlgOk.RaiseEvent(new RoutedEventArgs(System.Windows.Controls.Primitives.ButtonBase.ClickEvent));
        if (Take("shoot")) Shoot();
        if (Take("close")) UI(() => Window.Close());
        if (Take("quit")) BeginStop(() => { allowClose = true; Window.Close(); });
    }

    string[] TakeLines(string name)
    {
        string file = System.IO.Path.Combine(selfTest, name);
        if (!File.Exists(file)) return null;
        string[] lines = File.ReadAllLines(file); // still being written: throws, and the next tick reads it
        File.Delete(file);
        return lines;
    }

    bool Take(string name)
    {
        string file = System.IO.Path.Combine(selfTest, name);
        if (!File.Exists(file)) return false;
        try { File.Delete(file); } catch { }
        return true;
    }

    void Shoot()
    {
        RadioButton[] pages = Pages();
        string stamp = DateTime.Now.ToString("HHmmss");
        foreach (RadioButton page in pages)
        {
            page.IsChecked = true;
            Drain();
            if (page == navHealth) { Window.Dispatcher.Invoke(DispatcherPriority.ApplicationIdle, new Action(() => { })); DrawCharts(); }
            Window.Dispatcher.Invoke(DispatcherPriority.ApplicationIdle, new Action(() => { }));
            FrameworkElement content = (FrameworkElement)Window.Content;
            RenderTargetBitmap bitmap = new RenderTargetBitmap((int)(content.ActualWidth * 2), (int)(content.ActualHeight * 2), 192, 192, PixelFormats.Pbgra32);
            DrawingVisual visual = new DrawingVisual();
            using (DrawingContext context = visual.RenderOpen())
            {
                context.DrawRectangle(Window.Background, null, new Rect(0, 0, content.ActualWidth, content.ActualHeight));
                VisualBrush brush = new VisualBrush(content);
                brush.Stretch = Stretch.None; brush.AlignmentX = AlignmentX.Left; brush.AlignmentY = AlignmentY.Top;
                brush.ViewboxUnits = BrushMappingMode.Absolute; brush.Viewbox = new Rect(0, 0, content.ActualWidth, content.ActualHeight);
                context.DrawRectangle(brush, null, new Rect(0, 0, content.ActualWidth, content.ActualHeight));
            }
            bitmap.Render(visual);
            PngBitmapEncoder encoder = new PngBitmapEncoder();
            encoder.Frames.Add(BitmapFrame.Create(bitmap));
            using (FileStream file = File.Create(System.IO.Path.Combine(selfTest, stamp + "-" + page.Name.Substring(3) + ".png"))) encoder.Save(file);
        }
        navOverview.IsChecked = true;
    }
}
