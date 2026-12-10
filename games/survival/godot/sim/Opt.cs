namespace CampFire.Sim;

/// <summary>Read by the parity codec: an <see cref="Opt{T}"/> member without a value is left out of the TypeScript shape.</summary>
public interface IOpt
{
    bool Has { get; }
    object? Boxed { get; }
}

/// <summary>
/// A TypeScript optional field that may also hold null (<c>siege?: number | null</c>): absent (<c>default</c>), present
/// and null, or present with a value. Assigning a value or null makes it present; assign <c>default</c> to delete it.
/// Fields that are only ever absent or a value use a plain nullable instead.
/// </summary>
public readonly struct Opt<T> : IOpt
{
    public readonly bool Has;
    public readonly T Value;

    public Opt(T value)
    {
        Has = true;
        Value = value;
    }

    public static implicit operator Opt<T>(T value) => new(value);

    bool IOpt.Has => Has;
    object? IOpt.Boxed => Value;
}
