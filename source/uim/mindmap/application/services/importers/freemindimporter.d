/// FreeMind / Freeplane `.mm` → outline.
module uim.mindmap.application.services.importers.freemindimporter;

import std.uni : toLower;

import uim.mindmap.application.services.importers.outline;
import uim.mindmap.application.services.importers.xmlhelpers;
import uim.mindmap.domain.exceptions;

OutlineNode parseFreeMind(string content)
{
    auto doc = parseXml(content, "FreeMind");
    auto maps = elements(doc, "map");
    if (maps.length == 0)
        throw new ValidationException("FreeMind: Element <map> fehlt");
    auto roots = elements(maps[0], "node");
    if (roots.length == 0)
        throw new ValidationException("FreeMind: kein Wurzelknoten gefunden");

    OutlineNode convert(ref XmlNode e)
    {
        auto text = attr(e, "TEXT");
        if (text is null)
            foreach (rc; elements(e, "richcontent"))
                text ~= textContent(rc);
        auto n = new OutlineNode(normalizeText(text));
        if (n.text.length == 0)
            n.text = "…";
        auto color = attr(e, "COLOR");
        if (color.length == 7 && color[0] == '#')
            n.color = color.toLower;
        n.collapsed = attr(e, "FOLDED", "false") == "true";
        foreach (c; elements(e, "node"))
            n.children ~= convert(c);
        return n;
    }

    return convert(roots[0]);
}

unittest
{
    auto r = parseFreeMind(`<map version="1.0.1"><node TEXT="Root"><node TEXT="A" COLOR="#FF0000" FOLDED="true">` ~
        `<node TEXT="A1"/></node><node><richcontent TYPE="NODE"><html><body><p>Rich</p></body></html></richcontent></node></node></map>`);
    assert(r.text == "Root" && r.children.length == 2);
    assert(r.children[0].color.get == "#ff0000" && r.children[0].collapsed);
    assert(r.children[1].text == "Rich");
}
