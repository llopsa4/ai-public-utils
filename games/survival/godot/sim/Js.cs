using System;

namespace CampFire.Sim;

/// <summary>JavaScript number semantics the sim ports need to match the TypeScript bit for bit.</summary>
public static class Js
{
    /// <summary>Math.imul on two uint32 values, as a uint32 (the low 32 bits of the product).</summary>
    public static uint Imul(uint a, uint b) => unchecked(a * b);

    /// <summary>Math.round: halves round up (towards +infinity), unlike Math.Round.</summary>
    public static double Round(double x) => Math.Floor(x + 0.5);

    /// <summary>
    /// Math.hypot(a, b) with V8's algorithm (math.tq MathHypot): scale by the largest magnitude and sum
    /// with Kahan compensation. A plain Math.Sqrt(a*a + b*b) can differ from it in the last bit.
    /// </summary>
    public static double Hypot(double a, double b)
    {
        double aa = Math.Abs(a), ab = Math.Abs(b);
        if (double.IsNaN(a) || double.IsNaN(b))
            return double.IsInfinity(aa) || double.IsInfinity(ab) ? double.PositiveInfinity : double.NaN;
        double mx = Math.Max(aa, ab);
        if (double.IsInfinity(mx)) return double.PositiveInfinity;
        if (mx == 0.0) return 0.0;
        // V8's Kahan sum over the two scaled squares (aa, then ab), unrolled: after the first term the
        // compensation is exactly 0, so the second term is added as it is.
        double n0 = aa / mx, n1 = ab / mx;
        double sum = n0 * n0 + n1 * n1;
        return Math.Sqrt(sum) * mx;
    }

    /// <summary>A number as JavaScript prints it in a template string (5, 0.7, never "-0"); integers up to 1e15 only.</summary>
    public static string Str(double x)
    {
        if (x == 0) return "0";
        if (x == Math.Floor(x) && Math.Abs(x) < 1e15) return ((long)x).ToString(System.Globalization.CultureInfo.InvariantCulture);
        return x.ToString("R", System.Globalization.CultureInfo.InvariantCulture);
    }

    /// <summary>A double sent as little-endian IEEE-754 hex (how the parity files carry non-integer floats).</summary>
    public static double F64(string hex) => BitConverter.ToDouble(Convert.FromHexString(hex), 0);
}
