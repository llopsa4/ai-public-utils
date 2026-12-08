using System.IO;
using System.Net;
using System.Net.Http;
using System.Text.Json;
using System.Text.RegularExpressions;

namespace GameLibrary;

internal sealed record Game(string Id, string Title);
internal sealed record Asset(string Name, long Size, string Browser_Download_Url);
internal sealed record Release(string Tag_Name, bool Draft, bool Prerelease, Asset[] Assets);
internal sealed record Package(string Id, string Version, string Architecture, string Executable,
    long Size, string Sha256);
internal sealed record Update(Game Game, string Tag, Version Version, Asset Manifest, Asset Archive, Asset? Cover);

internal sealed class Releases : IDisposable
{
    internal const string Repository = "llopsa4/ai-public-utils";
    internal static readonly JsonSerializerOptions Json = new(JsonSerializerDefaults.Web);
    internal static readonly Game Launcher = new("launcher", "Game Library");
    private readonly HttpClient http = new() { Timeout = TimeSpan.FromSeconds(30) };
    private readonly Dictionary<int, (string? ETag, Release[] Items, bool More)> pages = [];
    private DateTimeOffset retryAfter;

    public Releases() => http.DefaultRequestHeaders.UserAgent.ParseAdd("AiPublicUtilsGameLibrary/1.0");

    public async Task<Dictionary<string, Update>> Latest(IEnumerable<Game> games)
    {
        if (DateTimeOffset.UtcNow < retryAfter)
            throw new IOException($"GitHub requests can resume at {retryAfter.ToLocalTime():t}.");
        List<Release> releases = [];
        for (int page = 1; ; page++)
        {
            using var request = new HttpRequestMessage(HttpMethod.Get,
                $"https://api.github.com/repos/{Repository}/releases?per_page=100&page={page}");
            if (pages.TryGetValue(page, out var cached) && cached.ETag is not null)
                request.Headers.TryAddWithoutValidation("If-None-Match", cached.ETag);
            using var response = await http.SendAsync(request);
            if (response.StatusCode == HttpStatusCode.TooManyRequests ||
                response.StatusCode == HttpStatusCode.Forbidden)
            {
                retryAfter = response.Headers.RetryAfter?.Date ?? DateTimeOffset.UtcNow.Add(
                    response.Headers.RetryAfter?.Delta ?? TimeSpan.FromMinutes(5));
                if (response.Headers.TryGetValues("X-RateLimit-Reset", out var reset) &&
                    long.TryParse(reset.FirstOrDefault(), out long epoch))
                    retryAfter = DateTimeOffset.FromUnixTimeSeconds(epoch);
            }
            if (response.StatusCode != HttpStatusCode.NotModified)
            {
                response.EnsureSuccessStatusCode();
                var items = JsonSerializer.Deserialize<Release[]>(await response.Content.ReadAsStringAsync(), Json)
                    ?? throw new IOException("GitHub returned an empty release list.");
                bool more = response.Headers.TryGetValues("Link", out var links) &&
                    links.Any(link => link.Contains("rel=\"next\"", StringComparison.Ordinal));
                cached = (response.Headers.ETag?.ToString(), items, more);
                pages[page] = cached;
            }
            releases.AddRange(cached.Items);
            if (!cached.More) break;
        }
        return Select(releases, games);
    }

    internal static Dictionary<string, Update> Select(IEnumerable<Release> releases, IEnumerable<Game> games)
    {
        Dictionary<string, Update> result = [];
        foreach (Game game in games)
        foreach (Release release in releases)
        {
            string prefix = game.Id + "-v";
            if (release.Draft || release.Prerelease || !release.Tag_Name.StartsWith(prefix, StringComparison.Ordinal))
                continue;
            string versionText = release.Tag_Name[prefix.Length..];
            if (!Regex.IsMatch(versionText, @"^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$") ||
                !Version.TryParse(versionText, out var version) ||
                (result.TryGetValue(game.Id, out var previous) && previous.Version >= version))
                continue;
            Asset? manifest = Find(release, "manifest.json");
            Asset? archive = Find(release, "win-x64.zip");
            if (manifest is not null && archive is not null)
                result[game.Id] = new(game, release.Tag_Name, version, manifest, archive, Find(release, "cover.png"));
        }
        return result;
    }

    private static Asset? Find(Release release, string name)
    {
        string url = $"https://github.com/{Repository}/releases/download/{release.Tag_Name}/{name}";
        return release.Assets.FirstOrDefault(asset => asset.Name == name && asset.Size > 0 &&
            asset.Browser_Download_Url == url);
    }

    public Task<Stream> Open(Asset asset) => http.GetStreamAsync(asset.Browser_Download_Url);

    public void Dispose() => http.Dispose();
}
