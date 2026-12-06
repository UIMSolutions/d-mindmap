/// Automatic layout strategies.
module uim.mindmap.domain.enumerations.layoutkind;

import std.conv : to, ConvException;
import uim.mindmap.domain.exceptions;

enum LayoutKind : string
{
    radial = "radial",
    tree = "tree"
}

LayoutKind parseLayoutKind(string value) @safe
{
    try
        return value.to!LayoutKind;
    catch (ConvException)
        throw new ValidationException("Unbekanntes Layout '" ~ value ~ "'");
}
