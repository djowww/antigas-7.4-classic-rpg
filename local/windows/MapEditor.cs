// "Editors\Map Editor.exe" of the Windows package: opens the Antigas Map Editor, which sits in
// files\server\tools\editors\map-editor so it finds the map and the items of the server by itself.
using System;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Runtime.InteropServices;

[assembly: AssemblyTitle("Antigas Map Editor")]
[assembly: AssemblyProduct("Tibia 7.4 Local")]

static class MapEditor
{
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int MessageBoxW(IntPtr owner, string text, string title, uint type);

    static int Main()
    {
        string folder = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, @"..\files\server\tools\editors\map-editor");
        string exe = Path.Combine(folder, "Antigas Map Editor.exe");
        try
        {
            if (!File.Exists(exe)) throw new Exception("File not found: " + exe + "\n\nExtract the whole zip and open Map Editor.exe from inside the folder Editors.");
            ProcessStartInfo info = new ProcessStartInfo(exe);
            info.WorkingDirectory = folder;
            info.UseShellExecute = false;
            Process.Start(info);
            return 0;
        }
        catch (Exception error)
        {
            MessageBoxW(IntPtr.Zero, error.Message, "Antigas Map Editor", 0x10);
            return 1;
        }
    }
}
