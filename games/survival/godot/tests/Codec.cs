using System;
using System.Collections;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using System.Reflection;
using System.Runtime.CompilerServices;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Text.Json.Serialization;
using CampFire.Sim;

namespace CampFire.Tests;

/// <summary>
/// The C# twin of <c>scripts/parity/codec.ts</c> (GP2): reads and writes the parity encoding (integers as JSON numbers,
/// other numbers as <c>{"$f": hex}</c>, <c>{"$u": 1}</c>, <c>{"$fn"}</c>, <c>{"$map"}</c>, <c>{"$set"}</c>,
/// <c>{"$ta"}</c>, <c>{"$ref": path}</c>), compares encoded trees and applies trace patches.
/// </summary>
public static class Codec
{
    // ---- reading -------------------------------------------------------------------------------------------

    public static bool IsTag(JsonNode? n, string tag) => n is JsonObject o && o.ContainsKey(tag);

    /// <summary>A number from an encoded node: a JSON number or {"$f": hex}.</summary>
    public static double Num(JsonNode? n)
    {
        if (n is JsonObject o && o["$f"] is JsonNode h) return Js.F64(h.GetValue<string>());
        if (n is JsonValue v && v.GetValueKind() == JsonValueKind.Number)
            return v.TryGetValue<double>(out var d) ? d : double.Parse(v.ToJsonString(), CultureInfo.InvariantCulture);
        throw new FormatException($"not a number: {n?.ToJsonString() ?? "null"}");
    }

    public static int Int(JsonNode? n) => checked((int)Num(n));
    public static long Long(JsonNode? n) => checked((long)Num(n));

    /// <summary>
    /// Plain JSON for an encoded tree with no refs or callbacks: numbers become JSON numbers (exact: System.Text.Json
    /// writes the shortest round-trip form), {"$u"} becomes null. For handing data or config to code that reads JSON.
    /// </summary>
    public static JsonNode? Plain(JsonNode? n)
    {
        switch (n)
        {
            case null: return null;
            case JsonArray a: return new JsonArray(a.Select(Plain).ToArray());
            case JsonObject o when o.ContainsKey("$f"): return JsonValue.Create(Num(o));
            case JsonObject o when o.ContainsKey("$u"): return null;
            case JsonObject o:
                var r = new JsonObject();
                foreach (var (k, v) in o) if (k != "$class") r[k] = Plain(v);
                return r;
            default: return n.DeepClone();
        }
    }

    public static JsonElement Element(JsonNode? encoded) => JsonSerializer.SerializeToElement(Plain(encoded));

    /// <summary>The node a {"$ref": path} points to inside <paramref name="root"/>, or the node itself.</summary>
    public static JsonNode? Resolve(JsonNode? root, JsonNode? n)
    {
        for (int hops = 0; n is JsonObject o && o["$ref"] is JsonArray path; hops++)
        {
            if (hops > 64) throw new FormatException("ref loop");
            n = At(root, path);
        }
        return n;
    }

    public static JsonNode? At(JsonNode? root, JsonArray path)
    {
        JsonNode? at = root;
        foreach (var step in path)
        {
            at = Resolve(root, at);
            at = step!.GetValueKind() == JsonValueKind.Number ? (at as JsonArray)?[step.GetValue<int>()] : (at as JsonObject)?[step.GetValue<string>()];
        }
        return at;
    }

    /// <summary>True when a tree holds a {"$fn"} (a callback argument: such a call cannot be replayed).</summary>
    public static bool HasFunction(JsonNode? n) => n switch
    {
        JsonArray a => a.Any(HasFunction),
        JsonObject o => o.ContainsKey("$fn") || o.Any(kv => HasFunction(kv.Value)),
        _ => false,
    };

    // ---- writing -------------------------------------------------------------------------------------------

    /// <summary>A number as the TypeScript side encodes it.</summary>
    public static JsonNode F(double x)
    {
        if (Math.Floor(x) == x && Math.Abs(x) <= 9007199254740991.0 && !(x == 0 && double.IsNegative(x)))
            return JsonValue.Create((long)x);
        return new JsonObject { ["$f"] = Convert.ToHexString(BitConverter.GetBytes(x)).ToLowerInvariant() };
    }

    /// <summary>
    /// Encodes a C# value in the TypeScript JSON shape: public fields and properties by their camelCase name (or a
    /// [JsonPropertyName]); a null member is left out when it carries [JsonIgnore(Condition = WhenWritingNull)], as
    /// TypeScript leaves out an absent optional field. Tuples and records go by their members too.
    /// </summary>
    public static JsonNode? Encode(object? v)
    {
        switch (v)
        {
            case null: return null;
            case JsonNode n: return n.DeepClone();
            case string s: return JsonValue.Create(s);
            case bool b: return JsonValue.Create(b);
            case double d: return F(d);
            case float f: return F(f);
            case int or long or uint or short or ushort or byte or sbyte: return JsonValue.Create(Convert.ToInt64(v, CultureInfo.InvariantCulture));
            case ulong ul: return F(ul);
            case IOpt opt: return opt.Has ? Encode(opt.Boxed) : null;
            case ITuple tuple when v.GetType().IsValueType:
                var ta = new JsonArray();
                for (int i = 0; i < tuple.Length; i++) ta.Add(Encode(tuple[i]));
                return ta;
            case ISet<int> set: return new JsonObject { ["$set"] = new JsonArray(set.Select(x => (JsonNode?)x).ToArray()) };
            case IDictionary dict:
                var o = new JsonObject();
                foreach (DictionaryEntry e in dict) o[Convert.ToString(e.Key, CultureInfo.InvariantCulture)!] = Encode(e.Value);
                return o;
            case IEnumerable seq:
                var a = new JsonArray();
                foreach (var x in seq) a.Add(Encode(x));
                return a;
        }
        var t = v.GetType();
        if (t.IsEnum) return JsonValue.Create(Camel(v.ToString()!));
        var obj = new JsonObject();
        const BindingFlags pub = BindingFlags.Public | BindingFlags.Instance;
        foreach (var m in t.GetFields(pub).Cast<MemberInfo>().Concat(t.GetProperties(pub).Where(p => p.GetIndexParameters().Length == 0)))
        {
            if (m.GetCustomAttribute<JsonIgnoreAttribute>() is { Condition: JsonIgnoreCondition.Always }) continue;
            if (m is PropertyInfo { Name: "EqualityContract" }) continue;
            object? val = m is FieldInfo fi ? fi.GetValue(v) : ((PropertyInfo)m).GetValue(v);
            if (val is IOpt { Has: false }) continue;
            if (val == null && m.GetCustomAttribute<JsonIgnoreAttribute>() is { Condition: JsonIgnoreCondition.WhenWritingNull }) continue;
            string name = m.GetCustomAttribute<JsonPropertyNameAttribute>()?.Name ?? Camel(m.Name);
            obj[name] = Encode(val);
        }
        return obj;
    }

    static string Camel(string s) => s.Length == 0 || char.IsLower(s[0]) ? s : char.ToLowerInvariant(s[0]) + s[1..];

    // ---- decoding into sim classes -------------------------------------------------------------------------

    /// <summary>
    /// Reads encoded arguments into the sim's classes, the reverse of <see cref="Encode"/>: members by camelCase name (or
    /// [JsonPropertyName]), a missing key keeps the member's default (an <see cref="Opt{T}"/> stays absent), an unknown key
    /// throws. One decoder per call: a {"$ref"} to a node it has already read returns the same object, so
    /// <c>stepPerson(s, p)</c> gets the <c>p</c> that is inside <c>s.people</c>.
    /// </summary>
    public sealed class Decoder
    {
        readonly JsonNode? _root;
        readonly Dictionary<JsonNode, object> _memo = new(ReferenceEqualityComparer.Instance);
        static readonly Dictionary<Type, Dictionary<string, FieldInfo>> Members = new();

        /// <param name="root">The node "$ref" paths start from: the call's argument array.</param>
        public Decoder(JsonNode? root) { _root = root; }

        public T Get<T>(JsonNode? n) => (T)Read(n, typeof(T))!;

        public object? Read(JsonNode? n, Type t)
        {
            n = Resolve(_root, n);
            if (IsTag(n, "$u")) n = null;
            if (Nullable.GetUnderlyingType(t) is Type under) return n == null ? null : Read(n, under);
            if (t.IsGenericType && t.GetGenericTypeDefinition() == typeof(Opt<>))
                return Activator.CreateInstance(t, new[] { Read(n, t.GetGenericArguments()[0]) });
            if (n == null) return t.IsValueType ? Activator.CreateInstance(t) : null;
            if (typeof(JsonNode).IsAssignableFrom(t)) return n.DeepClone();
            if (t == typeof(string)) return n.GetValue<string>();
            if (t == typeof(bool)) return n.GetValue<bool>();
            if (t == typeof(double)) return Num(n);
            if (t == typeof(int)) return checked((int)WholeNumber(n));
            if (t == typeof(long)) return checked((long)WholeNumber(n));
            if (t == typeof(uint)) return checked((uint)WholeNumber(n));
            if (t.IsValueType && typeof(ITuple).IsAssignableFrom(t))
            {
                var a = n.AsArray();
                var types = t.GetGenericArguments();
                return Activator.CreateInstance(t, types.Select((et, i) => Read(a[i], et)).ToArray());
            }
            if (_memo.TryGetValue(n, out var seen)) return seen;
            if (t == typeof(TileGrid))
            {
                var g = new TileGrid(n.AsArray().Select(x => x!.GetValue<string>()).ToArray());
                _memo[n] = g;
                return g;
            }
            if (t.IsArray)
            {
                var a = n.AsArray();
                var et = t.GetElementType()!;
                var arr = Array.CreateInstance(et, a.Count);
                _memo[n] = arr;
                for (int i = 0; i < a.Count; i++) arr.SetValue(Read(a[i], et), i);
                return arr;
            }
            if (t.IsGenericType && t.GetGenericTypeDefinition() == typeof(List<>))
            {
                var list = (IList)Activator.CreateInstance(t)!;
                _memo[n] = list;
                var et = t.GetGenericArguments()[0];
                foreach (var x in n.AsArray()) list.Add(Read(x, et));
                return list;
            }
            if (t == typeof(HashSet<int>))
            {
                var set = new HashSet<int>();
                _memo[n] = set;
                foreach (var x in n["$set"]!.AsArray()) set.Add(checked((int)WholeNumber(x!)));
                return set;
            }
            if (t.IsGenericType && t.GetGenericTypeDefinition() == typeof(Dictionary<,>))
            {
                var dict = (IDictionary)Activator.CreateInstance(t)!;
                _memo[n] = dict;
                var vt = t.GetGenericArguments()[1];
                foreach (var (k, v) in n.AsObject()) if (k != "$class") dict[k] = Read(v, vt);
                return dict;
            }
            var obj = Activator.CreateInstance(t, true)!;
            _memo[n] = obj;
            var members = MembersOf(t);
            foreach (var (k, v) in n.AsObject())
            {
                if (k == "$class") continue;
                if (!members.TryGetValue(k, out var f)) throw new FormatException($"{t.Name} has no member for key '{k}'");
                f.SetValue(obj, Read(v, f.FieldType));
            }
            return obj;
        }

        static double WholeNumber(JsonNode n)
        {
            double x = Num(n);
            if (Math.Floor(x) != x) throw new FormatException($"expected an integer, got {x.ToString("R", CultureInfo.InvariantCulture)}");
            return x;
        }

        static Dictionary<string, FieldInfo> MembersOf(Type t)
        {
            if (Members.TryGetValue(t, out var m)) return m;
            m = new Dictionary<string, FieldInfo>();
            foreach (var f in t.GetFields(BindingFlags.Public | BindingFlags.Instance))
                m[f.GetCustomAttribute<JsonPropertyNameAttribute>()?.Name ?? Camel(f.Name)] = f;
            return Members[t] = m;
        }
    }

    // ---- comparing -----------------------------------------------------------------------------------------

    /// <summary>
    /// The first difference between an expected and an actual encoded tree, or null. Integers and strings must match
    /// exactly; when either side is a non-integer float the two must agree within 1e-9 (relative above 1). Refs are
    /// followed inside their own roots. A "$class" key is ignored.
    /// </summary>
    public static string? Compare(JsonNode? exp, JsonNode? act, JsonNode? expRoot, JsonNode? actRoot, string path)
    {
        exp = Resolve(expRoot, exp);
        act = Resolve(actRoot, act);
        if (exp == null || act == null)
            return exp == null && act == null ? null : $"{path}: expected {Show(exp)}, got {Show(act)}";
        if (IsNumber(exp) && IsNumber(act))
        {
            double a = Num(exp), b = Num(act);
            if (exp is JsonValue && act is JsonValue) return a == b ? null : $"{path}: expected {Show(exp)}, got {Show(act)}";
            if (a.Equals(b) || Math.Abs(a - b) <= 1e-9 * Math.Max(1, Math.Max(Math.Abs(a), Math.Abs(b)))) return null;
            return $"{path}: expected {a.ToString("R", CultureInfo.InvariantCulture)}, got {b.ToString("R", CultureInfo.InvariantCulture)}";
        }
        switch (exp)
        {
            case JsonArray ea when act is JsonArray aa:
                if (ea.Count != aa.Count) return $"{path}: expected {ea.Count} items, got {aa.Count}";
                for (int i = 0; i < ea.Count; i++)
                    if (Compare(ea[i], aa[i], expRoot, actRoot, $"{path}[{i}]") is string m) return m;
                return null;
            case JsonObject eo when act is JsonObject ao:
                foreach (var (k, v) in eo)
                {
                    if (k == "$class") continue;
                    if (!ao.ContainsKey(k)) return $"{path}.{k}: missing (expected {Show(v)})";
                    if (Compare(v, ao[k], expRoot, actRoot, $"{path}.{k}") is string m) return m;
                }
                foreach (var (k, v) in ao)
                    if (k != "$class" && !eo.ContainsKey(k)) return $"{path}.{k}: unexpected {Show(v)}";
                return null;
            case JsonValue ev when act is JsonValue av:
                return JsonNode.DeepEquals(ev, av) ? null : $"{path}: expected {Show(exp)}, got {Show(act)}";
        }
        return $"{path}: expected {Show(exp)}, got {Show(act)}";
    }

    static bool IsNumber(JsonNode n) =>
        (n is JsonValue v && v.GetValueKind() == JsonValueKind.Number) || (n is JsonObject o && o.Count == 1 && o.ContainsKey("$f"));

    public static string Show(JsonNode? n)
    {
        if (n == null) return "null";
        if (IsNumber(n)) return Num(n).ToString("R", CultureInfo.InvariantCulture);
        string s = n.ToJsonString();
        return s.Length > 120 ? s[..117] + "..." : s;
    }

    // ---- trace patches -------------------------------------------------------------------------------------

    /// <summary>Applies trace ops ([path, value] sets, [path] deletes) in place and returns the (maybe new) root.</summary>
    public static JsonNode? Patch(JsonNode? root, JsonArray ops)
    {
        foreach (var op in ops)
        {
            var o = (JsonArray)op!;
            var path = (JsonArray)o[0]!;
            JsonNode? value = o.Count > 1 ? o[1]?.DeepClone() : null;
            if (path.Count == 0)
            {
                root = value;
                continue;
            }
            JsonNode? at = root;
            for (int i = 0; i < path.Count - 1; i++) at = Child(at, path[i]!);
            var last = path[path.Count - 1]!;
            if (last.GetValueKind() == JsonValueKind.Number) ((JsonArray)at!)[last.GetValue<int>()] = value;
            else if (o.Count > 1) ((JsonObject)at!)[last.GetValue<string>()] = value;
            else ((JsonObject)at!).Remove(last.GetValue<string>());
        }
        return root;
    }

    static JsonNode? Child(JsonNode? at, JsonNode step) =>
        step.GetValueKind() == JsonValueKind.Number ? ((JsonArray)at!)[step.GetValue<int>()] : ((JsonObject)at!)[step.GetValue<string>()];
}
