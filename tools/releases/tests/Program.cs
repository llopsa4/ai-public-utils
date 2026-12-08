using System.IO.Compression;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using GameLibrary;

var rift = new Game("the-rift", "The Rift");
var kota = new Game("kota", "Kota");
Release MakeRelease(Game game, string version, long packageSize = 100, bool prerelease = false)
{
    string tag = game.Id + "-v" + version;
    Asset Asset(string name, long size) => new(name, size,
        $"https://github.com/{Releases.Repository}/releases/download/{tag}/{name}");
    return new(tag, false, prerelease, [Asset("manifest.json", 250), Asset("win-x64.zip", packageSize)]);
}

void Check(bool valid, string message)
{
    if (!valid) throw new Exception(message);
}

var selection = Releases.Select([
    MakeRelease(kota, "2.0.0"), MakeRelease(rift, "1.1.0"), MakeRelease(rift, "1.10.0"),
    MakeRelease(rift, "3.0.0", prerelease: true), MakeRelease(kota, "3.0.0") with { Draft = true }
], [rift, kota]);
Check(selection[kota.Id].Version == new Version(2, 0, 0), "Kota resolves independently");
Check(selection[rift.Id].Version == new Version(1, 10, 0), "Highest stable version wins");

string maxVersion = "2147483647.2147483647.2147483647";
var supportedTags = Releases.Select([
    MakeRelease(Releases.Launcher, "2147483648.0.0"), MakeRelease(Releases.Launcher, "1.0.0"),
    MakeRelease(kota, maxVersion), MakeRelease(kota, "2147483647.2147483648.0"),
    MakeRelease(kota, "2147483647.2147483647.2147483648")
], [Releases.Launcher, kota]);
Check(supportedTags[Releases.Launcher.Id].Version == new Version(1, 0, 0), "Overflowing launcher tag is skipped");
Check(supportedTags[kota.Id].Version.ToString() == maxVersion, "Largest supported game tag is selectable");

byte[] Zip(string name)
{
    using var buffer = new MemoryStream();
    using (var zip = new ZipArchive(buffer, ZipArchiveMode.Create, true))
    using (var entry = zip.CreateEntry(name).Open())
        entry.Write(Encoding.UTF8.GetBytes("fixture"));
    return buffer.ToArray();
}

string root = Path.Combine(Path.GetTempPath(), "game-library-fixtures-" + Guid.NewGuid().ToString("N"));
var store = new Installations(Path.Combine(root, "Packages"));
async Task<Package> Stage(Game game, string version, byte[] archive, byte[]? delivered = null)
{
    var package = new Package(game.Id, version, "win-x64", "game.exe", archive.Length,
        Convert.ToHexString(SHA256.HashData(archive)));
    var release = Releases.Select([MakeRelease(game, version, archive.Length)], [game])[game.Id];
    return await store.Stage(release, asset => Task.FromResult<Stream>(new MemoryStream(
        asset.Name == "manifest.json" ? JsonSerializer.SerializeToUtf8Bytes(package, Releases.Json) : delivered ?? archive)),
        _ => { });
}

async Task Reject(Func<Task> install, string message)
{
    try { await install(); }
    catch (IOException) { return; }
    throw new Exception(message);
}

try
{
    byte[] valid = Zip("./game.exe");
    store.Activate(rift, await Stage(rift, "1.0.0", valid));
    store.Activate(kota, await Stage(kota, "3.0.0", valid));
    string saves = Path.Combine(root, "Saves", rift.Id);
    Directory.CreateDirectory(saves);
    File.WriteAllText(Path.Combine(saves, "save.json"), "saved");

    await Reject(() => Stage(rift, "1.1.0", valid, valid[..8]), "Truncated download should fail");
    await Reject(() => Stage(rift, "1.1.0", valid, new byte[valid.Length]), "Corrupt download should fail");
    await Reject(() => Stage(rift, "1.1.0", Zip("../game.exe")), "Unsafe package paths should fail");
    Check(store.Current(rift)?.Version == "1.0.0", "Previous version stays active after failed downloads");
    Package update = await Stage(rift, "1.1.0", valid);
    Check(store.Current(rift)?.Version == "1.0.0", "Staging does not change the active build");
    store.Activate(rift, update);
    Check(store.Current(rift)?.Version == "1.1.0", "Verified version activated");
    Check(store.Current(kota)?.Version == "3.0.0", "Kota was unaffected");
    store.Uninstall(rift);
    Check(File.Exists(Path.Combine(saves, "save.json")) && store.Current(rift) is null, "Uninstall preserves saves");

    if (args is [var packageFolder])
    {
        var metadata = JsonSerializer.Deserialize<Package>(File.ReadAllText(Path.Combine(packageFolder, "manifest.json")),
            Releases.Json)!;
        var game = new Game(metadata.Id, metadata.Id);
        var release = Releases.Select([MakeRelease(game, metadata.Version, metadata.Size)], [game])[game.Id];
        Package staged = await store.Stage(release,
            asset => Task.FromResult<Stream>(File.OpenRead(Path.Combine(packageFolder, asset.Name))), _ => { });
        store.Activate(game, staged);
        Check(store.Current(game) is not null, "Built package can be installed");
    }
    Console.WriteLine("Release discovery, staging, recovery and uninstall passed.");
}
finally
{
    Directory.Delete(root, true);
}
