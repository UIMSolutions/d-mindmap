/// Value object: a node colour as `#rrggbb`.
module uim.mindmap.domain.types.nodecolor;

import std.ascii : isHexDigit, toLower;
import std.algorithm : all, map;
import std.array : array;
import uim.mindmap.domain.exceptions;

struct NodeColor
{
    private string _hex = "#206bc4";

    /// Parses and normalises a `#rrggbb` colour; throws ValidationException otherwise.
    static NodeColor parse(string hex) @safe
    {
        if (hex.length != 7 || hex[0] != '#' || !hex[1 .. $].all!isHexDigit)
            throw new ValidationException("Ungültige Farbe '" ~ hex ~ "' (erwartet #rrggbb)");
        NodeColor c;
        c._hex = "#" ~ hex[1 .. $].map!(ch => cast(immutable char) toLower(ch)).array;
        return c;
    }

    string hex() const @safe pure nothrow @nogc
    {
        return _hex;
    }
}

/// Default branch palette (tabler.io colours).
immutable string[] branchPalette = [
    "#206bc4", "#d63939", "#2fb344", "#f76707", "#ae3ec9",
    "#17a2b8", "#f59f00", "#d6336c", "#74b816", "#4263eb"
];

unittest
{
    assert(NodeColor.parse("#AABBCC").hex == "#aabbcc");
    bool thrown;
    try NodeColor.parse("red");
    catch (ValidationException) thrown = true;
    assert(thrown);
}
