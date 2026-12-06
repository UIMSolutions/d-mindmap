module uim.mindmap.application.services.importers.xmlhelpers;

import std.array : appender;
import std.uni : sicmp;
import dxml.dom : DOMEntity, EntityType, parseDOM;
import dxml.parser : simpleXML, XMLParsingException;
import dxml.util : decodeXML;

import uim.mindmap.domain.exceptions;

alias XmlNode = DOMEntity!string;

XmlNode parseXml(string content, string formatName)
{
    try
        return parseDOM!simpleXML(content);
    catch (XMLParsingException e)
        throw new ValidationException(formatName ~ ": ungültiges XML (Zeile " ~ toStr(e.pos.line) ~ ")");
}

/// Case-insensitive attribute lookup with XML entity decoding.
string attr(ref XmlNode e, string name, string fallback = null)
{
    foreach (a; e.attributes)
        if (sicmp(a.name, name) == 0)
        {
            try
                return decodeXML(a.value);
            catch (Exception)
                return a.value;
        }
    return fallback;
}

XmlNode[] elements(ref XmlNode e, string name)
{
    XmlNode[] result;
    if (e.type != EntityType.elementStart)
        return result;
    foreach (c; e.children)
        if ((c.type == EntityType.elementStart || c.type == EntityType.elementEmpty) && sicmp(c.name, name) == 0)
            result ~= c;
    return result;
}

/// Concatenated text content of an element (e.g. FreeMind rich content).
string textContent(ref XmlNode e)
{
    auto buf = appender!string;
    void walk(ref XmlNode n)
    {
        if (n.type == EntityType.text || n.type == EntityType.cdata)
        {
            try buf ~= decodeXML(n.text);
            catch (Exception) buf ~= n.text;
            buf ~= " ";
        }
        else if (n.type == EntityType.elementStart)
            foreach (c; n.children)
                walk(c);
    }
    walk(e);
    return buf.data;
}

private string toStr(int v)
{
    import std.conv : to;

    return v.to!string;
}
