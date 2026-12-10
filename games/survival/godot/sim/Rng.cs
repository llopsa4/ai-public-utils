namespace CampFire.Sim;

/// <summary>Port of src/sim/rng.ts: seeded mulberry32. The state is one uint32, so it stays serialisable.</summary>
public sealed class Rng
{
    public uint S;

    public Rng() { }
    public Rng(long seed) { S = unchecked((uint)seed); }

    /// <summary>Next float in [0, 1).</summary>
    public double Next()
    {
        uint s = unchecked(S + 0x6d2b79f5u);
        S = s;
        uint t = s;
        t = Js.Imul(t ^ (t >> 15), t | 1u);
        t ^= unchecked(t + Js.Imul(t ^ (t >> 7), t | 61u));
        return (t ^ (t >> 14)) / 4294967296.0;
    }
}
