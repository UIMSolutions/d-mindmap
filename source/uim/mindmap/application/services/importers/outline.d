/// Format-neutral tree produced by all importers.
module uim.mindmap.application.services.importers.outline;

import std.conv : to;
import std.range : take;
import std.string : strip, replace;
import std.typecons : Nullable;
import std.utf : count;

import uim.mindmap.domain.entities.mindmap : maxNodeTextLength;

final class OutlineNode
{
    string text;
    OutlineNode[] children;
    Nullable!string color;
    Nullable!string shape;
    bool collapsed;
    string description;
    bool hasPosition;
    double x = 0, y = 0;

    this(string text) @safe
    {
        this.text = text;
    }

    OutlineNode add(string text) @safe
    {
        auto c = new OutlineNode(text);
        children ~= c;
        return c;
    }

    size_t size() const @safe
    {
        size_t n = 1;
        foreach (c; children)
            n += c.size;
        return n;
    }
}

/// Trims, normalises line breaks and truncates overly long texts.
string normalizeText(string text) @safe
{
    auto t = text.replace("\r\n", "\n").replace("\r", "\n").strip;
    if (t.count > maxNodeTextLength)
        t = t.take(maxNodeTextLength).to!string;
    return t;
}
