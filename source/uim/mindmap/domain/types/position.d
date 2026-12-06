/// Value object: a point on the (infinite) mindmap canvas.
module uim.mindmap.domain.types.position;

import std.math : isFinite;

struct Position
{
    double x = 0;
    double y = 0;

    Position translate(double dx, double dy) const @safe pure nothrow @nogc
    {
        return Position(x + dx, y + dy);
    }

    bool isValid() const @safe pure nothrow @nogc
    {
        return isFinite(x) && isFinite(y);
    }
}

unittest
{
    auto p = Position(1, 2).translate(3, 4);
    assert(p == Position(4, 6));
    assert(!Position(double.nan, 0).isValid);
}
