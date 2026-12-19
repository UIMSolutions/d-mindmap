/// OPML 2.0 → outline.
module uim.mindmap.application.services.importers.opmlimporter;

import std.string : strip;

import uim.mindmap.application.services.importers.outline;
import uim.mindmap.application.services.importers.xmlhelpers;
import uim.mindmap.domain.exceptions;

OutlineNode parseOpml(string content)
{
    auto doc = parseXml(content, "OPML");
    auto opml = elements(doc, "opml");
    if (opml.length == 0)
        throw new ValidationException("err.import.opmlMissing");

    string title;
    foreach (head; elements(opml[0], "head"))
        foreach (t; elements(head, "title"))
            title = normalizeText(textContent(t));

    XmlNode[] outlines;
    foreach (body_; elements(opml[0], "body"))
        outlines ~= elements(body_, "outline");
    if (outlines.length == 0)
        throw new ValidationException("err.import.opmlEmpty");

    OutlineNode convert(ref XmlNode e)
    {
        auto n = new OutlineNode(normalizeText(attr(e, "text", attr(e, "title", ""))));
        if (n.text.length == 0)
            n.text = "…";
        n.description = attr(e, "_note", ""); // OPML convention for notes
        foreach (c; elements(e, "outline"))
            n.children ~= convert(c);
        return n;
    }

    if (outlines.length == 1)
    {
        auto root = convert(outlines[0]);
        if (root.text == "…" && title.length)
            root.text = title;
        return root;
    }
    auto root = new OutlineNode(title.length ? title : "Import");
    foreach (o; outlines)
        root.children ~= convert(o);
    return root;
}

unittest
{
    auto r = parseOpml(`<?xml version="1.0"?><opml version="2.0"><head><title>T</title></head><body>` ~
        `<outline text="A &amp; B"><outline text="A1"/></outline><outline title="C"/></body></opml>`);
    assert(r.text == "T" && r.children.length == 2);
    assert(r.children[0].text == "A & B" && r.children[0].children[0].text == "A1");
    assert(r.children[1].text == "C");
}
