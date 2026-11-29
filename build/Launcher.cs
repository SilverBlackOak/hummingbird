using System;
using System.Diagnostics;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using System.Threading.Tasks;
using System.Windows.Forms;

internal static class Launcher
{
    [STAThread]
    private static int Main(string[] args)
    {
        string mode = args.Length == 1 ? args[0] : "";
        string[] modes = { "", "-SwitchTest", "-InteractionTest", "-FoxTest", "-ItemDragTest", "-MenuTest", "-SmokeTest" };
        if (args.Length > 1 || Array.IndexOf(modes, mode) < 0) return 2;
        string session = Path.Combine(Path.GetTempPath(), "DesktopCompanions-" + Guid.NewGuid().ToString("N"));
        try
        {
            Directory.CreateDirectory(session);
            using (Stream payload = Assembly.GetExecutingAssembly().GetManifestResourceStream("CompanionPayload"))
            using (var zip = new ZipArchive(payload, ZipArchiveMode.Read))
                zip.ExtractToDirectory(session);

            bool resume = false;
            while (true)
            {
                var start = new ProcessStartInfo();
                start.FileName = Path.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\powershell.exe");
                start.WorkingDirectory = session;
                start.Arguments = "-NoProfile -STA -ExecutionPolicy Bypass -File Start.ps1 " + mode + (resume ? " -ResumeCompanion" : "");
                start.UseShellExecute = false;
                start.CreateNoWindow = true;
                start.RedirectStandardOutput = true;
                start.RedirectStandardError = true;
                using (var child = Process.Start(start))
                {
                    Task<string> output = child.StandardOutput.ReadToEndAsync();
                    Task<string> errors = child.StandardError.ReadToEndAsync();
                    child.WaitForExit();
                    Console.Write(output.Result);
                    Console.Error.Write(errors.Result);
                    if (mode.Length == 0 && child.ExitCode != 0 && child.ExitCode != 42)
                        MessageBox.Show(errors.Result, "Desktop Companions");
                    if (mode.Length > 0) Console.WriteLine("Companion exit " + child.ExitCode);
                    if (child.ExitCode != 42) return child.ExitCode;
                }
                if (!File.Exists(Path.Combine(session, "next-companion.json")))
                    throw new InvalidDataException("The companion selection is missing.");
                resume = true;
            }
        }
        catch (Exception ex)
        {
            if (mode.Length == 0) MessageBox.Show(ex.Message, "Desktop Companions");
            else Console.Error.WriteLine(ex);
            return 1;
        }
        finally
        {
            try { if (Directory.Exists(session)) Directory.Delete(session, true); }
            catch (IOException) { }
            catch (UnauthorizedAccessException) { }
        }
    }
}

