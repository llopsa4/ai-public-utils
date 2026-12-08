using System.IO;
using System.IO.Compression;
using System.Security.Cryptography;
using System.Text.Json;
using System.Text.RegularExpressions;

namespace GameLibrary;

internal sealed class Installations(string root)
{
    public string Folder(Game game) => Path.Combine(root, game.Id);
    private string Marker(Game game) => Path.Combine(Folder(game), "current.json");
    public string Executable(Game game, Package package) =>
        Path.Combine(Folder(game), package.Version, package.Executable);

    public Package? Current(Game game)
    {
        if (!File.Exists(Marker(game))) return null;
        Package? package = JsonSerializer.Deserialize<Package>(File.ReadAllText(Marker(game)), Releases.Json);
        return package is not null && File.Exists(Executable(game, package)) ? package : null;
    }

    public async Task<Package> Stage(Update update, Func<Asset, Task<Stream>> open, Action<long> progress)
    {
        using Stream metadata = await open(update.Manifest);
        using var buffer = new MemoryStream();
        await Copy(metadata, buffer, 16384, _ => { });
        buffer.Position = 0;
        Package package = await JsonSerializer.DeserializeAsync<Package>(buffer, Releases.Json)
            ?? throw new IOException("The release has no package manifest.");
        if (package.Id != update.Game.Id || package.Version != update.Version.ToString() ||
            package.Architecture != "win-x64" || package.Size != update.Archive.Size ||
            !Regex.IsMatch(package.Sha256, "^[a-fA-F0-9]{64}$") ||
            !Regex.IsMatch(package.Executable, @"^[A-Za-z0-9_-]+\.exe$"))
            throw new IOException("The release manifest does not match the Windows package.");

        string folder = Folder(update.Game);
        Directory.CreateDirectory(folder);
        string temporary = Path.Combine(folder, ".download-" + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(temporary);
        try
        {
            string archive = Path.Combine(temporary, "game.zip");
            using (Stream source = await open(update.Archive))
            await using (var output = File.Create(archive))
            {
                await Copy(source, output, package.Size, progress);
                if (output.Length != package.Size) throw new IOException("The download is incomplete.");
            }
            await using (var input = File.OpenRead(archive))
            {
                string hash = Convert.ToHexString(await SHA256.HashDataAsync(input));
                if (!hash.Equals(package.Sha256, StringComparison.OrdinalIgnoreCase))
                    throw new IOException("The download failed verification.");
            }
            string extracted = Path.Combine(temporary, "files");
            await Task.Run(() => Extract(archive, extracted));
            if (!File.Exists(Path.Combine(extracted, package.Executable)))
                throw new IOException("The package is missing its executable.");
            string destination = Path.Combine(folder, package.Version);
            if (Directory.Exists(destination)) Directory.Delete(destination, true);
            Directory.Move(extracted, destination);
            return package;
        }
        finally
        {
            Directory.Delete(temporary, true);
        }
    }

    internal static void Extract(string archive, string destination)
    {
        using var zip = ZipFile.OpenRead(archive);
        foreach (var entry in zip.Entries)
        {
            string name = entry.FullName.StartsWith("./", StringComparison.Ordinal) ? entry.FullName[2..] : entry.FullName;
            if (name.Length == 0 && entry.FullName == "./") continue;
            string[] segments = name.TrimEnd('/').Split('/');
            if (segments.Any(segment => segment.Length == 0 || segment.EndsWith('.') ||
                segment.EndsWith(' ') || segment.IndexOfAny(Path.GetInvalidFileNameChars()) >= 0 ||
                Regex.IsMatch(segment, @"^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(\.|$)", RegexOptions.IgnoreCase)))
                throw new IOException("The package contains an invalid Windows path.");
        }
        zip.ExtractToDirectory(destination);
    }

    public void Activate(Game game, Package package)
    {
        if (!File.Exists(Executable(game, package))) throw new IOException("The staged game is missing.");
        string next = Marker(game) + ".tmp";
        File.WriteAllText(next, JsonSerializer.Serialize(package, Releases.Json));
        File.Move(next, Marker(game), true);
    }

    public void Uninstall(Game game)
    {
        if (Directory.Exists(Folder(game))) Directory.Delete(Folder(game), true);
    }

    private static async Task Copy(Stream source, Stream output, long limit, Action<long> progress)
    {
        byte[] buffer = new byte[128 * 1024];
        long total = 0;
        using var stallTimeout = new CancellationTokenSource();
        while (true)
        {
            stallTimeout.CancelAfter(TimeSpan.FromSeconds(30));
            int count = await source.ReadAsync(buffer, stallTimeout.Token);
            stallTimeout.CancelAfter(Timeout.InfiniteTimeSpan);
            if (count == 0) break;
            total += count;
            if (total > limit) throw new IOException("The download exceeds its expected length.");
            await output.WriteAsync(buffer.AsMemory(0, count));
            progress(total);
        }
    }
}
