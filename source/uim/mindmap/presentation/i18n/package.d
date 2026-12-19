/// Internationalisation (German / English) of the presentation layer.
///
/// The language is taken from (in this order) the `mm_lang` cookie (set via
/// `/lang/:code`), the `Accept-Language` header and finally German as default.
/// Templates receive a `Translator t` and call `t("key")`; the editor script gets
/// all `js.*` keys as JSON. Domain exceptions carry message keys and are rendered
/// here, too.
module uim.mindmap.presentation.i18n;

import std.algorithm : startsWith;
import std.array : replace;
import std.conv : to;
import std.string : indexOf, split, strip, toLower;
import vibe.data.json : Json;
import vibe.http.server : HTTPServerRequest;

public import uim.mindmap.presentation.i18n.catalog : catalogEntries;
import uim.mindmap.domain.exceptions : DomainException;

enum Lang
{
    de,
    en
}

enum langCookie = "mm_lang";

private immutable string[2][string] catalog;

shared static this()
{
    string[2][string] c;
    foreach (e; catalogEntries)
        c[e[0]] = [e[1], e[2]];
    catalog = cast(immutable) c;
}

/// Parses "de", "en", "en-US" … ; returns false for unsupported languages.
bool parseLang(string code, out Lang lang) @safe pure
{
    auto c = code.strip.toLower;
    if (c.startsWith("de")) { lang = Lang.de; return true; }
    if (c.startsWith("en")) { lang = Lang.en; return true; }
    return false;
}

/// Picks the first supported language of an `Accept-Language` header (quality order).
Lang langFromAcceptLanguage(string header, Lang fallback = Lang.de) @safe
{
    import std.algorithm : sort;

    struct Entry { string code; double q; size_t pos; }
    Entry[] entries;
    foreach (i, part; header.split(","))
    {
        auto fields = part.split(";");
        if (fields.length == 0 || fields[0].strip.length == 0)
            continue;
        double q = 1;
        foreach (f; fields[1 .. $])
        {
            auto kv = f.strip;
            if (kv.startsWith("q="))
            {
                try
                    q = kv[2 .. $].to!double;
                catch (Exception)
                    q = 0;
            }
        }
        entries ~= Entry(fields[0].strip, q, i);
    }
    entries.sort!((a, b) => a.q > b.q || (a.q == b.q && a.pos < b.pos));
    foreach (e; entries)
    {
        Lang l;
        if (e.q > 0 && parseLang(e.code, l))
            return l;
    }
    return fallback;
}

Lang detectLang(scope HTTPServerRequest req) @safe
{
    Lang l;
    auto c = req.cookies.get(langCookie, "");
    if (c.length && parseLang(c, l))
        return l;
    return langFromAcceptLanguage(req.headers.get("Accept-Language", ""));
}

Translator translatorFor(scope HTTPServerRequest req) @safe
{
    return Translator(detectLang(req));
}

/// Translates message keys; `{0}`, `{1}` … are replaced by the arguments.
struct Translator
{
    Lang lang;

    string code() const @safe pure nothrow
    {
        return lang == Lang.en ? "en" : "de";
    }

    /// BCP-47 locale for `Intl` / `toLocaleString` in the browser.
    string locale() const @safe pure nothrow
    {
        return lang == Lang.en ? "en-GB" : "de-DE";
    }

    string opCall(string key, string[] args...) const @safe
    {
        string s;
        if (auto e = key in catalog)
            s = (*e)[lang];
        else
            s = key; // missing translations stay visible instead of failing
        foreach (i, a; args)
            s = s.replace("{" ~ i.to!string ~ "}", a);
        return s;
    }

    bool has(string key) const @safe nothrow
    {
        return (key in catalog) !is null;
    }

    /// User-facing text for an exception (domain exceptions are translated by key).
    string error(const Throwable e) const @trusted
    {
        if (auto d = cast(const DomainException) e)
            return opCall(d.key, d.args.dup);
        return e.msg;
    }

    /// All `js.*` entries (without prefix) as JSON, safe for embedding in `<script>`.
    string jsCatalogJson() const @safe
    {
        auto j = Json.emptyObject;
        foreach (k, v; catalog)
            if (k.startsWith("js."))
                j[k[3 .. $]] = v[lang];
        return j.toString.replace("<", "\\u003c");
    }
}

unittest
{
    assert(langFromAcceptLanguage("en-US,en;q=0.9,de;q=0.8") == Lang.en);
    assert(langFromAcceptLanguage("fr-FR,de;q=0.5,en;q=0.7") == Lang.en);
    assert(langFromAcceptLanguage("fr") == Lang.de);
    assert(langFromAcceptLanguage("") == Lang.de);
    assert(langFromAcceptLanguage("en;q=0,de") == Lang.de);

    auto de = Translator(Lang.de), en = Translator(Lang.en);
    assert(de("err.nodeNotFound", "x") != en("err.nodeNotFound", "x"));
    assert(en("no.such.key") == "no.such.key");
    assert(en.error(new DomainException("err.mindmapNotFound", ["42"])).indexOf("42") >= 0);
    assert(de.jsCatalogJson.indexOf("<") < 0);
}

/// Every entry has both translations, keys are unique, and every `t("…")` key used in
/// the Diet templates exists in the catalog.
unittest
{
    import std.algorithm : canFind;
    import std.regex : matchAll, regex;

    bool[string] seen;
    foreach (e; catalogEntries)
    {
        assert(e[1].length && e[2].length, "missing translation: " ~ e[0]);
        assert(e[0] !in seen, "duplicate key: " ~ e[0]);
        seen[e[0]] = true;
    }
    static foreach (view; ["layout.dt", "navbar.dt", "index.dt", "editor.dt", "projects.dt",
            "project.dt", "persons.dt", "person.dt", "personfields.dt", "search.dt", "help.dt", "searchresults.dt"])
    {
        foreach (m; import(view).matchAll(regex(`\bt\("([A-Za-z0-9_.]+)"\s*[,)]`)))
            assert(m[1] in seen, view ~ " uses unknown key " ~ m[1]);
    }
}
