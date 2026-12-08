using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Text.Json;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Imaging;

namespace GameLibrary;

public partial class MainWindow : Window
{
    private readonly Releases releases = new();
    private readonly Installations installs = new(Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Game Library", "Packages"));
    private readonly Game[] catalog;
    private Dictionary<string, Update> available = [];
    private readonly Dictionary<string, string> activity = [];
    private readonly Dictionary<string, BitmapImage> covers = [];
    private bool refreshing;

    public MainWindow()
    {
        InitializeComponent();
        var assembly = Assembly.GetExecutingAssembly();
        using Stream catalogFile = assembly.GetManifestResourceStream(
            assembly.GetManifestResourceNames().Single(name => name.EndsWith("catalog.json")))!;
        catalog = JsonSerializer.Deserialize<Game[]>(catalogFile, Releases.Json)!;
        Render();
        Loaded += async (_, _) => await Refresh();
    }

    private async void RefreshClick(object sender, RoutedEventArgs e) => await Refresh();

    private async Task Refresh()
    {
        if (refreshing) return;
        refreshing = true;
        Status.Text = "Checking GitHub for releases…";
        try
        {
            available = await releases.Latest(catalog.Append(Releases.Launcher));
            Version current = Assembly.GetExecutingAssembly().GetName().Version!;
            LauncherUpdate.Visibility = available.TryGetValue("launcher", out var launcher) &&
                launcher.Version > new Version(current.Major, current.Minor, Math.Max(current.Build, 0))
                ? Visibility.Visible : Visibility.Collapsed;
            Status.Text = available.Keys.Any(id => id != "launcher") ? "Release library up to date." : "No game releases yet.";
            Render();
            await Task.WhenAll(catalog.Select(async game =>
            {
                if (!available.TryGetValue(game.Id, out var release)) return;
                var installed = installs.Current(game);
                if (installed is not null && Version.Parse(installed.Version) < release.Version)
                    await Install(release);
            }));
        }
        catch (Exception error)
        {
            Status.Text = $"Could not check releases. Installed games can still be played. {error.Message}";
        }
        finally
        {
            refreshing = false;
            Render();
        }
    }

    private async Task Install(Update update)
    {
        Game game = update.Game;
        if (!activity.TryAdd(game.Id, "Preparing download…")) return;
        Render();
        try
        {
            int previous = -1;
            var package = await installs.Stage(update, releases.Open, bytes =>
            {
                int percent = (int)(bytes * 100d / update.Archive.Size);
                if (percent == previous) return;
                previous = percent;
                activity[game.Id] = percent == 100 ? "Verifying package…" : $"Downloading {percent}%";
                Render();
            });
            activity[game.Id] = "Ready after the game closes";
            Render();
            while (IsPlaying(game)) await Task.Delay(1000);
            installs.Activate(game, package);
            Status.Text = $"{game.Title} {package.Version} is ready.";
        }
        catch (Exception error)
        {
            Status.Text = $"{game.Title} could not update. {error.Message}";
        }
        finally
        {
            activity.Remove(game.Id);
            Render();
        }
    }

    private bool IsPlaying(Game game)
    {
        Package? package = installs.Current(game);
        if (package is null) return false;
        string path = installs.Executable(game, package);
        bool running = false;
        foreach (Process process in Process.GetProcessesByName(Path.GetFileNameWithoutExtension(path)))
        {
            using (process)
            {
                try { running |= string.Equals(process.MainModule?.FileName, path, StringComparison.OrdinalIgnoreCase); }
                catch (Exception error) when (error is InvalidOperationException or System.ComponentModel.Win32Exception) { }
            }
        }
        return running;
    }

    private void Play(Game game, Package package)
    {
        try
        {
            string path = installs.Executable(game, package);
            using Process? process = Process.Start(new ProcessStartInfo(path)
            {
                WorkingDirectory = Path.GetDirectoryName(path)!
            });
            if (process is not null)
            {
                process.EnableRaisingEvents = true;
                // Refresh even for games launched outside this session via the next manual check.
                _ = RedrawAfterExit(process.Id);
            }
            Render();
        }
        catch (Exception error) { Status.Text = $"Could not launch {game.Title}. {error.Message}"; }
    }

    private async Task RedrawAfterExit(int id)
    {
        try
        {
            using Process running = Process.GetProcessById(id);
            await running.WaitForExitAsync();
        }
        catch (ArgumentException) { }
        Render();
    }

    private async void LauncherUpdateClick(object sender, RoutedEventArgs e)
    {
        if (!available.TryGetValue("launcher", out var update)) return;
        LauncherUpdate.IsEnabled = false;
        try
        {
            Package package = await installs.Stage(update, releases.Open,
                bytes => Status.Text = $"Downloading launcher {(int)(bytes * 100d / update.Archive.Size)}%");
            var start = new ProcessStartInfo(installs.Executable(update.Game, package));
            start.ArgumentList.Add("--replace-launcher");
            start.ArgumentList.Add(Environment.ProcessPath!);
            start.ArgumentList.Add(Environment.ProcessId.ToString());
            using var helper = Process.Start(start) ?? throw new IOException("Could not start the launcher update.");
            Application.Current.Shutdown();
        }
        catch (Exception error) { Status.Text = $"Could not update the launcher. {error.Message}"; }
        finally { LauncherUpdate.IsEnabled = true; }
    }

    private void Render()
    {
        Games.Children.Clear();
        foreach (Game game in catalog)
        {
            Package? installed = installs.Current(game);
            available.TryGetValue(game.Id, out var update);
            var row = new DockPanel { Background = new SolidColorBrush(Color.FromRgb(36, 44, 60)),
                Margin = new Thickness(0, 0, 0, 8) };
            var actions = new StackPanel { Orientation = Orientation.Horizontal,
                VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(10) };
            DockPanel.SetDock(actions, Dock.Right);
            row.Children.Add(actions);
            bool busy = activity.TryGetValue(game.Id, out string? state);
            if (installed is not null)
            {
                bool playing = IsPlaying(game);
                AddButton(actions, playing ? "Playing" : "Play", () => Play(game, installed), !playing);
                AddButton(actions, "Uninstall", () => Remove(game), !playing && !busy);
                if (update is not null && Version.Parse(installed.Version) < update.Version && !busy)
                    AddButton(actions, "Retry update", async () => await Install(update));
            }
            else if (update is not null)
                AddButton(actions, "Install", async () => await Install(update), !busy);

            var cover = new Border { Width = 62, Height = 50, Margin = new Thickness(10),
                Background = new SolidColorBrush(Color.FromRgb(47, 62, 86)),
                Child = new TextBlock { Text = game.Title[..1], FontSize = 25,
                    HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center } };
            if (update?.Cover is { } art)
            {
                if (!covers.TryGetValue(art.Browser_Download_Url, out var bitmap))
                {
                    bitmap = new BitmapImage(new Uri(art.Browser_Download_Url));
                    covers[art.Browser_Download_Url] = bitmap;
                }
                cover.Child = new Image { Source = bitmap, Stretch = Stretch.UniformToFill };
            }
            row.Children.Add(cover);
            var details = new StackPanel { Margin = new Thickness(4, 10, 0, 10) };
            details.Children.Add(new TextBlock { Text = game.Title, FontSize = 17, FontWeight = FontWeights.SemiBold });
            string version = installed is null ? "Not installed" : $"Installed {installed.Version}";
            if (update is not null) version += $"  ·  Release {update.Version}  ·  {update.Archive.Size / 1048576d:N0} MB";
            else if (installed is null) version = "Awaiting a Windows release";
            details.Children.Add(new TextBlock { Text = state ?? version, TextWrapping = TextWrapping.Wrap,
                Foreground = new SolidColorBrush(Color.FromRgb(182, 194, 216)) });
            row.Children.Add(details);
            Games.Children.Add(row);
        }
    }

    private void Remove(Game game)
    {
        if (MessageBox.Show(this, $"Remove {game.Title}? Its saves are kept.", "Uninstall game",
            MessageBoxButton.YesNo) != MessageBoxResult.Yes) return;
        try { installs.Uninstall(game); }
        catch (Exception error) { Status.Text = error.Message; }
        Render();
    }

    private static void AddButton(Panel panel, string content, Action click, bool enabled = true)
    {
        var button = new Button { Content = content, IsEnabled = enabled };
        button.Click += (_, _) => click();
        panel.Children.Add(button);
    }
}
