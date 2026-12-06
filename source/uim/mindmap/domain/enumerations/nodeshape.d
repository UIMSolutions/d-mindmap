/// Visual shape of a node.
module uim.mindmap.domain.enumerations.nodeshape;

import std.conv : to, ConvException;
import uim.mindmap.domain.exceptions;

enum NodeShape : string
{
    rounded = "rounded",
    rectangle = "rectangle",
    pill = "pill",
    ellipse = "ellipse"
}

NodeShape parseNodeShape(string value) @safe
{
    try
        return value.to!NodeShape;
    catch (ConvException)
        throw new ValidationException("Unbekannte Knotenform '" ~ value ~ "'");
}

unittest
{
    assert(parseNodeShape("pill") == NodeShape.pill);
}
