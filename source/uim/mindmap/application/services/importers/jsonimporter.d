/// JSON → outline. Accepts the native export (flat `nodes` with `parentId`, positions,
/// colours, shapes) and a simple nested form `{ "text": "...", "children": [...] }`.
module uim.mindmap.application.services.importers.jsonimporter;

import vibe.data.json : Json, JSONException, parseJsonString;

import uim.mindmap.application.services.importers.outline;
import uim.mindmap.domain.exceptions;

OutlineNode parseJsonDocument(string content)
{
    Json doc;
    try
        doc = parseJsonString(content);
    catch (JSONException e)
        throw new ValidationException("JSON: " ~ e.msg);

    if (doc.type == Json.Type.object && doc["nodes"].type == Json.Type.array)
        return parseFlat(doc);
    if (doc.type == Json.Type.object && (doc["text"].type == Json.Type.string || doc["title"].type == Json.Type.string))
        return parseNested(doc);
    throw new ValidationException("JSON: unbekanntes Format (erwartet \"nodes\" oder \"text\"/\"children\")");
}

private string str(Json j, string key, string fallback = "")
{
    auto v = j[key];
    return v.type == Json.Type.string ? v.get!string : fallback;
}

private OutlineNode parseFlat(Json doc)
{
    OutlineNode[string] byId;
    string[string] parentOf;
    string[] order;
    OutlineNode root;

    foreach (j; doc["nodes"])
    {
        auto id = str(j, "id");
        if (id.length == 0 || id in byId)
            throw new ValidationException("JSON: Knoten ohne oder mit doppelter id");
        auto n = new OutlineNode(normalizeText(str(j, "text", "…")));
        if (n.text.length == 0)
            n.text = "…";
        if (j["color"].type == Json.Type.string) n.color = j["color"].get!string;
        if (j["shape"].type == Json.Type.string) n.shape = j["shape"].get!string;
        if (j["collapsed"].type == Json.Type.bool_) n.collapsed = j["collapsed"].get!bool;
        auto x = j["x"], y = j["y"];
        if ((x.type == Json.Type.float_ || x.type == Json.Type.int_) && (y.type == Json.Type.float_ || y.type == Json.Type.int_))
        {
            n.hasPosition = true;
            n.x = x.to!double;
            n.y = y.to!double;
        }
        byId[id] = n;
        order ~= id;
        auto parent = str(j, "parentId");
        if (parent.length == 0)
        {
            if (root !is null)
                throw new ValidationException("JSON: mehr als ein Wurzelknoten");
            root = n;
        }
        else
            parentOf[id] = parent;
    }
    if (root is null)
        throw new ValidationException("JSON: kein Wurzelknoten (parentId leer) gefunden");
    foreach (id; order)
        if (auto p = id in parentOf)
        {
            auto parent = *p in byId;
            if (parent is null)
                throw new ValidationException("JSON: unbekannter Elternknoten '" ~ *p ~ "'");
            (*parent).children ~= byId[id];
        }
    if (root.size != order.length)
        throw new ValidationException("JSON: Knoten bilden keinen zusammenhängenden Baum");
    if (doc["title"].type == Json.Type.string && doc["title"].get!string.length)
        root.text = normalizeText(doc["title"].get!string);
    return root;
}

private OutlineNode parseNested(Json j, size_t depth = 0)
{
    if (depth > 200)
        throw new ValidationException("JSON: zu tief verschachtelt");
    auto n = new OutlineNode(normalizeText(str(j, "text", str(j, "title", "…"))));
    if (n.text.length == 0)
        n.text = "…";
    if (j["color"].type == Json.Type.string) n.color = j["color"].get!string;
    if (j["children"].type == Json.Type.array)
        foreach (c; j["children"])
            if (c.type == Json.Type.object)
                n.children ~= parseNested(c, depth + 1);
    return n;
}

unittest
{
    auto flat = parseJsonDocument(`{"title":"T","nodes":[{"id":"r","parentId":"","text":"T","x":0,"y":0},` ~
        `{"id":"a","parentId":"r","text":"A","x":10,"y":20,"color":"#ff0000","shape":"pill"},{"id":"b","parentId":"a","text":"B"}]}`);
    assert(flat.text == "T" && flat.children[0].hasPosition && flat.children[0].x == 10);
    assert(flat.children[0].children[0].text == "B" && !flat.children[0].children[0].hasPosition);

    auto nested = parseJsonDocument(`{"text":"R","children":[{"text":"A"},{"text":"B","children":[{"text":"B1"}]}]}`);
    assert(nested.size == 4);

    bool cyclic;
    try parseJsonDocument(`{"nodes":[{"id":"r","text":"R"},{"id":"a","parentId":"b","text":"A"},{"id":"b","parentId":"a","text":"B"}]}`);
    catch (ValidationException) cyclic = true;
    assert(cyclic);
}
