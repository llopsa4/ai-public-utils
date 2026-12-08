using System.Threading;
using System.Windows;
using System.Diagnostics;
using System.IO;

namespace GameLibrary;

public partial class App : Application
{
    private Mutex? instance;

    protected override void OnStartup(StartupEventArgs e)
    {
        if (e.Args is ["--replace-launcher", var destination, var parent])
        {
            try
            {
                try
                {
                    using var previous = Process.GetProcessById(int.Parse(parent));
                    if (!previous.WaitForExit(30000)) throw new IOException("The old launcher is still open.");
                }
                catch (ArgumentException) { }
                string staged = destination + ".update";
                File.Copy(Environment.ProcessPath!, staged, true);
                File.Move(staged, destination, true);
                using var replacement = Process.Start(destination);
            }
            catch (Exception error)
            {
                MessageBox.Show(error.Message, "Launcher update failed");
            }
            Shutdown();
            return;
        }
        instance = new Mutex(true, "Local\\AiPublicUtilsGameLibrary", out bool first);
        if (!first)
        {
            Shutdown();
            return;
        }
        base.OnStartup(e);
    }

    protected override void OnExit(ExitEventArgs e)
    {
        instance?.Dispose();
        base.OnExit(e);
    }
}
